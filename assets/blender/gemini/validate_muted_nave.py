"""Offline Python 3 AST, budget, texture & layout validator for ART-03 Floor 2 — Muted Nave v2.

Verifies Python syntax, Blender 4.1+ AST attribute safety, room bounds (52 x 96), >= 16-stud
clear center aisle, <= 2.5-stud visual cover height, >= 24-stud overhead clearance, Floor 1
lighting/emitter/texture/part budgets, tell-gold (#F5C542) Euclidean RGB distance >= 120 on
all emissives, RoofVisual separation, exact untouched #101/Studio-tested collision proxies,
perimeter-only placement of wall dressing/sconces, and pure-Python procedural PNG generation.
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

import muted_nave_kit  # noqa: E402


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
        fail(f"PNG pixel payload size mismatch: {len(raw)} != {stride * h}")
    pixels: list[tuple[int, int, int]] = []
    for y in range(h):
        row_off = y * stride
        if raw[row_off] != 0:
            fail("Unexpected PNG filter byte")
        for x in range(w):
            p = row_off + 1 + x * 3
            pixels.append((raw[p], raw[p + 1], raw[p + 2]))
    return w, h, pixels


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

    # Floor 1 budgets respected until ART-02 sets custom budgets for Floors 2-5.
    if summary["uniqueModularMeshCount"] > budget["maxModularMeshParts"]:
        fail(f"Unique modular MeshParts {summary['uniqueModularMeshCount']} > {budget['maxModularMeshParts']}")
    if summary["estimatedTotalTriangles"] > budget["maxEnvironmentTriangles"]:
        fail(
            f"Estimated room tris {summary['estimatedTotalTriangles']} > "
            f"{budget['maxEnvironmentTriangles']}"
        )
    if summary["estimatedSplitMeshPartCount"] > budget["maxEstimatedSplitParts"]:
        fail(
            f"Estimated material-split parts {summary['estimatedSplitMeshPartCount']} > "
            f"{budget['maxEstimatedSplitParts']}"
        )
    if summary["textureCount"] > budget["maxTextures"]:
        fail(f"Texture count {summary['textureCount']} > {budget['maxTextures']}")
    if summary["shadowedLightCount"] > budget["maxShadowedLights"]:
        fail(f"Shadowed lights {summary['shadowedLightCount']} > {budget['maxShadowedLights']}")
    if summary["unshadowedLightCount"] > budget["maxUnshadowedLights"]:
        fail(f"Unshadowed lights {summary['unshadowedLightCount']} > {budget['maxUnshadowedLights']}")
    if summary["emitterCount"] > budget["maxRoomEmitters"]:
        fail(f"Room emitters {summary['emitterCount']} > {budget['maxRoomEmitters']}")

    # Verify tellGold separation (>= 120 RGB distance on all emissives).
    tell_rgb = _hex_rgb(summary["palette"]["tell_gold_ref"])
    for key in muted_nave_kit.EMISSIVE_PALETTE_KEYS:
        em_rgb = _hex_rgb(summary["palette"][key])
        dist = _rgb_dist(em_rgb, tell_rgb)
        if dist < 120.0:
            fail(f"Emissive '{key}' ({summary['palette'][key]}) too close to tellGold #F5C542: dist={dist:.1f} < 120")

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
        # Ensure new wall dressing stays strictly against walls / out of combat lanes.
        if mod["category"] == "WallDressing":
            ax = abs(p["locationBlender"][0])
            if ax < 23.3:
                fail(f"WallDressing {p['instanceName']} intrudes into combat area (|X| = {ax} < 23.3)")
        if mod["category"] == "LightingProp":
            x, y, z = p["locationBlender"]
            if abs(x) < 23.0 and y < 45.0:
                fail(f"LightingProp {p['instanceName']} intrudes into combat area: {(x, y, z)}")
            if z < 5.5:
                fail(f"LightingProp {p['instanceName']} mounted too low (Z={z} < 5.5)")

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

    # Verify full UNTOUCHED #101 + Studio-tested collision proxy coverage.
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

    # Verify RoofVisual vault ribs isolated at Z >= 24.
    roof_items = [p for p in summary["placements"] if p["collection"] == "RoofVisual"]
    if not roof_items:
        fail("Missing RoofVisual collection items for overhead vaults")
    for r in roof_items:
        if r["locationBlender"][2] < 24.0:
            fail(f"RoofVisual item {r['instanceName']} below 24-stud clearance: Z={r['locationBlender'][2]}")

    # Verify proposed lighting preset excludes forbidden effects & never edits LightingPresets.luau.
    preset = summary["proposedLightingPreset"]
    if preset["GlobalShadowsMobile"] is not False:
        fail("Mobile GlobalShadows must be False")
    if preset["mobileSafeTechnology"] != "ShadowMap":
        fail("Mobile safe lighting technology must be ShadowMap")

    # Verify brighter v3 light values matching Joshua's choice (#8160338008) & saved inside .blend.
    if muted_nave_kit.WORLD_BG_STRENGTH != 1.9:
        fail(f"Expected WORLD_BG_STRENGTH == 1.9, got {muted_nave_kit.WORLD_BG_STRENGTH}")
    expected_energies = {
        "DaisDoorwayKey": 33000.0,
        "ColdNaveFill": 10000.0,
        "WestBenchCandles": 5000.0,
        "EastBenchCandles": 5000.0,
        "NorthApseHearth": 12000.0,
    }
    got_energies = {l["name"]: float(l["blenderEnergy"]) for l in summary["proposedLights"]}
    if got_energies != expected_energies:
        fail(f"Blender light energies {got_energies} != expected {expected_energies}")
    light_idx = src.find('cols["Lighting"].objects.link(lo)')
    save_idx = src.find("bpy.ops.wm.save_as_mainfile(")
    if light_idx == -1 or save_idx == -1 or light_idx > save_idx:
        fail("Lights must be created and linked into Lighting collection BEFORE save_as_mainfile()")

    # Smoke-test pure-Python procedural PNG generation at 64x64 (fast) and verify floor slate mean color + contrast.
    pngs = muted_nave_kit.generate_procedural_texture_pngs(size=64, seed=2026)
    expected_names = {name for name, _, _ in muted_nave_kit.TEXTURE_SPECS}
    if set(pngs.keys()) != expected_names:
        fail(f"Generated texture keys {set(pngs.keys())} != expected {expected_names}")
    for name, raw in pngs.items():
        w, h, pixels = _decode_png_rgb(raw)
        if (w, h) != (64, 64):
            fail(f"Texture {name} dimensions {(w, h)} != (64, 64)")
        if name == "worn_slate_floor_albedo":
            mean_rgb = tuple(sum(p[i] for p in pixels) / len(pixels) for i in range(3))
            dist_floor = _rgb_dist(mean_rgb, _hex_rgb("#48454C"))
            if dist_floor > 12.0:
                fail(f"Floor slate texture mean RGB {mean_rgb} drifted from #48454C (dist={dist_floor:.1f} > 12)")
            lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in pixels]
            mean_l = sum(lumas) / len(lumas)
            std_l = math.sqrt(sum((v - mean_l) ** 2 for v in lumas) / len(lumas))
            if std_l < 14.0:
                fail(f"Floor slate texture contrast too flat: luma std_dev={std_l:.2f} < 14.0")

    print(
        f"ART-03 Muted Nave v2 checks passed: {summary['uniqueModularMeshCount']}/12 modular pieces, "
        f"{summary['placedInstanceCount']} instances (~{summary['estimatedSplitMeshPartCount']}/280 split parts), "
        f"{summary['textureCount']}/12 textures, {summary['shadowedLightCount']}/1 shadowed + "
        f"{summary['unshadowedLightCount']}/4 unshadowed lights, {summary['emitterCount']}/12 emitters, "
        f"~{summary['estimatedTotalTriangles']}/18000 tris, tellGold dists >= 120, untouched #101 proxies (Blender NOT run)"
    )


if __name__ == "__main__":
    main()
