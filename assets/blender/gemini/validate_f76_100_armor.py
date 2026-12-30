"""Offline AST, topology, winding, blocky-body-fit, spoiler-lock & readable-PNG validator for ART-05G f76_100 armor."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import f76_100_armor_kit as kit  # noqa: E402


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
    src = (HERE / "f76_100_armor_kit.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr: {node.attr}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated yellow/gold hex {bad}")

    summary = kit.manifest_summary()
    if True:
        if summary.get("containsFalseSummitReveal") is not False:
            fail("containsFalseSummitReveal must strictly be False")
    if summary["setCount"] != 4 or summary["pieceCount"] != 36:
        fail(f"expected 4 sets / 36 modular pieces, got {summary['setCount']} / {summary['pieceCount']}")

    per_set = []
    for aset in kit.ARMOR_SETS:
        set_tris = 0
        for slot, fn in aset.pieces + (("Accent", aset.accent_builder),):
            mb = fn()
            mn, mx = mb.bounds()
            w, d, h = mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]
            if slot == "Helmet" and (mn[0] > -0.62 or mx[0] < 0.62 or mn[1] > -0.62 or mx[1] < 0.62 or h < 1.16):
                fail(f"{aset.set_id}_Helmet fails 1x1x1 head enclosure: {mn}..{mx}")
            if slot == "Cuirass" and (mn[0] > -1.14 or mx[0] < 1.14 or mn[1] > -0.62 or mx[1] < 0.62):
                fail(f"{aset.set_id}_Cuirass fails 2x1 torso enclosure: {mn}..{mx}")
            if slot in ("LeftPauldron", "RightPauldron") and (mn[0] > -0.62 or mx[0] < 0.62 or mn[1] > -0.62 or mx[1] < 0.62 or w < 1.30 or d < 1.28 or h < 0.85):
                fail(f"{aset.set_id}_{slot} fails blocky arm + heroic scale: {mn}..{mx}")
            if slot in ("LeftGauntlet", "RightGauntlet") and (mn[0] > -0.60 or mx[0] < 0.60 or mn[1] > -0.60 or mx[1] < 0.60):
                fail(f"{aset.set_id}_{slot} fails 1x1 arm clearance: {mn}..{mx}")
            if slot in ("LeftGreave", "RightGreave") and (mn[0] > -0.60 or mx[0] < 0.60 or mn[1] > -0.60 or mx[1] < 0.60):
                fail(f"{aset.set_id}_{slot} fails 1x1 leg clearance: {mn}..{mx}")
            if len(mb.tris) > kit.PIECE_TRI_CAP:
                fail(f"{aset.set_id}_{slot}: tris={len(mb.tris)} > cap {kit.PIECE_TRI_CAP}")
            set_tris += len(mb.tris)
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                if kit._signed_volume(mb.verts, sub) <= 0.0:
                    fail(f"{aset.set_id}_{slot}: inside-out shell")
                for a, b, c in sub:
                    if 0.5 * kit._vlen(kit._vcross(kit._vsub(mb.verts[b], mb.verts[a]), kit._vsub(mb.verts[c], mb.verts[a]))) <= 1e-7:
                        fail(f"{aset.set_id}_{slot}: degenerate triangle")
        if set_tris > kit.SET_TRI_CAP:
            fail(f"{aset.set_id}: total tris={set_tris} > cap {kit.SET_TRI_CAP}")
        per_set.append(f"{aset.set_id}={set_tris}")

    lumas = []
    for fn, data in kit.generate_texture_pngs(size=64, seed=2026).items():
        w, h, mean, std = _decode_png(data)
        if (w, h) != (64, 64) or std < 8.0:
            fail(f"{fn}: bad PNG or low std={std:.2f}")
        if "albedo" in fn:
            if mean < 65.0:
                fail(f"{fn}: albedo too dark mean={mean:.1f}")
            lumas.append(f"{mean:.0f}")

    print(f"PASS: validate_f76_100_armor.py (sets={','.join(per_set)}, pieces=36+4, totalTris={summary['totalBuiltTriangles']}, albedoLuma={','.join(lumas)}, blockyFit=OK, degens=0, insideOut=0)")


if __name__ == "__main__":
    main()
