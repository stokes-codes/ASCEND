"""Offline AST, bounds, ID-preservation, power-swatch, PNG & no-yellow-tell validator for f6_100_realm_swords_kit.py."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import f6_100_realm_swords_kit as sk  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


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
    px = [
        (raw[y * stride + 1 + x * 3], raw[y * stride + 2 + x * 3], raw[y * stride + 3 + x * 3])
        for y in range(h)
        for x in range(w)
    ]
    return w, h, px


def main() -> None:
    src = (HERE / "f6_100_realm_swords_kit.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr/call: {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
            fn = node.func.id
            if fn.startswith("_") and not fn.startswith("__") and fn not in defs:
                fail(f"undefined internal helper called: {fn}")

    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated yellow/gold hex {bad} found")

    m = sk.build_manifest()
    if m["containsFalseSummitReveal"] is not False:
        fail("gear manifest must keep containsFalseSummitReveal=False")
    if m["powerSwatches"] != {"flame": "#FF5C1C", "lightning": "#9C78FF", "frost": "#78CEFF"}:
        fail(f"powerSwatches must match PR #149 exactly: {m['powerSwatches']}")
    if tuple(m["preservedF1_5SwordIds"]) != ("cinder_edge", "keepers_oath", "hollowfang"):
        fail("must preserve PR #150 sword IDs")
    if tuple(m["preservedF1_5ArmorIds"]) != ("ashen_guard", "sanctuary_iron", "sentinel_plate"):
        fail("must preserve PR #137 armor IDs")

    total = 0
    for sid, sw in m["swords"].items():
        if sid in m["preservedF1_5SwordIds"]:
            fail(f"{sid} collides with preserved PR #150 ID")
        expected = sw["beveledBoxes"] * sk.BEVEL_BOX_TRIS + sw["plainBoxes"] * sk.PLAIN_BOX_TRIS
        if sw["plannedTriangles"] != expected:
            fail(f"{sid}: plannedTriangles={sw['plannedTriangles']} != {expected}")
        if sw["plannedTriangles"] > sw["triangleBudget"]:
            fail(f"{sid}: {sw['plannedTriangles']} > {sw['triangleBudget']}")
        if abs((sw["bboxMaxZ"] - sw["bboxMinZ"]) - sw["lengthStuds"]) > 1e-6:
            fail(f"{sid}: lengthStuds={sw['lengthStuds']} != bboxMaxZ-bboxMinZ")
        if sw["importTurnAroundBladeAxisDeg"] != 90:
            fail(f"{sid}: must document 90 deg blade-axis import turn")
        if sw["accentTextured"] or sw["accentEmissive"] or sw["accentRestingHex"] != "#FFFFFF":
            fail(f"{sid}: accent mesh must be untextured, non-emissive, pure white #FFFFFF")
        total += sw["plannedTriangles"]

    if total != m["totalPlannedTriangles"] or total > sk.TOTAL_TRIANGLE_BUDGET:
        fail(f"total tris mismatch or over budget: {total}")

    pngs = sk.generate_texture_pngs(size=64, seed=2026)
    expected_pngs = {
        "forged_brand_albedo.png",
        "prism_edge_albedo.png",
        "rift_cleaver_albedo.png",
        "realm_swords_roughness.png",
    }
    if set(pngs.keys()) != expected_pngs:
        fail(f"unexpected PNG keys: {sorted(pngs.keys())}")
    for fn, data in pngs.items():
        w, h, px = _decode_png_rgb(data)
        if (w, h) != (64, 64):
            fail(f"{fn}: bad size {(w, h)}")
        lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
        mean = sum(lumas) / len(lumas)
        std = math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))
        if std < 3.0:
            fail(f"{fn}: low luminance variance std={std:.2f}")

    summary = ", ".join(f"{k}={v['plannedTriangles']}" for k, v in m["swords"].items())
    print(f"PASS: validate_f6_100_realm_swords.py (swords=4, tris=[{summary}], total={total}, textures=4)")


if __name__ == "__main__":
    main()
