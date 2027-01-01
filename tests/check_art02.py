"""Build ART-02 spaces in a Luau mock and check the greybox contract.

Luau CLI modules cannot see Roblox globals, so this harness loads the art
sources into one mocked environment. It is a static construction check, not a
Studio playtest.
"""
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
LUAU = "luau"

MODULES = [
    ("Theme", ROOT / "src/server/Art/Theme.luau"),
    ("Layout", ROOT / "src/server/Art/Layout.luau"),
    ("GothicKit", ROOT / "src/server/Art/GothicKit.luau"),
    ("LightingPresets", ROOT / "src/server/Art/LightingPresets.luau"),
    ("VfxPool", ROOT / "src/server/Art/VfxPool.luau"),
    ("Modes", ROOT / "src/shared/Modes.luau"),
    ("Bastion", ROOT / "src/shared/Bastion.luau"),
    ("PracticeGround", ROOT / "src/shared/PracticeGround.luau"),
    ("BastionBlocks", ROOT / "src/server/Art/BastionBlocks.luau"),
    ("LobbyBuilder", ROOT / "src/server/Art/LobbyBuilder.luau"),
    ("WorldBuilder", ROOT / "src/server/Art/WorldBuilder.luau"),
    ("Greybox", ROOT / "src/server/Tower/Roblox/Greybox.luau"),
    ("StalkerLook", ROOT / "src/server/Art/StalkerLook.luau"),
]
# StalkerLook is loaded after Theme because it requires Theme.


def static_checks() -> None:
    greybox = (ROOT / "src/server/Tower/Roblox/Greybox.luau").read_text(encoding="utf-8")
    bootstrap = (ROOT / "src/server/Bootstrap.server.luau").read_text(encoding="utf-8")
    tell = (ROOT / "src/server/Enemies/TellShape.luau").read_text(encoding="utf-8")
    pose = (ROOT / "src/server/Enemies/StalkerPose.luau").read_text(encoding="utf-8")
    kit = (ROOT / "src/server/Art/GothicKit.luau").read_text(encoding="utf-8")
    builder = (ROOT / "src/server/Art/WorldBuilder.luau").read_text(encoding="utf-8")
    stalker = (ROOT / "src/server/Enemies/Roblox/StalkerBody.luau").read_text(encoding="utf-8")
    if "WorldBuilder.createSanctuary" not in greybox or "WorldBuilder.createArena" not in greybox:
        raise SystemExit("Greybox must keep the createSanctuary/createArena API")
    if "Lifecycle.boot({})" not in bootstrap:
        raise SystemExit("ART-02 must not activate live Bootstrap")
    if "SWIPE_SLICES = 12" not in tell:
        raise SystemExit("TellShape swipe geometry changed")
    if "legSpread = 37" not in pose:
        raise SystemExit("Stagger pose changed")
    for flag in ("CanCollide = false", "CanQuery = false", "CanTouch = false", "Anchored = true"):
        if flag not in kit:
            raise SystemExit(f"GothicKit.decor missing {flag}")
    for token in ('"Floor"', '"Wall"'):
        if token not in kit:
            raise SystemExit(f"GothicKit missing collision proxy {token}")
    for token in ('"Trim"', '"TowerGate"', '"Keeper"', '"SpawnPad"', '"Pillar"', '"SouthGate"'):
        if token not in builder:
            raise SystemExit(f"WorldBuilder missing collision proxy {token}")
    if "TellShape.strips" not in stalker:
        raise SystemExit("StalkerBody must keep TellShape markings")
    look = (ROOT / "src/server/Art/StalkerLook.luau").read_text(encoding="utf-8")
    if "StalkerAura" not in look or "StalkerAuraWisp" not in look:
        raise SystemExit("StalkerLook must add the tiny aura glow")
    if "tween:Cancel()" not in look:
        raise SystemExit("StalkerLook must cancel spawn fade tweens before a tell")
    if "model.Destroying:Connect" not in look or "function cleanup" not in look:
        raise SystemExit("StalkerLook must clear tween tables when a model is destroyed")
    if "weld.Part0 = parent" not in look or 'limb(model, "Head")' not in look:
        raise SystemExit("StalkerLook decor must weld to animated limbs")
    if "weld.Part0 = root" in look:
        raise SystemExit("StalkerLook must not weld decor to the root")
    if 'SetAttribute("LookLimb"' not in look:
        raise SystemExit("StalkerLook must tag decor with LookLimb for death motion")
    if 'highlight.Name = "StalkerRim"' in look:
        raise SystemExit("StalkerLook must use one Highlight")
    builder = (ROOT / "src/server/Art/WorldBuilder.luau").read_text(encoding="utf-8")
    if "LightingPresets.applyArena" in builder:
        raise SystemExit("Arena builders must not swap the shared Lighting preset")
    if "VfxPool.create(model" not in builder:
        raise SystemExit("Arena VFX pools must live on the arena model")
    if "HeroTowerGate" not in kit or "HeroCinderCrown" not in kit:
        raise SystemExit("GothicKit must add the room hero landmarks")
    if "ParticleEmitter" not in kit:
        raise SystemExit("GothicKit must add ash/ember emitters")
    if (ROOT / "src/server/Art/Theme.luau").read_text(encoding="utf-8").find("tellGold") < 0:
        raise SystemExit("Theme is missing tell gold")


def rewrite(source: str) -> str:
    replacements = {
        'require("./Theme")': 'Modules.Theme',
        'require("./Layout")': 'Modules.Layout',
        'require("./GothicKit")': 'Modules.GothicKit',
        'require("./LightingPresets")': 'Modules.LightingPresets',
        'require("./LobbyBuilder")': 'Modules.LobbyBuilder',
        'require("./BastionBlocks")': 'Modules.BastionBlocks',
        'require("./Modes")': 'Modules.Modes',
        'require(game:GetService("ReplicatedStorage").ASCEND.Modes)': 'Modules.Modes',
        'require(game:GetService("ReplicatedStorage").ASCEND.Bastion)': 'Modules.Bastion',
        'require(game:GetService("ReplicatedStorage").ASCEND.PracticeGround)': 'Modules.PracticeGround',
        'require("./VfxPool")': 'Modules.VfxPool',
        'require("../../Art/WorldBuilder")': 'Modules.WorldBuilder',
        'require("../../Art/StalkerLook")': 'Modules.StalkerLook',
    }
    for old, new in replacements.items():
        source = source.replace(old, new)
    return source


def runtime_script() -> str:
    mock = (ROOT / "tests/art02_mock.luau").read_text(encoding="utf-8")
    assertions = (ROOT / "tests/art02_world.luau").read_text(encoding="utf-8")
    chunks = [mock, "local Modules = {}"]
    for name, path in MODULES:
        source = rewrite(path.read_text(encoding="utf-8"))
        chunks.append(f"Modules.{name} = (function()\n{source}\nend)()")
    chunks.append(assertions)
    return "\n".join(chunks)


def main() -> int:
    static_checks()
    script = runtime_script()
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / "art02_runtime.luau"
        path.write_text(script, encoding="utf-8")
        completed = subprocess.run([LUAU, str(path)], cwd=ROOT)
        return completed.returncode


if __name__ == "__main__":
    sys.exit(main())
