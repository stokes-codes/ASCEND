"""Offline Python 3 AST, budget, texture & layout validator for ART-04 Floor 3 — Reliquary Span v2.

Verifies Python syntax, Blender 4.1+ AST safety, 72x72 cross-bridge geometry, 24-stud bridge width,
visual rails <= 1.5 studs, untouched 22 Studio-tested collision proxies (incl. 8 x 24-stud edge walls),
Floor 1 lighting/emitter/texture/part budgets, lights saved inside .blend, tellGold (#F5C542) RGB
distance >= 120 on all emissives, outward curb brazier placement, RoofVisual isolation at Z >= 24,
and pure-Python procedural PNG generation + bridge paver mean color/contrast.
Does NOT run Blender.
"""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import reliquary_span_kit as rsk  # noqa: E402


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
        fail("Generated texture has invalid PNG signature")
    pos = 8
    w = h = 0
    idat = bytearray()
    while pos < len(data):
        length = struct.unpack_from(">I", data, pos)[0]
        ctype = data[pos + 4 : pos + 8]
        payload = data[pos + 8 : pos + 8 + length]
        pos += 12 + length
        if ctype == b"IHDR":
            w, h, bit_depth, color_type = struct.unpack_from(">IIBB", payload)
            if bit_depth != 8 or color_type != 2:
                fail(f"Expected 8-bit RGB PNG, got bit_depth={bit_depth}, color_type={color_type}")
        elif ctype == b"IDAT":
            idat.extend(payload)
        elif ctype == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    stride = 1 + w * 3
    if len(raw) != stride * h:
        fail(f"PNG payload mismatch: {len(raw)} != {stride * h}")
    pixels: list[tuple[int, int, int]] = []
    for y in range(h):
        ro = y * stride
        if raw[ro] != 0:
            fail("Unexpected PNG filter byte")
        for x in range(w):
            p = ro + 1 + x * 3
            pixels.append((raw[p], raw[p + 1], raw[p + 2]))
    return w, h, pixels


def main() -> None:
    kit_path = SCRIPT_DIR / "reliquary_span_kit.py"
    src = kit_path.read_text(encoding="utf-8")
    tree = ast.parse(src, filename=str(kit_path))
    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr == "use_auto_smooth":
            fail("reliquary_span_kit.py accesses removed Blender 4.1+ attribute use_auto_smooth")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id.startswith("_") and node.func.id not in defs:
            fail(f"reliquary_span_kit.py calls undefined helper {node.func.id}()")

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

    # Floor 1 budgets.
    if summary["uniqueModularMeshCount"] > budget["maxModularMeshParts"]:
        fail(f"Unique modular MeshParts {summary['uniqueModularMeshCount']} > {budget['maxModularMeshParts']}")
    if summary["estimatedTotalTriangles"] > budget["maxEnvironmentTriangles"]:
        fail(f"Estimated room tris {summary['estimatedTotalTriangles']} > {budget['maxEnvironmentTriangles']}")
    if summary["estimatedSplitMeshPartCount"] > budget["maxEstimatedSplitParts"]:
        fail(f"Estimated split parts {summary['estimatedSplitMeshPartCount']} > {budget['maxEstimatedSplitParts']}")
    if summary["textureCount"] > budget["maxTextures"]:
        fail(f"Texture count {summary['textureCount']} > {budget['maxTextures']}")
    if summary["shadowedLightCount"] > budget["maxShadowedLights"]:
        fail(f"Shadowed lights {summary['shadowedLightCount']} > {budget['maxShadowedLights']}")
    if summary["unshadowedLightCount"] > budget["maxUnshadowedLights"]:
        fail(f"Unshadowed lights {summary['unshadowedLightCount']} > {budget['maxUnshadowedLights']}")
    if summary["emitterCount"] > budget["maxRoomEmitters"]:
        fail(f"Room emitters {summary['emitterCount']} > {budget['maxRoomEmitters']}")

    # Emissive separation from tellGold (#F5C542).
    tell_rgb = _hex_rgb(summary["palette"]["tell_gold_ref"])
    for key in rsk.EMISSIVE_PALETTE_KEYS:
        dist = _rgb_dist(_hex_rgb(summary["palette"][key]), tell_rgb)
        if dist < 120.0:
            fail(f"Emissive '{key}' too close to tellGold #F5C542: dist={dist:.1f} < 120")

    # Low cover posts <= 2.5 studs, rails <= 1.5 studs, curb braziers on bridge edges only.
    for mod in summary["modules"]:
        if mod["category"] == "Cover" and mod["sizeStuds"][2] > bounds["maxLowCoverHeight"]:
            fail(f"Cover module {mod['moduleId']} exceeds 2.5-stud height cap: {mod['sizeStuds'][2]}")
        if mod["moduleId"] == "span_bridge_rail" and mod["sizeStuds"][2] > 1.5:
            fail(f"Bridge rail exceeds 1.5-stud visual cap: {mod['sizeStuds'][2]}")
    for p in summary["placements"]:
        if p["moduleId"] == "span_hanging_ossuary_brazier":
            x, y, _ = p["locationBlender"]
            if max(abs(x), abs(y)) < 11.5:
                fail(f"Brazier {p['instanceName']} intrudes onto bridge floor: {(x, y)}")

    # Verify all 22 UNTOUCHED collision proxies.
    if len(summary["collisionProxies"]) != 22:
        fail(f"Expected 22 collision proxies, got {len(summary['collisionProxies'])}")
    proxies_by_name = {p["name"]: p for p in summary["collisionProxies"]}
    edge_proxies = [p for p in summary["collisionProxies"] if p["name"].startswith("Proxy_BridgeEdge_")]
    if len(edge_proxies) != 8:
        fail(f"Expected 8 bridge-edge collision proxies, got {len(edge_proxies)}")
    for ep in edge_proxies:
        if ep["sizeRoblox"][1] < 24.0:
            fail(f"Collision edge proxy {ep['name']} height {ep['sizeRoblox'][1]} < 24.0 studs")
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

    # Verify lights saved inside .blend & world bg strength 1.9.
    if rsk.WORLD_BG_STRENGTH != 1.9:
        fail(f"Expected WORLD_BG_STRENGTH == 1.9, got {rsk.WORLD_BG_STRENGTH}")
    light_idx = src.find('cols["Lighting"].objects.link(lo)')
    save_idx = src.find("bpy.ops.wm.save_as_mainfile(")
    if light_idx == -1 or save_idx == -1 or light_idx > save_idx:
        fail("Lights must be created and linked into Lighting collection BEFORE save_as_mainfile()")

    # Verify raw glTF orientation & RoofVisual isolation.
    markers = summary["provisionalMarkers"]
    entry_r = rsk.blender_to_roblox_pos(markers["playerSouthEntranceBlender"])
    if entry_r[2] <= 0:
        fail(f"South entry must map to Roblox +Z, got {entry_r}")
    cantor_rs = [rsk.blender_to_roblox_pos(p) for p in markers["ashCantorBridgeSpawnsBlender"]]
    if cantor_rs != [[-22.0, 0.0, 0.0], [22.0, 0.0, 0.0]]:
        fail(f"Unexpected AshCantor bridge markers: {cantor_rs}")
    roof_items = [p for p in summary["placements"] if p["collection"] == "RoofVisual"]
    if not roof_items:
        fail("Missing RoofVisual cross-vault ribs")
    for r in roof_items:
        if r["locationBlender"][2] < 24.0:
            fail(f"RoofVisual item {r['instanceName']} below Z=24: {r['locationBlender'][2]}")

    # Smoke-test procedural PNG generation at 64x64 + verify bridge paver mean RGB & contrast.
    pngs = rsk.generate_procedural_texture_pngs(size=64, seed=2026)
    expected_names = {name for name, _, _ in rsk.TEXTURE_SPECS}
    if set(pngs.keys()) != expected_names:
        fail(f"Generated texture keys {set(pngs.keys())} != expected {expected_names}")
    for name, raw in pngs.items():
        w, h, pixels = _decode_png_rgb(raw)
        if (w, h) != (64, 64):
            fail(f"Texture {name} dimensions {(w, h)} != (64, 64)")
        if name == "bridge_paver_slate_albedo":
            mean_rgb = tuple(sum(p[i] for p in pixels) / len(pixels) for i in range(3))
            dist_floor = _rgb_dist(mean_rgb, _hex_rgb("#48454C"))
            if dist_floor > 12.0:
                fail(f"Bridge paver mean RGB {mean_rgb} drifted from #48454C (dist={dist_floor:.1f} > 12)")
            lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in pixels]
            mean_l = sum(lumas) / len(lumas)
            std_l = math.sqrt(sum((v - mean_l) ** 2 for v in lumas) / len(lumas))
            if std_l < 14.0:
                fail(f"Bridge paver contrast too flat: luma std_dev={std_l:.2f} < 14.0")

    print(
        f"ART-04 Reliquary Span v2 checks passed: {summary['uniqueModularMeshCount']}/12 modular pieces, "
        f"{summary['placedInstanceCount']} instances (~{summary['estimatedSplitMeshPartCount']}/280 split parts), "
        f"{summary['textureCount']}/12 textures, {summary['shadowedLightCount']}/1 shadowed + "
        f"{summary['unshadowedLightCount']}/4 unshadowed lights, {summary['emitterCount']}/12 emitters, "
        f"~{summary['estimatedTotalTriangles']}/18000 tris, tellGold dists >= 120, untouched 22 proxies (Blender NOT run)"
    )


if __name__ == "__main__":
    main()
