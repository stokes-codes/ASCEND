"""Offline static & spec validator for ART-04 VaultWarden Blender 4.x generator.

Runs in plain Python 3 with zero Blender dependency. Verifies:
- Clean Python syntax (ast.parse) and Blender 4.1+ safety (no removed use_auto_smooth)
- Required 7-part enemy rig naming and parentLimb contract in both split (9-part) and merged (7-part) modes
- Scale & silhouette targets (7.20 tall x 5.60 wide, feet resting at Z = 0.0, wider than Stalker/Cantor)
- Triangle budget compliance (<= 3,500 Stalker baseline AND <= 5,000 PR #94 Warden proposal)
- Guard clearance (VaultShield clear of chest slit & above floor tells)
- Untextured Neon Chest slit (#A7B4C2) and Roblox (X, Z, -Y) weld offset consistency
"""

from __future__ import annotations

import ast
from pathlib import Path
import sys

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import generate_vault_warden as vw  # noqa: E402

FORBIDDEN_BLENDER4_PATTERNS = (
    "use_auto_smooth",
    "bpy.ops.mesh.primitive_cube_add(",  # prefer bmesh for deterministic construction
)


def validate_syntax_and_blender4_safety() -> list[str]:
    errors: list[str] = []
    target = SCRIPT_DIR / "generate_vault_warden.py"
    source = target.read_text(encoding="utf-8")
    try:
        ast.parse(source, filename=str(target))
    except SyntaxError as exc:
        errors.append(f"SyntaxError in {target.name}: {exc}")

    for line_no, line in enumerate(source.splitlines(), start=1):
        stripped = line.strip()
        if stripped.startswith("#"):
            continue
        for pat in FORBIDDEN_BLENDER4_PATTERNS:
            if pat in stripped:
                errors.append(f"{target.name}:{line_no} contains forbidden Blender 4.x pattern {pat!r}")
    return errors


def validate_blockout_mode(merge_equipment: bool) -> list[str]:
    errors: list[str] = []
    mode_label = "merged_7_parts" if merge_equipment else "split_9_parts"
    spec = vw.build_offline_blockout_spec(merge_equipment=merge_equipment)
    parts = spec["parts"]

    # Required 7 enemy parts must always exist.
    for req in vw.REQUIRED_ENEMY_PARTS:
        if req not in parts:
            errors.append(f"[{mode_label}] Missing required enemy part: {req}")

    if not merge_equipment:
        for equip, expected_parent in (("VaultShield", "LeftArm"), ("VaultMaul", "RightArm")):
            if equip not in parts:
                errors.append(f"[{mode_label}] Missing equipment part: {equip}")
            elif parts[equip]["parentLimb"] != expected_parent:
                errors.append(
                    f"[{mode_label}] {equip} parentLimb={parts[equip]['parentLimb']!r}, expected {expected_parent!r}"
                )

    if spec["partCount"] > vw.MAX_PARTS_BUDGET:
        errors.append(f"[{mode_label}] partCount {spec['partCount']} exceeds cap {vw.MAX_PARTS_BUDGET}")

    if spec["plannedTriangles"] > vw.STALKER_BASELINE_BUDGET:
        errors.append(
            f"[{mode_label}] plannedTriangles {spec['plannedTriangles']} exceeds Stalker baseline {vw.STALKER_BASELINE_BUDGET}"
        )
    if spec["plannedTriangles"] > vw.WARDEN_PROPOSED_BUDGET:
        errors.append(
            f"[{mode_label}] plannedTriangles {spec['plannedTriangles']} exceeds PR #94 cap {vw.WARDEN_PROPOSED_BUDGET}"
        )

    bounds = spec["overallPlannedBounds"]
    width = bounds["sizeBlender"][0]
    height = bounds["sizeBlender"][2]
    min_z = bounds["minBlender"][2]

    if abs(height - 7.20) > 0.05:
        errors.append(f"[{mode_label}] Planned height {height} != 7.20 studs")
    if abs(width - 5.60) > 0.05:
        errors.append(f"[{mode_label}] Planned width {width} != 5.60 studs")
    if abs(min_z) > 1e-4:
        errors.append(f"[{mode_label}] Feet min Z {min_z} != 0.0")

    # Chest must stay untextured Neon.
    chest = parts["Chest"]
    if chest["textured"] or not chest["emissive"]:
        errors.append(f"[{mode_label}] Chest must be untextured emissive Neon")

    # Verify wide planted leg pivots (wider than HollowStalker +/-0.43) and flat feet.
    left_leg = parts["LeftLeg"]
    right_leg = parts["RightLeg"]
    if abs(left_leg["pivotBlender"][0]) <= 0.60 or abs(right_leg["pivotBlender"][0]) <= 0.60:
        errors.append(f"[{mode_label}] Leg stance pivots too narrow for VaultWarden")
    if left_leg["plannedBounds"]["minBlender"][2] != 0.0 or right_leg["plannedBounds"]["minBlender"][2] != 0.0:
        errors.append(f"[{mode_label}] Both feet must rest at Z = 0.0")

    # Verify Guard shield clearance from chest slit & floor tells (split mode).
    if not merge_equipment:
        shield_box = parts["VaultShield"]["plannedBounds"]
        torso_box = parts["Torso"]["plannedBounds"]
        if shield_box["maxBlender"][0] > torso_box["minBlender"][0]:
            errors.append(f"[{mode_label}] VaultShield overlaps Torso X bounds in neutral pose")
        if shield_box["minBlender"][2] < 0.75:
            errors.append(f"[{mode_label}] VaultShield hangs too close to floor tells (min Z < 0.75)")

    # Verify Roblox coordinate conversion on every part.
    for name, p in parts.items():
        expected_weld = vw.compute_weld_offset_roblox(
            p["plannedBounds"]["centerBlender"],
            p["pivotBlender"],
        )
        if p["weldOffsetRoblox"] != expected_weld:
            errors.append(f"[{mode_label}] {name} weldOffsetRoblox mismatch: {p['weldOffsetRoblox']} != {expected_weld}")

    return errors


def main() -> int:
    errors: list[str] = []
    errors.extend(validate_syntax_and_blender4_safety())
    errors.extend(validate_blockout_mode(merge_equipment=False))
    errors.extend(validate_blockout_mode(merge_equipment=True))

    if errors:
        print("VaultWarden validation FAILED:")
        for err in errors:
            print(f"  - {err}")
        return 1

    split_spec = vw.build_offline_blockout_spec(merge_equipment=False)
    print(
        "VaultWarden offline validation PASSED: "
        f"{split_spec['partCount']} parts (split) / 7 parts (merged), "
        f"{split_spec['plannedTriangles']} planned tris "
        f"(<= {vw.STALKER_BASELINE_BUDGET} Stalker baseline & <= {vw.WARDEN_PROPOSED_BUDGET} PR #94 cap), "
        f"{split_spec['overallPlannedBounds']['sizeBlender'][0]}W x "
        f"{split_spec['overallPlannedBounds']['sizeBlender'][2]}H studs."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
