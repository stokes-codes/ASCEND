"""Offline AST & layout validator for ART-04 Floor 5 Sentinel Well kit (no Blender needed)."""

from __future__ import annotations

import ast
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import sentinel_well_kit as swk  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def main() -> None:
    src = (HERE / "sentinel_well_kit.py").read_text(encoding="utf-8")
    for node in ast.walk(ast.parse(src)):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender attr/call: {node.attr}")
    s = swk.layout_summary()
    b, bud = s["roomBounds"], s["budget"]
    if b["width"] != 90.0 or b["length"] != 90.0 or b["clearHeight"] < 28.0:
        fail("room must be 90x90 with >= 28 clear height")
    if b["fallHazards"] or b["checkpointShrine"]:
        fail("no fall hazards or checkpoint shrine allowed")
    if s["uniqueModularMeshCount"] > bud["maxModularMeshParts"] or s["estimatedTotalTriangles"] > bud["maxEnvironmentTriangles"]:
        fail("budget exceeded")
    mods = {m["moduleId"]: m for m in s["modules"]}
    if mods["well_south_gate"]["sizeStuds"][0] != 30.0:
        fail("well_south_gate must span 30 studs to close gaps against SouthBay_1/2")
    px = {p["name"]: p for p in s["collisionProxies"]}
    for cname in ("Proxy_Corner_NW", "Proxy_Corner_NE", "Proxy_Corner_SW", "Proxy_Corner_SE"):
        if cname not in px:
            fail(f"missing corner pier collision proxy: {cname}")
    for wname, axis, expected_inner in (
        ("Proxy_NorthWall", 1, 44.0),
        ("Proxy_SouthWall", 1, -44.0),
        ("Proxy_WestWall", 0, -44.0),
        ("Proxy_EastWall", 0, 44.0),
    ):
        wp = px[wname]
        sign = -1.0 if expected_inner > 0 else 1.0
        inner = round(wp["centerBlender"][axis] + sign * wp["sizeBlender"][axis] * 0.5, 3)
        if inner != expected_inner:
            fail(f"{wname} inner face {inner} != {expected_inner}")
    pillars = [p for p in s["placements"] if p["instanceName"].startswith("Pillar_")]
    if len(pillars) != 4:
        fail("need exactly 4 pillars")
    half = b["width"] / 2.0
    for p in pillars:
        x, y, _ = p["locationBlender"]
        edge = b["pillarSize"] / 2.0
        wall_gap = half - (abs(x) + edge)
        pair_gap = 2 * abs(x) - 2 * edge
        if wall_gap < b["minRushLane"] or pair_gap < b["minRushLane"]:
            fail(f"rush lane < {b['minRushLane']} near {p['instanceName']} (wall {wall_gap}, pair {pair_gap})")
        if abs(x) != abs(y):
            fail("pillars must be symmetric")
    if not any(p["instanceName"] == "SouthGate" and p["locationRoblox"][2] > 0 for p in s["placements"]):
        fail("south gate must map to Roblox +Z")
    for p in s["placements"]:
        if p["collection"] == "RoofVisual" and p["locationBlender"][2] < 28.0:
            fail("RoofVisual below 28")
    names = {p["instanceName"].lower() for p in s["placements"]} | {m["moduleId"] for m in s["modules"]}
    if any(w in n for n in names for w in ("shrine", "checkpoint", "altar", "chest")):
        fail("Floor 5 must not include shrine/checkpoint/altar/chest dressing")
    print(
        f"ART-04 Sentinel Well checks passed: {s['uniqueModularMeshCount']} modules, {s['placedInstanceCount']} instances, "
        f"{len(s['collisionProxies'])} proxies, ~{s['estimatedTotalTriangles']} tris (Blender NOT run)"
    )


if __name__ == "__main__":
    main()
