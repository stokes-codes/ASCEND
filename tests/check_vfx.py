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
    match = re.search(r"local\s+CombatEffects\s*=\s*\{(.*?)\n\}\s*\ntable\.freeze\(CombatEffects\)\s*\nreturn\s+CombatEffects\s*$", text, re.S)
    if not match:
        fail("CombatEffects.luau must freeze and return CombatEffects table")
    body = match.group(1)
    for export_name in REQUIRED_COMBAT_EFFECTS_EXPORTS:
        if not re.search(rf"\b{export_name}\s*=", body):
            fail(f"CombatEffects.luau missing backward-compatible export: {export_name}")


def check_solver_hygiene_and_tell_bounds() -> None:
    # Guard against legacy-solver union-key dictionary annotations and V2 frozen-return patterns.
    union_key_re = re.compile(r"\{\s*\[\s*(?:QualityPreset|ElementId|ResourceKind)\s*\]\s*:")
    frozen_return_re = re.compile(r"^\s*return\s+table\.freeze\(")
    for name in (*PURE_MODULES, *ROBLOX_MODULES):
        path = VFX_DIR / name
        for lineno, line in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
            code = line.split("--", 1)[0]
            if union_key_re.search(code):
                fail(f"{path.relative_to(ROOT)}:{lineno} uses union-key map type rejected by legacy Luau solver")
            if frozen_return_re.search(code):
                fail(f"{path.relative_to(ROOT)}:{lineno} returns table.freeze(...) directly (use statement freeze)")

    # Verify StalkerLunge matches src/server/Enemies/TellShape.luau (width 6, from -3, to 17).
    tell_plan = (VFX_DIR / "TellPlan.luau").read_text(encoding="utf-8")
    lunge_match = re.search(r"local\s+STALKER_LUNGE\s*:\s*TellSpec\s*=\s*\{(.*?)\}", tell_plan, re.S)
    if not lunge_match:
        fail("TellPlan.luau missing STALKER_LUNGE TellSpec")
    lunge_block = lunge_match.group(1)
    for field, expected in (("from", "-3"), ("to", "17"), ("width", "6")):
        if not re.search(rf"\b{field}\s*=\s*{re.escape(expected)}\b", lunge_block):
            fail(f"TellPlan.luau STALKER_LUNGE must set {field} = {expected} to match TellShape.luau")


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
    check_solver_hygiene_and_tell_bounds()
    check_rojo_sourcemap()
    print("VFX static, solver-hygiene, tell-bounds, export-compatibility, and Rojo sourcemap checks passed")
    run_optional_luau()


if __name__ == "__main__":
    main()
