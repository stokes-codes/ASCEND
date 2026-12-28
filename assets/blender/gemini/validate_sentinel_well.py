"""Offline AST, budget, texture & layout validator for ART-04 Floor 5 Sentinel Well v2 (no Blender needed)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import sentinel_well_kit as swk  # noqa: E402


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
    src = (HERE / "sentinel_well_kit.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender attr/call: {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id.startswith("_") and node.func.id not in defs:
            fail(f"calls undefined helper {node.func.id}()")
    s = swk.layout_summary()
    b, bud = s["roomBounds"], s["budget"]
    if b["width"] != 90.0 or b["length"] != 90.0 or b["clearHeight"] < 28.0:
        fail("room must be 90x90 with >= 28 clear height")
    if b["fallHazards"] or b["checkpointShrine"]:
        fail("no fall hazards or checkpoint shrine allowed")
    if s["uniqueModularMeshCount"] > bud["maxModularMeshParts"] or s["estimatedTotalTriangles"] > bud["maxEnvironmentTriangles"]:
        fail("budget exceeded")
    if s["estimatedSplitMeshPartCount"] > bud["maxEstimatedSplitParts"]:
        fail(f"split parts {s['estimatedSplitMeshPartCount']} > {bud['maxEstimatedSplitParts']}")
    if s["textureCount"] > bud["maxTextures"] or s["shadowedLightCount"] > bud["maxShadowedLights"] or s["unshadowedLightCount"] > bud["maxUnshadowedLights"] or s["emitterCount"] > bud["maxRoomEmitters"]:
        fail("Floor 1 lighting/emitter/texture cap exceeded")
    tell_rgb = _hex_rgb(s["palette"]["tell_gold_ref"])
    for key in swk.EMISSIVE_PALETTE_KEYS:
        if _rgb_dist(_hex_rgb(s["palette"][key]), tell_rgb) < 120.0:
            fail(f"emissive {key} too close to tellGold")

    mods = {m["moduleId"]: m for m in s["modules"]}
    if mods["well_south_gate"]["sizeStuds"][0] != 30.0:
        fail("well_south_gate must span 30 studs to close gaps against SouthBay_1/2")
    px = {p["name"]: p for p in s["collisionProxies"]}
    if len(s["collisionProxies"]) != 13:
        fail(f"expected 13 untouched proxies, got {len(s['collisionProxies'])}")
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
        if half - (abs(x) + edge) < b["minRushLane"] or 2 * abs(x) - 2 * edge < b["minRushLane"]:
            fail(f"rush lane < {b['minRushLane']} near {p['instanceName']}")
        if abs(x) != abs(y):
            fail("pillars must be symmetric")
    if not any(p["instanceName"] == "SouthGate" and p["locationRoblox"][2] > 0 for p in s["placements"]):
        fail("south gate must map to Roblox +Z")
    if not any(p["instanceName"] == "NorthSentinelApse" for p in s["placements"]):
        fail("missing bespoke NorthSentinelApse")
    for p in s["placements"]:
        if p["collection"] == "RoofVisual" and p["locationBlender"][2] < 28.0:
            fail(f"RoofVisual {p['instanceName']} below 28")
        if p["moduleId"] == "well_perimeter_rubble_chains":
            x, y, _ = p["locationBlender"]
            if max(abs(x), abs(y)) < 43.0:
                fail(f"wall trim {p['instanceName']} intrudes into rush lane: {(x, y)}")
    names = {p["instanceName"].lower() for p in s["placements"]} | {m["moduleId"] for m in s["modules"]}
    if any(w in n for n in names for w in ("shrine", "checkpoint", "altar", "chest")):
        fail("Floor 5 must not include shrine/checkpoint/altar/chest dressing")

    if swk.WORLD_BG_STRENGTH != 1.9:
        fail("expected WORLD_BG_STRENGTH == 1.9")
    li, si = src.find('cols["Lighting"].objects.link(lo)'), src.find("bpy.ops.wm.save_as_mainfile(")
    if li == -1 or si == -1 or li > si:
        fail("lights must be saved before save_as_mainfile()")

    pngs = swk.generate_procedural_texture_pngs(size=64, seed=2026)
    if set(pngs.keys()) != {n for n, _, _ in swk.TEXTURE_SPECS}:
        fail("texture set mismatch")
    for n, raw in pngs.items():
        w, h, pixels = _decode_png_rgb(raw)
        if (w, h) != (64, 64):
            fail(f"{n} bad dims")
        if n == "well_sanctum_slate_albedo":
            mr = tuple(sum(p[i] for p in pixels) / len(pixels) for i in range(3))
            if _rgb_dist(mr, _hex_rgb("#48454C")) > 12.0:
                fail(f"floor mean {mr} drifted from #48454C")
            lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in pixels]
            ml = sum(lumas) / len(lumas)
            std = math.sqrt(sum((v - ml) ** 2 for v in lumas) / len(lumas))
            if std < 14.0:
                fail(f"floor contrast too low: {std:.2f}")

    print(
        f"ART-04 Sentinel Well v2 checks passed: {s['uniqueModularMeshCount']}/12 modules, "
        f"{s['placedInstanceCount']} instances (~{s['estimatedSplitMeshPartCount']}/280 split parts), "
        f"{s['textureCount']}/12 textures, {s['shadowedLightCount']}/1 shadowed + {s['unshadowedLightCount']}/4 unshadowed lights, "
        f"{s['emitterCount']}/12 emitters, ~{s['estimatedTotalTriangles']}/20000 tris, tellGold dists >= 120, "
        f"untouched {len(s['collisionProxies'])} proxies (Blender NOT run)"
    )


if __name__ == "__main__":
    main()
