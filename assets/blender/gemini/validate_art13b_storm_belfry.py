"""Strict offline validator for ART-13B Storm-Belfry Summit 3D Limitless Arena."""

from __future__ import annotations

import argparse
import ast
import json
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art13b_storm_belfry_arena as b13  # noqa: E402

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
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", required=True)
    ap.add_argument("--script", required=True)
    ap.add_argument("--doc", default="")
    args = ap.parse_args()
    out = Path(args.out_dir)
    errs: list[str] = []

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

    # Geometry & exact placement invariants
    for pid, budget, builder, _col, _ho in b13.PIECE_SPECS:
        mb = builder()
        if len(mb.tris) > budget:
            errs.append(f"{pid}: tris {len(mb.tris)} > {budget}")
        for ts, te in mb.shell_ranges:
            sub = mb.tris[ts:te]
            if b13._signed_vol(mb.verts, sub) <= 0.0:
                errs.append(f"{pid}: inside-out shell at {ts}")
            for a, b, c in sub:
                area = 0.5 * b13._vlen(b13._vcross(b13._vsub(mb.verts[b], mb.verts[a]), b13._vsub(mb.verts[c], mb.verts[a])))
                if area <= 1e-6:
                    errs.append(f"{pid}: degenerate tri")
        mn, mx = mb.bounds()
        if pid == "belfry_combat_floor" and abs(mx[2]) > 0.005:
            errs.append(f"belfry_combat_floor maxZ={mx[2]:.4f} != 0.0")
        elif pid == "belfry_parapet_ring":
            if abs(mn[2]) > 0.005 or not (3.2 <= mx[2] <= 3.8):
                errs.append(f"parapet Z bounds invalid: {mn[2]:.3f}..{mx[2]:.3f}")
            rmin = min(math.hypot(v[0], v[1]) for v in mb.verts)
            if rmin < 44.0:
                errs.append(f"parapet inner radius {rmin:.2f} < 44.0")
        elif pid == "belfry_rim_gateway":
            if abs(mn[2]) > 0.005:
                errs.append(f"gateway minZ={mn[2]:.4f} != 0.0")
            for vx, _vy, vz in mb.verts:
                if abs(vx) < 3.65 and 0.05 < vz < 11.5:
                    errs.append(f"gateway vertex blocks clear opening: x={vx:.2f} z={vz:.2f}")
                    break
        elif pid == "belfry_north_bell_arch":
            if abs(mn[2]) > 0.005 or (mx[2] - mn[2]) < 25.0:
                errs.append(f"bell arch height/ground invalid: minZ={mn[2]:.3f} H={mx[2]-mn[2]:.2f}")
        elif pid == "belfry_tower_drum_below" and mx[2] > -1.0:
            errs.append(f"drum maxZ={mx[2]:.3f} > -1.0")
        elif pid == "belfry_far_spires_highonly":
            rmin = min(math.hypot(v[0], v[1]) for v in mb.verts)
            if rmin < 72.0:
                errs.append(f"far spires inner radius {rmin:.2f} < 72.0")
        print(f"  [{pid}] tris={len(mb.tris)}/{budget} z=[{mn[2]:.2f},{mx[2]:.2f}] shells={len(mb.shell_ranges)} OK")

    # 9 seamless 512x512 PBR textures + strict ct=0 grayscale + cool floor check
    tex_dir = out / "textures"
    for fn, ect, rng in (
        ("belfry_floor_albedo.png", 2, None),
        ("belfry_floor_roughness.png", 0, (196, 226)),
        ("belfry_floor_normal.png", 2, None),
        ("belfry_stone_albedo.png", 2, None),
        ("belfry_stone_roughness.png", 0, (198, 228)),
        ("belfry_stone_normal.png", 2, None),
        ("belfry_iron_albedo.png", 2, None),
        ("belfry_iron_roughness.png", 0, (126, 168)),
        ("belfry_iron_normal.png", 2, None),
    ):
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
        elif fn == "belfry_floor_albedo.png":
            rs = [rows[y][x * 3] for y in range(0, h, 8) for x in range(0, w, 8)]
            gs = [rows[y][x * 3 + 1] for y in range(0, h, 8) for x in range(0, w, 8)]
            bs = [rows[y][x * 3 + 2] for y in range(0, h, 8) for x in range(0, w, 8)]
            diff_mean = (sum(rs) - sum(bs)) / len(rs)
            diff_max = max(r - b for r, b in zip(rs, bs))
            if diff_mean > 18.0 or diff_max > 28:
                errs.append(f"floor albedo warm/yellow: mean(R-B)={diff_mean:.1f} max(R-B)={diff_max}")
            print(f"  [{fn}] 512x512 ct=2 COOL FLOOR mean_rgb=({sum(rs)/len(rs):.1f},{sum(gs)/len(gs):.1f},{sum(bs)/len(bs):.1f}) R-B={diff_mean:.1f}")
        elif fn.endswith("_albedo.png"):
            rs = [rows[y][x * 3] for y in range(0, h, 8) for x in range(0, w, 8)]
            gs = [rows[y][x * 3 + 1] for y in range(0, h, 8) for x in range(0, w, 8)]
            bs = [rows[y][x * 3 + 2] for y in range(0, h, 8) for x in range(0, w, 8)]
            print(f"  [{fn}] 512x512 ct=2 mean_rgb=({sum(rs)/len(rs):.1f},{sum(gs)/len(gs):.1f},{sum(bs)/len(bs):.1f})")
        else:
            rx = [rows[y][x * 3] for y in range(0, h, 8) for x in range(0, w, 8)]
            print(f"  [{fn}] 512x512 ct=2 normal_R_span={max(rx)-min(rx)}")

    # Preview sheet
    sp = out / "art13b_storm_belfry_sheet.png"
    if not sp.exists():
        errs.append("Missing art13b_storm_belfry_sheet.png")
    else:
        w, h, ct, rows = _decode_png(sp)
        if (w, h, ct) != (1920, 1080, 2):
            errs.append(f"sheet got {(w, h, ct)} expected (1920, 1080, 2)")
        ls = [0.2126 * rows[y][x * 3] + 0.7152 * rows[y][x * 3 + 1] + 0.0722 * rows[y][x * 3 + 2] for y in range(0, h, 8) for x in range(0, w, 8)]
        span = max(ls) - min(ls)
        print(f"  [art13b_storm_belfry_sheet.png] {w}x{h} ct={ct} mean={sum(ls)/len(ls):.1f} span={span:.1f}")
        if span < 120.0:
            errs.append(f"sheet span {span:.1f} < 120")

    # Layout + manifest JSON
    lay = json.loads((out / "art13b_layout.json").read_text(encoding="utf-8"))
    a = lay["arenaSpec"]
    if a["clearFightRadius"] < 42.0 or not a["parapetClosed"] or a["containsFalseSummitReveal"] or a["floorYellowOrOrangeWarnings"]:
        errs.append("Layout invariant failed")
    if len(a["gateways"]) != 8:
        errs.append("Expected 8 gateways")
    for gw in a["gateways"]:
        rs, rg = math.hypot(gw["spawn"][0], gw["spawn"][2]), math.hypot(gw["gate"][0], gw["gate"][2])
        if abs(rs - 38.0) > 0.05 or abs(rg - 45.5) > 0.05:
            errs.append(f"Gateway {gw['index']} bad radii {rs:.2f}/{rg:.2f}")
    mf = json.loads((out / "art13b_manifest.json").read_text(encoding="utf-8"))
    if mf.get("containsFalseSummitReveal") is not False or len(mf.get("pieces", {})) != 6 or len(mf.get("textures", {})) != 9:
        errs.append("Manifest invariant failed")

    if errs:
        print("VALIDATION FAILED:\n" + "\n".join(f"  - {e}" for e in errs))
        return 1
    print("ALL ART-13B VALIDATION CHECKS PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
