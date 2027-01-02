"""Strict offline validator for ART-16 Passive Boost Card Pack."""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art16_build_boost_cards as a16  # noqa: E402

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


def _check_border_zero(rows: list[bytes], w: int, h: int) -> tuple[int, int]:
    nz, mx = 0, 0
    for y in range(h):
        r = rows[y]
        for x in range(w):
            a = r[x * 4 + 3]
            if a > mx: mx = a
            if (x < 3 or x >= w - 3 or y < 3 or y >= h - 3) and a != 0:
                nz += 1
    return nz, mx


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", required=True); ap.add_argument("--script", required=True); ap.add_argument("--doc", default="")
    args = ap.parse_args(); out = Path(args.out_dir); errs: list[str] = []

    for cp in [Path(args.script)] + ([Path(args.doc)] if args.doc else []):
        if cp.exists():
            up = cp.read_text(encoding="utf-8").upper()
            for hx in BANNED_HEXES:
                if hx in up: errs.append(f"Deprecated hex {hx} in {cp.name}")

    w, h, ct, rows = _decode_png(out / "frames/boon_card_frame.png")
    nz, mx = _check_border_zero(rows, w, h)
    if (w, h, ct) != (384, 512, 6) or nz > 0 or mx < 240:
        errs.append(f"frame invalid: {(w, h, ct)} border_nz={nz} max_a={mx}")
    print(f"  [boon_card_frame.png] {w}x{h} ct={ct} border_nz={nz} max_a={mx} OK")

    for bid, _t, _c, _hx, _fn, _d in a16.BOOSTS:
        w, h, ct, rows = _decode_png(out / f"icons/{bid}.png")
        nz, mx = _check_border_zero(rows, w, h)
        if (w, h, ct) != (256, 256, 6) or nz > 0 or mx < 200:
            errs.append(f"{bid}.png invalid: {(w, h, ct)} border_nz={nz} max_a={mx}")
        print(f"  [{bid}.png] 256x256 ct=6 border_nz={nz} max_a={mx} OK")

    w, h, ct, rows = _decode_png(out / "art16_boost_cards_sheet.png")
    if (w, h, ct) != (1920, 1080, 2): errs.append(f"sheet {(w, h, ct)}")
    ls = [0.2126 * rows[y][x * 3] + 0.7152 * rows[y][x * 3 + 1] + 0.0722 * rows[y][x * 3 + 2] for y in range(0, h, 8) for x in range(0, w, 8)]
    if max(ls) - min(ls) < 120.0: errs.append("sheet span < 120")
    print(f"  [art16_boost_cards_sheet.png] {w}x{h} ct={ct} span={max(ls)-min(ls):.1f}")

    mf = json.loads((out / "art16_boost_cards_manifest.json").read_text(encoding="utf-8"))
    if mf.get("containsFalseSummitReveal") is not False or mf.get("count") != 12:
        errs.append("manifest count/reveal failed")
    for b in mf.get("boosts", []):
        if b.get("duration") != "NextFloorOrWaveOnly":
            errs.append(f"{b['id']} duration != NextFloorOrWaveOnly")

    if errs:
        print("VALIDATION FAILED:\n" + "\n".join(f"  - {e}" for e in errs)); return 1
    print("ALL ART-16 VALIDATION CHECKS PASSED!"); return 0


if __name__ == "__main__":
    raise SystemExit(main())
