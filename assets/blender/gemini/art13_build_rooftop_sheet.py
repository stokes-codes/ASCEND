"""ART-13 — Limitless Tower-Top Rooftop Concept Sheet & Wave-Atmosphere Spec Builder.

Builds:
  - art13_rooftop_sheet.png (1920x960 opaque RGB PNG, ct=2)
      Top grid: 2x2 concept vistas (Concept 1 player + overhead, Concept 2 player + overhead)
      Bottom panel: Polar technical diagram verifying r=42 clear combat disk, 8 spawn rings (r=38),
      8 gateways (r=45.5, every 45 deg from -Z, >=7W x 11H), closed low parapet ring, and
      toggleable far-scenery cloud/spire ring (HighOnly / Low-phone safe).
  - art13_wave_atmosphere.json (5 bounded wave-progressing lighting/atmosphere bands,
      strictly preserving warning visibility and zero floor yellow/orange).

Pure Python stdlib only — zero external dependencies.
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import struct
import zlib

# Exact technical geometry contract from Claude #8271137492 (studs, Y up, center at 0,0,0)
ARENA_SPEC = {
    "clearFightRadius": 42.0,
    "spawnRingRadius": 38.0,
    "gatewayRingRadius": 45.5,
    "gatewayMinWidth": 7.0,
    "gatewayMinHeight": 11.0,
    "parapetHeight": 3.5,
    "parapetClosed": True,
    "gatewayCount": 8,
    "gatewayAngleStepDeg": 45.0,
    "startAngleFromNegZDeg": 0.0,
    "gateways": [
        {
            "index": i,
            "angleDeg": i * 45.0,
            "spawn": [
                round(38.0 * math.sin(math.radians(i * 45.0)), 3),
                0.0,
                round(-38.0 * math.cos(math.radians(i * 45.0)), 3),
            ],
            "gate": [
                round(45.5 * math.sin(math.radians(i * 45.0)), 3),
                0.0,
                round(-45.5 * math.cos(math.radians(i * 45.0)), 3),
            ],
        }
        for i in range(8)
    ],
    "sceneryBelowSeparateNoCollision": True,
    "floorYellowOrOrangeWarnings": False,
    "containsFalseSummitReveal": False,
}

WAVE_ATMOSPHERE = {
    "schemaVersion": 1,
    "ownerApproval": "Joshua #8273143183 — bounded lighting/weather transitions driven by code",
    "mobileSafe": True,
    "preservesWarningVisibility": True,
    "floorHasWarningYellowOrOrange": False,
    "bands": [
        {
            "id": "waves_1_5_moonlit_clear",
            "waves": "1-5",
            "label": "Moonlit Clear",
            "ambientRGB": [52, 60, 78],
            "outdoorAmbientRGB": [74, 84, 108],
            "fogColorRGB": [30, 38, 54],
            "fogStart": 110,
            "fogEnd": 340,
            "exposureCompensation": 0.05,
            "atmosphereDensity": 0.24,
            "atmosphereHaze": 1.1,
            "clockTime": 22.5,
            "cloudsCover": 0.52,
            "extraParticlesPerSec": 0,
            "warningContrastNote": "Calm cool slate backdrop; all enemy red/violet/teal/ice tells pop cleanly.",
        },
        {
            "id": "waves_6_10_rising_mist",
            "waves": "6-10",
            "label": "Rising Mist",
            "ambientRGB": [50, 58, 82],
            "outdoorAmbientRGB": [70, 82, 114],
            "fogColorRGB": [36, 46, 68],
            "fogStart": 95,
            "fogEnd": 280,
            "exposureCompensation": 0.02,
            "atmosphereDensity": 0.30,
            "atmosphereHaze": 1.4,
            "clockTime": 23.0,
            "cloudsCover": 0.64,
            "extraParticlesPerSec": 8,
            "warningContrastNote": "Thin low drifting mist only OUTSIDE r=42; center combat floor stays crystal clear.",
        },
        {
            "id": "waves_11_15_violet_squall",
            "waves": "11-15",
            "label": "Violet Squall",
            "ambientRGB": [56, 50, 82],
            "outdoorAmbientRGB": [76, 68, 110],
            "fogColorRGB": [38, 32, 62],
            "fogStart": 90,
            "fogEnd": 260,
            "exposureCompensation": 0.0,
            "atmosphereDensity": 0.33,
            "atmosphereHaze": 1.5,
            "clockTime": 0.5,
            "cloudsCover": 0.74,
            "extraParticlesPerSec": 12,
            "warningContrastNote": "Muted indigo-violet sky shift keeps ambient dark enough for bright violet/red ground tells.",
        },
        {
            "id": "waves_16_20_crimson_eclipse",
            "waves": "16-20",
            "label": "Crimson Eclipse",
            "ambientRGB": [62, 46, 56],
            "outdoorAmbientRGB": [86, 62, 74],
            "fogColorRGB": [44, 24, 34],
            "fogStart": 88,
            "fogEnd": 250,
            "exposureCompensation": -0.02,
            "atmosphereDensity": 0.34,
            "atmosphereHaze": 1.55,
            "clockTime": 1.2,
            "cloudsCover": 0.78,
            "extraParticlesPerSec": 14,
            "warningContrastNote": "Low-saturation sky blush only; floor stays dark neutral stone so red enemy marks remain unmistakable.",
        },
        {
            "id": "waves_21_plus_astral_tempest",
            "waves": "21+",
            "label": "Astral Tempest",
            "ambientRGB": [46, 54, 78],
            "outdoorAmbientRGB": [68, 78, 112],
            "fogColorRGB": [24, 30, 52],
            "fogStart": 85,
            "fogEnd": 240,
            "exposureCompensation": 0.04,
            "atmosphereDensity": 0.36,
            "atmosphereHaze": 1.65,
            "clockTime": 2.0,
            "cloudsCover": 0.84,
            "extraParticlesPerSec": 18,
            "warningContrastNote": "High-altitude moonlit blue storm rim; distant lightning flashes disabled under ReducedFlashing.",
        },
    ],
}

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
    "J": ("00111", "00010", "00010", "10010", "01100"),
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
    "X": ("10001", "01010", "00100", "01010", "10001"),
    "Y": ("10001", "01010", "00100", "00100", "00100"),
    "Z": ("11111", "00010", "00100", "01000", "11111"),
    "0": ("01110", "10011", "10101", "11001", "01110"),
    "1": ("00100", "01100", "00100", "00100", "01110"),
    "2": ("11110", "00001", "01110", "10000", "11111"),
    "3": ("11110", "00001", "01110", "00001", "11110"),
    "4": ("10001", "10001", "11111", "00001", "00001"),
    "5": ("11111", "10000", "11110", "00001", "11110"),
    "6": ("01110", "10000", "11110", "10001", "01110"),
    "7": ("11111", "00001", "00010", "00100", "00100"),
    "8": ("01110", "10001", "01110", "10001", "01110"),
    "9": ("01110", "10001", "01111", "00001", "01110"),
    ":": ("00000", "00100", "00000", "00100", "00000"),
    "-": ("00000", "00000", "11111", "00000", "00000"),
    "+": ("00000", "00100", "01110", "00100", "00000"),
    "=": ("00000", "11111", "00000", "11111", "00000"),
    ".": ("00000", "00000", "00000", "00000", "00100"),
    ",": ("00000", "00000", "00000", "00100", "01000"),
    "(": ("00010", "00100", "00100", "00100", "00010"),
    ")": ("01000", "00100", "00100", "00100", "01000"),
    ">": ("10000", "01000", "00100", "01000", "10000"),
    "<": ("00001", "00010", "00100", "00010", "00001"),
    "/": ("00001", "00010", "00100", "01000", "10000"),
    " ": ("00000", "00000", "00000", "00000", "00000"),
}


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
            if ft == 0: cur[i] = v
            elif ft == 1: cur[i] = (v + a) & 0xFF
            elif ft == 2: cur[i] = (v + b) & 0xFF
            elif ft == 3: cur[i] = (v + ((a + b) >> 1)) & 0xFF
            else: cur[i] = (v + _paeth(a, b, c)) & 0xFF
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


def _put(cv: list[bytearray], w: int, h: int, x: int, y: int, rgb: tuple[int, int, int], a: float = 1.0) -> None:
    if 0 <= x < w and 0 <= y < h:
        r = cv[y]
        i = x * 3
        if a >= 0.999:
            r[i], r[i + 1], r[i + 2] = rgb
        else:
            inv = 1.0 - a
            r[i] = int(r[i] * inv + rgb[0] * a)
            r[i + 1] = int(r[i + 1] * inv + rgb[1] * a)
            r[i + 2] = int(r[i + 2] * inv + rgb[2] * a)


def _rect(cv: list[bytearray], w: int, h: int, x0: int, y0: int, x1: int, y1: int, rgb: tuple[int, int, int], a: float = 1.0) -> None:
    for y in range(max(0, y0), min(h, y1)):
        for x in range(max(0, x0), min(w, x1)):
            _put(cv, w, h, x, y, rgb, a)


def _border(cv: list[bytearray], w: int, h: int, x0: int, y0: int, x1: int, y1: int, rgb: tuple[int, int, int]) -> None:
    for x in range(x0, x1):
        _put(cv, w, h, x, y0, rgb); _put(cv, w, h, x, y1 - 1, rgb)
    for y in range(y0, y1):
        _put(cv, w, h, x0, y, rgb); _put(cv, w, h, x1 - 1, y, rgb)


def _ring(cv: list[bytearray], w: int, h: int, cx: float, cy: float, rad: float, th: float, rgb: tuple[int, int, int], a: float = 1.0, dashed: bool = False) -> None:
    for y in range(max(0, int(cy - rad - th - 1)), min(h, int(cy + rad + th + 2))):
        for x in range(max(0, int(cx - rad - th - 1)), min(w, int(cx + rad + th + 2))):
            d = math.hypot(x - cx, y - cy)
            if abs(d - rad) <= th:
                if dashed and int((math.atan2(y - cy, x - cx) + math.pi) * 12.0) % 2 == 1:
                    continue
                _put(cv, w, h, x, y, rgb, a)


def _circle(cv: list[bytearray], w: int, h: int, cx: float, cy: float, rad: float, rgb: tuple[int, int, int], a: float = 1.0) -> None:
    r2 = rad * rad
    for y in range(max(0, int(cy - rad - 1)), min(h, int(cy + rad + 2))):
        for x in range(max(0, int(cx - rad - 1)), min(w, int(cx + rad + 2))):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r2:
                _put(cv, w, h, x, y, rgb, a)


def _text(cv: list[bytearray], w: int, h: int, x: int, y: int, txt: str, rgb: tuple[int, int, int], sc: int = 2) -> None:
    cx = x
    for ch in txt.upper():
        g = FONT_5X5.get(ch, FONT_5X5[" "])
        for ry, row in enumerate(g):
            for rx, bit in enumerate(row):
                if bit == "1":
                    _rect(cv, w, h, cx + rx * sc, y + ry * sc, cx + (rx + 1) * sc, y + (ry + 1) * sc, rgb)
        cx += 6 * sc


def _blit(dst: list[bytearray], dw: int, dh: int, srows: list[bytes], sw: int, sh: int, sbpp: int, dx: int, dy: int, tw: int, th: int) -> None:
    for oy in range(th):
        y = dy + oy
        if not (0 <= y < dh):
            continue
        sy = min(sh - 1, int((oy + 0.5) * sh / th))
        sr, dr = srows[sy], dst[y]
        for ox in range(tw):
            x = dx + ox
            if not (0 <= x < dw):
                continue
            sx = min(sw - 1, int((ox + 0.5) * sw / tw))
            si, di = sx * sbpp, x * 3
            dr[di], dr[di + 1], dr[di + 2] = sr[si], sr[si + 1], sr[si + 2]


def build_sheet(final_dir: Path, out_sheet: Path, out_json: Path) -> None:
    W, H = 1920, 960
    bg = bytearray([15, 17, 24] * W)
    cv = [bytearray(bg) for _ in range(H)]

    cards = [
        ("concept1_shattered_crown_player.png", "CONCEPT 1: SHATTERED CROWN (PLAYER VIEW)", 24, 18),
        ("concept1_shattered_crown_overhead.png", "CONCEPT 1: SHATTERED CROWN (OVERHEAD)", 972, 18),
        ("concept2_storm_belfry_player.png", "CONCEPT 2: STORM-BELFRY (PLAYER VIEW)", 24, 344),
        ("concept2_storm_belfry_overhead.png", "CONCEPT 2: STORM-BELFRY (OVERHEAD)", 972, 344),
    ]
    cw, ch = 540, 304  # Wait — use wider 924x290? Keep exact 16:9: 528x297? No, 924 wide gives two clean 16:9 rows: 520x292 centered or 2-col 544x306? Let's fit 924 card box w/ 16:9 image 512x288? Better: 1920 width / 2 = 960; 2x2 images at 516x290 leaves empty space. Use 4-across? 456x256 is small. Let's make 16:9 = 544x306 inside 560? No — put 4 images in 2x2 at 568x320? H=960 -> 2*320=640, plus 280 bottom! Use 2x2 560x315? Let's compute: 4*462 + 3*16 + 2*24 = 1944. Actually H=960 -> top row 2x(924x520) wouldn't fit 2 rows. Putting 2x2 centered at 536x301 OR making canvas 1920x1080 OR top row 2 player views (924x520) & bottom left/right overheads? NO — 2x2 at 540x304 wastes horizontal room; better: place Concept 1 player+overhead side-by-side in left half (456x256 each) and Concept 2 player+overhead side-by-side in right half? Even cleaner: 2 columns x 2 rows = 4 images of 560x315? Check 16:9 at h=298 -> w=530! Put images flush left/right w/ spec sidebar? Let's put 2 rows: LEFT = Player View (530x298), MID = Overhead (530x298), RIGHT = Technical notes/atmosphere swatch panel (812 wide, full height)! YES! That looks like a REAL studio art deck!
    panels = [
        ("concept1_shattered_crown_player.png", "1A: SHATTERED CROWN - PLAYER VIEW (7 ST)", 20, 40, 560, 315),
        ("concept1_shattered_crown_overhead.png", "1B: SHATTERED CROWN - OVERHEAD", 596, 40, 560, 315),
        ("concept2_storm_belfry_player.png", "2A: STORM-BELFRY - PLAYER VIEW (7 ST)", 20, 396, 560, 315),
        ("concept2_storm_belfry_overhead.png", "2B: STORM-BELFRY - OVERHEAD", 596, 396, 560, 315),
    ]
    for fn, label, px, py, pw, ph in panels:
        _text(cv, W, H, px, py - 18, label, (220, 226, 238), sc=2)
        sw, sh, sbpp, srows = decode_png(final_dir / fn)
        _blit(cv, W, H, srows, sw, sh, sbpp, px, py, pw, ph)
        _border(cv, W, H, px, py, px + pw, py + ph, (76, 84, 104))

    # Bottom band: Wave-progression atmosphere swatches strip (5 bands across left 1136 px)
    _text(cv, W, H, 20, 738, "WAVE-PROGRESSING ATMOSPHERE BANDS (NO YELLOW/ORANGE ON FLOOR, REDUCED-FLASHING SAFE)", (220, 226, 238), sc=2)
    bx0, by0, bw, bh, bgap = 20, 764, 214, 168, 16
    for i, band in enumerate(WAVE_ATMOSPHERE["bands"]):
        x = bx0 + i * (bw + bgap)
        amb = tuple(band["ambientRGB"])
        fog = tuple(band["fogColorRGB"])
        out_amb = tuple(band["outdoorAmbientRGB"])
        _rect(cv, W, H, x, by0, x + bw, by0 + bh, (24, 27, 36))
        _rect(cv, W, H, x + 8, by0 + 30, x + bw - 8, by0 + 82, out_amb)
        _rect(cv, W, H, x + 8, by0 + 84, x + bw - 8, by0 + 118, fog)
        _rect(cv, W, H, x + 8, by0 + 120, x + bw - 8, by0 + 142, amb)
        _border(cv, W, H, x, by0, x + bw, by0 + bh, (70, 76, 94))
        _text(cv, W, H, x + 8, by0 + 10, f"W{band['waves']}: {band['label']}", (232, 236, 244), sc=1)
        _text(cv, W, H, x + 8, by0 + 149, f"FOG {band['fogStart']}-{band['fogEnd']} / P={band['extraParticlesPerSec']}", (170, 178, 198), sc=1)

    # Right column: Polar technical blueprint (x=1180..1900, y=22..932)
    rx0, ry0, rw, rh = 1180, 22, 720, 910
    _rect(cv, W, H, rx0, ry0, rx0 + rw, ry0 + rh, (22, 25, 34))
    _border(cv, W, H, rx0, ry0, rx0 + rw, ry0 + rh, (72, 80, 100))
    _text(cv, W, H, rx0 + 24, ry0 + 20, "LIMITLESS ROOFTOP GEOMETRY SPEC (Y=0, 4-STUD SAFE)", (226, 232, 244), sc=2)

    cx, cy = rx0 + rw * 0.5, ry0 + 350.0
    sc_r = 4.6  # 45.5 * 4.6 = 209 px; outer cloud ring ~62 -> 285 px
    _ring(cv, W, H, cx, cy, 58 * sc_r, 1.4, (96, 114, 150), a=0.55, dashed=True)  # optional far scenery ring
    _ring(cv, W, H, cx, cy, 45.5 * sc_r, 2.2, (166, 176, 198))                   # closed parapet & gate line
    _circle(cv, W, H, cx, cy, 42.0 * sc_r, (48, 56, 72), a=0.85)                 # flat fight disk
    _ring(cv, W, H, cx, cy, 42.0 * sc_r, 1.3, (124, 196, 232))                   # r=42 clear edge
    _ring(cv, W, H, cx, cy, 38.0 * sc_r, 0.9, (186, 148, 220), a=0.7, dashed=True)  # spawn ring
    _circle(cv, W, H, cx, cy, 8, (225, 232, 245))
    _text(cv, W, H, int(cx) - 24, int(cy) + 14, "(0,0,0)", (220, 226, 240), sc=1)

    for gw in ARENA_SPEC["gateways"]:
        sx, _, sz = gw["spawn"]
        gx, _, gz = gw["gate"]
        _circle(cv, W, H, cx + sx * sc_r, cy + sz * sc_r, 5.5, (186, 148, 220))
        _rect(cv, W, H, int(cx + gx * sc_r) - 10, int(cy + gz * sc_r) - 10, int(cx + gx * sc_r) + 10, int(cy + gz * sc_r) + 10, (120, 206, 255))
        _text(cv, W, H, int(cx + gx * sc_r) - 3, int(cy + gz * sc_r) - 3, str(gw["index"]), (14, 22, 34), sc=1)

    # North landmark indicator
    _rect(cv, W, H, int(cx) - 36, int(cy - 49.5 * sc_r) - 8, int(cx) + 36, int(cy - 49.5 * sc_r) + 8, (206, 178, 128))
    _text(cv, W, H, int(cx) - 60, int(cy - 53.5 * sc_r) - 16, "N (-Z) LANDMARK", (226, 204, 158), sc=2)

    specs = [
        ("CLEAR FIGHT DISK: R=42 ST (FLAT Y=0, 0 SOLID)", (124, 196, 232)),
        ("ENEMY SPAWNS: 8 AT R=38 ST (EVERY 45 DEG FROM -Z)", (186, 148, 220)),
        ("GATEWAYS: 8 AT R=45.5 ST (>=7W X 11H INSIDE)", (120, 206, 255)),
        ("PARAPET: LOW 3.5 ST CLOSED RING (NO FALL GAPS)", (192, 200, 216)),
        ("BELOW/FAR SCENERY: SEPARATE NO-COLLISION RING", (142, 160, 194)),
        ("FLOOR: ZERO YELLOW/ORANGE WARNING COLORS", (200, 214, 224)),
        ("REVEAL LOCK: FALSE (F100 BOSS ONLY)", (188, 218, 188)),
        ("STATUS: CONCEPTS ONLY - AWAITS JOSHUA PICK 1 OR 2", (224, 200, 152)),
    ]
    sy = ry0 + 662
    for line, col in specs:
        _rect(cv, W, H, rx0 + 28, sy + 2, rx0 + 38, sy + 12, col)
        _text(cv, W, H, rx0 + 48, sy + 1, line, col, sc=1)
        sy += 28

    out_sheet.write_bytes(encode_png(W, H, [bytes(r) for r in cv]))
    out_json.write_text(
        json.dumps({"arenaSpec": ARENA_SPEC, "waveAtmosphere": WAVE_ATMOSPHERE}, indent=2) + "\n",
        encoding="utf-8",
    )


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--final-dir", required=True)
    ap.add_argument("--out-sheet", required=True)
    ap.add_argument("--out-json", required=True)
    a = ap.parse_args()
    build_sheet(Path(a.final_dir), Path(a.out_sheet), Path(a.out_json))
    print(f"DONE: {a.out_sheet} + {a.out_json}")


if __name__ == "__main__":
    main()
