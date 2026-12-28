"""Offline AST, PNG, rig pivot, budget & tell-gold validator for ART-07 Batch 1 (no Blender needed)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_batch1_enemies as batch1  # noqa: E402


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


def _rgb_std(px: list[tuple[int, int, int]]) -> float:
    lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
    mean = sum(lumas) / len(lumas)
    return math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))


def main() -> None:
    script_path = HERE / "art07_batch1_enemies.py"
    src = script_path.read_text(encoding="utf-8")
    tree = ast.parse(src)

    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr/call: {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
            fn = node.func.id
            if fn.startswith("_") and not fn.startswith("__") and fn not in defs:
                fail(f"undefined internal helper called: {fn}")

    tell_rgb = batch1.hex_to_rgb(batch1.TELL_GOLD_HEX)
    for eid in batch1.DEFAULT_ENEMIES:
        summary = batch1.blockout_summary(eid)
        if summary["feetMinZ"] != 0.0:
            fail(f"{eid}: feetMinZ={summary['feetMinZ']} != 0.0")
        cap = 4500 if summary["isElite"] else 3500
        if summary["plannedTriangles"] > cap:
            fail(f"{eid}: plannedTriangles={summary['plannedTriangles']} > {cap}")
        if summary["textureBudget"] > 4:
            fail(f"{eid}: textureBudget={summary['textureBudget']} > 4")

        parts = summary["parts"]
        if "Chest" not in parts:
            fail(f"{eid}: missing Chest emissive slot")
        if parts["Chest"]["textured"]:
            fail(f"{eid}: Chest must stay untextured for Roblox Neon runtime tinting")

        has_tell_glow = False
        for pname, p in parts.items():
            if not p["parentLimb"]:
                fail(f"{eid}.{pname}: missing parentLimb")
            wr = p["plannedWeldOffsetRoblox"]
            if len(wr) != 3 or not all(isinstance(v, (int, float)) for v in wr):
                fail(f"{eid}.{pname}: invalid weldOffsetsRoblox={wr}")
            if p["emissive"] and p["restingColorHex"]:
                dist = math.sqrt(sum((a - b) ** 2 for a, b in zip(batch1.hex_to_rgb(p["restingColorHex"]), tell_rgb)))
                if dist < 120.0:
                    fail(f"{eid}.{pname}: emissive {p['restingColorHex']} too close to tellGold (dist={dist:.1f})")
            if p["glowSlot"] and not p["textured"] and pname != "Chest":
                has_tell_glow = True
        if not has_tell_glow:
            fail(f"{eid}: missing untextured tell-glow mesh part")

        pngs = batch1.generate_texture_pngs(eid, size=64, seed=2026)
        if len(pngs) != 4:
            fail(f"{eid}: expected 4 PNGs, got {len(pngs)}")
        for fn, data in pngs.items():
            w, h, px = _decode_png_rgb(data)
            if (w, h) != (64, 64):
                fail(f"{fn}: bad dimensions {(w, h)}")
            std = _rgb_std(px)
            if std < 3.0:
                fail(f"{fn}: low texture variance std={std:.2f}")

        print(
            f"OK {eid}: parts={len(parts)}, plannedTris={summary['plannedTriangles']}/{cap}, "
            f"feetMinZ={summary['feetMinZ']}, textures={len(pngs)}"
        )

    print("PASS: validate_art07_batch1.py (AST, banned APIs, helper defs, PNGs, pivots, budgets, tellGold)")


if __name__ == "__main__":
    main()
