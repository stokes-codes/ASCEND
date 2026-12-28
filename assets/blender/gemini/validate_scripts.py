"""Offline Python 3 syntax, rig-contract, pivot, and budget validator for ART-03 scripts.

Runs cleanly without Blender installed. Does NOT claim Blender export or render execution.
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


def check_syntax() -> None:
    for path in sorted(SCRIPT_DIR.glob("*.py")):
        src = path.read_text(encoding="utf-8")
        ast.parse(src, filename=str(path))
        # Guard against Blender 4.1+ removed mesh.use_auto_smooth API in generator scripts.
        if path.name != Path(__file__).name and "use_auto_smooth" in src:
            fail(f"{path.name} uses removed Blender 4.1+ use_auto_smooth attribute")


def check_ash_cantor_contract() -> None:
    summary = generate_ash_cantor.blockout_summary(include_focus=True)
    parts = summary["parts"]

    # 1. Exact 7 required enemy meshes per Claude's ART-03 rig handoff.
    for req in common.REQUIRED_ENEMY_PARTS:
        if req not in parts:
            fail(f"AshCantor missing required rigid part: {req}")

    # 2. Triangle budget <= 3,500 (including optional FocusCenser).
    if summary["plannedTotalTriangles"] > generate_ash_cantor.TRIANGLE_BUDGET:
        fail(
            f"AshCantor planned tris {summary['plannedTotalTriangles']} exceeds "
            f"budget {generate_ash_cantor.TRIANGLE_BUDGET}"
        )

    # 3. Feet at Z = 0.0, top at 6.60 studs (taller than HollowStalker's 5.925).
    for leg in ("LeftLeg", "RightLeg"):
        min_z = parts[leg]["plannedBoundingBoxBlender"]["min"][2]
        if abs(min_z) > 1e-4:
            fail(f"{leg} foot must rest at Z = 0.0 (got {min_z})")
    head_max_z = parts["Head"]["plannedBoundingBoxBlender"]["max"][2]
    if abs(head_max_z - 6.60) > 1e-4:
        fail(f"AshCantor height must be 6.60 studs (got {head_max_z})")

    # 4. Separate untextured emissive Chest core + ForearmGlow warning slots on arms.
    if parts["Chest"]["textured"] is not False or parts["Chest"]["emissive"] is not True:
        fail("Chest must be untextured and emissive so runtime can recolor it")
    for arm in ("LeftArm", "RightArm"):
        if parts[arm]["glowSlot"] != "ForearmGlow":
            fail(f"{arm} must expose ForearmGlow material slot")

    # 5. Symmetry on arms & legs and valid Roblox (X, Z, -Y) weld offsets.
    la_piv = parts["LeftArm"]["pivotBlender"]
    ra_piv = parts["RightArm"]["pivotBlender"]
    if la_piv[0] != -ra_piv[0] or la_piv[1] != ra_piv[1] or la_piv[2] != ra_piv[2]:
        fail(f"Arm pivots not X-symmetric: {la_piv} vs {ra_piv}")

    ll_piv = parts["LeftLeg"]["pivotBlender"]
    rl_piv = parts["RightLeg"]["pivotBlender"]
    if ll_piv[0] != -rl_piv[0] or ll_piv[1] != rl_piv[1] or ll_piv[2] != rl_piv[2]:
        fail(f"Leg pivots not X-symmetric: {ll_piv} vs {rl_piv}")

    # Verify Roblox conversion math: (X, Y, Z) -> (X, Z, -Y)
    if common.blender_to_roblox_vec((1.0, 2.0, 3.0)) != [1.0, 3.0, -2.0]:
        fail("blender_to_roblox_vec conversion mismatch")

    # Verify no-focus mode also stays valid.
    no_focus = generate_ash_cantor.blockout_summary(include_focus=False)
    if "FocusCenser" in no_focus["parts"]:
        fail("--no-focus mode must omit FocusCenser")
    if no_focus["plannedTotalTriangles"] > generate_ash_cantor.TRIANGLE_BUDGET:
        fail("no-focus planned triangles exceed budget")


def main() -> None:
    check_syntax()
    check_ash_cantor_contract()
    print("ART-03 AshCantor Python syntax, rig-contract, pivot, and budget checks passed (Blender NOT run)")


if __name__ == "__main__":
    main()
