"""Offline Python 3 AST & layout validator for ART-03 Floor 2 — Muted Nave modular gothic kit.

Verifies Python syntax, Blender 4.1+ AST attribute safety, room bounds (52 x 96), >= 16-stud
clear center aisle, <= 2.5-stud visual cover height, >= 24-stud overhead clearance, mobile
triangle & MeshPart budgets, RoofVisual separation, full #101 collision proxy coverage, and
exact C24 (#101) / C25 (#104) registration under Roblox = (X, Z, -Y). Does NOT run Blender.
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
    tree = ast.parse(src, filename=str(kit_path))
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr == "use_auto_smooth":
            fail("muted_nave_kit.py accesses removed Blender 4.1+ attribute use_auto_smooth")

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

    by_name = {p["instanceName"]: p for p in summary["placements"]}
    for p in summary["placements"]:
        mod = mod_by_id[p["moduleId"]]
        if mod["category"] == "Cover":
            cx = abs(p["locationBlender"][0])
            half_w = mod["sizeStuds"][0] * 0.5
            if cx - half_w < 8.0:
                fail(f"Cover {p['instanceName']} intrudes into >= 16-stud center aisle (inner X = {cx - half_w})")

    # Reconcile exact #101 anchors under raw glTF transform Roblox = (X, Z, -Y).
    if by_name["NorthDais"]["locationRoblox"] != [0.0, 0.0, -38.0]:
        fail(f"NorthDais Roblox position must be [0, 0, -38] for #101, got {by_name['NorthDais']['locationRoblox']}")
    if by_name["EastCollapsedColumn"]["locationRoblox"] != [16.0, 0.0, -13.0]:
        fail(
            "EastCollapsedColumn Roblox position must be [16, 0, -13] for #101, "
            f"got {by_name['EastCollapsedColumn']['locationRoblox']}"
        )

    markers = summary["provisionalMarkers"]
    expected_roblox_markers = [
        (markers["playerSouthEntranceBlender"], [0.0, 0.0, 36.0], "Entry"),
        (markers["waveAStalkerSpawnsBlender"][0], [-6.0, 0.0, 14.0], "WaveA_1"),
        (markers["waveAStalkerSpawnsBlender"][1], [6.0, 0.0, 14.0], "WaveA_2"),
        (markers["waveBStalkerSpawnBlender"], [-8.0, 2.0, -35.0], "WaveB_Stalker"),
        (markers["waveBAshCantorDaisSpawnBlender"], [6.0, 2.0, -35.0], "WaveB_Cantor"),
    ]
    for b_pos, expected_r, label in expected_roblox_markers:
        got = muted_nave_kit.blender_to_roblox_pos(b_pos)
        if got != expected_r:
            fail(f"{label} Roblox marker {got} != expected {expected_r}")

    # Verify full #101 collision proxy coverage (floor, pews, column, smooth wedge ramp, dais, walls).
    proxies_by_name = {p["name"]: p for p in summary["collisionProxies"]}
    for req_proxy in (
        "Proxy_Floor",
        "Proxy_WestPew",
        "Proxy_WestPew_2",
        "Proxy_WestPew_3",
        "Proxy_EastPew",
        "Proxy_EastPew_2",
        "Proxy_EastCollapsedColumn",
        "Proxy_DaisLectern",
        "Proxy_DaisRamp",
        "Proxy_NorthDais",
    ):
        if req_proxy not in proxies_by_name:
            fail(f"Missing required #101/cover collision proxy: {req_proxy}")
    # Verify wall inner faces match innermost visual pier/pilaster/gate faces (Claude 8144736303).
    wx = proxies_by_name["Proxy_WestWall"]
    ex = proxies_by_name["Proxy_EastWall"]
    nw = proxies_by_name["Proxy_NorthWall"]
    sw = proxies_by_name["Proxy_SouthWall"]
    if round(wx["centerBlender"][0] + wx["sizeBlender"][0] * 0.5, 3) != -23.2:
        fail(f"Proxy_WestWall inner face must be -23.2 (got {wx})")
    if round(ex["centerBlender"][0] - ex["sizeBlender"][0] * 0.5, 3) != 23.2:
        fail(f"Proxy_EastWall inner face must be +23.2 (got {ex})")
    if round(nw["centerBlender"][1] - nw["sizeBlender"][1] * 0.5, 3) != 45.9:
        fail(f"Proxy_NorthWall inner face must be +45.9 (got {nw})")
    if round(sw["centerBlender"][1] + sw["sizeBlender"][1] * 0.5, 3) != -45.6:
        fail(f"Proxy_SouthWall inner face must be -45.6 (got {sw})")
    if proxies_by_name["Proxy_DaisRamp"].get("shape") != "wedge_north_up":
        fail("Proxy_DaisRamp must be a rising wedge ('wedge_north_up'), not a flat vertical box")

    # Verify visual north apse wall encloses the room behind the dais (Claude 8142364873).
    if "NorthApseWall" not in by_name:
        fail("Missing visual NorthApseWall behind NorthDais")

    # Verify RoofVisual vault ribs are isolated at Z >= 24 for PR #85 camera fade compatibility.
    roof_items = [p for p in summary["placements"] if p["collection"] == "RoofVisual"]
    if not roof_items:
        fail("Missing RoofVisual collection items for overhead vaults")
    for r in roof_items:
        if r["locationBlender"][2] < 24.0:
            fail(f"RoofVisual item {r['instanceName']} below 24-stud clearance: Z={r['locationBlender'][2]}")

    print(
        f"ART-03 Muted Nave checks passed: {summary['uniqueModularMeshCount']} modular pieces, "
        f"{summary['placedInstanceCount']} instances, {len(summary['collisionProxies'])} collision proxies, "
        f"~{summary['estimatedTotalTriangles']} tris, reconciled with #101 (Blender NOT run)"
    )


if __name__ == "__main__":
    main()
