"""Strict validator for ART-11B final painted menu artwork PNGs (exact dimensions, valid PNG, contrast, distinctness)."""

from __future__ import annotations

from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
FINAL_DIR = HERE / "final"
REPO_DIR = HERE.parent.parent / "docs" / "art" / "gemini" / "art11b_menu_art"

EXPECTED = {
    "mode_solo.png": (512, 512),
    "mode_duo.png": (512, 512),
    "mode_trio.png": (512, 512),
    "mode_squad.png": (512, 512),
    "mode_limitless.png": (512, 512),
    "vip_crest.png": (512, 512),
    "shop_banner.png": (1024, 256),
}


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    return a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)


def _decode_rgb_rows(fn: str, data: bytes, ew: int, eh: int) -> list[bytes]:
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        fail(f"{fn}: bad PNG signature")
    pos, w, h, bd, ct_col, idat = 8, 0, 0, 0, -1, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, bd, ct_col = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    if (w, h, bd) != (ew, eh, 8) or ct_col not in (2, 6):
        fail(f"{fn}: got {(w, h, bd, ct_col)}, expected {(ew, eh, 8, '2 or 6')}")
    bpp = 3 if ct_col == 2 else 4
    stride = w * bpp
    raw = zlib.decompress(bytes(idat))
    if len(raw) != h * (1 + stride):
        fail(f"{fn}: decoded byte mismatch")
    rows: list[bytes] = []
    prev = bytearray(stride)
    for y in range(h):
        ftype = raw[y * (1 + stride)]
        src = raw[y * (1 + stride) + 1 : (y + 1) * (1 + stride)]
        cur = bytearray(stride)
        for i in range(stride):
            a = cur[i - bpp] if i >= bpp else 0
            b = prev[i]
            c = prev[i - bpp] if i >= bpp else 0
            v = src[i]
            if ftype == 0:
                cur[i] = v
            elif ftype == 1:
                cur[i] = (v + a) & 0xFF
            elif ftype == 2:
                cur[i] = (v + b) & 0xFF
            elif ftype == 3:
                cur[i] = (v + ((a + b) >> 1)) & 0xFF
            elif ftype == 4:
                cur[i] = (v + _paeth(a, b, c)) & 0xFF
            else:
                fail(f"{fn}: unsupported PNG filter {ftype}")
        rows.append(bytes(cur))
        prev = cur
    return rows, bpp


def _resolve_dir() -> Path:
    if FINAL_DIR.exists():
        return FINAL_DIR
    if REPO_DIR.exists():
        return REPO_DIR
    fail(f"Could not locate menu art PNG directory ({FINAL_DIR} or {REPO_DIR})")
    raise AssertionError


def main() -> None:
    target_dir = _resolve_dir()
    thumbs: dict[str, list[tuple[int, int, int]]] = {}
    for fn, (ew, eh) in EXPECTED.items():
        p = target_dir / fn
        if not p.exists():
            fail(f"missing {p}")
        data = p.read_bytes()
        rows, bpp = _decode_rgb_rows(fn, data, ew, eh)
        thumb_sz = 32 if fn == "vip_crest.png" else 96
        lums = []
        samples = []
        for ty in range(thumb_sz):
            sy = min(eh - 1, int((ty + 0.5) * eh / thumb_sz))
            for tx in range(thumb_sz):
                sx = min(ew - 1, int((tx + 0.5) * ew / thumb_sz))
                r, g, b = rows[sy][sx * bpp], rows[sy][sx * bpp + 1], rows[sy][sx * bpp + 2]
                lums.append(0.2126 * r + 0.7152 * g + 0.0722 * b)
                if fn.startswith("mode_") and 16 <= ty < 80 and 16 <= tx < 80 and ty % 8 == 0 and tx % 8 == 0:
                    samples.append((r, g, b))
        lo, hi = min(lums), max(lums)
        if hi - lo < 120.0:
            fail(f"{fn}: low contrast at {thumb_sz}px (lum {lo:.1f}..{hi:.1f})")
        if fn.startswith("mode_"):
            thumbs[fn] = samples
        print(f"OK {fn:20s} {ew}x{eh} bpp={bpp} bytes={len(data):6d} {thumb_sz}px_lum={lo:.0f}..{hi:.0f}")

    keys = sorted(thumbs.keys())
    for i in range(len(keys)):
        for j in range(i + 1, len(keys)):
            a, b = thumbs[keys[i]], thumbs[keys[j]]
            diff = sum(abs(a[k][c] - b[k][c]) for k in range(len(a)) for c in range(3)) / (len(a) * 3)
            if diff < 12.0:
                fail(f"{keys[i]} vs {keys[j]} too similar (mean diff={diff:.1f})")
    print("PASS: validate_art11b_menu_art.py (7/7 painted PNGs, exact dimensions, valid deflate+filter, legible at 96px/32px, 5/5 mode icons distinct)")


if __name__ == "__main__":
    main()
