"""Offline AST, spec, budget, PNG & transparent-center validator for roll_altar_and_screen_edge_kit.py."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import roll_altar_and_screen_edge_kit as kit  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _decode_png(data: bytes, expect_ctype: int) -> tuple[int, int, list[tuple[int, ...]]]:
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
            if bd != 8 or ctype != expect_ctype:
                fail(f"expected 8-bit ctype={expect_ctype}, got bd={bd} ctype={ctype}")
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    bpp = 3 if expect_ctype == 2 else 4
    stride = 1 + w * bpp
    px = [
        tuple(raw[y * stride + 1 + x * bpp : y * stride + 1 + (x + 1) * bpp])
        for y in range(h)
        for x in range(w)
    ]
    return w, h, px


def main() -> None:
    src = (HERE / "roll_altar_and_screen_edge_kit.py").read_text(encoding="utf-8")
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

    m = kit.build_manifest()
    if m["scope"] != "ASSET_AND_GENERATOR_ONLY_NO_LUAU_NO_PAID_RNG":
        fail(f"unexpected scope: {m['scope']}")
    if m["feetMinZ"] != 0.0:
        fail(f"feetMinZ={m['feetMinZ']} != 0.0")

    total_tris = 0
    for name, p in m["parts"].items():
        expected = p["beveledBoxes"] * kit.BEVEL_BOX_TRIS + p["plainBoxes"] * kit.PLAIN_BOX_TRIS
        if p["plannedTriangles"] != expected:
            fail(f"{name}: plannedTriangles={p['plannedTriangles']} != {expected}")
        if p["canCollide"] or p["canQuery"] or p["canTouch"] or not p["massless"]:
            fail(f"{name}: visual mesh must be non-colliding, non-query, non-touch, massless")
        if p["accentRestingHex"] is not None:
            if p["accentRestingHex"] != "#FFFFFF" or p["accentEmissive"]:
                fail(f"{name}: accent slot must be #FFFFFF and non-emissive")
        total_tris += p["plannedTriangles"]

    if total_tris != m["altarPlannedTriangles"] or total_tris > kit.ALTAR_TRIANGLE_BUDGET:
        fail(f"altar tris mismatch or over budget: {total_tris}")

    # Validate 2 RGB altar textures
    altar_pngs = kit.generate_altar_texture_pngs(size=64, seed=2026)
    if set(altar_pngs.keys()) != {"altar_slate_albedo.png", "altar_slate_roughness.png"}:
        fail("unexpected altar PNG keys")
    for fn, data in altar_pngs.items():
        w, h, px = _decode_png(data, expect_ctype=2)
        if (w, h) != (64, 64):
            fail(f"{fn}: bad size {(w, h)}")
        lumas = [0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2] for p in px]
        mean = sum(lumas) / len(lumas)
        std = math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))
        if std < 3.0:
            fail(f"{fn}: low luminance variance std={std:.2f}")

    # Validate 2 RGBA screen-edge PNGs (strictly transparent central 40% box for tell readability)
    edge_pngs = kit.generate_screen_edge_pngs(width=128, height=72, seed=2026)
    if set(edge_pngs.keys()) != {"screen_edge_dash.png", "screen_edge_cinder_sweep.png"}:
        fail("unexpected screen-edge PNG keys")
    for fn, data in edge_pngs.items():
        w, h, px = _decode_png(data, expect_ctype=6)
        if (w, h) != (128, 72):
            fail(f"{fn}: bad size {(w, h)}")
        center_max_a = 0
        outer_max_a = 0
        for y in range(h):
            ny = (y / (h - 1)) * 2.0 - 1.0
            for x in range(w):
                nx = (x / (w - 1)) * 2.0 - 1.0
                a = px[y * w + x][3]
                if abs(nx) <= 0.40 and abs(ny) <= 0.40:
                    center_max_a = max(center_max_a, a)
                if abs(nx) >= 0.85 or abs(ny) >= 0.85:
                    outer_max_a = max(outer_max_a, a)
        if center_max_a != 0:
            fail(f"{fn}: center must be fully transparent, got max_alpha={center_max_a}")
        if outer_max_a < 40 or outer_max_a > 220:
            fail(f"{fn}: unexpected outer_max_a={outer_max_a} (expect 40..220)")

    print(
        f"PASS: validate_roll_altar_and_screen_edge.py "
        f"(altarParts={len(m['parts'])}, altarTris={total_tris}/{kit.ALTAR_TRIANGLE_BUDGET}, "
        f"altarTextures={len(altar_pngs)}, screenEdges={len(edge_pngs)}, centerAlpha=0)"
    )


if __name__ == "__main__":
    main()
