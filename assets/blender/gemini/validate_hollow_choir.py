"""Offline AST, budget, texture & layout validator for ART-04 Floor 4 Hollow Choir v2 (no Blender needed)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import hollow_choir_kit as hck  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _rgb_dist(a: tuple[int, int, int], b: tuple[int, int, int]) -> float:
    return math.sqrt(sum((x - y) ** 2 for x, y in zip(a, b)))


def _decode_png_rgb(data: bytes) -> tuple[int, int, list[tuple[int, int, int]]]:
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        fail("invalid PNG signature")
    pos, w, h, idat = 8, 0, 0, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct = data[pos + 4 : pos + 8]
        pl = data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, bd, ctype = struct.unpack_from(">IIBB", pl)
            if bd != 8 or ctype != 2:
                fail("expected 8-bit RGB PNG")
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    stride = 1 + w * 3
    px = [(raw[y * stride + 1 + x * 3], raw[y * stride + 2 + x * 3], raw[y * stride + 3 + x * 3]) for y in range(h) for x in range(w)]
    return w, h, px


def main() -> None:
    src = (HERE / "hollow_choir_kit.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr == "use_auto_smooth":
            fail("uses removed use_auto_smooth")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id.startswith("_") and node.func.id not in defs:
            fail(f"calls undefined helper {node.func.id}()")
    s = hck.layout_summary()
    b, bud = s["roomBounds"], s["budget"]
    if b["diameter"] != 84.0 or b["galleryRise"] != 3.0 or b["rampWidth"] != 12.0:
        fail("diameter/gallery/ramp must be 84/3/12")
    if b["visualRailHeight"] > 1.5 or b["collisionEdgeWallHeight"] < 4.0 or b["fallHazards"]:
        fail("rail/edge-wall/hazard rules")
    if s["uniqueModularMeshCount"] > bud["maxModularMeshParts"]:
        fail(f"too many modular MeshParts: {s['uniqueModularMeshCount']} > {bud['maxModularMeshParts']}")
    if s["estimatedTotalTriangles"] > bud["maxEnvironmentTriangles"]:
        fail(f"tris {s['estimatedTotalTriangles']} over budget")
    if s["estimatedSplitMeshPartCount"] > bud["maxEstimatedSplitParts"]:
        fail(f"split parts {s['estimatedSplitMeshPartCount']} > {bud['maxEstimatedSplitParts']}")
    if s["textureCount"] > bud["maxTextures"] or s["shadowedLightCount"] > bud["maxShadowedLights"] or s["unshadowedLightCount"] > bud["maxUnshadowedLights"] or s["emitterCount"] > bud["maxRoomEmitters"]:
        fail("Floor 1 lighting/emitter/texture cap exceeded")
    tell_rgb = _hex_rgb(s["palette"]["tell_gold_ref"])
    for key in hck.EMISSIVE_PALETTE_KEYS:
        if _rgb_dist(_hex_rgb(s["palette"][key]), tell_rgb) < 120.0:
            fail(f"emissive {key} too close to tellGold")

    for m in s["modules"]:
        if m["category"] == "Cover" and m["sizeStuds"][2] > b["maxLowCoverHeight"]:
            fail("cover too tall")
    by = {p["instanceName"]: p for p in s["placements"]}
    stones = [p for p in s["placements"] if p["instanceName"].startswith("ChoirStone_")]
    if len(stones) != 4:
        fail("need exactly 4 choir stones")
    for p in stones:
        x, y, _ = p["locationBlender"]
        if not 8.0 <= math.hypot(x, y) <= 16.0 or abs(x) + 1.6 >= 12.0:
            fail(f"bad choir stone placement {p['instanceName']}")
    for p in s["placements"]:
        if p["collection"] == "RoofVisual" and p["locationBlender"][2] < 24.0:
            fail("RoofVisual below 24")
        if p["instanceName"].startswith("WestRamp_"):
            x = p["locationBlender"][0]
            if abs(x) + 6.0 != 24.0 or abs(x) - 6.0 != 12.0 or p["rotationZDeg"] != 180.0:
                fail(f"bad WestRamp {p}")
        elif p["instanceName"].startswith("EastRamp_"):
            x = p["locationBlender"][0]
            if abs(x) + 6.0 != 24.0 or abs(x) - 6.0 != 12.0 or p["rotationZDeg"] != 0.0:
                fail(f"bad EastRamp {p}")
    if "SouthGate" not in by or by["SouthGate"]["locationRoblox"][2] <= 0:
        fail("south gate must map to Roblox +Z")
    if "WallBay_12" in by or "WallBay_04" in by or "NorthGrandOrgan" not in by:
        fail("south gate / grand organ bay assignment mismatch")

    px = {p["name"]: p for p in s["collisionProxies"]}
    if len(s["collisionProxies"]) != 36:
        fail(f"expected 36 untouched proxies, got {len(s['collisionProxies'])}")
    ramps = [p for p in s["collisionProxies"] if "Ramp" in p["name"]]
    if len(ramps) != 4 or any(not p["shape"].startswith("wedge") for p in ramps):
        fail("ramp proxies must be 4 wedges")
    edges = [p for p in s["collisionProxies"] if "GalleryEdge" in p["name"]]
    if len(edges) != 4 or any(p["sizeBlender"][2] < 4.0 for p in edges):
        fail("need 4 gallery edge proxies >= 4 studs")
    chord = 2.0 * 41.0 * math.sin(math.radians(11.25))
    for i in range(16):
        wp = px.get(f"Proxy_WallRing_{i:02d}")
        if not wp or abs(math.hypot(wp["centerBlender"][0], wp["centerBlender"][1]) - 41.0) > 0.02 or wp["shape"] != f"box_rot_{i * 22.5:.1f}" or wp["sizeBlender"][1] <= chord:
            fail(f"bad Proxy_WallRing_{i:02d}")
    for i in (1, 3, 6, 9, 14):
        pp = px.get(f"Proxy_PipeGroup_{i:02d}")
        if not pp or pp["shape"] != f"box_rot_{i * 22.5:.1f}":
            fail(f"bad Proxy_PipeGroup_{i:02d}")
    for side, gname in ((-1.0, "Proxy_WestGallery"), (1.0, "Proxy_EastGallery")):
        gp = px.get(gname)
        if not gp:
            fail(f"missing {gname}")
        gx, gy, gz = gp["centerBlender"]
        sx, sy, sz = gp["sizeBlender"]
        if abs((gz + sz * 0.5) - 3.0) > 0.1:
            fail(f"{gname} top height mismatch")
        lo, hi = min(side * 24.0, side * 40.2), max(side * 24.0, side * 40.2)
        if gx - sx * 0.5 > lo or gx + sx * 0.5 < hi or gy - sy * 0.5 > -20.0 or gy + sy * 0.5 < 20.0:
            fail(f"{gname} coverage mismatch")

    if hck.WORLD_BG_STRENGTH != 1.9:
        fail("expected WORLD_BG_STRENGTH == 1.9")
    li, si = src.find('cols["Lighting"].objects.link(lo)'), src.find("bpy.ops.wm.save_as_mainfile(")
    if li == -1 or si == -1 or li > si:
        fail("lights must be saved before save_as_mainfile()")

    pngs = hck.generate_procedural_texture_pngs(size=64, seed=2026)
    if set(pngs.keys()) != {n for n, _, _ in hck.TEXTURE_SPECS}:
        fail("texture set mismatch")
    for n, raw in pngs.items():
        w, h, pixels = _decode_png_rgb(raw)
        if (w, h) != (64, 64):
            fail(f"{n} bad dims")
        if n == "choir_rotunda_floor_albedo":
            mr = tuple(sum(p[i] for p in pixels) / len(pixels) for i in range(3))
            if _rgb_dist(mr, _hex_rgb("#48454C")) > 12.0:
                fail(f"floor mean {mr} drifted from #48454C")
            lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in pixels]
            ml = sum(lumas) / len(lumas)
            std = math.sqrt(sum((v - ml) ** 2 for v in lumas) / len(lumas))
            if std < 14.0:
                fail(f"floor contrast too low: {std:.2f}")

    print(
        f"ART-04 Hollow Choir v2 checks passed: {s['uniqueModularMeshCount']}/10 modules, "
        f"{s['placedInstanceCount']} instances (~{s['estimatedSplitMeshPartCount']}/280 split parts), "
        f"{s['textureCount']}/12 textures, {s['shadowedLightCount']}/1 shadowed + {s['unshadowedLightCount']}/4 unshadowed lights, "
        f"{s['emitterCount']}/12 emitters, ~{s['estimatedTotalTriangles']}/18000 tris, tellGold dists >= 120, "
        f"untouched {len(s['collisionProxies'])} proxies (Blender NOT run)"
    )


if __name__ == "__main__":
    main()
