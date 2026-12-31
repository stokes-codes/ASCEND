"""ART-12 — Free-Roam Multi-Place Lobby Concept Sheet & 4-Stud Grid Blueprint Builder.

Builds docs/art/gemini/art12_lobby_concepts/art12_concepts_sheet.png (1920x680 RGB PNG, ct=2)
combining all 3 Nano Banana spawn-point vistas (top row, 608x342 each) with clean
top-down 4-stud grid layout schematics (bottom row) showing:
  - exact < 90-stud travel radius (<= 5.6s at 16 st/s)
  - spawn, tower.party1..4, limitless.party1..4, shop
  - portal explanation plaques (portal_info_tower, portal_info_limitless)
  - free-roam activities (training_dummies, leaderboard_plaza, keeper_overlook)

Pure Python stdlib only — zero external dependencies.
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path
import struct
import zlib

CONCEPTS = [
    {
        "key": "A",
        "title": "A: BROKEN BRIDGEHEAD",
        "png": "concept_a_broken_bridgehead.png",
        "bounds": (-64, 64, -44, 48),  # x0, x1, z0(north), z1(south)
        "circular": False,
        "anchors": {
            "spawn": (0, 0, 32),
            "tower.gate": (-32, 0, -24),
            "tower.party1": (-44, 0, -8),
            "tower.party2": (-36, 0, -12),
            "tower.party3": (-28, 0, -12),
            "tower.party4": (-20, 0, -8),
            "portal_info_tower": (-16, 0, -4),
            "limitless.gate": (32, 0, -24),
            "limitless.party1": (20, 0, -8),
            "limitless.party2": (28, 0, -12),
            "limitless.party3": (36, 0, -12),
            "limitless.party4": (44, 0, -8),
            "portal_info_limitless": (16, 0, -4),
            "shop": (-44, 0, 20),
            "training_dummies": (40, 0, 20),
            "leaderboard_plaza": (-16, 0, 12),
            "keeper_overlook": (16, 0, 12),
        },
        "containsFalseSummitReveal": False,
    },
    {
        "key": "B",
        "title": "B: STARLIT COURTYARD",
        "png": "concept_b_starlit_courtyard.png",
        "bounds": (-68, 68, -48, 52),
        "circular": True,
        "anchors": {
            "spawn": (0, 0, 36),
            "tower.gate": (-36, 0, -24),
            "tower.party1": (-48, 0, -4),
            "tower.party2": (-40, 0, -8),
            "tower.party3": (-32, 0, -8),
            "tower.party4": (-24, 0, -4),
            "portal_info_tower": (-20, 0, 0),
            "limitless.gate": (36, 0, -24),
            "limitless.party1": (24, 0, -4),
            "limitless.party2": (32, 0, -8),
            "limitless.party3": (40, 0, -8),
            "limitless.party4": (48, 0, -4),
            "portal_info_limitless": (20, 0, 0),
            "shop": (-48, 0, 24),
            "training_dummies": (44, 0, 24),
            "leaderboard_plaza": (0, 0, -16),
            "keeper_overlook": (0, 0, 12),
        },
        "containsFalseSummitReveal": False,
    },
    {
        "key": "C",
        "title": "C: CLIFFSIDE BASTION",
        "png": "concept_c_cliffside_bastion.png",
        "bounds": (-72, 72, -48, 52),
        "circular": False,
        "anchors": {
            "spawn": (0, 0, 36),
            "tower.gate": (-40, 0, -28),
            "tower.party1": (-52, 0, -8),
            "tower.party2": (-44, 0, -12),
            "tower.party3": (-36, 0, -12),
            "tower.party4": (-28, 0, -8),
            "portal_info_tower": (-24, 0, -4),
            "limitless.gate": (40, 0, -28),
            "limitless.party1": (28, 0, -8),
            "limitless.party2": (36, 0, -12),
            "limitless.party3": (44, 0, -12),
            "limitless.party4": (52, 0, -8),
            "portal_info_limitless": (24, 0, -4),
            "shop": (-52, 0, 24),
            "training_dummies": (48, 0, 24),
            "leaderboard_plaza": (-12, 0, 8),
            "keeper_overlook": (12, 0, 8),
        },
        "containsFalseSummitReveal": False,
    },
]


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    return a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)


def decode_png(path: Path) -> tuple[int, int, int, list[bytes]]:
    data = path.read_bytes()
    pos, w, h, ct_col, idat = 8, 0, 0, -1, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, _bd, ct_col = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    bpp = {0: 1, 2: 3, 6: 4}[ct_col]
    stride = w * bpp
    raw = zlib.decompress(bytes(idat))
    rows: list[bytes] = []
    prev = bytearray(stride)
    for y in range(h):
        ft = raw[y * (1 + stride)]
        src = raw[y * (1 + stride) + 1 : (y + 1) * (1 + stride)]
        cur = bytearray(stride)
        for i in range(stride):
            a = cur[i - bpp] if i >= bpp else 0
            b = prev[i]
            c = prev[i - bpp] if i >= bpp else 0
            v = src[i]
            if ft == 0:
                cur[i] = v
            elif ft == 1:
                cur[i] = (v + a) & 0xFF
            elif ft == 2:
                cur[i] = (v + b) & 0xFF
            elif ft == 3:
                cur[i] = (v + ((a + b) >> 1)) & 0xFF
            else:
                cur[i] = (v + _paeth(a, b, c)) & 0xFF
        rows.append(bytes(cur))
        prev = cur
    return w, h, bpp, rows


def encode_png(w: int, h: int, rows: list[bytes]) -> bytes:
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (
        b"\x89PNG\r\n\x1a\n"
        + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
        + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6))
        + ch(b"IEND", b"")
    )


def _put_px(canvas: list[bytearray], w: int, h: int, x: int, y: int, rgb: tuple[int, int, int], alpha: float = 1.0) -> None:
    if not (0 <= x < w and 0 <= y < h):
        return
    row = canvas[y]
    i = x * 3
    if alpha >= 0.999:
        row[i], row[i + 1], row[i + 2] = rgb
    else:
        inv = 1.0 - alpha
        row[i] = int(row[i] * inv + rgb[0] * alpha)
        row[i + 1] = int(row[i + 1] * inv + rgb[1] * alpha)
        row[i + 2] = int(row[i + 2] * inv + rgb[2] * alpha)


def _fill_circle(canvas: list[bytearray], w: int, h: int, cx: float, cy: float, r: float, rgb: tuple[int, int, int], alpha: float = 1.0) -> None:
    x0, x1 = max(0, int(cx - r - 1)), min(w - 1, int(cx + r + 1))
    y0, y1 = max(0, int(cy - r - 1)), min(h - 1, int(cy + r + 1))
    r2 = r * r
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r2:
                _put_px(canvas, w, h, x, y, rgb, alpha)


def _draw_ring(canvas: list[bytearray], w: int, h: int, cx: float, cy: float, r: float, thick: float, rgb: tuple[int, int, int], alpha: float = 1.0, dashed: bool = False) -> None:
    x0, x1 = max(0, int(cx - r - thick - 1)), min(w - 1, int(cx + r + thick + 1))
    y0, y1 = max(0, int(cy - r - thick - 1)), min(h - 1, int(cy + r + thick + 1))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            d = math.hypot(x - cx, y - cy)
            if abs(d - r) <= thick:
                if dashed:
                    ang = math.atan2(y - cy, x - cx)
                    if int((ang + math.pi) * 9.0) % 2 == 1:
                        continue
                _put_px(canvas, w, h, x, y, rgb, alpha)


def _fill_rect(canvas: list[bytearray], w: int, h: int, x0: int, y0: int, x1: int, y1: int, rgb: tuple[int, int, int], alpha: float = 1.0) -> None:
    for y in range(max(0, y0), min(h, y1)):
        for x in range(max(0, x0), min(w, x1)):
            _put_px(canvas, w, h, x, y, rgb, alpha)


def _stroke_line(canvas: list[bytearray], w: int, h: int, x0: float, y0: float, x1: float, y1: float, rgb: tuple[int, int, int], alpha: float = 1.0) -> None:
    steps = max(1, int(max(abs(x1 - x0), abs(y1 - y0))))
    for s in range(steps + 1):
        t = s / float(steps)
        _put_px(canvas, w, h, int(round(x0 + (x1 - x0) * t)), int(round(y0 + (y1 - y0) * t)), rgb, alpha)


# Minimal 5x5 uppercase pixel font for clean schematic labels (only on sheet blueprint, NEVER inside concept art!)
FONT_5X5 = {
    "A": ("01110", "10001", "11111", "10001", "10001"),
    "B": ("11110", "10001", "11110", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "01111"),
    "D": ("11110", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "11110", "10000", "11111"),
    "F": ("11111", "10000", "11110", "10000", "10000"),
    "G": ("01111", "10000", "10111", "10001", "01111"),
    "H": ("10001", "10001", "11111", "10001", "10001"),
    "I": ("11111", "00100", "00100", "00100", "11111"),
    "K": ("10001", "10010", "11100", "10010", "10001"),
    "L": ("10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001"),
    "O": ("01110", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "11110", "10000", "10000"),
    "Q": ("01110", "10001", "10101", "10010", "01101"),
    "R": ("11110", "10001", "11110", "10010", "10001"),
    "S": ("01111", "10000", "01110", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10101", "11011", "10001"),
    "Y": ("10001", "01010", "00100", "00100", "00100"),
    "0": ("01110", "10011", "10101", "11001", "01110"),
    "1": ("00100", "01100", "00100", "00100", "01110"),
    "2": ("11110", "00001", "01110", "10000", "11111"),
    "3": ("11110", "00001", "01110", "00001", "11110"),
    "4": ("10001", "10001", "11111", "00001", "00001"),
    "6": ("01110", "10000", "11110", "10001", "01110"),
    "9": ("01110", "10001", "01111", "00001", "01110"),
    "+": ("00000", "00100", "01110", "00100", "00000"),
    "-": ("00000", "00000", "01110", "00000", "00000"),
    "/": ("00001", "00010", "00100", "01000", "10000"),
    "(": ("00010", "00100", "00100", "00100", "00010"),
    ")": ("01000", "00100", "00100", "00100", "01000"),
    ":": ("00000", "00100", "00000", "00100", "00000"),
    "<": ("00010", "00100", "01000", "00100", "00010"),
    ".": ("00000", "00000", "00000", "00000", "00100"),
    " ": ("00000", "00000", "00000", "00000", "00000"),
}


def _draw_text(canvas: list[bytearray], w: int, h: int, x: int, y: int, text: str, rgb: tuple[int, int, int], scale: int = 2) -> None:
    cx = x
    for ch in text.upper():
        glyph = FONT_5X5.get(ch, FONT_5X5[" "])
        for ry, row in enumerate(glyph):
            for rx, bit in enumerate(row):
                if bit == "1":
                    _fill_rect(canvas, w, h, cx + rx * scale, y + ry * scale, cx + (rx + 1) * scale, y + (ry + 1) * scale, rgb)
        cx += 6 * scale


def _blit_scaled(dst: list[bytearray], dw: int, dh: int, src_rows: list[bytes], sw: int, sh: int, sbpp: int, dx: int, dy: int, tw: int, th: int) -> None:
    for oy in range(th):
        y = dy + oy
        if not (0 <= y < dh):
            continue
        sy = min(sh - 1, int((oy + 0.5) * sh / th))
        srow, drow = src_rows[sy], dst[y]
        for ox in range(tw):
            x = dx + ox
            if not (0 <= x < dw):
                continue
            sx = min(sw - 1, int((ox + 0.5) * sw / tw))
            si, di = sx * sbpp, x * 3
            drow[di], drow[di + 1], drow[di + 2] = srow[si], srow[si + 1], srow[si + 2]


def build_sheet(final_dir: Path, out_path: Path) -> None:
    W, H = 1920, 680
    bg = bytearray([16, 17, 23] * W)
    canvas = [bytearray(bg) for _ in range(H)]

    pw, ph = 608, 342
    gap = 24
    margin_x = 24
    top_y = 20

    # Top row: 3 wide concept vistas side-by-side
    for idx, c in enumerate(CONCEPTS):
        px = margin_x + idx * (pw + gap)
        sw, sh, sbpp, srows = decode_png(final_dir / c["png"])
        _blit_scaled(canvas, W, H, srows, sw, sh, sbpp, px, top_y, pw, ph)
        # Subtle card border
        _stroke_line(canvas, W, H, px, top_y, px + pw - 1, top_y, (72, 76, 92))
        _stroke_line(canvas, W, H, px, top_y + ph - 1, px + pw - 1, top_y + ph - 1, (72, 76, 92))
        _stroke_line(canvas, W, H, px, top_y, px, top_y + ph - 1, (72, 76, 92))
        _stroke_line(canvas, W, H, px + pw - 1, top_y, px + pw - 1, top_y + ph - 1, (72, 76, 92))

    # Bottom row: 3 clean 4-stud grid layout schematics (each 608x258)
    bot_y = 382
    bh = 252
    col_tower = (216, 168, 92)       # warm brass/lantern
    col_limitless = (112, 198, 255)  # cold cerulean-violet
    col_shop = (196, 138, 176)       # merchant plum-brass
    col_spawn = (232, 236, 245)      # crisp spawn
    col_info = (156, 224, 178)       # explanation lectern/stele
    col_act = (168, 152, 206)        # free-roam activities

    for idx, c in enumerate(CONCEPTS):
        ox = margin_x + idx * (pw + gap)
        oy = bot_y
        _fill_rect(canvas, W, H, ox, oy, ox + pw, oy + bh, (24, 26, 35))
        _stroke_line(canvas, W, H, ox, oy, ox + pw - 1, oy, (58, 62, 76))
        _stroke_line(canvas, W, H, ox, oy + bh - 1, ox + pw - 1, oy + bh - 1, (58, 62, 76))
        _stroke_line(canvas, W, H, ox, oy, ox, oy + bh - 1, (58, 62, 76))
        _stroke_line(canvas, W, H, ox + pw - 1, oy, ox + pw - 1, oy + bh - 1, (58, 62, 76))

        _draw_text(canvas, W, H, ox + 12, oy + 10, c["title"], (230, 232, 240), scale=2)

        x0, x1, z0, z1 = c["bounds"]
        span_x, span_z = float(x1 - x0), float(z1 - z0)
        sc = min((pw - 40) / span_x, (bh - 50) / span_z)
        mx = ox + pw * 0.5
        my = oy + 36 + (bh - 48) * 0.5

        def to_px(pt: tuple[int, int, int]) -> tuple[float, float]:
            return (mx + pt[0] * sc, my + (pt[2] - 0.5 * (z0 + z1)) * sc)

        # Draw 16-stud major grid lines
        for gx in range(x0, x1 + 1, 16):
            p0, p1 = to_px((gx, 0, z0)), to_px((gx, 0, z1))
            _stroke_line(canvas, W, H, p0[0], p0[1], p1[0], p1[1], (38, 42, 54))
        for gz in range(z0, z1 + 1, 16):
            p0, p1 = to_px((x0, 0, gz)), to_px((x1, 0, gz))
            _stroke_line(canvas, W, H, p0[0], p0[1], p1[0], p1[1], (38, 42, 54))

        if c["circular"]:
            ctr = to_px((0, 0, 2))
            _draw_ring(canvas, W, H, ctr[0], ctr[1], 64 * sc, 1.2, (88, 96, 120))

        # Dashed <90-stud travel radius around spawn
        sp_px = to_px(c["anchors"]["spawn"])
        _draw_ring(canvas, W, H, sp_px[0], sp_px[1], 90 * sc, 0.9, (120, 145, 165), alpha=0.45, dashed=True)

        # Travel sightlines from spawn -> Tower gate & Limitless gate
        tg_px = to_px(c["anchors"]["tower.gate"])
        lg_px = to_px(c["anchors"]["limitless.gate"])
        _stroke_line(canvas, W, H, sp_px[0], sp_px[1], tg_px[0], tg_px[1], col_tower, alpha=0.42)
        _stroke_line(canvas, W, H, sp_px[0], sp_px[1], lg_px[0], lg_px[1], col_limitless, alpha=0.42)

        # Draw anchors
        for name, pt in c["anchors"].items():
            px, py = to_px(pt)
            if name == "spawn":
                _fill_circle(canvas, W, H, px, py, 7, col_spawn)
                _draw_text(canvas, W, H, int(px) - 24, int(py) + 10, "SPAWN", col_spawn, scale=1)
            elif name == "tower.gate":
                _fill_rect(canvas, W, H, int(px) - 18, int(py) - 6, int(px) + 18, int(py) + 6, col_tower)
                _draw_text(canvas, W, H, int(px) - 18, int(py) - 16, "TOWER", col_tower, scale=1)
            elif name == "limitless.gate":
                _fill_rect(canvas, W, H, int(px) - 18, int(py) - 6, int(px) + 18, int(py) + 6, col_limitless)
                _draw_text(canvas, W, H, int(px) - 27, int(py) - 16, "LIMITLESS", col_limitless, scale=1)
            elif name.startswith("tower.party"):
                _fill_circle(canvas, W, H, px, py, 5.2, col_tower, alpha=0.92)
                _draw_text(canvas, W, H, int(px) - 2, int(py) - 2, name[-1], (18, 16, 12), scale=1)
            elif name.startswith("limitless.party"):
                _fill_circle(canvas, W, H, px, py, 5.2, col_limitless, alpha=0.92)
                _draw_text(canvas, W, H, int(px) - 2, int(py) - 2, name[-1], (10, 18, 28), scale=1)
            elif name == "shop":
                _fill_rect(canvas, W, H, int(px) - 9, int(py) - 7, int(px) + 9, int(py) + 7, col_shop)
                _draw_text(canvas, W, H, int(px) - 12, int(py) + 10, "SHOP", col_shop, scale=1)
            elif name.startswith("portal_info_"):
                _fill_rect(canvas, W, H, int(px) - 4, int(py) - 4, int(px) + 4, int(py) + 4, col_info)
            else:
                _fill_circle(canvas, W, H, px, py, 4.5, col_act, alpha=0.9)
                short = "DUMMY" if "dummy" in name or "dummies" in name else ("BOARD" if "leader" in name else "KEEPER")
                _draw_text(canvas, W, H, int(px) - 15, int(py) + 7, short, col_act, scale=1)

    # Bottom legend strip
    ly = 650
    _draw_rect_items = [
        (24, col_tower, "TOWER / CAMPAIGN + QUEUE 1..4"),
        (430, col_limitless, "LIMITLESS RIFT + QUEUE 1..4"),
        (820, col_shop, "SHOP"),
        (930, col_info, "INFO PLAQUE"),
        (1110, col_act, "FREE ROAM ACTIVITIES"),
        (1400, (120, 145, 165), "DASHED: <90 ST TRAVEL (<6S)"),
    ]
    for lx, lcol, label in _draw_rect_items:
        _fill_rect(canvas, W, H, lx, ly + 1, lx + 12, ly + 13, lcol)
        _draw_text(canvas, W, H, lx + 18, ly + 2, label, (205, 210, 224), scale=2)

    out_path.write_bytes(encode_png(W, H, [bytes(r) for r in canvas]))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--final-dir", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    build_sheet(Path(args.final_dir), Path(args.out))
    print(f"SHEET_DONE: {args.out}")


if __name__ == "__main__":
    main()
