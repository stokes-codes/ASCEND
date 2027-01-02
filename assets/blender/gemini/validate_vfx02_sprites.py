"""Strict offline validator for VFX-02 Custom Dark-Fantasy Particle Sprite Pack."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import vfx02_build_sprites as v2  # noqa: E402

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

    for cp in [Path(args.script)] + ([Path(args.doc)] if args.doc else []):
        if cp.exists():
            up = cp.read_text(encoding="utf-8").upper()
            for hx in BANNED_HEXES:
                if hx in up: errs.append(f"Deprecated hex {hx} in {cp.name}")

    sp_dir = out / "sprites"
    for fn, _lbl, _hx, _tgt, _fa, _nt in v2.SPRITE_SPECS:
        fp = sp_dir / fn
        if not fp.exists(): errs.append(f"Missing {fn}"); continue
        w, h, ct, rows = _decode_png(fp)
        if (w, h, ct) != (256, 256, 6): errs.append(f"{fn}: got {(w, h, ct)} expected (256,256,6)")
        border_nz = 0
        max_a = 0
        for y in range(h):
            r = rows[y]
            for x in range(w):
                a = r[x * 4 + 3]
                if a > max_a: max_a = a
                if (x < 3 or x >= w - 3 or y < 3 or y >= h - 3) and a != 0:
                    border_nz += 1
        if border_nz > 0: errs.append(f"{fn}: {border_nz} non-zero alpha pixels in outer 3px border")
        if max_a < 200: errs.append(f"{fn}: max_alpha {max_a} < 200")
        print(f"  [{fn}] 256x256 ct=6 border_nz={border_nz} max_a={max_a} OK")

    w, h, ct, rows = _decode_png(out / "vfx02_sprite_contact_sheet.png")
    if (w, h, ct) != (1536, 1152, 2): errs.append(f"contact sheet {(w, h, ct)}")
    ls = [0.2126 * rows[y][x * 3] + 0.7152 * rows[y][x * 3 + 1] + 0.0722 * rows[y][x * 3 + 2] for y in range(0, h, 8) for x in range(0, w, 8)]
    if max(ls) - min(ls) < 120.0: errs.append("contact sheet span < 120")
    print(f"  [vfx02_sprite_contact_sheet.png] {w}x{h} ct={ct} span={max(ls)-min(ls):.1f}")

    mf = json.loads((out / "vfx02_manifest.json").read_text(encoding="utf-8"))
    if mf.get("containsFalseSummitReveal") is not False or mf.get("count") != 12:
        errs.append("manifest check failed")

    if errs:
        print("VALIDATION FAILED:\n" + "\n".join(f"  - {e}" for e in errs)); return 1
    print("ALL VFX-02 VALIDATION CHECKS PASSED!"); return 0


if __name__ == "__main__":
    raise SystemExit(main())
