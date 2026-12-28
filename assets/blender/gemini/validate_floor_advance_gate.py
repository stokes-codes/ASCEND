"""Offline AST, PNG, opening clearance, budget & tell-gold validator for floor_advance_gate.py."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import floor_advance_gate as fg  # noqa: E402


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
    src = (HERE / "floor_advance_gate.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr/call: {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
            fn = node.func.id
            if fn.startswith("_") and not fn.startswith("__") and fn not in defs:
                fail(f"undefined internal helper called: {fn}")

    s = fg.blockout_summary()
    if s["feetMinZ"] != 0.0:
        fail(f"feetMinZ={s['feetMinZ']} != 0.0")
    if s.get("robloxModelName") != "Gate" or s.get("veilPartName") != "Veil":
        fail("expected robloxModelName='Gate' and veilPartName='Veil' for v30 portal animation")
    veil = s["parts"].get("Veil")
    if veil is None:
        fail("missing required 'Veil' part")
    if veil["bboxMinBlender"][2] != 0.0:
        fail(f"Veil must start at Z=0.0 ground, got {veil['bboxMinBlender'][2]}")
    if veil["bboxMaxBlender"][2] < 12.0:
        fail(f"Veil must fill pointed arch to >= 12.0 height, got {veil['bboxMaxBlender'][2]}")
    if veil["textured"]:
        fail("Veil must stay untextured for clean runtime tinting/fading")
    if s["openingWidthStuds"] < 6.5 or s["openingHeightStuds"] < 10.0:
        fail("walkable opening too small")
    if s["plannedTriangles"] > fg.TRIANGLE_BUDGET:
        fail(f"plannedTriangles={s['plannedTriangles']} > {fg.TRIANGLE_BUDGET}")
    if s["textureBudget"] > 4:
        fail("textureBudget > 4")

    tell = fg.hex_to_rgb(fg.TELL_GOLD_HEX)
    for k in ("open_violet", "threshold_mist", "steel_inactive"):
        dist = math.sqrt(sum((a - b) ** 2 for a, b in zip(fg.hex_to_rgb(fg.PALETTE[k]), tell)))
        if dist < 120.0:
            fail(f"{k} too close to tellGold (dist={dist:.1f})")

    pngs = fg.generate_texture_pngs(size=64, seed=2026)
    if len(pngs) != 4:
        fail(f"expected 4 PNGs, got {len(pngs)}")
    for fn, data in pngs.items():
        w, h, px = _decode_png_rgb(data)
        if (w, h) != (64, 64):
            fail(f"{fn}: bad size {(w, h)}")
        lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
        mean = sum(lumas) / len(lumas)
        std = math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))
        if std < 3.0:
            fail(f"{fn}: low variance std={std:.2f}")

    print(
        f"PASS: validate_floor_advance_gate.py (parts={len(s['parts'])}, "
        f"plannedTris={s['plannedTriangles']}/{s['triangleBudget']}, "
        f"opening={s['openingWidthStuds']}W x {s['openingHeightStuds']}H, "
        f"feetMinZ={s['feetMinZ']}, textures={len(pngs)})"
    )


if __name__ == "__main__":
    main()
