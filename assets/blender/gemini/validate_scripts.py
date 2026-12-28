"""Offline Python 3 AST, rig-contract, pivot, and budget validator for ART-03 scripts.

Runs cleanly without Blender installed. Does NOT claim Blender export or render execution.
Uses AST attribute inspection on generator/toolkit scripts only so sibling validators
referencing removed Blender 4.x attribute names in string guards never trigger false positives.
"""

from __future__ import annotations

import ast
from pathlib import Path
import sys

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import common  # noqa: E402
import generate_ash_cantor  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def check_syntax_and_blender4_ast() -> None:
    for path in sorted(SCRIPT_DIR.glob("*.py")):
        src = path.read_text(encoding="utf-8")
        tree = ast.parse(src, filename=str(path))
        # Inspect attribute access only on generator/toolkit scripts (never validator string constants).
        if path.name.startswith("validate_"):
            continue
        for node in ast.walk(tree):
            if isinstance(node, ast.Attribute) and node.attr == "use_auto_smooth":
                fail(
                    f"{path.name}:{getattr(node, 'lineno', '?')} accesses removed "
                    "Blender 4.1+ attribute use_auto_smooth"
                )


def check_ash_cantor_contract() -> None:
    # Default mode must omit FocusCenser (empty open palms for both-hand casting per Claude).
    summary = generate_ash_cantor.blockout_summary()
    parts = summary["parts"]

    if "FocusCenser" in parts:
        fail("Default AshCantor blockout must omit FocusCenser (--no-focus default)")

    # 1. Exact 7 required enemy meshes per Claude's ART-03 rig handoff.
    for req in common.REQUIRED_ENEMY_PARTS:
        if req not in parts:
            fail(f"AshCantor missing required rigid part: {req}")

    # 2. Separate untextured tintable LeftForearm & RightForearm meshes (matching Stalker in ModelLayout.luau).
    for side in ("Left", "Right"):
        forearm = f"{side}Forearm"
        arm = f"{side}Arm"
        if forearm not in parts:
            fail(f"AshCantor missing separate tintable mesh: {forearm}")
        if parts[forearm]["parentLimb"] != arm:
            fail(f"{forearm} must have parentLimb={arm!r}, got {parts[forearm]['parentLimb']!r}")
        if parts[forearm]["textured"] is not False:
            fail(f"{forearm} must stay untextured so runtime can recolor the MeshPart cleanly")

    # 3. Triangle budget <= 3,500 in both default and optional --with-focus modes.
    if summary["plannedTotalTriangles"] > generate_ash_cantor.TRIANGLE_BUDGET:
        fail(
            f"AshCantor default planned tris {summary['plannedTotalTriangles']} exceeds "
            f"budget {generate_ash_cantor.TRIANGLE_BUDGET}"
        )

    # 4. Feet at Z = 0.0, top at 6.60 studs (taller than HollowStalker's 5.925).
    for leg in ("LeftLeg", "RightLeg"):
        min_z = parts[leg]["plannedBoundingBoxBlender"]["min"][2]
        if abs(min_z) > 1e-4:
            fail(f"{leg} foot must rest at Z = 0.0 (got {min_z})")
    head_max_z = parts["Head"]["plannedBoundingBoxBlender"]["max"][2]
    if abs(head_max_z - 6.60) > 1e-4:
        fail(f"AshCantor height must be 6.60 studs (got {head_max_z})")

    # 5. Separate untextured emissive Chest core & unobstructed front placement (Claude 8142364873).
    if parts["Chest"]["textured"] is not False or parts["Chest"]["emissive"] is not True:
        fail("Chest must be untextured and emissive so runtime can recolor it")
    chest_front_y = parts["Chest"]["plannedBoundingBoxBlender"]["min"][1]
    torso_front_y = parts["Torso"]["plannedBoundingBoxBlender"]["min"][1]
    if chest_front_y >= torso_front_y:
        fail(
            f"Chest front Y ({chest_front_y}) must sit proud of Torso front Y ({torso_front_y}) "
            "so the violet core is visible from 0/20/40-deg front angles"
        )

    # 6. Symmetry on arms, forearms & legs and valid Roblox (X, Z, -Y) weld offsets.
    for left_name, right_name in (("LeftArm", "RightArm"), ("LeftForearm", "RightForearm"), ("LeftLeg", "RightLeg")):
        lp = parts[left_name]["pivotBlender"]
        rp = parts[right_name]["pivotBlender"]
        if lp[0] != -rp[0] or lp[1] != rp[1] or lp[2] != rp[2]:
            fail(f"Pivots not X-symmetric: {left_name}={lp} vs {right_name}={rp}")

    if common.blender_to_roblox_vec((1.0, 2.0, 3.0)) != [1.0, 3.0, -2.0]:
        fail("blender_to_roblox_vec conversion mismatch")

    # 7. Optional --with-focus mode (game-right -> Blender LeftArm; game-left -> Blender RightArm).
    focus_right = generate_ash_cantor.blockout_summary(include_focus=True, focus_hand="game-right")
    if focus_right["parts"]["FocusCenser"]["parentLimb"] != "LeftArm":
        fail("game-right FocusCenser must mount to Blender LeftArm (swaps on 180-deg Y yaw)")
    if focus_right["plannedTotalTriangles"] > generate_ash_cantor.TRIANGLE_BUDGET:
        fail("with-focus planned triangles exceed budget")

    focus_left = generate_ash_cantor.blockout_summary(include_focus=True, focus_hand="game-left")
    if focus_left["parts"]["FocusCenser"]["parentLimb"] != "RightArm":
        fail("game-left FocusCenser must mount to Blender RightArm (swaps on 180-deg Y yaw)")


def main() -> None:
    check_syntax_and_blender4_ast()
    check_ash_cantor_contract()
    print("ART-03 AshCantor AST, rig-contract, forearm, focus-default, pivot, and budget checks passed (Blender NOT run)")


if __name__ == "__main__":
    main()
