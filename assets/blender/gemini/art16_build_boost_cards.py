"""ART-16 — Single-Floor / Single-Wave Passive Boost Card Pack & UI Mockup Builder.

Builds:
  - frames/boon_card_frame.png (384x512 RGBA ct=6, gothic slate-obsidian card frame w/ alpha=0 4px margin)
  - icons/boon_*.png (12x 256x256 RGBA ct=6 white-body heraldic emblems w/ alpha=0 4px margin)
  - art16_boost_cards_sheet.png (1920x1080 RGB ct=2: 3-card choice mockup + 6x2 emblem catalog)
  - art16_boost_cards_manifest.json (12 provisional boosts, strict NextFloorOrWaveOnly duration)

Pure Python stdlib only — zero external dependencies.
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import struct
import zlib

SZ = 256
FW, FH = 384, 512


def _clamp01(x: float) -> float: return 0.0 if x <= 0.0 else (1.0 if x >= 1.0 else x)
def _u8(x: float) -> int: return max(0, min(255, int(round(x * 255.0))))
def _hex(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _encode_png(w: int, h: int, color_type: int, rows: list[bytes]) -> bytes:
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (
        b"\x89PNG\r\n\x1a\n"
        + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, color_type, 0, 0, 0))
        + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6))
        + ch(b"IEND", b"")
    )


def _sd_seg(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
    vx, vy = bx - ax, by - ay
    wx, wy = px - ax, py - ay
    d = vx * vx + vy * vy
    t = 0.0 if d < 1e-9 else _clamp01((wx * vx + wy * vy) / d)
    return math.hypot(px - (ax + vx * t), py - (ay + vy * t))


def _sd_box(px: float, py: float, bx: float, by: float, r: float = 0.0) -> float:
    qx, qy = abs(px) - bx + r, abs(py) - by + r
    return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r


def _fill(d: float, feather: float = 0.025) -> float:
    return _clamp01((feather - d) / feather)


def _ring(d: float, w: float, feather: float = 0.018) -> float:
    return _fill(abs(d) - w, feather)


def _make_icon(fn) -> tuple[bytes, list[list[float]]]:
    rows: list[bytes] = []
    amat: list[list[float]] = []
    for y in range(SZ):
        row = bytearray(SZ * 4)
        ar = [0.0] * SZ
        ny = (y / float(SZ - 1)) * 2.0 - 1.0
        for x in range(SZ):
            if x < 4 or x >= SZ - 4 or y < 4 or y >= SZ - 4:
                a = 0.0
            else:
                nx = (x / float(SZ - 1)) * 2.0 - 1.0
                r = math.hypot(nx, ny)
                edge = _clamp01((0.94 - max(abs(nx), abs(ny))) / 0.06)
                a = _clamp01(fn(nx, ny, r) * edge)
            ar[x] = a
            i = x * 4
            v = 244 + int(11.0 * a)
            row[i], row[i + 1], row[i + 2], row[i + 3] = v, v, v, _u8(a)
        rows.append(bytes(row))
        amat.append(ar)
    return _encode_png(SZ, SZ, 6, rows), amat


def _i_passive_healing(x: float, y: float, r: float) -> float:
    # Gothic vitality cross + subtle circular halo pulse
    bar_v = _fill(_sd_box(x, y + 0.02, 0.14, 0.48, 0.05))
    bar_h = _fill(_sd_box(x, y + 0.02, 0.46, 0.14, 0.05))
    halo = _ring(r - 0.68, 0.032)
    diamond = _fill((abs(x) + abs(y + 0.02)) * 0.72 - 0.24) * 0.45
    return max(bar_v, bar_h, halo * 0.78, diamond)


def _i_vampiric_edge(x: float, y: float, r: float) -> float:
    # Curved crescent blade + vitality droplet
    c1 = math.hypot(x + 0.06, y) - 0.56
    c2 = math.hypot(x - 0.20, y + 0.06) - 0.48
    cres = _fill(max(c1, -c2), 0.028)
    drop = _fill(math.hypot(x * 1.35 - 0.34, y - 0.08 * (1.0 - max(0.0, -y))) - 0.18 + max(0.0, -y - 0.02) * 0.45)
    return max(cres, drop)


def _i_iron_aegis(x: float, y: float, r: float) -> float:
    # Faceted gothic heater shield
    ax = abs(x)
    top = -y - 0.62
    side = ax - (0.52 - 0.28 * max(0.0, y + 0.12) ** 1.3)
    bot = y - 0.68 + ax * 0.92
    d_sh = max(top, side, bot)
    outer = _fill(d_sh, 0.028)
    inner = _fill(d_sh + 0.12, 0.022)
    cross_v = _fill(_sd_box(x, y + 0.02, 0.065, 0.46, 0.015))
    cross_h = _fill(_sd_box(x, y + 0.14, 0.34, 0.065, 0.015))
    return max(_ring(d_sh + 0.02, 0.055), inner * 0.38, max(cross_v, cross_h) * outer)


def _i_parry_fortress(x: float, y: float, r: float) -> float:
    # Crossed twin blades over lower chevron
    b1 = _fill(_sd_seg(x, y, -0.50, 0.42, 0.50, -0.52) - 0.055)
    b2 = _fill(_sd_seg(x, y, 0.50, 0.42, -0.50, -0.52) - 0.055)
    g1 = _fill(_sd_seg(x, y, -0.44, 0.18, -0.18, 0.42) - 0.045)
    g2 = _fill(_sd_seg(x, y, 0.44, 0.18, 0.18, 0.42) - 0.045)
    chev = _fill(min(_sd_seg(x, y, -0.44, 0.46, 0.0, 0.70), _sd_seg(x, y, 0.44, 0.46, 0.0, 0.70)) - 0.05)
    return max(b1, b2, g1, g2, chev)


def _i_blade_fury(x: float, y: float, r: float) -> float:
    # Sharp vertical broadsword + impact burst
    blade = _fill(max(abs(x) - (0.11 - 0.08 * _clamp01((-y - 0.15) / 0.55)), abs(y + 0.12) - 0.58))
    guard = _fill(_sd_box(x, y - 0.28, 0.34, 0.055, 0.02))
    hilt = _fill(_sd_box(x, y - 0.50, 0.055, 0.20, 0.02))
    ang = math.atan2(y + 0.20, x)
    burst = max(0.0, math.cos(ang * 4.0)) ** 8 * math.exp(-math.hypot(x, y + 0.20) * 3.2) * 0.85
    return max(blade, guard, hilt, burst)


def _i_heavy_cleave(x: float, y: float, r: float) -> float:
    # Wide sweeping arc + impact wedge
    arc = _ring(math.hypot(x + 0.08, y - 0.10) - 0.58, 0.085) * _clamp01((0.35 - x - y * 0.4) / 0.25)
    wedge = _fill(min(_sd_seg(x, y, -0.10, -0.10, 0.58, 0.44), _sd_seg(x, y, -0.10, -0.10, 0.44, 0.62)) - 0.05)
    dot = _fill(math.hypot(x - 0.18, y - 0.18) - 0.15)
    return max(arc, wedge * 0.9, dot)


def _i_swift_step(x: float, y: float, r: float) -> float:
    # Triple swept dash chevrons pointing right
    a = 0.0
    for ox, sc in ((-0.36, 0.72), (0.0, 0.95), (0.34, 0.78)):
        cx = x - ox
        d = min(_sd_seg(cx, y, -0.18 * sc, -0.44 * sc, 0.20 * sc, 0.0), _sd_seg(cx, y, -0.18 * sc, 0.44 * sc, 0.20 * sc, 0.0))
        a = max(a, _fill(d - 0.068))
    return a


def _i_arcane_flow(x: float, y: float, r: float) -> float:
    # Radiant orb / chalice with rising concentric arcs
    orb = _fill(math.hypot(x, y - 0.10) - 0.24)
    cup = _fill(min(_sd_seg(x, y, -0.40, -0.02, -0.22, 0.48), _sd_seg(x, y, 0.40, -0.02, 0.22, 0.48), _sd_seg(x, y, -0.22, 0.48, 0.22, 0.48)) - 0.05)
    base = _fill(_sd_box(x, y - 0.62, 0.30, 0.055, 0.02))
    ring1 = _ring(math.hypot(x, y + 0.16) - 0.46, 0.032) * _clamp01((-y - 0.08) / 0.18)
    return max(orb, cup, base, ring1)


def _i_skill_haste(x: float, y: float, r: float) -> float:
    # Gothic hourglass inside swift ring
    ax = abs(x)
    top_cap = _fill(_sd_box(x, y + 0.56, 0.38, 0.055, 0.02))
    bot_cap = _fill(_sd_box(x, y - 0.56, 0.38, 0.055, 0.02))
    d_tri1 = max(ax - abs(y) * 0.65 - 0.02, abs(y + 0.28) - 0.26)
    d_tri2 = max(ax - abs(y) * 0.65 - 0.02, abs(y - 0.28) - 0.26)
    glass = max(_fill(d_tri1) * 0.9, _fill(d_tri2) * 0.9)
    ring = _ring(r - 0.72, 0.032) * _clamp01((abs(x) - 0.18) / 0.20)
    return max(top_cap, bot_cap, glass, ring)


def _i_ember_surge(x: float, y: float, r: float) -> float:
    # Rising triad flame crest
    def flame(cx: float, cy: float, w: float, h: float) -> float:
        t = _clamp01((cy - y) / h)
        ww = w * (1.0 - t) ** 0.75 * (0.65 + 0.55 * math.sin(t * math.pi))
        return _fill(abs(x - cx) - ww) * (1.0 if cy - h <= y <= cy + 0.08 else 0.0)
    return max(flame(0.0, 0.56, 0.32, 1.18), flame(-0.32, 0.56, 0.22, 0.78) * 0.85, flame(0.32, 0.56, 0.22, 0.78) * 0.85)


def _i_second_wind(x: float, y: float, r: float) -> float:
    # Heart core flanked by twin swept wings
    ax = abs(x)
    heart = _fill(min(math.hypot(ax - 0.13, y + 0.04) - 0.16, max(ax * 0.9 + y * 0.7 - 0.22, -y - 0.02)))
    w1 = _fill(_sd_seg(ax, y, 0.22, 0.04, 0.68, -0.34) - 0.055)
    w2 = _fill(_sd_seg(ax, y, 0.24, 0.20, 0.64, -0.10) - 0.048)
    w3 = _fill(_sd_seg(ax, y, 0.22, 0.36, 0.54, 0.14) - 0.042)
    return max(heart, w1, w2, w3)


def _i_keen_focus(x: float, y: float, r: float) -> float:
    # Slit diamond eye + 4-point center star
    eye = _ring(max(abs(y) + 0.42 * x * x - 0.32, abs(x) - 0.72), 0.04)
    iris = _ring(r - 0.26, 0.038)
    star = max(_fill(_sd_box(x, y, 0.04, 0.28, 0.01)), _fill(_sd_box(x, y, 0.28, 0.04, 0.01)))
    return max(eye, iris, star)


BOOSTS = [
    ("boon_passive_healing", "HEARTH REGEN", "Sustain", "#3AC89B", _i_passive_healing, "+4 HP / 2S ON NEXT FLOOR"),
    ("boon_vampiric_edge", "SIPHON BLADE", "Sustain", "#E04A7A", _i_vampiric_edge, "+3 HP PER MELEE HIT"),
    ("boon_iron_aegis", "IRON WARD", "Defense", "#6EA8E8", _i_iron_aegis, "-20% DAMAGE TAKEN"),
    ("boon_parry_fortress", "RIPOSTE CREST", "Defense", "#78CEFF", _i_parry_fortress, "+40% PARRY STAGGER"),
    ("boon_blade_fury", "KEEN STEEL", "Offense", "#E85A3A", _i_blade_fury, "+18% SWORD DAMAGE"),
    ("boon_heavy_cleave", "CRUSHING BLOW", "Offense", "#E85A3A", _i_heavy_cleave, "+30% HEAVY ATTACK DMG"),
    ("boon_swift_step", "WINDSTEP", "Mobility", "#5AD6C4", _i_swift_step, "+18% DODGE DISTANCE"),
    ("boon_arcane_flow", "MANA SPRING", "Arcane", "#A45BFF", _i_arcane_flow, "+35% MANA REGEN"),
    ("boon_skill_haste", "QUICKENED SIGIL", "Arcane", "#8C7BFF", _i_skill_haste, "-25% SKILL COOLDOWN"),
    ("boon_ember_surge", "CINDER SURGE", "Element", "#FF7838", _i_ember_surge, "+25% ELEMENTAL DMG"),
    ("boon_second_wind", "LAST BREATH", "Sustain", "#48D6A4", _i_second_wind, "1X SURVIVE AT 25% HP"),
    ("boon_keen_focus", "TOWER'S EYE", "Arcane", "#B8D4FF", _i_keen_focus, "+20% CRIT CHANCE"),
]


def _make_card_frame() -> tuple[bytes, list[tuple[int, int, int, int]]]:
    """384x512 RGBA (ct=6) gothic slate-obsidian card frame with alpha=0 outer 4px margin."""
    buf: list[bytes] = []
    # Also keep packed pixel list for compositing into mockup
    flat: list[tuple[int, int, int, int]] = []
    for y in range(FH):
        row = bytearray(FW * 4)
        for x in range(FW):
            if x < 4 or x >= FW - 4 or y < 4 or y >= FH - 4:
                r, g, b, a = 0, 0, 0, 0
            else:
                nx = (x - FW * 0.5) / (FW * 0.5)
                ny = (y - FH * 0.5) / (FH * 0.5)
                d = _sd_box(nx, ny, 0.94, 0.95, 0.08)
                body = _fill(d, 0.015)
                trim = _ring(d + 0.03, 0.018, 0.008)
                inner_trim = _ring(d + 0.09, 0.008, 0.006)
                # Medallion socket ring near upper center
                med = _ring(math.hypot(nx, ny + 0.24) - 0.36, 0.016, 0.008)
                # Horizontal divider line
                div = _fill(max(abs(ny - 0.28) - 0.006, abs(nx) - 0.72), 0.006)
                # Gothic corner filigree brackets
                corner = _ring(math.hypot(abs(nx) - 0.81, abs(ny) - 0.85) - 0.048, 0.012, 0.008)
                if body <= 0.01:
                    r, g, b, a = 0, 0, 0, 0
                else:
                    # Cool obsidian slate body gradient + pale silver-slate trim
                    base = 22 + int(14.0 * (1.0 - max(0.0, ny + 0.4) * 0.7))
                    hi = max(trim * 0.85, inner_trim * 0.35, med * 0.78, div * 0.62, corner * 0.72)
                    r = min(255, int(base + (202 - base) * hi))
                    g = min(255, int((base + 3) + (210 - (base + 3)) * hi))
                    b = min(255, int((base + 12) + (226 - (base + 12)) * hi))
                    a = _u8(body)
            i = x * 4
            row[i], row[i + 1], row[i + 2], row[i + 3] = r, g, b, a
            flat.append((r, g, b, a))
        buf.append(bytes(row))
    return _encode_png(FW, FH, 6, buf), flat


FONT_5X5 = {
    "A": ("01110", "10001", "11111", "10001", "10001"), "B": ("11110", "10001", "11110", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "01111"), "D": ("11110", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "11110", "10000", "11111"), "F": ("11111", "10000", "11110", "10000", "10000"),
    "G": ("01111", "10000", "10111", "10001", "01111"), "H": ("10001", "10001", "11111", "10001", "10001"),
    "I": ("11111", "00100", "00100", "00100", "11111"), "J": ("00111", "00010", "00010", "10010", "01100"),
    "K": ("10001", "10010", "11100", "10010", "10001"), "L": ("10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10001", "10001"), "N": ("10001", "11001", "10101", "10011", "10001"),
    "O": ("01110", "10001", "10001", "10001", "01110"), "P": ("11110", "10001", "11110", "10000", "10000"),
    "Q": ("01110", "10001", "10101", "10010", "01101"), "R": ("11110", "10001", "11110", "10010", "10001"),
    "S": ("01111", "10000", "01110", "00001", "11110"), "T": ("11111", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "01110"), "V": ("10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10101", "11011", "10001"), "X": ("10001", "01010", "00100", "01010", "10001"),
    "Y": ("10001", "01010", "00100", "00100", "00100"), "Z": ("11111", "00010", "00100", "01000", "11111"),
    "0": ("01110", "10011", "10101", "11001", "01110"), "1": ("00100", "01100", "00100", "00100", "01110"),
    "2": ("11110", "00001", "01110", "10000", "11111"), "3": ("11110", "00001", "01110", "00001", "11110"),
    "4": ("10001", "10001", "11111", "00001", "00001"), "5": ("11111", "10000", "11110", "00001", "11110"),
    "6": ("01110", "10000", "11110", "10001", "01110"), "7": ("11111", "00001", "00010", "00100", "00100"),
    "8": ("01110", "10001", "01110", "10001", "01110"), "9": ("01110", "10001", "01111", "00001", "01110"),
    ":": ("00000", "00100", "00000", "00100", "00000"), "-": ("00000", "00000", "11111", "00000", "00000"),
    "+": ("00000", "00100", "01110", "00100", "00000"), "_": ("00000", "00000", "00000", "00000", "11111"),
    "%": ("11001", "11010", "00100", "01011", "10011"), "'": ("00100", "00100", "00000", "00000", "00000"),
    ",": ("00000", "00000", "00000", "00100", "01000"), ".": ("00000", "00000", "00000", "00000", "00100"),
    "/": ("00001", "00010", "00100", "01000", "10000"), "|": ("00100", "00100", "00100", "00100", "00100"),
    "[": ("01110", "01000", "01000", "01000", "01110"), "]": ("01110", "00010", "00010", "00010", "01110"),
    "(": ("00010", "00100", "00100", "00100", "00010"), ")": ("01000", "00100", "00100", "00100", "01000"),
    "&": ("01100", "10010", "01100", "10010", "01101"), "=": ("00000", "11111", "00000", "11111", "00000"),
    " ": ("00000", "00000", "00000", "00000", "00000"),
}


def _rect(cv, w, h, x0, y0, x1, y1, rgb):
    for y in range(max(0, y0), min(h, y1)):
        r = cv[y]
        for x in range(max(0, x0), min(w, x1)):
            i = x * 3; r[i], r[i + 1], r[i + 2] = rgb


def _border(cv, w, h, x0, y0, x1, y1, rgb):
    _rect(cv, w, h, x0, y0, x1, y0 + 1, rgb); _rect(cv, w, h, x0, y1 - 1, x1, y1, rgb)
    _rect(cv, w, h, x0, y0, x0 + 1, y1, rgb); _rect(cv, w, h, x1 - 1, y0, x1, y1, rgb)


def _text(cv, w, h, x, y, txt, rgb, sc=1):
    cx = x
    for ch in txt.upper():
        for ry, row in enumerate(FONT_5X5.get(ch, FONT_5X5[" "])):
            for rx, bit in enumerate(row):
                if bit == "1": _rect(cv, w, h, cx + rx * sc, y + ry * sc, cx + (rx + 1) * sc, y + (ry + 1) * sc, rgb)
        cx += 6 * sc


def _text_cx(cv, w, h, cx, y, txt, rgb, sc=1):
    tw = len(txt) * 6 * sc - sc
    _text(cv, w, h, int(cx - tw * 0.5), y, txt, rgb, sc)


def _blend_icon(cv, w, h, amat, tint, dx, dy, sz):
    for oy in range(sz):
        y = dy + oy
        if not (0 <= y < h): continue
        sy = min(SZ - 1, int((oy + 0.5) * SZ / sz))
        dr = cv[y]
        for ox in range(sz):
            x = dx + ox
            if not (0 <= x < w): continue
            sx = min(SZ - 1, int((ox + 0.5) * SZ / sz))
            a = amat[sy][sx]
            if a <= 0.004: continue
            i = x * 3
            dr[i] = int(dr[i] * (1.0 - a) + tint[0] * a)
            dr[i + 1] = int(dr[i + 1] * (1.0 - a) + tint[1] * a)
            dr[i + 2] = int(dr[i + 2] * (1.0 - a) + tint[2] * a)


def build_all(out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    fr_dir = out_dir / "frames"; fr_dir.mkdir(exist_ok=True)
    ic_dir = out_dir / "icons"; ic_dir.mkdir(exist_ok=True)

    frame_bytes, frame_px = _make_card_frame()
    (fr_dir / "boon_card_frame.png").write_bytes(frame_bytes)

    icon_amats: dict[str, list[list[float]]] = {}
    manifest_boosts = []
    for bid, title, cat, tint_hex, fn, desc in BOOSTS:
        png_bytes, amat = _make_icon(fn)
        (ic_dir / f"{bid}.png").write_bytes(png_bytes)
        icon_amats[bid] = amat
        manifest_boosts.append({
            "id": bid,
            "title": title,
            "category": cat,
            "tintHex": tint_hex,
            "icon": f"icons/{bid}.png",
            "duration": "NextFloorOrWaveOnly",
            "provisionalEffect": desc,
        })

    # Compose 1920x1080 sheet: Top = live 3-Card Choice UI mockup; Bottom = 6x2 catalog of all 12 emblems
    W, H = 1920, 1080
    cv = [bytearray([13, 15, 22] * W) for _ in range(H)]
    _text(cv, W, H, 28, 16, "ART-16: SINGLE-FLOOR / WAVE PASSIVE BOOST CARDS (CHOOSE 1 OF 3 - NEXT FLOOR OR WAVE ONLY)", (230, 234, 246), sc=2)

    # Top mockup arena band
    _rect(cv, W, H, 28, 48, W - 28, 594, (19, 22, 32))
    _border(cv, W, H, 28, 48, W - 28, 594, (64, 72, 92))
    _text_cx(cv, W, H, W * 0.5, 68, "CHOOSE 1 OF 3 RANDOMIZED BOOSTS", (236, 240, 250), sc=2)
    _text_cx(cv, W, H, W * 0.5, 90, "ACTIVE FOR THE NEXT FLOOR OR LIMITLESS WAVE ONLY  |  [1] [2] [3]  /  TAP  /  D-PAD", (156, 170, 198), sc=1)

    sample_ids = ("boon_passive_healing", "boon_iron_aegis", "boon_skill_haste")
    boost_by_id = {b[0]: b for b in BOOSTS}
    card_w, card_h = 330, 440
    start_x = (W - (3 * card_w + 2 * 64)) // 2
    card_y = 122
    for idx, bid in enumerate(sample_ids):
        _bid, title, cat, tint_hex, _fn, desc = boost_by_id[bid]
        tint = _hex(tint_hex)
        cx0 = start_x + idx * (card_w + 64)
        # Subtle category rim glow behind card
        _border(cv, W, H, cx0 - 3, card_y - 3, cx0 + card_w + 3, card_y + card_h + 3, tint)
        _border(cv, W, H, cx0 - 1, card_y - 1, cx0 + card_w + 1, card_y + card_h + 1, tint)
        # Blit RGBA card frame scaled cleanly to 330x440
        for oy in range(card_h):
            sy = min(FH - 1, int((oy + 0.5) * FH / card_h))
            dr = cv[card_y + oy]
            for ox in range(card_w):
                sx = min(FW - 1, int((ox + 0.5) * FW / card_w))
                pr, pg, pb, pa = frame_px[sy * FW + sx]
                if pa == 0: continue
                af = pa / 255.0
                i = (cx0 + ox) * 3
                dr[i] = int(dr[i] * (1.0 - af) + pr * af)
                dr[i + 1] = int(dr[i + 1] * (1.0 - af) + pg * af)
                dr[i + 2] = int(dr[i + 2] * (1.0 - af) + pb * af)

        # Emblem inside upper socket
        _blend_icon(cv, W, H, icon_amats[bid], tint, cx0 + (card_w - 154) // 2, card_y + 92, 154)
        _text_cx(cv, W, H, cx0 + card_w * 0.5, card_y + 44, f"[{idx + 1}]  {cat.upper()}", tint, sc=2)
        _text_cx(cv, W, H, cx0 + card_w * 0.5, card_y + 296, title, (238, 242, 250), sc=2)
        _text_cx(cv, W, H, cx0 + card_w * 0.5, card_y + 332, desc, (194, 204, 224), sc=1)
        _rect(cv, W, H, cx0 + 48, card_y + 372, cx0 + card_w - 48, card_y + 402, (32, 37, 52))
        _border(cv, W, H, cx0 + 48, card_y + 372, cx0 + card_w - 48, card_y + 402, tint)
        _text_cx(cv, W, H, cx0 + card_w * 0.5, card_y + 383, "NEXT FLOOR / WAVE ONLY", tint, sc=1)

    # Bottom 6x2 catalog of all 12 boost emblems
    _text(cv, W, H, 28, 616, "12 CUSTOM 256X256 RGBA BOOST EMBLEMS (WHITE-BODY, STRICT ALPHA=0 BORDER, RUNTIME TINTABLE)", (222, 228, 240), sc=2)
    tw, th, gap_x, gap_y = 294, 200, 20, 18
    for idx, (bid, title, cat, tint_hex, _fn, _desc) in enumerate(BOOSTS):
        tint = _hex(tint_hex)
        tx = 28 + (idx % 6) * (tw + gap_x)
        ty = 648 + (idx // 6) * (th + gap_y)
        _rect(cv, W, H, tx, ty, tx + tw, ty + th, (22, 25, 36))
        _border(cv, W, H, tx, ty, tx + tw, ty + th, (68, 76, 98))
        _blend_icon(cv, W, H, icon_amats[bid], tint, tx + (tw - 116) // 2, ty + 16, 116)
        _text_cx(cv, W, H, tx + tw * 0.5, ty + 144, title, (234, 238, 246), sc=2)
        _text_cx(cv, W, H, tx + tw * 0.5, ty + 168, f"{cat.upper()} | {bid}", (152, 166, 192), sc=1)

    (out_dir / "art16_boost_cards_sheet.png").write_bytes(_encode_png(W, H, 2, [bytes(r) for r in cv]))
    manifest = {
        "pack": "ART-16",
        "count": len(manifest_boosts),
        "frame": "frames/boon_card_frame.png",
        "boosts": manifest_boosts,
        "containsFalseSummitReveal": False,
    }
    (out_dir / "art16_boost_cards_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", default="/tmp/ascend-test/art16")
    a = ap.parse_args()
    build_all(Path(a.out_dir))
    print(f"ART16_DONE: {a.out_dir}")


if __name__ == "__main__":
    main()
