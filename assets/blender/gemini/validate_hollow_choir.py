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
        if abs(x) + 1.6 >= 12.0:
            fail(f"choir stone {p['instanceName']} overlaps ramp foot at |X|=12 (edge X={abs(x) + 1.6})")
    for p in s["placements"]:
        if p["collection"] == "RoofVisual" and p["locationBlender"][2] < 24.0:
            fail("RoofVisual below 24")
        if p["instanceName"].startswith("WestRamp_"):
            x = p["locationBlender"][0]
            if abs(x) + 6.0 != 24.0 or abs(x) - 6.0 != 12.0:
                fail(f"{p['instanceName']} must span X in [-24, -12], center={x}")
            if p["rotationZDeg"] != 180.0:
                fail(f"{p['instanceName']} must rotate 180 deg to rise toward -X")
        elif p["instanceName"].startswith("EastRamp_"):
            x = p["locationBlender"][0]
            if abs(x) + 6.0 != 24.0 or abs(x) - 6.0 != 12.0:
                fail(f"{p['instanceName']} must span X in [12, 24], center={x}")
            if p["rotationZDeg"] != 0.0:
                fail(f"{p['instanceName']} must rotate 0 deg to rise toward +X")
    if "SouthGate" not in by or by["SouthGate"]["locationRoblox"][2] <= 0:
        fail("south gate must map to Roblox +Z")
    if "WallBay_12" in by:
        fail("south gate bay must be left open")
    px = {p["name"]: p for p in s["collisionProxies"]}
    ramps = [p for p in s["collisionProxies"] if "Ramp" in p["name"]]
    if len(ramps) != 4 or any(not p["shape"].startswith("wedge") for p in ramps):
        fail("ramp proxies must be 4 wedges")
    for rp in ramps:
        x = rp["centerBlender"][0]
        if abs(x) + 6.0 != 24.0 or abs(x) - 6.0 != 12.0:
            fail(f"{rp['name']} must span |X| in [12, 24] flush with gallery edge, center={x}")
    edges = [p for p in s["collisionProxies"] if "GalleryEdge" in p["name"]]
    if len(edges) != 4 or any(p["sizeBlender"][2] < 4.0 for p in edges):
        fail("need 4 gallery edge proxies >= 4 studs")
    chord = 2.0 * 41.0 * math.sin(math.radians(11.25))
    for i in range(16):
        wp = px.get(f"Proxy_WallRing_{i:02d}")
        if not wp:
            fail(f"missing Proxy_WallRing_{i:02d}")
        r_center = (wp["centerBlender"][0] ** 2 + wp["centerBlender"][1] ** 2) ** 0.5
        if abs(r_center - 41.0) > 0.02:
            fail(f"Proxy_WallRing_{i:02d} center radius {r_center:.3f} != 41.0 (inner face 40.0)")
        expected_shape = f"box_rot_{i * 22.5:.1f}"
        if wp["shape"] != expected_shape:
            fail(f"Proxy_WallRing_{i:02d} shape={wp['shape']} != {expected_shape} (must be tangential)")
        if wp["sizeBlender"][1] <= chord:
            fail(f"Proxy_WallRing_{i:02d} tangential length {wp['sizeBlender'][1]} <= chord {chord:.2f}")
    # Verify all 5 PipeGroup cover boxes (Claude 8144736303).
    for i in (1, 3, 6, 9, 14):
        pp = px.get(f"Proxy_PipeGroup_{i:02d}")
        if not pp:
            fail(f"missing Proxy_PipeGroup_{i:02d}")
        expected_shape = f"box_rot_{i * 22.5:.1f}"
        if pp["shape"] != expected_shape:
            fail(f"Proxy_PipeGroup_{i:02d} shape={pp['shape']} != {expected_shape}")
        r_inner = (pp["centerBlender"][0] ** 2 + pp["centerBlender"][1] ** 2) ** 0.5 - pp["sizeBlender"][0] * 0.5
        if r_inner > 38.0:
            fail(f"Proxy_PipeGroup_{i:02d} inner radius {r_inner:.3f} > 38.0")
    if "Proxy_CenterFloor" not in px:
        fail("missing center floor proxy")
    # Every visible walkable gallery point (up to |X|=40.2, Y in [-20, 20]) must have solid floor at Z=3.0.
    for side, gname in ((-1.0, "Proxy_WestGallery"), (1.0, "Proxy_EastGallery")):
        gp = px.get(gname)
        if not gp:
            fail(f"missing {gname}")
        gx, gy, gz = gp["centerBlender"]
        sx, sy, sz = gp["sizeBlender"]
        if abs((gz + sz * 0.5) - 3.0) > 0.1:
            fail(f"{gname} top height {gz + sz * 0.5} != 3.0")
        min_x, max_x = gx - sx * 0.5, gx + sx * 0.5
        lo, hi = (min(side * 24.0, side * 40.2), max(side * 24.0, side * 40.2))
        if min_x > lo or max_x < hi:
            fail(f"{gname} X range [{min_x}, {max_x}] fails to cover visible gallery [{lo}, {hi}]")
        if gy - sy * 0.5 > -20.0 or gy + sy * 0.5 < 20.0:
            fail(f"{gname} Y range does not cover [-20, 20]")
    print(
        f"ART-04 Hollow Choir checks passed: {s['uniqueModularMeshCount']} modules, {s['placedInstanceCount']} instances, "
        f"{len(s['collisionProxies'])} proxies, ~{s['estimatedTotalTriangles']} tris (Blender NOT run)"
    )


if __name__ == "__main__":
    main()
