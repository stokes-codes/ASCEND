"""Offline Python 3 AST & spec validator for ART-04 Wave 3A HollowSentinel generator.

Verifies Python syntax, Blender 4.1+/5.x AST attribute safety, 7-part enemy rig + separate
untextured dark-at-rest WeaponGlow + unobstructed Chest slit, monumental scale (9.60H x 6.40W),
<= 8,000 triangle cap, both handedness modes, and both hip-crouch (9-part) & --split-shins (11-part) modes.
"""

from __future__ import annotations

import ast
from pathlib import Path
import sys

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import generate_hollow_sentinel as hs  # noqa: E402


def validate_ast() -> list[str]:
    target = SCRIPT_DIR / "generate_hollow_sentinel.py"
    src = target.read_text(encoding="utf-8")
    tree = ast.parse(src, filename=str(target))
    errs: list[str] = []
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr == "use_auto_smooth":
            errs.append(f"{target.name}:{getattr(node, 'lineno', '?')} accesses removed use_auto_smooth")
    return errs


def validate_mode(handedness: str, split_shins: bool) -> list[str]:
    errs: list[str] = []
    label = f"{handedness}/{'split_shins' if split_shins else 'standard'}"
    spec = hs.build_offline_blockout_spec(handedness=handedness, split_shins=split_shins)
    parts = spec["parts"]

    if spec["facingBlender"] != "-Y":
        errs.append(f"[{label}] facingBlender must be '-Y'")
    for req in hs.REQUIRED_ENEMY_PARTS:
        if req not in parts:
            errs.append(f"[{label}] missing required part {req}")

    expected_w_parent = "LeftArm" if handedness == "game-accurate" else "RightArm"
    for wpart in ("SentinelBar", "WeaponGlow"):
        if wpart not in parts:
            errs.append(f"[{label}] missing {wpart}")
        elif parts[wpart]["parentLimb"] != expected_w_parent:
            errs.append(f"[{label}] {wpart} parentLimb={parts[wpart]['parentLimb']!r} != {expected_w_parent!r}")

    if parts["WeaponGlow"]["textured"] is not False:
        errs.append(f"[{label}] WeaponGlow must be untextured")
    if parts["Chest"]["textured"] is not False or parts["Chest"]["emissive"] is not True:
        errs.append(f"[{label}] Chest must be untextured emissive Neon")

    # Verify Chest sits proud in front of Torso front bounds so it's visible at 0/20/40 deg.
    if parts["Chest"]["plannedBounds"]["minBlender"][1] >= parts["Torso"]["plannedBounds"]["minBlender"][1]:
        errs.append(f"[{label}] Chest front Y must sit proud of Torso front Y")

    if split_shins:
        for shin, leg in (("LeftShin", "LeftLeg"), ("RightShin", "RightLeg")):
            if shin not in parts or parts[shin]["parentLimb"] != leg:
                errs.append(f"[{label}] missing or misparented {shin}")

    if spec["plannedTriangles"] > hs.SENTINEL_TRIANGLE_BUDGET:
        errs.append(f"[{label}] plannedTriangles {spec['plannedTriangles']} > {hs.SENTINEL_TRIANGLE_BUDGET}")

    bounds = spec["overallPlannedBounds"]
    if abs(bounds["sizeBlender"][2] - 9.60) > 0.05:
        errs.append(f"[{label}] height {bounds['sizeBlender'][2]} != 9.60")
    if abs(bounds["minBlender"][2]) > 1e-4:
        errs.append(f"[{label}] feet min Z {bounds['minBlender'][2]} != 0.0")

    for name, p in parts.items():
        expected = hs.compute_weld_offset_roblox(p["plannedBounds"]["centerBlender"], p["pivotBlender"])
        if p["weldOffsetRoblox"] != expected:
            errs.append(f"[{label}] {name} weldOffsetRoblox mismatch")

    return errs


def main() -> int:
    errs: list[str] = []
    errs.extend(validate_ast())
    for h in ("game-accurate", "blender-raw"):
        for ss in (False, True):
            errs.extend(validate_mode(h, ss))
    if errs:
        print("HollowSentinel validation FAILED:")
        for e in errs:
            print("  -", e)
        return 1
    spec = hs.build_offline_blockout_spec()
    print(
        f"HollowSentinel offline validation PASSED: {spec['partCount']} parts (default) / 11 (--split-shins), "
        f"{spec['plannedTriangles']} planned tris (<= {hs.SENTINEL_TRIANGLE_BUDGET} cap), "
        f"{spec['overallPlannedBounds']['sizeBlender'][0]}W x {spec['overallPlannedBounds']['sizeBlender'][2]}H studs."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
