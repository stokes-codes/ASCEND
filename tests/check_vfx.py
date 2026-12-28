"""Static, Rojo boundary, and optional headless Luau checks for VFX-01."""
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
VFX_DIR = ROOT / "src/client/VFX"
COMBAT_EFFECTS = ROOT / "src/client/Effects/CombatEffects.luau"
VFX_TEST = ROOT / "tests/vfx.luau"

PURE_MODULES = ("Settings.luau", "Presets.luau", "Budget.luau", "Pool.luau", "TellPlan.luau")
ROBLOX_MODULES = ("Runtime.luau", "TellVfx.luau")
FORBIDDEN_IN_PURE = (
    "Instance.new",
    "game:GetService",
    "Workspace",
    "Color3.",
    "Vector3.",
    "CFrame.",
    "TweenService",
    "RunService",
    "GuiService",
)
REQUIRED_COMBAT_EFFECTS_EXPORTS = (
    "swing",
    "slam",
    "sweep",
    "prepare",
    "dodge",
    "hit",
    "parry",
    "parried",
    "guard",
    "hurt",
)


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def check_strict_and_assets() -> None:
    targets = [VFX_DIR / name for name in (*PURE_MODULES, *ROBLOX_MODULES)] + [COMBAT_EFFECTS, VFX_TEST]
    for path in targets:
        if not path.is_file():
            fail(f"Missing expected VFX file: {path.relative_to(ROOT)}")
        text = path.read_text(encoding="utf-8")
        first_line = text.splitlines()[0].strip() if text.splitlines() else ""
        if first_line != "--!strict":
            fail(f"{path.relative_to(ROOT)} must start with --!strict (got {first_line!r})")
        for lineno, line in enumerate(text.splitlines(), start=1):
            code = line.split("--", 1)[0]
            if "rbxassetid://" in code and path != VFX_TEST:
                fail(f"{path.relative_to(ROOT)}:{lineno} references unauthorized rbxassetid:// upload")

    for name in PURE_MODULES:
        path = VFX_DIR / name
        text = path.read_text(encoding="utf-8")
        for lineno, line in enumerate(text.splitlines(), start=1):
            code = line.split("--", 1)[0]
            for token in FORBIDDEN_IN_PURE:
                if token in code:
                    fail(f"Pure module {path.relative_to(ROOT)}:{lineno} must not reference Roblox API {token!r}")


def check_combat_effects_exports() -> None:
    text = COMBAT_EFFECTS.read_text(encoding="utf-8")
    match = re.search(r"return\s+table\.freeze\(\{(.*)\}\)\s*$", text, re.S)
    if not match:
        fail("CombatEffects.luau must return table.freeze({...})")
    body = match.group(1)
    for export_name in REQUIRED_COMBAT_EFFECTS_EXPORTS:
        if not re.search(rf"\b{export_name}\s*=", body):
            fail(f"CombatEffects.luau missing backward-compatible export: {export_name}")


def check_rojo_sourcemap() -> None:
    raw = subprocess.check_output(["rojo", "sourcemap"], cwd=ROOT, text=True)
    tree = json.loads(raw)

    found: dict[str, str] = {}

    def walk(node: dict, path: tuple[str, ...] = ()) -> None:
        current = (*path, node["name"])
        for fp in node.get("filePaths", []):
            if fp.startswith("src/client/VFX/"):
                found[fp] = "/".join(current)
        for child in node.get("children", []):
            walk(child, current)

    walk(tree)
    for name in (*PURE_MODULES, *ROBLOX_MODULES):
        rel = f"src/client/VFX/{name}"
        if rel not in found:
            fail(f"{rel} missing from Rojo sourcemap")
        if not found[rel].startswith("ASCEND/StarterPlayer/StarterPlayerScripts/ASCEND/VFX/"):
            fail(f"{rel} mapped to unexpected Rojo path: {found[rel]}")


def run_optional_luau() -> None:
    luau_bin = shutil.which("luau")
    if luau_bin:
        subprocess.run([luau_bin, str(VFX_TEST)], cwd=ROOT, check=True)
    else:
        print("NOTE: 'luau' CLI not found on PATH; skipped executing tests/vfx.luau (static & Rojo checks passed).")


def main() -> None:
    check_strict_and_assets()
    check_combat_effects_exports()
    check_rojo_sourcemap()
    print("VFX static, export-compatibility, and Rojo sourcemap checks passed")
    run_optional_luau()


if __name__ == "__main__":
    main()
