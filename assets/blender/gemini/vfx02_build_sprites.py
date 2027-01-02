"""VFX-02 — Custom Dark-Fantasy Particle Sprite Pack (12x 256x256 RGBA ct=6).

Replaces Roblox stock rbxasset://textures/particles/*.dds across CombatEffects.luau,
SkillEffects.luau, FarewellStage.luau, and EndingStage.luau with crisp white-body
feathered-alpha sprites tinted by ParticleEmitter.Color at runtime.

Pure Python stdlib only — deterministic procedural SDF/noise generation.
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import struct
import zlib

SZ = 256


def _clamp01(x: float) -> float: return 0.0 if x <= 0.0 else (1.0 if x >= 1.0 else x)
def _u8(x: float) -> int: return max(0, min(255, int(round(x * 255.0))))


def _hash2(ix: int, iy: int, seed: int) -> float:
    n = (ix * 374761393 + iy * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def _vnoise(x: float, y: float, seed: int) -> float:
    ix, iy = int(math.floor(x)), int(math.floor(y))
    fx, fy = x - ix, y - iy
    sx, sy = fx * fx * (3.0 - 2.0 * fx), fy * fy * (3.0 - 2.0 * fy)
    a, b = _hash2(ix, iy, seed), _hash2(ix + 1, iy, seed)
    c, d = _hash2(ix, iy + 1, seed), _hash2(ix + 1, iy + 1, seed)
    return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy


def _fbm(x: float, y: float, seed: int) -> float:
    return 0.55 * _vnoise(x, y, seed) + 0.30 * _vnoise(x * 2.0, y * 2.0, seed + 19) + 0.15 * _vnoise(x * 4.0, y * 4.0, seed + 41)


def _encode_png(w: int, h: int, color_type: int, rows: list[bytes]) -> bytes:
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (
        b"\x89PNG\r\n\x1a\n"
        + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, color_type, 0, 0, 0))
        + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6))
        + ch(b"IEND", b"")
    )


def _make_sprite(alpha_fn) -> tuple[bytes, list[list[float]]]:
    """Generate 256x256 RGBA (ct=6) white-body sprite with strict alpha=0 on outer 4px border."""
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
                edge_fade = _clamp01((0.94 - max(abs(nx), abs(ny))) / 0.10)
                a = _clamp01(alpha_fn(nx, ny, r) * edge_fade)
            ar[x] = a
            i = x * 4
            # Pure white/light-neutral RGB (248..255) so Roblox ParticleEmitter.Color tints cleanly
            v = 248 + int(7.0 * a)
            row[i], row[i + 1], row[i + 2], row[i + 3] = v, v, v, _u8(a)
        rows.append(bytes(row))
        amat.append(ar)
    return _encode_png(SZ, SZ, 6, rows), amat


def _a_hit_starburst(x: float, y: float, r: float) -> float:
    ang = math.atan2(y, x)
    rays = max(0.0, math.cos(ang * 4.0)) ** 6 * math.exp(-r * 2.9)
    diag = max(0.0, math.cos((ang + math.pi * 0.25) * 4.0)) ** 10 * math.exp(-r * 4.2)
    core = math.exp(-r * r * 18.0)
    return core + rays * 0.92 + diag * 0.65


def _a_parry_ring(x: float, y: float, r: float) -> float:
    ang = math.atan2(y, x)
    ring = math.exp(-((r - 0.62) / 0.085) ** 2)
    notch = 0.72 + 0.28 * math.cos(ang * 4.0)
    inner = math.exp(-((r - 0.42) / 0.04) ** 2) * 0.42
    spark = max(0.0, math.cos(ang * 8.0)) ** 10 * math.exp(-((r - 0.72) / 0.14) ** 2) * 0.55
    return ring * notch + inner + spark


def _a_dodge_streak(x: float, y: float, r: float) -> float:
    # Sleek tapered crescent dash streak
    taper = math.exp(-(y / 0.20) ** 2)
    env = math.exp(-((x - 0.05) / 0.52) ** 2)
    tail = math.exp(-((y - 0.06 * math.sin(x * 3.0)) / 0.08) ** 2) * math.exp(-((x + 0.15) / 0.48) ** 2)
    return taper * env * 0.78 + tail * 0.65


def _a_flame_ember(x: float, y: float, r: float) -> float:
    n = _fbm(x * 3.2 + 5.0, y * 3.2 + 2.0, 11)
    elong = math.hypot(x * 1.45, (y + 0.10) * 0.92)
    return math.exp(-elong * elong * 11.0) * (0.75 + 0.45 * n)


def _a_flame_plume(x: float, y: float, r: float) -> float:
    n = _fbm(x * 2.8 + 1.0, y * 3.6 + 8.0, 23)
    w_scale = 1.0 + 0.55 * _clamp01(-y)
    d = math.hypot(x * 1.35 * w_scale, (y + 0.08) * 1.05)
    shape = _clamp01(1.0 - (d / (0.62 + 0.30 * n)))
    return (shape ** 1.3) * (0.65 + 0.45 * n)


def _a_flame_scorch_ring(x: float, y: float, r: float) -> float:
    n = _fbm(x * 4.5 + 3.0, y * 4.5 + 7.0, 37)
    ring = math.exp(-((r - 0.60 + 0.10 * (n - 0.5)) / 0.13) ** 2)
    return ring * (0.55 + 0.55 * n)


def _a_lightning_arc(x: float, y: float, r: float) -> float:
    # Jagged diagonal branching bolt
    disp = 0.16 * math.sin(x * 11.0) + 0.08 * math.sin(x * 27.0)
    d_main = abs(y - (x * 0.25 + disp))
    main = math.exp(-(d_main / 0.048) ** 2) * _clamp01(1.0 - abs(x) / 0.88)
    halo = math.exp(-(d_main / 0.16) ** 2) * _clamp01(1.0 - abs(x) / 0.88) * 0.42
    # Secondary fork
    d_fork = abs((y - 0.18 * (x - 0.05) - 0.07 * math.sin(x * 22.0)) - 0.24 * max(0.0, x + 0.1))
    fork = math.exp(-(d_fork / 0.032) ** 2) * (1.0 if -0.15 < x < 0.72 else 0.0) * 0.82
    return main + halo + fork


def _a_lightning_spark(x: float, y: float, r: float) -> float:
    ang = math.atan2(y, x)
    spikes = max(0.0, math.cos(ang * 2.0)) ** 14 * math.exp(-r * 2.4)
    cross = max(0.0, math.cos((ang + math.pi * 0.5) * 2.0)) ** 16 * math.exp(-r * 3.1)
    core = math.exp(-r * r * 26.0)
    return core + spikes * 0.95 + cross * 0.75


def _a_lightning_corona(x: float, y: float, r: float) -> float:
    ang = math.atan2(y, x)
    n = _fbm(math.cos(ang) * 2.5 + 3.0, math.sin(ang) * 2.5 + 3.0, 53)
    ring = math.exp(-((r - 0.56 - 0.09 * (n - 0.5)) / 0.075) ** 2)
    arcs = max(0.0, math.cos(ang * 6.0 + n * 3.0)) ** 8 * math.exp(-((r - 0.64) / 0.15) ** 2)
    return ring * 0.85 + arcs * 0.82


def _a_frost_crystal(x: float, y: float, r: float) -> float:
    # 6-point sharp ice snowflake / diamond shard
    ang = math.atan2(y, x)
    arm = max(0.0, math.cos(ang * 3.0)) ** 12
    sub = max(0.0, math.cos((ang + math.pi / 6.0) * 3.0)) ** 16 * 0.55
    hex_core = math.exp(-r * r * 14.0)
    blades = (arm * math.exp(-r * 2.3) + sub * math.exp(-r * 3.3)) * _clamp01(1.0 - r / 0.90)
    return hex_core + blades * 0.92


def _a_frost_mist(x: float, y: float, r: float) -> float:
    n = _fbm(x * 2.6 + 9.0, y * 2.6 + 4.0, 71)
    cloud = math.exp(-r * r * 3.8) * (0.64 + 0.66 * n)
    return cloud * 1.12


def _a_dawn_mote(x: float, y: float, r: float) -> float:
    ang = math.atan2(y, x)
    core = math.exp(-r * r * 20.0)
    halo = math.exp(-r * r * 5.2) * 0.52
    twinkle = max(0.0, math.cos(ang * 2.0)) ** 18 * math.exp(-r * 3.0) * 0.72
    return core + halo + twinkle


SPRITE_SPECS = [
    ("vfx_hit_starburst.png", "HIT STARBURST", "#EAE8FF", "CombatEffects.luau", _a_hit_starburst, "Basic/crit hit flash"),
    ("vfx_parry_ring.png", "PARRY RING", "#8ED8FF", "CombatEffects.luau", _a_parry_ring, "Successful parry burst"),
    ("vfx_dodge_streak.png", "DODGE STREAK", "#B0A6FF", "CombatEffects.luau", _a_dodge_streak, "Dodge dash afterimage"),
    ("vfx_flame_ember.png", "FLAME EMBER", "#FF7838", "SkillEffects.luau", _a_flame_ember, "Rising ember spark"),
    ("vfx_flame_plume.png", "FLAME PLUME", "#E85A3A", "SkillEffects.luau", _a_flame_plume, "Fire burst plume"),
    ("vfx_flame_scorch_ring.png", "FLAME SCORCH RING", "#FF682E", "SkillEffects.luau", _a_flame_scorch_ring, "Ground scorch wave"),
    ("vfx_lightning_arc.png", "LIGHTNING ARC", "#78CEFF", "SkillEffects.luau", _a_lightning_arc, "Branching bolt arc"),
    ("vfx_lightning_spark.png", "LIGHTNING SPARK", "#A8E6FF", "SkillEffects.luau", _a_lightning_spark, "Electrical hit spark"),
    ("vfx_lightning_corona.png", "LIGHTNING CORONA", "#88B4FF", "SkillEffects.luau", _a_lightning_corona, "Charged aura ring"),
    ("vfx_frost_crystal.png", "FROST CRYSTAL", "#B8ECFF", "SkillEffects.luau", _a_frost_crystal, "Ice shard & shatter"),
    ("vfx_frost_mist.png", "FROST MIST", "#A8D4EA", "SkillEffects.luau", _a_frost_mist, "Cold swirling mist"),
    ("vfx_dawn_mote.png", "DAWN MOTE", "#FFD9A6", "EndingStage.luau", _a_dawn_mote, "Replaces sparkles_main.dds"),
]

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
    "_": ("00000", "00000", "00000", "00000", "11111"), ".": ("00000", "00000", "00000", "00000", "00100"),
    "(": ("00010", "00100", "00100", "00100", "00010"), ")": ("01000", "00100", "00100", "00100", "01000"),
    ",": ("00000", "00000", "00000", "00100", "01000"), "=": ("00000", "11111", "00000", "11111", "00000"),
    "&": ("01100", "10010", "01100", "10010", "01101"),
    "/": ("00001", "00010", "00100", "01000", "10000"), "|": ("00100", "00100", "00100", "00100", "00100"),
    " ": ("00000", "00000", "00000", "00000", "00000"),
}


def _hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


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


def build_all(out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    sp_dir = out_dir / "sprites"; sp_dir.mkdir(exist_ok=True)

    W, H = 1536, 1152
    cv = [bytearray([15, 17, 24] * W) for _ in range(H)]
    _text(cv, W, H, 28, 20, "VFX-02: CUSTOM PARTICLE SPRITE PACK (12X 256X256 RGBA WHITE-BODY, RUNTIME TINTABLE)", (228, 232, 244), sc=2)

    cw, ch, gap = 360, 340, 16
    manifest_sprites = []
    for idx, (fn, title, tint_hex, target, fn_alpha, note) in enumerate(SPRITE_SPECS):
        png_bytes, amat = _make_sprite(fn_alpha)
        (sp_dir / fn).write_bytes(png_bytes)
        tint = _hex_rgb(tint_hex)

        x0 = 24 + (idx % 4) * (cw + gap)
        y0 = 56 + (idx // 4) * (ch + gap)
        _rect(cv, W, H, x0, y0, x0 + cw, y0 + ch, (22, 25, 35))
        _border(cv, W, H, x0, y0, x0 + cw, y0 + ch, (72, 80, 102))

        # Left half: raw white sprite over dark checker; Right half: runtime-tinted preview on dark background
        sw = 160
        for oy in range(sw):
            sy = min(SZ - 1, int((oy + 0.5) * SZ / sw))
            for ox in range(sw):
                sx = min(SZ - 1, int((ox + 0.5) * SZ / sw))
                a = amat[sy][sx]
                # Raw checker backdrop
                bg_c = 42 if ((ox // 12 + oy // 12) % 2 == 0) else 28
                rl = int(bg_c * (1.0 - a) + 252 * a)
                dr = cv[y0 + 34 + oy]
                i1 = (x0 + 14 + ox) * 3
                dr[i1], dr[i1 + 1], dr[i1 + 2] = rl, rl, rl
                # Tinted preview over deep dark slate
                i2 = (x0 + 186 + ox) * 3
                dr[i2] = int(16 * (1.0 - a) + tint[0] * a)
                dr[i2 + 1] = int(18 * (1.0 - a) + tint[1] * a)
                dr[i2 + 2] = int(26 * (1.0 - a) + tint[2] * a)

        _text(cv, W, H, x0 + 14, y0 + 14, title, (234, 238, 246), sc=2)
        _text(cv, W, H, x0 + 14, y0 + 206, "RAW ALPHA        TINTED PREVIEW", (148, 160, 184), sc=1)
        _text(cv, W, H, x0 + 14, y0 + 230, fn, (194, 204, 224), sc=1)
        _text(cv, W, H, x0 + 14, y0 + 248, f"TARGET: {target}", (160, 174, 198), sc=1)
        _text(cv, W, H, x0 + 14, y0 + 266, note, (140, 152, 176), sc=1)
        _text(cv, W, H, x0 + 14, y0 + 292, "256X256 RGBA | BORDER A=0 | CT=6", (120, 196, 172), sc=1)

        manifest_sprites.append({
            "file": f"sprites/{fn}",
            "size": [256, 256],
            "colorType": 6,
            "previewTintHex": tint_hex,
            "targetScript": target,
            "purpose": note,
            "reducedFlashingNote": "Scale Rate down 50% and clamp LightEmission <= 0.5 when ReducedFlashing is enabled.",
        })

    (out_dir / "vfx02_sprite_contact_sheet.png").write_bytes(_encode_png(W, H, 2, [bytes(r) for r in cv]))
    manifest = {"pack": "VFX-02", "count": len(manifest_sprites), "sprites": manifest_sprites, "containsFalseSummitReveal": False}
    (out_dir / "vfx02_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", default="/tmp/ascend-test/vfx02")
    a = ap.parse_args()
    build_all(Path(a.out_dir))
    print(f"VFX02_DONE: {a.out_dir}")


if __name__ == "__main__":
    main()
