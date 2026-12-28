"""Offline Python 3 validator for ART-03 Floor 2 — Muted Nave modular gothic kit.

Verifies Python syntax, Blender 4.1+ compatibility, room bounds (52 x 96), >= 16-stud
clear center aisle, <= 2.5-stud cover height, >= 24-stud overhead clearance, mobile
triangle & MeshPart budgets, and RoofVisual separation. Does NOT run Blender.
"""

from __future__ import annotations

import ast
from pathlib import Path
import sys

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import muted_nave_kit  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def main() -> None:
    kit_path = SCRIPT_DIR / "muted_nave_kit.py"
    src = kit_path.read_text(encoding="utf-8")
    ast.parse(src, filename=str(kit_path))
    if "use_auto_smooth" in src:
        fail("muted_nave_kit.py uses removed Blender 4.1+ use_auto_smooth")

    summary = muted_nave_kit.layout_summary()
    bounds = summary["roomBounds"]
    budget = summary["budget"]

    # Room bounds match D02 / PR #94 / Astra C24 PR #101 (52 wide x 96 long).
    if bounds["width"] != 52.0 or bounds["length"] != 96.0:
        fail(f"Muted Nave bounds must be 52x96 (got {bounds['width']}x{bounds['length']})")
    if bounds["clearHeight"] < 24.0:
        fail(f"Clear height must be >= 24 studs (got {bounds['clearHeight']})")
    if bounds["centerAisleClearWidth"] < 16.0:
        fail(f"Center aisle must be >= 16 studs wide (got {bounds['centerAisleClearWidth']})")
    if bounds["southGateClearWidth"] < 10.0 or bounds["southGateClearHeight"] < 12.0:
        fail("South gate clear opening must be >= 10x12 studs")

    # Mobile budgets per PR #94 FLOORS_2_5_ENVIRONMENT.md.
    if summary["uniqueModularMeshCount"] > budget["maxModularMeshParts"]:
        fail(f"Unique modular MeshParts {summary['uniqueModularMeshCount']} > {budget['maxModularMeshParts']}")
    if summary["estimatedTotalTriangles"] > budget["maxEnvironmentTriangles"]:
        fail(
            f"Estimated room tris {summary['estimatedTotalTriangles']} > "
            f"{budget['maxEnvironmentTriangles']}"
        )

    # Low cover height <= 2.5 studs & clear center corridor X in [-10, +10].
    mod_by_id = {m["moduleId"]: m for m in summary["modules"]}
    for mod in summary["modules"]:
        if mod["category"] == "Cover" and mod["sizeStuds"][2] > bounds["maxLowCoverHeight"]:
            fail(f"Cover module {mod['moduleId']} exceeds 2.5-stud height cap: {mod['sizeStuds'][2]}")

    for p in summary["placements"]:
        mod = mod_by_id[p["moduleId"]]
        if mod["category"] == "Cover":
            cx = abs(p["locationBlender"][0])
            half_w = mod["sizeStuds"][0] * 0.5
            if cx - half_w < 8.0:
                fail(f"Cover {p['instanceName']} intrudes into >= 16-stud center aisle (inner X = {cx - half_w})")

    # Verify RoofVisual vault ribs are isolated at Z >= 24 for PR #85 camera fade compatibility.
    roof_items = [p for p in summary["placements"] if p["collection"] == "RoofVisual"]
    if not roof_items:
        fail("Missing RoofVisual collection items for overhead vaults")
    for r in roof_items:
        if r["locationBlender"][2] < 24.0:
            fail(f"RoofVisual item {r['instanceName']} below 24-stud clearance: Z={r['locationBlender'][2]}")

    print(
        f"ART-03 Muted Nave checks passed: {summary['uniqueModularMeshCount']} modular pieces, "
        f"{summary['placedInstanceCount']} instances, ~{summary['estimatedTotalTriangles']} tris (Blender NOT run)"
    )


if __name__ == "__main__":
    main()
