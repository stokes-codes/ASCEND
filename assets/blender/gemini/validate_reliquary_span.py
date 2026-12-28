"""Offline Python 3 AST & layout validator for ART-04 Floor 3 — Reliquary Span modular gothic kit.

Verifies Python syntax, Blender 4.1+ AST attribute safety, 72x72 cross-bridge geometry,
24-stud bridge width (>= 16 min), visual rails <= 1.5 studs, solid collision edge containment
walls >= 4.0 studs (per Claude 8142026400 CantorRetreat ray check), low dais posts <= 2.5 studs,
mobile triangle & MeshPart budgets, RoofVisual isolation at Z >= 24, and zero fall hazards.
Does NOT run Blender.
"""

from __future__ import annotations

import ast
from pathlib import Path
import sys

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import reliquary_span_kit as rsk  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def main() -> None:
    kit_path = SCRIPT_DIR / "reliquary_span_kit.py"
    src = kit_path.read_text(encoding="utf-8")
    tree = ast.parse(src, filename=str(kit_path))
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr == "use_auto_smooth":
            fail("reliquary_span_kit.py accesses removed Blender 4.1+ attribute use_auto_smooth")

    summary = rsk.layout_summary()
    bounds = summary["roomBounds"]
    budget = summary["budget"]

    if bounds["width"] != 72.0 or bounds["length"] != 72.0:
        fail(f"Reliquary Span bounds must be 72x72 (got {bounds['width']}x{bounds['length']})")
    if bounds["bridgeWidth"] < 16.0:
        fail(f"Bridge width must be >= 16 studs (got {bounds['bridgeWidth']})")
    if bounds["visualRailHeight"] > 1.5:
        fail(f"Visual rail height must be <= 1.5 studs (got {bounds['visualRailHeight']})")
    if bounds["collisionEdgeWallHeight"] < 24.0:
        fail(f"Collision bridge edge wall height must be >= 24.0 studs (got {bounds['collisionEdgeWallHeight']})")
    if bounds["clearHeight"] < 24.0:
        fail(f"Clear height must be >= 24 studs (got {bounds['clearHeight']})")
    if bounds["fallHazards"] is not False:
        fail("Floor 3 must NOT introduce fall hazards")

    if summary["uniqueModularMeshCount"] > budget["maxModularMeshParts"]:
        fail(f"Unique modular MeshParts {summary['uniqueModularMeshCount']} > {budget['maxModularMeshParts']}")
    if summary["estimatedTotalTriangles"] > budget["maxEnvironmentTriangles"]:
        fail(
            f"Estimated room tris {summary['estimatedTotalTriangles']} > "
            f"{budget['maxEnvironmentTriangles']}"
        )

    # Low cover posts <= 2.5 studs & rails <= 1.5 studs.
    for mod in summary["modules"]:
        if mod["category"] == "Cover" and mod["sizeStuds"][2] > bounds["maxLowCoverHeight"]:
            fail(f"Cover module {mod['moduleId']} exceeds 2.5-stud height cap: {mod['sizeStuds'][2]}")
        if mod["moduleId"] == "span_bridge_rail" and mod["sizeStuds"][2] > 1.5:
            fail(f"Bridge rail exceeds 1.5-stud visual cap: {mod['sizeStuds'][2]}")

    # Verify all 8 solid bridge-edge containment proxies exist at >= 4.0 studs height (Claude 8142026400).
    proxies_by_name = {p["name"]: p for p in summary["collisionProxies"]}
    edge_proxies = [p for p in summary["collisionProxies"] if p["name"].startswith("Proxy_BridgeEdge_")]
    if len(edge_proxies) != 8:
        fail(f"Expected 8 bridge-edge collision proxies, got {len(edge_proxies)}")
    for ep in edge_proxies:
        if ep["sizeRoblox"][1] < 24.0:
            fail(f"Collision edge proxy {ep['name']} height {ep['sizeRoblox'][1]} < 24.0 studs")

    # Verify all 4 ReliquaryBier cover boxes and flush outer wall inner faces (Claude 8144736303).
    for bname in (
        "Proxy_ReliquaryBier_WestNorth",
        "Proxy_ReliquaryBier_WestSouth",
        "Proxy_ReliquaryBier_EastNorth",
        "Proxy_ReliquaryBier_EastSouth",
    ):
        if bname not in proxies_by_name:
            fail(f"Missing ReliquaryBier collision proxy: {bname}")
    nw = proxies_by_name["Proxy_NorthWall"]
    sw = proxies_by_name["Proxy_SouthWall"]
    ww = proxies_by_name["Proxy_WestWall"]
    ew = proxies_by_name["Proxy_EastWall"]
    if round(nw["centerBlender"][1] - nw["sizeBlender"][1] * 0.5, 3) != 33.8:
        fail(f"Proxy_NorthWall inner face must be +33.8 (got {nw})")
    if round(sw["centerBlender"][1] + sw["sizeBlender"][1] * 0.5, 3) != -33.6:
        fail(f"Proxy_SouthWall inner face must be -33.6 (got {sw})")
    if round(ww["centerBlender"][0] + ww["sizeBlender"][0] * 0.5, 3) != -33.8:
        fail(f"Proxy_WestWall inner face must be -33.8 (got {ww})")
    if round(ew["centerBlender"][0] - ew["sizeBlender"][0] * 0.5, 3) != 33.8:
        fail(f"Proxy_EastWall inner face must be +33.8 (got {ew})")

    # Verify raw glTF orientation: south entry at +Z Roblox, Cantors at X = +/-22.
    markers = summary["provisionalMarkers"]
    entry_r = rsk.blender_to_roblox_pos(markers["playerSouthEntranceBlender"])
    if entry_r[2] <= 0:
        fail(f"South entry must map to Roblox +Z, got {entry_r}")
    cantor_rs = [rsk.blender_to_roblox_pos(p) for p in markers["ashCantorBridgeSpawnsBlender"]]
    if cantor_rs != [[-22.0, 0.0, 0.0], [22.0, 0.0, 0.0]]:
        fail(f"Unexpected AshCantor bridge markers: {cantor_rs}")

    # Verify RoofVisual vault ribs isolated at Z >= 24.
    roof_items = [p for p in summary["placements"] if p["collection"] == "RoofVisual"]
    if not roof_items:
        fail("Missing RoofVisual cross-vault ribs")
    for r in roof_items:
        if r["locationBlender"][2] < 24.0:
            fail(f"RoofVisual item {r['instanceName']} below Z=24: {r['locationBlender'][2]}")

    print(
        f"ART-04 Reliquary Span checks passed: {summary['uniqueModularMeshCount']} modular pieces, "
        f"{summary['placedInstanceCount']} instances, {len(summary['collisionProxies'])} collision proxies "
        f"(incl. 8 x 24-stud bridge edge walls), ~{summary['estimatedTotalTriangles']} tris (Blender NOT run)"
    )


if __name__ == "__main__":
    main()
