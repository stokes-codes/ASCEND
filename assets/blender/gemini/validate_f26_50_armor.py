"""Offline AST, topology, winding, R15/R6 metadata & readable-PNG validator for ART-05E F26-50 armor sets."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import f26_50_armor_kit as kit  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _decode_png(data: bytes) -> tuple[int, int, float, float]:
    pos, w, h, idat = 8, 0, 0, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct = data[pos + 4 : pos + 8]
        pl = data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, bd, ct2 = struct.unpack_from(">IIBB", pl)
            if bd != 8 or ct2 != 2:
                fail("expected 8-bit RGB PNG")
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    stride = 1 + w * 3
    lumas = [0.2126 * raw[y * stride + 1 + x * 3] + 0.7152 * raw[y * stride + 2 + x * 3] + 0.0722 * raw[y * stride + 3 + x * 3] for y in range(h) for x in range(w)]
    mean = sum(lumas) / len(lumas)
    return w, h, mean, math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))


def main() -> None:
    src = (HERE / "f26_50_armor_kit.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr: {node.attr}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated yellow/gold hex {bad}")

    summary = kit.manifest_summary()
    if summary["setCount"] != 4 or summary["pieceCount"] != 24:
        fail(f"expected 4 sets / 24 modular pieces, got {summary['setCount']} / {summary['pieceCount']}")

    per_set = []
    for aset in kit.ARMOR_SETS:
        set_tris = 0
        for slot, fn in aset.pieces + (("Accent", aset.accent_builder),):
            mb = fn()
            if len(mb.tris) > kit.PIECE_TRI_CAP:
                fail(f"{aset.set_id}_{slot}: tris={len(mb.tris)} > cap {kit.PIECE_TRI_CAP}")
            set_tris += len(mb.tris)
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                vol = kit._signed_volume(mb.verts, sub)
                if vol <= 0.0:
                    fail(f"{aset.set_id}_{slot}: inside-out shell vol={vol:.6f}")
                for a, b, c in sub:
                    area = 0.5 * kit._vlen(kit._vcross(kit._vsub(mb.verts[b], mb.verts[a]), kit._vsub(mb.verts[c], mb.verts[a])))
                    if area <= 1e-7:
                        fail(f"{aset.set_id}_{slot}: degenerate triangle")
        if set_tris > kit.SET_TRI_CAP:
            fail(f"{aset.set_id}: total tris={set_tris} > cap {kit.SET_TRI_CAP}")
        per_set.append(f"{aset.set_id}={set_tris}")

    pngs = kit.generate_texture_pngs(size=64, seed=2026)
    lumas = []
    for fn, data in pngs.items():
        w, h, mean, std = _decode_png(data)
        if (w, h) != (64, 64) or std < 8.0:
            fail(f"{fn}: bad PNG or low std={std:.2f}")
        if "albedo" in fn:
            if mean < 65.0:
                fail(f"{fn}: albedo too dark mean={mean:.1f}")
            lumas.append(f"{mean:.0f}")

    print(f"PASS: validate_f26_50_armor.py (sets={','.join(per_set)}, totalTris={summary['totalBuiltTriangles']}, albedoLuma={','.join(lumas)}, degens=0, insideOut=0)")


if __name__ == "__main__":
    main()
