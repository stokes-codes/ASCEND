"""Offline AST, PNG, rig pivot, budget & no-yellow-tell validator for sentinel_minion.py."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import sentinel_minion as sm  # noqa: E402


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
    src = (HERE / "sentinel_minion.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr/call: {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
            fn = node.func.id
            if fn.startswith("_") and not fn.startswith("__") and fn not in defs:
                fail(f"undefined internal helper called: {fn}")

    s = sm.blockout_summary()
    if s["feetMinZ"] != 0.0:
        fail(f"feetMinZ={s['feetMinZ']} != 0.0")
    if s["plannedTriangles"] > sm.TRIANGLE_BUDGET:
        fail(f"plannedTriangles={s['plannedTriangles']} > {sm.TRIANGLE_BUDGET}")
    if s["textureBudget"] > 2:
        fail("textureBudget > 2")
    if s["heightStuds"] >= 4.0:
        fail("minion should stay miniature (< 4.0 studs vs 9.60 HollowSentinel)")

    parts = s["parts"]
    if parts["Chest"]["textured"] or parts["WeaponGlow"]["textured"]:
        fail("Chest and WeaponGlow must stay untextured for Roblox runtime tinting")

    # Handedness check: model faces -Y in Blender and rotates 180 deg Y in-game,
    # so striking game RightArm is Blender LeftArm at X = -0.86 (matching HollowSentinel #109).
    wg = parts["WeaponGlow"]
    if wg["parentLimb"] != "LeftArm":
        fail(f"WeaponGlow parentLimb={wg['parentLimb']} != 'LeftArm' (game RightArm)")
    if wg["pivotBlender"][0] != -0.86:
        fail(f"WeaponGlow pivotBlender[0]={wg['pivotBlender'][0]} != -0.86")
    if wg["bboxMaxBlender"][0] >= 0.0:
        fail(f"WeaponGlow bboxMaxBlender[0]={wg['bboxMaxBlender'][0]} must be < 0.0")
    if "(-0.86, -0.16, 1.08)" not in src or "(0.86, -0.16, 1.08)" in src:
        fail("WeaponGlow box center in _build_shardling must be (-0.86, -0.16, 1.08)")
    if s["measuredTrianglesBaseline"] != 728 or s["plannedTriangles"] != 728:
        fail(f"triangle baseline mismatch: planned={s['plannedTriangles']} baseline={s['measuredTrianglesBaseline']}")
    if s["heightStuds"] != 2.88:
        fail(f"heightStuds={s['heightStuds']} != 2.88 (Blender 5.3.1 measured baseline)")

    # Ensure zero yellow/gold warning colors (#EBC86E / #F5C542)
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated yellow/gold hex {bad} found in sentinel_minion.py")

    pngs = sm.generate_texture_pngs(size=64, seed=2026)
    if len(pngs) != 2:
        fail(f"expected 2 PNGs, got {len(pngs)}")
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
        f"PASS: validate_sentinel_minion.py (parts={len(parts)}, "
        f"plannedTris={s['plannedTriangles']}/{s['triangleBudget']}, "
        f"height={s['heightStuds']}, feetMinZ={s['feetMinZ']}, textures={len(pngs)})"
    )


if __name__ == "__main__":
    main()
