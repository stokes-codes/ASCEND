"""Strict offline validator for ART-12 Free-Roam Multi-Place Lobby Concepts."""

from __future__ import annotations

import argparse
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art12_build_sheets as b  # noqa: E402

BANNED_HEXES = (
    "".join(("#", "EBC", "86E")),
    "".join(("#", "F5C", "542")),
    "".join(("#", "FFD", "700")),
    "".join(("#", "EAB", "308")),
)


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    return a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)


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
                raise ValueError(f"{path.name}: bad IHDR")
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
        raise ValueError(f"{path.name}: raw size mismatch")
    rows: list[bytes] = []
    prev = bytearray(stride)
    for y in range(h):
        ft = raw[y * (1 + stride)]
        if ft > 4:
            raise ValueError(f"{path.name}: invalid PNG filter {ft}")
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
    ap.add_argument("--doc", default="")
    args = ap.parse_args()
    d = Path(args.dir)
    errors: list[str] = []

    print(f"Validating ART-12 concepts in: {d}")

    # 1. Source/doc banned hex scan
    for check_path in [Path(args.script)] + ([Path(args.doc)] if args.doc else []):
        if check_path.exists():
            up = check_path.read_text(encoding="utf-8").upper()
            for hx in BANNED_HEXES:
                if hx in up:
                    errors.append(f"Banned deprecated hex {hx} in {check_path.name}")

    # 2. PNG checks
    for fn, ew, eh in (
        ("concept_a_broken_bridgehead.png", 1280, 720),
        ("concept_b_starlit_courtyard.png", 1280, 720),
        ("concept_c_cliffside_bastion.png", 1280, 720),
        ("art12_concepts_sheet.png", 1920, 680),
    ):
        p = d / fn
        if not p.exists():
            errors.append(f"Missing {fn}")
            continue
        w, h, ct, rows = decode_png(p)
        if (w, h, ct) != (ew, eh, 2):
            errors.append(f"{fn}: got {(w, h, ct)} expected {(ew, eh, 2)}")
        # Check non-flat luminance contrast
        lvals = []
        for y in range(0, h, 8):
            row = rows[y]
            for x in range(0, w, 8):
                i = x * 3
                lvals.append(0.2126 * row[i] + 0.7152 * row[i + 1] + 0.0722 * row[i + 2])
        span = max(lvals) - min(lvals)
        mean_l = sum(lvals) / len(lvals)
        print(f"  [{fn}] {w}x{h} ct={ct} mean_luma={mean_l:.1f} span={span:.1f}")
        if span < 120.0:
            errors.append(f"{fn}: luminance span {span:.1f} < 120")

    # 3. Anchor table checks (4-stud grid, <90 st travel distance, required keys, reveal=false)
    req_keys = {
        "spawn", "shop", "portal_info_tower", "portal_info_limitless",
        "training_dummies", "leaderboard_plaza", "keeper_overlook",
        "tower.gate", "tower.party1", "tower.party2", "tower.party3", "tower.party4",
        "limitless.gate", "limitless.party1", "limitless.party2", "limitless.party3", "limitless.party4",
    }
    for c in b.CONCEPTS:
        anc = c["anchors"]
        if c["containsFalseSummitReveal"]:
            errors.append(f"Concept {c['key']}: containsFalseSummitReveal must be False")
        missing = req_keys - set(anc.keys())
        if missing:
            errors.append(f"Concept {c['key']}: missing anchors {missing}")
            continue
        sp = anc["spawn"]
        for k, pt in anc.items():
            if pt[0] % 4 != 0 or pt[2] % 4 != 0:
                errors.append(f"Concept {c['key']} {k}: {pt} not aligned to 4-stud grid")
            dist = math.hypot(pt[0] - sp[0], pt[2] - sp[2])
            if k.startswith(("tower.", "limitless.", "shop")) and dist > 90.0:
                errors.append(f"Concept {c['key']} {k}: dist={dist:.1f} st > 90.0 st")
        dt = math.hypot(anc["tower.gate"][0] - sp[0], anc["tower.gate"][2] - sp[2])
        dl = math.hypot(anc["limitless.gate"][0] - sp[0], anc["limitless.gate"][2] - sp[2])
        ds = math.hypot(anc["shop"][0] - sp[0], anc["shop"][2] - sp[2])
        print(f"  [Concept {c['key']}] 4-stud grid OK | spawn->tower={dt:.1f}st ({dt/16:.2f}s) | spawn->limitless={dl:.1f}st ({dl/16:.2f}s) | spawn->shop={ds:.1f}st")

    if errors:
        print("\nVALIDATION FAILED:")
        for e in errors:
            print(f"  - {e}")
        return 1
    print("\nALL ART-12 VALIDATION CHECKS PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
