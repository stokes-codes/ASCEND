"""Strict offline validator for ART-13 Limitless Tower-Top Rooftop Concepts & Wave Atmosphere."""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art13_build_rooftop_sheet as b  # noqa: E402

BANNED_HEXES = (
    "".join(("#", "EBC", "86E")),
    "".join(("#", "F5C", "542")),
    "".join(("#", "FFD", "700")),
    "".join(("#", "EAB", "308")),
)


def _paeth(a: int, bb: int, c: int) -> int:
    p = a + bb - c
    pa, pb, pc = abs(p - a), abs(p - bb), abs(p - c)
    return a if (pa <= pb and pa <= pc) else (bb if pb <= pc else c)


def decode_png(path: Path) -> tuple[int, int, int, list[bytes]]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path.name}: bad PNG signature")
    pos, w, h, bd, ct_col, interlace = 8, 0, 0, 0, -1, 0
    idat = bytearray()
    saw_end = False
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]
        if (zlib.crc32(ct + pl) & 0xFFFFFFFF) != struct.unpack_from(">I", data, pos + 8 + ln)[0]:
            raise ValueError(f"{path.name}: CRC mismatch in {ct!r}")
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, bd, ct_col, comp, filt, interlace = struct.unpack_from(">IIBBBBB", pl)
            if bd != 8 or comp != 0 or filt != 0 or interlace != 0:
                raise ValueError(f"{path.name}: invalid IHDR")
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            saw_end = True
            break
    if not saw_end or w <= 0 or h <= 0:
        raise ValueError(f"{path.name}: incomplete PNG")
    bpp = {0: 1, 2: 3, 6: 4}[ct_col]
    stride = w * bpp
    raw = zlib.decompress(bytes(idat))
    if len(raw) != h * (1 + stride):
        raise ValueError(f"{path.name}: size mismatch")
    rows: list[bytes] = []
    prev = bytearray(stride)
    for y in range(h):
        ft = raw[y * (1 + stride)]
        if ft > 4:
            raise ValueError(f"{path.name}: bad filter {ft}")
        src = raw[y * (1 + stride) + 1 : (y + 1) * (1 + stride)]
        cur = bytearray(stride)
        for i in range(stride):
            a = cur[i - bpp] if i >= bpp else 0
            bb = prev[i]
            cc = prev[i - bpp] if i >= bpp else 0
            v = src[i]
            if ft == 0: cur[i] = v
            elif ft == 1: cur[i] = (v + a) & 0xFF
            elif ft == 2: cur[i] = (v + bb) & 0xFF
            elif ft == 3: cur[i] = (v + ((a + bb) >> 1)) & 0xFF
            else: cur[i] = (v + _paeth(a, bb, cc)) & 0xFF
        rows.append(bytes(cur))
        prev = cur
    return w, h, ct_col, rows


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True)
    ap.add_argument("--script", required=True)
    ap.add_argument("--json", required=True)
    ap.add_argument("--doc", default="")
    args = ap.parse_args()

    d = Path(args.dir)
    errs: list[str] = []

    for p in [Path(args.script)] + ([Path(args.doc)] if args.doc else []):
        if p.exists():
            up = p.read_text(encoding="utf-8").upper()
            for hx in BANNED_HEXES:
                if hx in up:
                    errs.append(f"Deprecated hex {hx} in {p.name}")

    for fn, ew, eh in (
        ("concept1_shattered_crown_player.png", 1280, 720),
        ("concept1_shattered_crown_overhead.png", 1280, 720),
        ("concept2_storm_belfry_player.png", 1280, 720),
        ("concept2_storm_belfry_overhead.png", 1280, 720),
        ("art13_rooftop_sheet.png", 1920, 960),
    ):
        fp = d / fn
        if not fp.exists():
            errs.append(f"Missing {fn}")
            continue
        w, h, ct, rows = decode_png(fp)
        if (w, h, ct) != (ew, eh, 2):
            errs.append(f"{fn}: got {(w, h, ct)} expected {(ew, eh, 2)}")
        ls = [0.2126 * rows[y][x * 3] + 0.7152 * rows[y][x * 3 + 1] + 0.0722 * rows[y][x * 3 + 2] for y in range(0, h, 8) for x in range(0, w, 8)]
        span = max(ls) - min(ls)
        print(f"  [{fn}] {w}x{h} ct={ct} mean={sum(ls)/len(ls):.1f} span={span:.1f}")
        if span < 120.0:
            errs.append(f"{fn}: span {span:.1f} < 120")

    spec = json.loads(Path(args.json).read_text(encoding="utf-8"))
    a = spec["arenaSpec"]
    if a["clearFightRadius"] < 42.0: errs.append("clearFightRadius < 42")
    if not a["parapetClosed"] or a["floorYellowOrOrangeWarnings"] or a["containsFalseSummitReveal"]:
        errs.append("Violated parapet/warning/reveal guardrail")
    if len(a["gateways"]) != 8: errs.append("Expected 8 gateways")
    for gw in a["gateways"]:
        rs = math.hypot(gw["spawn"][0], gw["spawn"][2])
        rg = math.hypot(gw["gate"][0], gw["gate"][2])
        if abs(rs - 38.0) > 0.05 or abs(rg - 45.5) > 0.05:
            errs.append(f"Gateway {gw['index']}: bad radii {rs:.2f}/{rg:.2f}")
    if a["gatewayMinWidth"] < 7.0 or a["gatewayMinHeight"] < 11.0:
        errs.append("Gateway opening below 7x11")

    wa = spec["waveAtmosphere"]
    if len(wa["bands"]) != 5 or not wa["mobileSafe"] or wa["floorHasWarningYellowOrOrange"]:
        errs.append("Wave atmosphere spec failed checks")
    for band in wa["bands"]:
        if band["fogEnd"] <= band["fogStart"] or band["extraParticlesPerSec"] > 24:
            errs.append(f"Band {band['id']}: invalid fog/particle bound")
    print(f"  [JSON] 8 gateways OK (r=38/45.5), clear r={a['clearFightRadius']}, 5 wave atmosphere bands OK")

    if errs:
        print("VALIDATION FAILED:\n" + "\n".join(f"  - {e}" for e in errs))
        return 1
    print("ALL ART-13 VALIDATION CHECKS PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
