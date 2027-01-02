"""Strict offline validator for ART-14 Final Ascend Cutscene Hero Pieces."""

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
import art14_ascend_cutscene_pieces as a14  # noqa: E402

BANNED_HEXES = (
    "".join(("#", "EBC", "86E")),
    "".join(("#", "F5C", "542")),
    "".join(("#", "FFD", "700")),
    "".join(("#", "EAB", "308")),
)


def _decode_png(path: Path) -> tuple[int, int, int, list[bytes]]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path.name}: bad signature")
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
            if bd != 8 or comp != 0 or filt != 0 or interlace != 0:
                raise ValueError(f"{path.name}: bad IHDR")
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    bpp = {0: 1, 2: 3, 6: 4}[ct_col]
    raw = zlib.decompress(bytes(idat))
    if len(raw) != h * (1 + w * bpp):
        raise ValueError(f"{path.name}: size mismatch")
    rows = [raw[y * (1 + w * bpp) + 1 : (y + 1) * (1 + w * bpp)] for y in range(h)]
    return w, h, ct_col, rows


def main() -> int:
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", required=True)
    p.add_argument("--script", required=True)
    p.add_argument("--doc", default="")
    args = p.parse_args()
    out = Path(args.out_dir)
    errs: list[str] = []

    # 1. Source/doc static checks
    src = Path(args.script).read_text(encoding="utf-8")
    tree = ast.parse(src)
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            errs.append(f"Forbidden Blender attr: {node.attr}")
    for tok in ("loops.layers.uv", "ShaderNodeTexImage", "Non-Color", "pack_all", "export_yup=True"):
        if tok not in src:
            errs.append(f"Missing bpy/UV/PBR token: {tok}")
    for cp in [Path(args.script)] + ([Path(args.doc)] if args.doc else []):
        if cp.exists():
            up = cp.read_text(encoding="utf-8").upper()
            for hx in BANNED_HEXES:
                if hx in up:
                    errs.append(f"Deprecated hex {hx} in {cp.name}")

    # 2. Geometry checks for all 6 hero pieces
    for pid, _lbl, budget, builder, _yw, _pt, _rep in a14.PIECE_SPECS:
        mb = builder()
        if len(mb.tris) > budget:
            errs.append(f"{pid}: tris {len(mb.tris)} > {budget}")
        mn, mx = mb.bounds()
        if abs(mn[2]) > 0.005:
            errs.append(f"{pid}: minZ={mn[2]:.4f} != 0.0")
        for ts, te in mb.shell_ranges:
            sub = mb.tris[ts:te]
            if a14._signed_vol(mb.verts, sub) <= 0.0:
                errs.append(f"{pid}: inside-out shell at {ts}")
            for a, b, c in sub:
                area = 0.5 * a14._vlen(a14._vcross(a14._vsub(mb.verts[b], mb.verts[a]), a14._vsub(mb.verts[c], mb.verts[a])))
                if area <= 1e-6:
                    errs.append(f"{pid}: degenerate tri")
        print(f"  [{pid}] tris={len(mb.tris)}/{budget} size=({mx[0]-mn[0]:.2f},{mx[1]-mn[1]:.2f},{mx[2]-mn[2]:.2f}) minZ={mn[2]:.4f} shells={len(mb.shell_ranges)} OK")

    # 3. 9 seamless 512x512 PBR textures — STRICT ct=0 grayscale on ALL 3 roughness PNGs
    tex_dir = out / "textures"
    expected_tex = (
        ("ascend_stone_albedo.png", 2, None),
        ("ascend_stone_roughness.png", 0, (192, 224)),
        ("ascend_stone_normal.png", 2, None),
        ("ascend_iron_albedo.png", 2, None),
        ("ascend_iron_roughness.png", 0, (128, 168)),
        ("ascend_iron_normal.png", 2, None),
        ("ascend_gilded_albedo.png", 2, None),
        ("ascend_gilded_roughness.png", 0, (96, 140)),
        ("ascend_gilded_normal.png", 2, None),
    )
    for fn, ect, rng in expected_tex:
        fp = tex_dir / fn
        if not fp.exists():
            errs.append(f"Missing texture {fn}")
            continue
        w, h, ct, rows = _decode_png(fp)
        if (w, h, ct) != (512, 512, ect):
            errs.append(f"{fn}: got {(w, h, ct)} expected (512, 512, {ect})")
        if ect == 0 and rng is not None:
            vals = [rows[y][x] for y in range(0, h, 8) for x in range(0, w, 8)]
            if min(vals) < rng[0] or max(vals) > rng[1]:
                errs.append(f"{fn}: roughness [{min(vals)},{max(vals)}] outside {rng}")
            print(f"  [{fn}] 512x512 ct=0 GRAYSCALE range=[{min(vals)},{max(vals)}] mean={sum(vals)/len(vals):.1f}")
        elif fn.endswith("_albedo.png"):
            rs = [rows[y][x * 3] for y in range(0, h, 8) for x in range(0, w, 8)]
            gs = [rows[y][x * 3 + 1] for y in range(0, h, 8) for x in range(0, w, 8)]
            bs = [rows[y][x * 3 + 2] for y in range(0, h, 8) for x in range(0, w, 8)]
            print(f"  [{fn}] 512x512 ct=2 mean_rgb=({sum(rs)/len(rs):.1f},{sum(gs)/len(gs):.1f},{sum(bs)/len(bs):.1f})")
        else:
            rx = [rows[y][x * 3] for y in range(0, h, 8) for x in range(0, w, 8)]
            print(f"  [{fn}] 512x512 ct=2 normal_R_span={max(rx)-min(rx)}")

    # 4. Preview sheet (1920x1080 ct=2, contrast span >= 120)
    sp = out / "art14_ascend_pieces_sheet.png"
    if not sp.exists():
        errs.append("Missing art14_ascend_pieces_sheet.png")
    else:
        w, h, ct, rows = _decode_png(sp)
        if (w, h, ct) != (1920, 1080, 2):
            errs.append(f"art14_ascend_pieces_sheet.png: got {(w, h, ct)} expected (1920, 1080, 2)")
        ls = [0.2126 * rows[y][x * 3] + 0.7152 * rows[y][x * 3 + 1] + 0.0722 * rows[y][x * 3 + 2] for y in range(0, h, 8) for x in range(0, w, 8)]
        span = max(ls) - min(ls)
        print(f"  [art14_ascend_pieces_sheet.png] {w}x{h} ct={ct} mean={sum(ls)/len(ls):.1f} span={span:.1f}")
        if span < 120.0:
            errs.append(f"sheet contrast span {span:.1f} < 120")

    # 5. Manifest check
    mp = out / "art14_manifest.json"
    if not mp.exists():
        errs.append("Missing art14_manifest.json")
    else:
        mf = json.loads(mp.read_text(encoding="utf-8"))
        if mf.get("containsFalseSummitReveal") is not False:
            errs.append("containsFalseSummitReveal must be False")
        if len(mf.get("pieces", {})) != 6 or len(mf.get("textures", {})) != 9:
            errs.append("Manifest must list 6 pieces and 9 textures")

    if errs:
        print("VALIDATION FAILED:\n" + "\n".join(f"  - {e}" for e in errs))
        return 1
    print("ALL ART-14 VALIDATION CHECKS PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
