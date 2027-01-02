"""Strict offline validator for ART-15 Boss Farewell Hero Relic Props."""

from __future__ import annotations

import argparse
import ast
import json
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art15_boss_farewell_props as a15  # noqa: E402

BANNED_HEXES = ("".join(("#", "EBC", "86E")), "".join(("#", "F5C", "542")), "".join(("#", "FFD", "700")), "".join(("#", "EAB", "308")))


def _decode_png(path: Path) -> tuple[int, int, int, list[bytes]]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n": raise ValueError(f"{path.name}: bad signature")
    pos, w, h, bd, ct_col, interlace = 8, 0, 0, 0, -1, 0
    idat = bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]
        if (zlib.crc32(ct + pl) & 0xFFFFFFFF) != struct.unpack_from(">I", data, pos + 8 + ln)[0]:
            raise ValueError(f"{path.name}: CRC mismatch")
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, bd, ct_col, comp, filt, interlace = struct.unpack_from(">IIBBBBB", pl)
            if bd != 8 or comp != 0 or filt != 0 or interlace != 0: raise ValueError(f"{path.name}: bad IHDR")
        elif ct == b"IDAT": idat.extend(pl)
        elif ct == b"IEND": break
    bpp = {0: 1, 2: 3, 6: 4}[ct_col]
    raw = zlib.decompress(bytes(idat))
    if len(raw) != h * (1 + w * bpp): raise ValueError(f"{path.name}: size mismatch")
    return w, h, ct_col, [raw[y * (1 + w * bpp) + 1 : (y + 1) * (1 + w * bpp)] for y in range(h)]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", required=True); ap.add_argument("--script", required=True); ap.add_argument("--doc", default="")
    args = ap.parse_args(); out = Path(args.out_dir); errs: list[str] = []

    src = Path(args.script).read_text(encoding="utf-8")
    for node in ast.walk(ast.parse(src)):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            errs.append(f"Forbidden Blender attr: {node.attr}")
    for tok in ("loops.layers.uv", "ShaderNodeTexImage", "Non-Color", "pack_all", "export_yup=True"):
        if tok not in src: errs.append(f"Missing token: {tok}")
    for cp in [Path(args.script)] + ([Path(args.doc)] if args.doc else []):
        if cp.exists():
            up = cp.read_text(encoding="utf-8").upper()
            for hx in BANNED_HEXES:
                if hx in up: errs.append(f"Deprecated hex {hx} in {cp.name}")

    for pid, _lbl, budget, builder, _yw, _pt, _acc, _rep in a15.PIECE_SPECS:
        mb = builder(); mn, mx = mb.bounds()
        if len(mb.tris) > budget: errs.append(f"{pid}: {len(mb.tris)} > {budget}")
        if abs(mn[2]) > 0.005: errs.append(f"{pid}: minZ={mn[2]:.4f}")
        for ts, te in mb.shell_ranges:
            sub = mb.tris[ts:te]
            if a15._signed_vol(mb.verts, sub) <= 0.0: errs.append(f"{pid}: inside-out shell {ts}")
            for a, b, c in sub:
                if 0.5 * a15._vlen(a15._vcross(a15._vsub(mb.verts[b], mb.verts[a]), a15._vsub(mb.verts[c], mb.verts[a]))) <= 1e-6:
                    errs.append(f"{pid}: degenerate tri")
        print(f"  [{pid}] tris={len(mb.tris)}/{budget} minZ={mn[2]:.4f} shells={len(mb.shell_ranges)} OK")

    tex_dir = out / "textures"
    for fn, ect, rng in (
        ("farewell_obsidian_albedo.png", 2, None), ("farewell_obsidian_roughness.png", 0, (196, 226)), ("farewell_obsidian_normal.png", 2, None),
        ("farewell_iron_albedo.png", 2, None), ("farewell_iron_roughness.png", 0, (128, 168)), ("farewell_iron_normal.png", 2, None),
        ("farewell_prism_albedo.png", 2, None), ("farewell_prism_roughness.png", 0, (64, 112)), ("farewell_prism_normal.png", 2, None),
    ):
        w, h, ct, rows = _decode_png(tex_dir / fn)
        if (w, h, ct) != (512, 512, ect): errs.append(f"{fn}: bad {(w, h, ct)}")
        if ect == 0 and rng is not None:
            vals = [rows[y][x] for y in range(0, h, 8) for x in range(0, w, 8)]
            if min(vals) < rng[0] or max(vals) > rng[1]: errs.append(f"{fn}: [{min(vals)},{max(vals)}] outside {rng}")
            print(f"  [{fn}] 512x512 ct=0 GRAYSCALE [{min(vals)},{max(vals)}]")

    w, h, ct, rows = _decode_png(out / "art15_boss_farewell_sheet.png")
    if (w, h, ct) != (1920, 1080, 2): errs.append(f"sheet {(w, h, ct)}")
    ls = [0.2126 * rows[y][x * 3] + 0.7152 * rows[y][x * 3 + 1] + 0.0722 * rows[y][x * 3 + 2] for y in range(0, h, 8) for x in range(0, w, 8)]
    if max(ls) - min(ls) < 120.0: errs.append("sheet contrast < 120")
    print(f"  [art15_boss_farewell_sheet.png] {w}x{h} ct={ct} span={max(ls)-min(ls):.1f}")

    mf = json.loads((out / "art15_manifest.json").read_text(encoding="utf-8"))
    if mf.get("containsFalseSummitReveal") is not False or len(mf["pieces"]) != 6 or len(mf["textures"]) != 9:
        errs.append("manifest failed")

    if errs:
        print("VALIDATION FAILED:\n" + "\n".join(f"  - {e}" for e in errs)); return 1
    print("ALL ART-15 VALIDATION CHECKS PASSED!"); return 0


if __name__ == "__main__":
    raise SystemExit(main())
