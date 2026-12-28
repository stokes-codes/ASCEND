"""Offline AST & layout validator for ART-04 Floor 4 Hollow Choir kit (no Blender needed)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import hollow_choir_kit as hck  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def main() -> None:
    src = (HERE / "hollow_choir_kit.py").read_text(encoding="utf-8")
    for node in ast.walk(ast.parse(src)):
        if isinstance(node, ast.Attribute) and node.attr == "use_auto_smooth":
            fail("uses removed use_auto_smooth")
    s = hck.layout_summary()
    b, bud = s["roomBounds"], s["budget"]
    if b["diameter"] != 84.0 or b["galleryRise"] != 3.0 or b["rampWidth"] != 12.0:
        fail("diameter/gallery/ramp must be 84/3/12")
    if b["visualRailHeight"] > 1.5 or b["collisionEdgeWallHeight"] < 4.0 or b["fallHazards"]:
        fail("rail/edge-wall/hazard rules")
    if s["uniqueModularMeshCount"] > bud["maxModularMeshParts"]:
        fail("too many modular MeshParts")
    if s["estimatedTotalTriangles"] > bud["maxEnvironmentTriangles"]:
        fail(f"tris {s['estimatedTotalTriangles']} over budget")
    mods = {m["moduleId"]: m for m in s["modules"]}
    for m in s["modules"]:
        if m["category"] == "Cover" and m["sizeStuds"][2] > b["maxLowCoverHeight"]:
            fail("cover too tall")
    by = {p["instanceName"]: p for p in s["placements"]}
    stones = [p for p in s["placements"] if p["instanceName"].startswith("ChoirStone_")]
    if len(stones) != 4:
        fail("need exactly 4 choir stones")
    for p in stones:
        x, y, _ = p["locationBlender"]
        if not 8.0 <= math.hypot(x, y) <= 16.0:
            fail("choir stones must sit on a 8-16 stud ring so the center (r<8) stays open for dodges and slams")
    for p in s["placements"]:
        if p["collection"] == "RoofVisual" and p["locationBlender"][2] < 24.0:
            fail("RoofVisual below 24")
    if "SouthGate" not in by or by["SouthGate"]["locationRoblox"][2] <= 0:
        fail("south gate must map to Roblox +Z")
    if "WallBay_12" in by:
        fail("south gate bay must be left open")
    px = {p["name"]: p for p in s["collisionProxies"]}
    ramps = [p for p in s["collisionProxies"] if "Ramp" in p["name"]]
    if len(ramps) != 4 or any(not p["shape"].startswith("wedge") for p in ramps):
        fail("ramp proxies must be 4 wedges")
    edges = [p for p in s["collisionProxies"] if "GalleryEdge" in p["name"]]
    if len(edges) != 4 or any(p["sizeBlender"][2] < 4.0 for p in edges):
        fail("need 4 gallery edge proxies >= 4 studs")
    if "Proxy_CenterFloor" not in px:
        fail("missing center floor proxy")
    print(
        f"ART-04 Hollow Choir checks passed: {s['uniqueModularMeshCount']} modules, {s['placedInstanceCount']} instances, "
        f"{len(s['collisionProxies'])} proxies, ~{s['estimatedTotalTriangles']} tris (Blender NOT run)"
    )


if __name__ == "__main__":
    main()
