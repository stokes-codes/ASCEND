#!/usr/bin/env python3
"""Build ART-12 lobby C (Cliffside Bastion) GLBs, collisions, textures, and layout.

Game axes: +Y up, north = -Z, 1 unit = 1 stud. Anchors match concept C and
src/shared/Bastion.luau on feature/floor-mix. Do not move those anchors here.

Usage:
  python3 assets/blender/lobby_c/build_lobby_c.py --mode blockout
  python3 assets/blender/lobby_c/build_lobby_c.py --mode finished
"""

from __future__ import annotations

import argparse
import json
import math
import struct
import zlib
from pathlib import Path
from typing import Any

from glb_io import (
    Mesh,
    add_banner,
    add_box,
    add_cylinder,
    add_disc,
    add_oriented_box,
    add_ring_slice,
    add_rock,
    add_rotated_box,
    add_taper,
    write_glb,
)

HERE = Path(__file__).resolve().parent

# Concept C / Bastion.luau anchors. North is -Z.
ANCHORS = {
    "spawn": (0.0, 0.0, 36.0),
    "tower.gate": (-40.0, 0.0, -28.0),
    "limitless.gate": (40.0, 0.0, -28.0),
    "tower.party1": (-52.0, 0.0, -8.0),
    "tower.party2": (-44.0, 0.0, -12.0),
    "tower.party3": (-36.0, 0.0, -12.0),
    "tower.party4": (-28.0, 0.0, -8.0),
    "limitless.party1": (28.0, 0.0, -8.0),
    "limitless.party2": (36.0, 0.0, -12.0),
    "limitless.party3": (44.0, 0.0, -12.0),
    "limitless.party4": (52.0, 0.0, -8.0),
    "portal_info_tower": (-24.0, 0.0, -4.0),
    "portal_info_limitless": (24.0, 0.0, -4.0),
    "shop": (-52.0, 0.0, 24.0),
    "training_dummies": (48.0, 0.0, 24.0),
    "leaderboard_plaza": (-12.0, 0.0, 8.0),
    "keeper_overlook": (12.0, 0.0, 8.0),
}

# Placement of assets whose origin is not a named gameplay anchor.
PLACEMENTS = {
    "terrace_floor": (0.0, 0.0, 0.0),
    "terrace_parapet": (0.0, 0.0, 0.0),
    "tower_gatehouse": ANCHORS["tower.gate"],
    "limitless_observatory": ANCHORS["limitless.gate"],
    "tower_bay_1": ANCHORS["tower.party1"],
    "tower_bay_2": ANCHORS["tower.party2"],
    "tower_bay_3": ANCHORS["tower.party3"],
    "tower_bay_4": ANCHORS["tower.party4"],
    "limitless_bay_1": ANCHORS["limitless.party1"],
    "limitless_bay_2": ANCHORS["limitless.party2"],
    "limitless_bay_3": ANCHORS["limitless.party3"],
    "limitless_bay_4": ANCHORS["limitless.party4"],
    "info_lectern": ANCHORS["portal_info_tower"],
    "info_stele": ANCHORS["portal_info_limitless"],
    "shop_stall": ANCHORS["shop"],
    "dummy_ring": ANCHORS["training_dummies"],
    "training_dummy_a": (44.0, 0.0, 24.0),
    "training_dummy_b": (52.0, 0.0, 24.0),
    "knight_statue_a": (-20.0, 0.0, 8.0),
    "knight_statue_b": (-12.0, 0.0, 8.0),
    "knight_statue_c": (-4.0, 0.0, 8.0),
    "bell_arch": ANCHORS["keeper_overlook"],
    "vista_tower": (0.0, 0.0, -92.0),
    "campaign_portal": ANCHORS["tower.gate"],
    "limitless_portal": ANCHORS["limitless.gate"],
    "campaign_label": ANCHORS["tower.gate"],
    "limitless_label": ANCHORS["limitless.gate"],
}

FLOOR_W, FLOOR_D, FLOOR_T = 144.0, 100.0, 2.0
WALL_T, WALL_H, GUARD_H = 2.0, 3.5, 16.0
DOOR_W, DOOR_H = 10.0, 14.0
BAY_R, BAY_H = 3.5, 0.12
RING_H = 0.12

ASSET_IDS = [
    "terrace_floor",
    "terrace_parapet",
    "tower_gatehouse",
    "limitless_observatory",
    "tower_bay_1",
    "tower_bay_2",
    "tower_bay_3",
    "tower_bay_4",
    "limitless_bay_1",
    "limitless_bay_2",
    "limitless_bay_3",
    "limitless_bay_4",
    "info_lectern",
    "info_stele",
    "shop_stall",
    "dummy_ring",
    "training_dummy",
    "knight_statue_a",
    "knight_statue_b",
    "knight_statue_c",
    "bell_arch",
    "vista_tower",
    "campaign_portal",
    "limitless_portal",
    "campaign_label",
    "limitless_label",
]


def _mesh(name: str, material: str) -> Mesh:
    return Mesh(name, material)


def _png(path: Path, size: int, pixel_fn, rgba: bool = False) -> bytes:
    raw = bytearray()
    for y in range(size):
        raw.append(0)
        for x in range(size):
            pix = pixel_fn(x, y, size)
            raw.extend(pix if rgba else pix[:3])

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 6 if rgba else 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)
    return png


def _hash(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1274126177) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return (n & 0xFFFFFF) / 16777215.0


def _clamp(v: int) -> int:
    return max(0, min(255, v))


def _maps_from_color(color_fn, size: int, seed: int, mortar: bool) -> tuple:
    """Build a height field from the color function, then normal and roughness maps."""
    height = [[0.0] * size for _ in range(size)]
    for y in range(size):
        for x in range(size):
            r, g, b = color_fn(x, y, size)[:3]
            height[y][x] = (0.3 * r + 0.5 * g + 0.2 * b) / 255.0

    def normal_pix(x, y, _size):
        xl = height[y][(x - 1) % size]
        xr = height[y][(x + 1) % size]
        yu = height[(y - 1) % size][x]
        yd = height[(y + 1) % size][x]
        dx = (xl - xr) * 2.4
        dy = (yu - yd) * 2.4
        dz = 1.0
        ln = math.sqrt(dx * dx + dy * dy + dz * dz) or 1.0
        return (
            _clamp(int((dx / ln * 0.5 + 0.5) * 255)),
            _clamp(int((dy / ln * 0.5 + 0.5) * 255)),
            _clamp(int((dz / ln * 0.5 + 0.5) * 255)),
        )

    def rough_pix(x, y, _size):
        h = height[y][x]
        n = _hash(x, y, seed)
        # Crevices stay rough; worn faces polish slightly. G = roughness, B = metal.
        rough = 0.78 + (1.0 - h) * 0.18 + n * 0.04
        if mortar and (x % 32 < 2 or y % 28 < 2):
            rough = min(0.98, rough + 0.08)
        g = _clamp(int(rough * 255))
        metal = 8 if not mortar else 4
        return (0, g, metal)

    return normal_pix, rough_pix


def generate_textures(tex_dir: Path) -> dict[str, bytes]:
    tex_dir.mkdir(parents=True, exist_ok=True)

    def stone(base, var, seed, mortar=False, moss=False, soot=False):
        def pix(x, y, size):
            n = _hash(x, y, seed)
            m = _hash(x // 8, y // 8, seed + 9)
            t = 0.55 * n + 0.45 * m
            r = int(base[0] + (t - 0.5) * var)
            g = int(base[1] + (t - 0.5) * var)
            b = int(base[2] + (t - 0.5) * var)
            # Worn block faces: lighter near the middle of each course, darker at joints.
            if mortar:
                bx, by = x % 32, y % 28
                edge = min(bx, 31 - bx, by, 27 - by)
                if edge < 2:
                    r, g, b = r - 22, g - 20, b - 18
                elif edge < 4:
                    r, g, b = r - 8, g - 7, b - 6
                else:
                    wear = 6 if edge > 10 and n > 0.62 else 0
                    r, g, b = r + wear, g + wear - 1, b + wear - 2
            if moss and y > size * 0.62 and _hash(x // 6, y // 6, seed + 3) > 0.55:
                r, g, b = r - 10, g + 4, b - 12
            if soot and y < size * 0.28 and _hash(x // 5, y // 5, seed + 5) > 0.48:
                r, g, b = r - 14, g - 13, b - 12
            return (_clamp(r), _clamp(g), _clamp(b))

        return pix

    def cloth(base, seed):
        def pix(x, y, size):
            wave = 0.5 + 0.5 * math.sin((x + y) * 0.18)
            n = _hash(x, y, seed)
            t = 0.65 * wave + 0.35 * n
            return tuple(max(0, min(255, int(c * (0.75 + 0.35 * t)))) for c in base)

        return pix

    def wood(seed):
        def pix(x, y, size):
            grain = 0.5 + 0.5 * math.sin(y * 0.35 + _hash(x // 4, 0, seed) * 6.0)
            n = _hash(x, y, seed)
            t = 0.7 * grain + 0.3 * n
            return (int(62 + 40 * t), int(42 + 24 * t), int(28 + 14 * t))

        return pix

    def iron(seed):
        def pix(x, y, size):
            n = _hash(x, y, seed)
            v = int(48 + 28 * n)
            return (v, v + 2, v + 6)

        return pix

    def floor_pix(x, y, size):
        wx = (x / size) * 144.0 - 72.0
        wz = (y / size) * 100.0 - 50.0
        # Large uneven paving slabs. Cell size and splits vary so the floor is not a grid.
        cell = 18.0
        warp_x = wx + 1.1 * math.sin(wz * 0.07) + 0.6 * math.sin(wx * 0.05)
        warp_z = wz + 0.9 * math.sin(wx * 0.06) + 0.5 * math.cos(wz * 0.04)
        gx = int(math.floor((warp_x + 72.0) / cell))
        gz = int(math.floor((warp_z + 50.0) / cell))
        split = 0.34 + 0.34 * _hash(gx, gz, 3)
        local_x = ((warp_x + 72.0) / cell) - gx
        local_z = ((warp_z + 50.0) / cell) - gz
        cut = 0.36 + 0.28 * _hash(gx, gz, 5)
        sx = gx * 2 + (1 if local_x > split else 0)
        sz = gz * 2 + (1 if local_z > cut else 0)
        n = _hash(x, y, 11)
        slab = 74 + int(16 * _hash(sx, sz, 19)) + int(8 * n)
        edge_x = min(local_x, abs(local_x - split), 1.0 - local_x)
        edge_z = min(local_z, abs(local_z - cut), 1.0 - local_z)
        if edge_x < 0.028 or edge_z < 0.03:
            slab -= 22
        elif edge_x < 0.06 or edge_z < 0.06:
            slab -= 8
        elif n > 0.7:
            slab += 5
        wear = 0.0
        for px, pz in ((0.0, 36.0), (-40.0, -28.0), (40.0, -28.0), (-52.0, 24.0)):
            wear = max(wear, max(0.0, 1.0 - math.hypot(wx - px, wz - pz) / 12.0) * 0.28)
        slab = int(slab * (1.0 - 0.1 * wear) + 72 * wear)
        moss = 0
        if _hash(gx, gz, 27) > 0.72 and edge_x < 0.12:
            moss = 1
        return (
            _clamp(slab - (6 if moss else 0)),
            _clamp(slab - 2 + (3 if moss else 0)),
            _clamp(slab + 4 - (8 if moss else 0)),
        )

    def rock_pix(x, y, size):
        n = _hash(x, y, 71)
        m = _hash(x // 6, y // 6, 73)
        crack = 16 if (x + y * 3) % 47 < 2 or (x * 2 - y) % 61 < 2 else 0
        v = int(108 + 18 * n + 10 * m) - crack
        moss = 6 if y > size * 0.55 and m > 0.6 else 0
        return (_clamp(v - moss), _clamp(v - 1 + moss // 2), _clamp(v + 8 - moss))

    def mist_pix(x, y, size):
        nx = (x / size) * 2.0 - 1.0
        ny = (y / size) * 2.0 - 1.0
        fall = max(0.0, 1.0 - (nx * nx * 0.7 + ny * ny * 1.15))
        n = _hash(x, y, 91)
        v = int(186 + 28 * n)
        alpha = int(max(0.0, min(1.0, fall * (0.55 + 0.3 * n))) * 190)
        return (_clamp(v - 10), _clamp(v - 4), _clamp(v + 12), alpha)

    def portal_pix(campaign: bool, deep: bool = False):
        def pix(x, y, size):
            u = (x + 0.5) / size
            v = (y + 0.5) / size
            nx = u * 2.0 - 1.0
            ny = v * 2.0 - 1.0
            # Fill the whole sheet. A circular mask left the swirl cut off at the opening.
            edge = min(u, 1.0 - u, v, 1.0 - v)
            r = math.hypot(nx * 0.9, ny)
            ang = math.atan2(ny, nx)
            arm = 0.5 + 0.5 * math.sin(ang * 3.0 + r * (11.0 if deep else 15.0))
            filament = arm ** (2.4 if deep else 3.0)
            cross = 0.5 + 0.5 * math.sin(ang * 5.0 - r * 8.0 + (0.8 if deep else 0.0))
            n = _hash(x, y, 131 if campaign else 137)
            rim = math.exp(-((edge - 0.04) ** 2) / 0.0007)
            well = min(1.0, max(0.0, r / 0.62))
            spark = 1.0 if n > 0.984 and edge > 0.05 else 0.0
            glow = min(1.0, 0.04 + well * (0.78 * filament + 0.2 * cross) + rim * 0.95 + spark * 0.4)
            # Faint destination in the deep layer only.
            sight = 0.0
            if deep:
                if campaign:
                    tower = abs(nx) < 0.07 and -0.22 < ny < 0.28
                    roof = abs(nx) < (0.28 - ny) * 0.35 and 0.2 < ny < 0.4
                    sight = 0.55 if tower or roof else 0.0
                else:
                    arena = abs(r - 0.22) < 0.025
                    sight = 0.42 if arena else (0.2 if r < 0.08 else 0.0)
            glow = min(1.0, glow + sight * 0.35)
            fade = 1.0 if edge > 0.015 else max(0.0, edge / 0.015)
            alpha = int(max(0.0, min(1.0, ((0.82 if not deep else 0.64) + 0.16 * glow) * fade)) * 255)
            if campaign:
                return (
                    _clamp(int(22 + 150 * glow + 36 * sight)),
                    _clamp(int(4 + 48 * glow + 18 * sight)),
                    _clamp(int(48 + 190 * glow + 28 * sight)),
                    alpha,
                )
            # Limitless: dark crimson void, deep-red spiral arms, radial event-horizon rim.
            # A square rim swept across the opening when the preview rotated the UVs.
            void = max(0.0, 1.0 - r / 0.42)
            arm_glow = min(1.0, (0.02 + 0.9 * filament + 0.12 * cross) * (0.08 + 0.92 * well))
            arm_glow *= 1.0 - 0.55 * void
            horizon = math.exp(-((r - 0.78) ** 2) / 0.010)
            arm_glow = min(1.0, arm_glow + 0.82 * horizon)
            red = 6 + 176 * arm_glow
            green = 2 + 10 * arm_glow
            blue = 1 + 4 * arm_glow
            red *= 1.0 - 0.98 * void
            green *= 1.0 - 0.98 * void
            blue *= 1.0 - 0.96 * void
            alpha = int(max(0.0, min(1.0, (1.0 if not deep else 0.92) * fade)) * 255)
            return (_clamp(int(red)), _clamp(int(green)), _clamp(int(blue)), alpha)

        return pix

    FONT = {
        "A": ("01110", "10001", "10001", "11111", "10001", "10001", "10001"),
        "C": ("01111", "10000", "10000", "10000", "10000", "10000", "01111"),
        "E": ("11111", "10000", "10000", "11110", "10000", "10000", "11111"),
        "G": ("01111", "10000", "10000", "10111", "10001", "10001", "01110"),
        "I": ("11111", "00100", "00100", "00100", "00100", "00100", "11111"),
        "L": ("10000", "10000", "10000", "10000", "10000", "10000", "11111"),
        "M": ("10001", "11011", "10101", "10101", "10001", "10001", "10001"),
        "N": ("10001", "11001", "10101", "10011", "10001", "10001", "10001"),
        "P": ("11110", "10001", "10001", "11110", "10000", "10000", "10000"),
        "S": ("01111", "10000", "10000", "01110", "00001", "00001", "11110"),
        "T": ("11111", "00100", "00100", "00100", "00100", "00100", "00100"),
    }

    def label_pix(text: str, warm: bool):
        # The sign face is wide and short. Stretch glyphs in V so they read after the face squash.
        face_aspect = 8.5 / 1.72
        margin_x = 16
        gap_cells = 1
        cols = len(text) * 5 + (len(text) - 1) * gap_cells
        scale_x = (256 - 2 * margin_x) / cols
        scale_y = scale_x * face_aspect
        glyph_w = 5 * scale_x
        glyph_h = 7 * scale_y
        gap = gap_cells * scale_x
        total_w = len(text) * glyph_w + (len(text) - 1) * gap
        x0 = (256 - total_w) / 2
        y0 = (256 - glyph_h) / 2

        def pix(x, y, size):
            n = _hash(x, y, 111 if warm else 113)
            if warm:
                # Campaign sign: dark metal plate, lavender glyphs.
                base = (34 + int(6 * n), 24 + int(5 * n), 52 + int(8 * n))
                ink = (226, 206, 255)
            else:
                # Limitless sign: dark iron plate, hot crimson glyphs.
                base = (42 + int(6 * n), 16 + int(4 * n), 16 + int(4 * n))
                ink = (255, 176, 132)
            if x < 10 or y < 10 or x > size - 11 or y > size - 11:
                return tuple(max(0, c - 18) for c in base)
            lx = x - x0
            ly = y - y0
            if 0 <= ly < glyph_h and 0 <= lx < total_w:
                gi = int(lx // (glyph_w + gap))
                gx = lx % (glyph_w + gap)
                if gi < len(text) and gx < glyph_w:
                    row = FONT[text[gi]][min(6, int(ly // scale_y))]
                    if row[min(4, int(gx // scale_x))] == "1":
                        return ink
            return base

        return pix

    def banner_pix(base, seed):
        def pix(x, y, size):
            n = _hash(x, y, seed)
            edge = 18 if x < 10 or x > size - 11 or y < 8 else 0
            stripe = 16 if abs(x - size * 0.5) < 10 else 0
            return tuple(max(0, min(255, int(c * (0.72 + 0.28 * n)) - edge + stripe)) for c in base)

        return pix

    wall_fn = stone((86, 82, 94), 28, 23, mortar=True, moss=True, soot=True)
    obs_fn = stone((84, 80, 94), 18, 53, mortar=True, moss=True, soot=False)
    specs = {
        "lobby_c_floor.png": (512, floor_pix, False),
        "lobby_c_wall.png": (512, wall_fn, False),
        "lobby_c_trim.png": (256, stone((128, 112, 88), 18, 41, mortar=False), False),
        "lobby_c_iron.png": (256, iron(7), False),
        "lobby_c_wood.png": (256, wood(19), False),
        "lobby_c_cloth.png": (256, cloth((92, 48, 78), 29), False),
        "lobby_c_obsidian.png": (256, obs_fn, False),
        "lobby_c_rock.png": (512, rock_pix, False),
        "lobby_c_mist.png": (256, mist_pix, True),
        "lobby_c_banner_warm.png": (256, banner_pix((128, 72, 36), 81), False),
        "lobby_c_banner_cold.png": (256, banner_pix((62, 58, 118), 83), False),
        "lobby_c_banner_campaign.png": (256, banner_pix((78, 42, 128), 85), False),
        "lobby_c_banner_limitless.png": (256, banner_pix((128, 32, 36), 87), False),
        "lobby_c_portal_warm.png": (256, portal_pix(True), True),
        "lobby_c_portal_cold.png": (256, portal_pix(False), True),
        "lobby_c_portal_campaign_deep.png": (256, portal_pix(True, True), True),
        "lobby_c_portal_limitless_deep.png": (256, portal_pix(False, True), True),
        "lobby_c_label_campaign.png": (256, label_pix("CAMPAIGN", True), False),
        "lobby_c_label_limitless.png": (256, label_pix("LIMITLESS", False), False),
    }
    out = {}
    for name, (size, fn, rgba) in specs.items():
        out[name] = _png(tex_dir / name, size, fn, rgba=rgba)
    # Normal and roughness maps give the big stone masses crevice and wear breakup.
    for src, size, fn, mortar, seed in (
        ("wall", 512, wall_fn, True, 23),
        ("floor", 512, floor_pix, False, 11),
        ("obsidian", 256, obs_fn, True, 53),
        ("rock", 512, rock_pix, False, 71),
        ("trim", 256, stone((128, 112, 88), 18, 41, mortar=False), False, 41),
    ):
        n_fn, r_fn = _maps_from_color(fn, size, seed, mortar)
        out[f"lobby_c_{src}_n.png"] = _png(tex_dir / f"lobby_c_{src}_n.png", size, n_fn)
        out[f"lobby_c_{src}_r.png"] = _png(tex_dir / f"lobby_c_{src}_r.png", size, r_fn)
    return out


def materials_for(mode: str) -> dict[str, dict[str, Any]]:
    if mode == "blockout":
        gray = {"baseColorFactor": [0.45, 0.45, 0.47, 1], "metallicFactor": 0.0, "roughnessFactor": 0.9}
        dark = {"baseColorFactor": [0.28, 0.28, 0.30, 1], "metallicFactor": 0.0, "roughnessFactor": 0.9}
        glow_w = {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.4,
            "emissiveFactor": [0.95, 0.62, 0.28],
        }
        glow_c = {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.4,
            "emissiveFactor": [0.55, 0.72, 1.0],
        }
        return {
            "BlockGray": gray,
            "BlockDark": dark,
            "GlowWarm": glow_w,
            "GlowCold": glow_c,
            "PortalWarm": {
                "baseColorFactor": [1, 1, 1, 1],
                "metallicFactor": 0.0,
                "roughnessFactor": 0.35,
                "emissiveFactor": [0.85, 0.42, 0.16],
            },
            "PortalCold": {
                "baseColorFactor": [1, 1, 1, 1],
                "metallicFactor": 0.0,
                "roughnessFactor": 0.35,
                "emissiveFactor": [0.42, 0.36, 0.82],
            },
        }
    return {
        "FloorStone": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 1.0,
            "texture": "lobby_c_floor.png",
            "normalTexture": "lobby_c_floor_n.png",
            "roughnessTexture": "lobby_c_floor_r.png",
            "normalScale": 0.85,
        },
        "WallStone": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 1.0,
            "texture": "lobby_c_wall.png",
            "normalTexture": "lobby_c_wall_n.png",
            "roughnessTexture": "lobby_c_wall_r.png",
            "normalScale": 1.15,
        },
        "TrimStone": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.02,
            "roughnessFactor": 1.0,
            "texture": "lobby_c_trim.png",
            "normalTexture": "lobby_c_trim_n.png",
            "roughnessTexture": "lobby_c_trim_r.png",
            "normalScale": 0.7,
        },
        "Iron": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.78,
            "roughnessFactor": 0.42,
            "texture": "lobby_c_iron.png",
        },
        "Wood": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.8,
            "texture": "lobby_c_wood.png",
        },
        "Cloth": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.92,
            "texture": "lobby_c_cloth.png",
        },
        "Obsidian": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.02,
            "roughnessFactor": 1.0,
            "texture": "lobby_c_obsidian.png",
            "normalTexture": "lobby_c_obsidian_n.png",
            "roughnessTexture": "lobby_c_obsidian_r.png",
            "normalScale": 1.05,
        },
        "Rock": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 1.0,
            "texture": "lobby_c_rock.png",
            "normalTexture": "lobby_c_rock_n.png",
            "roughnessTexture": "lobby_c_rock_r.png",
            "normalScale": 1.2,
        },
        "Mist": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 1.0,
            "texture": "lobby_c_mist.png",
            "alphaMode": "BLEND",
            "doubleSided": True,
        },
        "BannerWarm": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.9,
            "texture": "lobby_c_banner_warm.png",
        },
        "BannerCold": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.9,
            "texture": "lobby_c_banner_cold.png",
        },
        "GlowWarm": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.35,
            "emissiveFactor": [1.0, 0.62, 0.24],
        },
        "GlowCold": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.35,
            "emissiveFactor": [0.52, 0.7, 1.0],
        },
        "GlowCampaign": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.28,
            "emissiveFactor": [0.62, 0.32, 1.0],
        },
        "GlowLimitless": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.28,
            "emissiveFactor": [0.95, 0.03, 0.045],
        },
        "GlowCampaignShard": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.28,
            "emissiveFactor": [0.72, 0.48, 1.0],
        },
        "GlowLimitlessShard": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.32,
            "emissiveFactor": [0.42, 0.025, 0.03],
        },
        "BannerCampaign": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.9,
            "texture": "lobby_c_banner_campaign.png",
        },
        "PortalWarm": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.12,
            "texture": "lobby_c_portal_warm.png",
            "emissiveFactor": [0.72, 0.38, 1.0],
            "alphaMode": "BLEND",
            "doubleSided": True,
        },
        "PortalCold": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.12,
            "texture": "lobby_c_portal_cold.png",
            "emissiveTexture": "lobby_c_portal_cold.png",
            "emissiveFactor": [0.62, 0.03, 0.05],
            "alphaMode": "BLEND",
            "doubleSided": True,
        },
        "PortalCampaignDeep": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.1,
            "texture": "lobby_c_portal_campaign_deep.png",
            "emissiveFactor": [0.55, 0.28, 0.95],
            "alphaMode": "BLEND",
            "doubleSided": True,
        },
        "PortalLimitlessDeep": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.1,
            "texture": "lobby_c_portal_limitless_deep.png",
            "emissiveTexture": "lobby_c_portal_limitless_deep.png",
            "emissiveFactor": [0.48, 0.02, 0.04],
            "alphaMode": "BLEND",
            "doubleSided": True,
        },
        "LabelCampaign": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.72,
            "texture": "lobby_c_label_campaign.png",
        },
        "LabelLimitless": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.72,
            "texture": "lobby_c_label_limitless.png",
        },
    }


def mats(mode: str) -> dict[str, str]:
    if mode == "blockout":
        return {
            "floor": "BlockDark",
            "wall": "BlockGray",
            "trim": "BlockGray",
            "iron": "BlockGray",
            "wood": "BlockGray",
            "cloth": "BlockGray",
            "obsidian": "BlockDark",
            "rock": "BlockGray",
            "mist": "BlockGray",
            "banner_w": "BlockGray",
            "banner_c": "BlockGray",
            "glow_w": "GlowWarm",
            "glow_c": "GlowCold",
            "glow_campaign": "GlowWarm",
            "glow_limitless": "GlowCold",
            "shard_campaign": "GlowWarm",
            "shard_limitless": "GlowCold",
            "banner_campaign": "BlockGray",
            "portal_w": "PortalWarm",
            "portal_c": "PortalCold",
            "portal_w_deep": "PortalWarm",
            "portal_c_deep": "PortalCold",
            "label_w": "BlockGray",
            "label_c": "BlockDark",
        }
    return {
        "floor": "FloorStone",
        "wall": "WallStone",
        "trim": "TrimStone",
        "iron": "Iron",
        "wood": "Wood",
        "cloth": "Cloth",
        "obsidian": "Obsidian",
        "rock": "Rock",
        "mist": "Mist",
        "banner_w": "BannerWarm",
        "banner_c": "BannerCold",
        "glow_w": "GlowWarm",
        "glow_c": "GlowCold",
        "glow_campaign": "GlowCampaign",
        "glow_limitless": "GlowLimitless",
        "shard_campaign": "GlowCampaignShard",
        "shard_limitless": "GlowLimitlessShard",
        "banner_campaign": "BannerCampaign",
        "portal_w": "PortalWarm",
        "portal_c": "PortalCold",
        "portal_w_deep": "PortalCampaignDeep",
        "portal_c_deep": "PortalLimitlessDeep",
        "label_w": "LabelCampaign",
        "label_c": "LabelLimitless",
    }


def build_terrace_floor(mode: str) -> list[Mesh]:
    m = mats(mode)
    floor = _mesh("terrace_floor_stone", m["floor"])
    hx, hz = FLOOR_W * 0.5, FLOOR_D * 0.5
    y0, y1 = -FLOOR_T, 0.0
    # Top uses 0-1 UVs and an upward normal so the paving map is the visible face.
    floor.add_tri((-hx, y1, -hz), (hx, y1, hz), (hx, y1, -hz), ((0.0, 0.0), (1.0, 1.0), (1.0, 0.0)))
    floor.add_tri((-hx, y1, -hz), (-hx, y1, hz), (hx, y1, hz), ((0.0, 0.0), (0.0, 1.0), (1.0, 1.0)))
    # Sides and underside follow the corrected outward order. The top stays as corrected by hand.
    floor.add_quad((-hx, y0, -hz), (hx, y0, -hz), (hx, y0, hz), (-hx, y0, hz))
    floor.add_quad((hx, y0, hz), (hx, y1, hz), (-hx, y1, hz), (-hx, y0, hz))
    floor.add_quad((-hx, y0, -hz), (-hx, y1, -hz), (hx, y1, -hz), (hx, y0, -hz))
    floor.add_quad((hx, y0, -hz), (hx, y1, -hz), (hx, y1, hz), (hx, y0, hz))
    floor.add_quad((-hx, y0, hz), (-hx, y1, hz), (-hx, y1, -hz), (-hx, y0, -hz))
    return [floor]


def build_terrace_parapet(mode: str) -> list[Mesh]:
    m = mats(mode)
    wall = _mesh("terrace_parapet_wall", m["wall"])
    trim = _mesh("terrace_parapet_trim", m["trim"])
    hw, hd = FLOOR_W * 0.5, FLOOR_D * 0.5
    # Walls sit on the floor edge, outer face beyond the terrace, closed corners.
    wall_bottom, wall_top = -0.08, WALL_H
    wall_cy, wall_sy = (wall_bottom + wall_top) * 0.5, wall_top - wall_bottom
    add_box(wall, 0.0, wall_cy, -(hd + WALL_T * 0.5), FLOOR_W + WALL_T * 2, wall_sy, WALL_T)
    add_box(wall, 0.0, wall_cy, hd + WALL_T * 0.5, FLOOR_W + WALL_T * 2, wall_sy, WALL_T)
    add_box(wall, -(hw + WALL_T * 0.5), wall_cy, 0.0, WALL_T, wall_sy, FLOOR_D)
    add_box(wall, hw + WALL_T * 0.5, wall_cy, 0.0, WALL_T, wall_sy, FLOOR_D)
    # Coping sits 0.06 above the wall top so faces are not coplanar.
    add_box(trim, 0.0, WALL_H + 0.28, -(hd + WALL_T * 0.5), FLOOR_W + WALL_T * 2 + 0.2, 0.44, WALL_T + 0.16)
    add_box(trim, 0.0, WALL_H + 0.28, hd + WALL_T * 0.5, FLOOR_W + WALL_T * 2 + 0.2, 0.44, WALL_T + 0.16)
    add_box(trim, -(hw + WALL_T * 0.5), WALL_H + 0.28, 0.0, WALL_T + 0.16, 0.44, FLOOR_D + 0.2)
    add_box(trim, hw + WALL_T * 0.5, WALL_H + 0.28, 0.0, WALL_T + 0.16, 0.44, FLOOR_D + 0.2)
    if mode == "finished":
        merlon = _mesh("terrace_parapet_merlon", m["trim"])
        rock = _mesh("terrace_parapet_rock", m["rock"])
        banner_w = _mesh("terrace_parapet_banner_w", m["banner_w"])
        banner_c = _mesh("terrace_parapet_banner_c", m["banner_c"])
        iron = _mesh("terrace_parapet_iron", m["iron"])
        # Low wall, about 3.5 studs, with modest varied merlons so cliffs stay visible.
        for i, x in enumerate(range(-68, 69, 8)):
            h = 0.7 + (0.25 if i % 2 == 0 else 0.0)
            add_box(merlon, float(x), WALL_H + 0.52 + h * 0.5, -(hd + WALL_T * 0.5), 2.0, h, WALL_T - 0.2)
            add_box(merlon, float(x) + 2.0, WALL_H + 0.52 + h * 0.45, hd + WALL_T * 0.5, 1.7, h - 0.1, WALL_T - 0.2)
        for i, z in enumerate(range(-40, 41, 8)):
            h = 0.65 + (0.2 if i % 2 == 0 else 0.0)
            add_box(merlon, -(hw + WALL_T * 0.5), WALL_H + 0.52 + h * 0.5, float(z), WALL_T - 0.2, h, 1.9)
            add_box(merlon, hw + WALL_T * 0.5, WALL_H + 0.52 + h * 0.5, float(z), WALL_T - 0.2, h, 1.9)
        for x in (-60, -36, 36, 60):
            add_box(wall, float(x), 1.7, -(hd + WALL_T + 0.45), 1.8, 3.5, 0.9)
            add_box(wall, float(x), 1.7, hd + WALL_T + 0.45, 1.8, 3.5, 0.9)
        mist = _mesh("terrace_parapet_mist", m["mist"])
        wood = _mesh("terrace_parapet_wood", m["wood"])
        seed = 3
        # Cliff silhouettes rise past the 3.5-stud wall so spawn can see them.
        # Outer faces drop toward Y=-7.6 so the fall reads from the night and overview cameras.
        for i, x in enumerate(range(-70, 71, 5)):
            peak = 12.85 + (0.28 if i % 3 == 0 else 0.1 if i % 2 == 0 else -0.18)
            add_rock(rock, float(x), peak * 0.46, -(hd + WALL_T + 6.4), 7.2, peak, 6.0, seed)
            add_rock(rock, float(x) + 1.8, 2.6, -(hd + WALL_T + 10.4), 6.4, peak - 1.0, 5.6, seed + 4)
            add_rock(rock, float(x) + 0.5, -3.4, -(hd + WALL_T + 14.6), 6.0, 8.0, 5.4, seed + 9)
            add_box(rock, float(x), -6.4, -(hd + WALL_T + 18.2), 5.8, 2.4, 3.6)
            south_peak = 12.55 + (0.28 if i % 2 == 0 else 0.06)
            add_rock(rock, float(x) + 1.4, south_peak * 0.46, hd + WALL_T + 6.6, 6.4, south_peak, 5.4, seed + 2)
            add_rock(rock, float(x) + 0.8, -0.4, hd + WALL_T + 10.6, 5.8, south_peak - 0.7, 5.2, seed + 6)
            seed += 1
        for i, z in enumerate(range(-46, 47, 5)):
            peak = 12.65 + (0.28 if i % 3 == 0 else 0.06)
            add_rock(rock, -(hw + WALL_T + 6.4), peak * 0.46, float(z), 5.6, peak, 6.6, seed)
            add_rock(rock, -(hw + WALL_T + 10.6), -0.2, float(z) + 1.0, 5.0, peak - 1.0, 5.8, seed + 3)
            add_rock(rock, hw + WALL_T + 6.4, peak * 0.45, float(z) + 1.2, 5.4, peak - 0.05, 6.4, seed + 7)
            add_rock(rock, hw + WALL_T + 10.6, -0.4, float(z), 4.8, peak - 1.2, 5.6, seed + 8)
            seed += 1
        for i, x in enumerate(range(-66, 67, 6)):
            add_rock(rock, float(x), 11.55 if i % 2 == 0 else 11.15, -(hd + WALL_T + 7.0), 5.2, 3.2, 3.2, seed)
            add_rock(rock, float(x) + 2.8, 11.35 if i % 2 else 10.95, hd + WALL_T + 7.2, 4.8, 3.0, 3.0, seed + 5)
            seed += 1
        for x, mesh_b in ((-28.0, banner_w), (28.0, banner_c)):
            add_box(iron, x, 3.2, -(hd - 0.18), 0.12, 0.12, 0.55)
            add_banner(mesh_b, x, 3.15, -(hd - 0.22), 1.8, 2.4, facing="z")
        # Iron straps and a few timber braces on the inner wall face.
        for x in range(-64, 65, 16):
            add_box(iron, float(x), 1.7, -(hd - 0.08), 0.16, 3.1, 0.12)
            add_box(iron, float(x), 1.7, hd - 0.08, 0.16, 3.1, 0.12)
        for z in range(-40, 41, 16):
            add_box(iron, -(hw - 0.08), 1.7, float(z), 0.12, 3.1, 0.16)
            add_box(iron, hw - 0.08, 1.7, float(z), 0.12, 3.1, 0.16)
        for x in (-52.0, -16.0, 16.0, 52.0):
            add_box(wood, x, 1.55, -(hd - 0.22), 0.28, 2.8, 0.22)
            add_box(wood, x, 2.85, -(hd - 0.22), 2.4, 0.22, 0.22)
        # Mist sits in the drop past the wall. Peaks stay above it so cliffs still read.
        for x in (-60.0, -42.0, -24.0, -6.0, 12.0, 30.0, 48.0, 62.0):
            add_box(mist, x, 4.15, -(hd + WALL_T + 2.55), 20.5, 3.6, 0.42)
            add_box(mist, x + 6.0, 5.35, -(hd + WALL_T + 4.8), 16.5, 2.8, 0.36)
            add_box(mist, x + 2.0, 4.05, hd + WALL_T + 2.65, 18.5, 3.4, 0.4)
            add_box(mist, x + 4.0, 5.55, hd + WALL_T + 4.9, 15.5, 2.6, 0.34)
        for z in (-32.0, -12.0, 8.0, 28.0):
            add_box(mist, -(hw + WALL_T + 2.55), 4.2, z, 0.4, 3.4, 18.5)
            add_box(mist, hw + WALL_T + 2.55, 4.1, z, 0.4, 3.2, 18.5)
        return [wall, trim, merlon, rock, banner_w, banner_c, iron, mist, wood]
    return [wall, trim]


def _arch_y(x: float, half: float, spring: float, rise: float) -> float:
    t = min(1.0, abs(x) / max(half, 1e-6))
    return spring + rise * ((1.0 - t) ** 0.68)


def _closed_pointed_arch(
    mesh: Mesh,
    z0: float,
    z1: float,
    half: float,
    spring: float,
    rise: float,
    thick: float,
    steps: int = 16,
) -> None:
    """One closed pointed arch ring. Inner curve is the opening; outer curve joins the wall."""
    inner = []
    outer = []
    for i in range(steps + 1):
        x = -half + (2.0 * half) * i / steps
        inner.append((x, _arch_y(x, half, spring, rise)))
        ox = x * ((half + thick) / half)
        outer.append((ox, _arch_y(ox, half + thick, spring, rise + thick * 0.55)))
    for i in range(steps):
        ix0, iy0 = inner[i]
        ix1, iy1 = inner[i + 1]
        ox0, oy0 = outer[i]
        ox1, oy1 = outer[i + 1]
        # Front, back, intrados, extrados. Wound so the ring is a closed outward solid.
        mesh.add_quad((ix0, iy0, z1), (ix1, iy1, z1), (ox1, oy1, z1), (ox0, oy0, z1))
        mesh.add_quad((ix0, iy0, z0), (ox0, oy0, z0), (ox1, oy1, z0), (ix1, iy1, z0))
        mesh.add_quad((ix0, iy0, z0), (ix1, iy1, z0), (ix1, iy1, z1), (ix0, iy0, z1))
        mesh.add_quad((ox0, oy0, z0), (ox0, oy0, z1), (ox1, oy1, z1), (ox1, oy1, z0))
    mesh.add_quad((inner[0][0], inner[0][1], z0), (inner[0][0], inner[0][1], z1), (outer[0][0], outer[0][1], z1), (outer[0][0], outer[0][1], z0))
    mesh.add_quad((inner[-1][0], inner[-1][1], z0), (outer[-1][0], outer[-1][1], z0), (outer[-1][0], outer[-1][1], z1), (inner[-1][0], inner[-1][1], z1))


def _spandrel_fill(
    mesh: Mesh,
    z0: float,
    z1: float,
    half: float,
    spring: float,
    rise: float,
    thick: float,
    top: float,
    steps: int = 16,
) -> None:
    """Wall between the arch extrados and the lintel, so the opening is not a square hole."""
    outer = []
    for i in range(steps + 1):
        x = -(half + thick) + (2.0 * (half + thick)) * i / steps
        outer.append((x, _arch_y(x, half + thick, spring, rise + thick * 0.55)))
    for i in range(steps):
        x0, y0 = outer[i]
        x1, y1 = outer[i + 1]
        mesh.add_quad((x0, y0, z1), (x0, top, z1), (x1, top, z1), (x1, y1, z1))
        mesh.add_quad((x0, y0, z0), (x1, y1, z0), (x1, top, z0), (x0, top, z0))
        mesh.add_quad((x0, y0, z0), (x0, y0, z1), (x1, y1, z1), (x1, y1, z0))
        mesh.add_quad((x0, top, z0), (x1, top, z0), (x1, top, z1), (x0, top, z1))
    mesh.add_quad((outer[0][0], outer[0][1], z0), (outer[0][0], outer[0][1], z1), (outer[0][0], top, z1), (outer[0][0], top, z0))
    mesh.add_quad((outer[-1][0], outer[-1][1], z0), (outer[-1][0], top, z0), (outer[-1][0], top, z1), (outer[-1][0], outer[-1][1], z1))


def _arch_voussoir_trim(trim: Mesh, z: float, half: float, spring: float, rise: float) -> None:
    # Thin stones sit on the closed arch ring. They are not the arch itself.
    for i in range(13):
        t = i / 12
        x = -half + 2.0 * half * t
        y = _arch_y(x, half, spring, rise) + 0.18
        yaw = math.atan2(_arch_y(x + 0.2, half, spring, rise) - _arch_y(x - 0.2, half, spring, rise), 0.4)
        add_oriented_box(trim, x, y, z, 0.58, 0.16, 0.12, yaw)
    add_box(trim, 0.0, spring + rise + 0.28, z, 0.62, 0.38, 0.16)


def add_dome_rib(
    mesh: Mesh,
    ang: float,
    r_spring: float,
    y_spring: float,
    r_crown: float,
    y_crown: float,
    width: float,
    depth: float,
    steps: int = 12,
    stop: float = 1.0,
) -> None:
    """Sweep a rectangular rib along a quarter-ellipse from the drum rim toward the crown."""
    rings: list[list[tuple[float, float, float]]] = []
    last = max(2, int(round(steps * stop)))
    for s in range(last + 1):
        t = (s / steps) if stop >= 0.999 else (s / last) * stop
        radius = r_crown + (r_spring - r_crown) * math.cos(t * math.pi * 0.5)
        height = y_spring + (y_crown - y_spring) * math.sin(t * math.pi * 0.5)
        cx = math.cos(ang) * radius
        cz = math.sin(ang) * radius
        tx = -math.sin(ang)
        tz = math.cos(ang)
        rx = math.cos(ang)
        rz = math.sin(ang)
        hw, hd = width * 0.5, depth * 0.5
        rings.append(
            [
                (cx - tx * hw - rx * hd, height - hd, cz - tz * hw - rz * hd),
                (cx + tx * hw - rx * hd, height - hd, cz + tz * hw - rz * hd),
                (cx + tx * hw + rx * hd, height + hd, cz + tz * hw + rz * hd),
                (cx - tx * hw + rx * hd, height + hd, cz - tz * hw + rz * hd),
            ]
        )
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        mesh.add_quad(a[0], a[1], b[1], b[0])
        mesh.add_quad(a[1], a[2], b[2], b[1])
        mesh.add_quad(a[2], a[3], b[3], b[2])
        mesh.add_quad(a[3], a[0], b[0], b[3])
    mesh.add_quad(rings[0][0], rings[0][3], rings[0][2], rings[0][1])
    mesh.add_quad(rings[-1][0], rings[-1][1], rings[-1][2], rings[-1][3])


def add_dome_shell(
    mesh: Mesh,
    a0: float,
    a1: float,
    r_spring: float,
    y_spring: float,
    r_crown: float,
    y_crown: float,
    thick: float,
    steps_a: int = 3,
    steps_t: int = 7,
    stop: float = 1.0,
) -> None:
    """Closed curved shell between two dome angles. Leaves the crown open."""
    outer: list[list[tuple[float, float, float]]] = []
    inner: list[list[tuple[float, float, float]]] = []
    last_t = max(0.18, min(1.0, stop))
    for ia in range(steps_a + 1):
        ang = a0 + (a1 - a0) * ia / steps_a
        o_row = []
        i_row = []
        for it in range(steps_t + 1):
            t = last_t * it / steps_t
            radius = r_crown + (r_spring - r_crown) * math.cos(t * math.pi * 0.5)
            height = y_spring + (y_crown - y_spring) * math.sin(t * math.pi * 0.5)
            ca, sa = math.cos(ang), math.sin(ang)
            o_row.append((ca * (radius + thick * 0.5), height, sa * (radius + thick * 0.5)))
            i_row.append((ca * (radius - thick * 0.5), height, sa * (radius - thick * 0.5)))
        outer.append(o_row)
        inner.append(i_row)
    for ia in range(steps_a):
        for it in range(steps_t):
            mesh.add_quad(outer[ia][it], outer[ia][it + 1], outer[ia + 1][it + 1], outer[ia + 1][it])
            mesh.add_quad(inner[ia][it], inner[ia + 1][it], inner[ia + 1][it + 1], inner[ia][it + 1])
    for it in range(steps_t):
        mesh.add_quad(outer[0][it], inner[0][it], inner[0][it + 1], outer[0][it + 1])
        mesh.add_quad(outer[-1][it], outer[-1][it + 1], inner[-1][it + 1], inner[-1][it])
    for ia in range(steps_a):
        mesh.add_quad(outer[ia][0], outer[ia + 1][0], inner[ia + 1][0], inner[ia][0])
        mesh.add_quad(outer[ia][-1], inner[ia][-1], inner[ia + 1][-1], outer[ia + 1][-1])


def add_swept_beam(
    mesh: Mesh,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    p2: tuple[float, float, float],
    width: float,
    thick: float,
    steps: int = 10,
) -> None:
    """Closed rectangular beam along a quadratic Bezier. Used for flying-buttress flyers."""
    rings: list[list[tuple[float, float, float]]] = []
    for s in range(steps + 1):
        t = s / steps
        u = 1.0 - t
        x = u * u * p0[0] + 2.0 * u * t * p1[0] + t * t * p2[0]
        y = u * u * p0[1] + 2.0 * u * t * p1[1] + t * t * p2[1]
        z = u * u * p0[2] + 2.0 * u * t * p1[2] + t * t * p2[2]
        tx = 2.0 * u * (p1[0] - p0[0]) + 2.0 * t * (p2[0] - p1[0])
        ty = 2.0 * u * (p1[1] - p0[1]) + 2.0 * t * (p2[1] - p1[1])
        tz = 2.0 * u * (p1[2] - p0[2]) + 2.0 * t * (p2[2] - p1[2])
        ln = math.sqrt(tx * tx + ty * ty + tz * tz) or 1.0
        tx, ty, tz = tx / ln, ty / ln, tz / ln
        sx, sy, sz = -tz, 0.0, tx
        sl = math.sqrt(sx * sx + sz * sz)
        if sl < 1e-5:
            sx, sy, sz, sl = 1.0, 0.0, 0.0, 1.0
        sx, sz = sx / sl, sz / sl
        ux = sy * tz - sz * ty
        uy = sz * tx - sx * tz
        uz = sx * ty - sy * tx
        ul = math.sqrt(ux * ux + uy * uy + uz * uz) or 1.0
        ux, uy, uz = ux / ul, uy / ul, uz / ul
        hw, ht = width * 0.5, thick * 0.5
        rings.append(
            [
                (x - sx * hw - ux * ht, y - sy * hw - uy * ht, z - sz * hw - uz * ht),
                (x + sx * hw - ux * ht, y + sy * hw - uy * ht, z + sz * hw - uz * ht),
                (x + sx * hw + ux * ht, y + sy * hw + uy * ht, z + sz * hw + uz * ht),
                (x - sx * hw + ux * ht, y - sy * hw + uy * ht, z - sz * hw + uz * ht),
            ]
        )
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        mesh.add_quad(a[0], b[0], b[1], a[1])
        mesh.add_quad(a[1], b[1], b[2], a[2])
        mesh.add_quad(a[2], b[2], b[3], a[3])
        mesh.add_quad(a[3], b[3], b[0], a[0])
    mesh.add_quad(rings[0][0], rings[0][1], rings[0][2], rings[0][3])
    mesh.add_quad(rings[-1][0], rings[-1][3], rings[-1][2], rings[-1][1])


def _pointed_arch_stones(trim: Mesh, z: float, spring: float, rise: float, half: float) -> None:
    _arch_voussoir_trim(trim, z, half, spring, rise)


def build_limitless_observatory(mode: str) -> list[Mesh]:
    m = mats(mode)
    wall = _mesh("limitless_observatory_Obsidian", m["obsidian"])
    trim = _mesh("limitless_observatory_Iron", m["iron"])
    frame = _mesh("limitless_observatory_TrimStone", m["trim"] if mode == "finished" else m["wall"])
    glow = _mesh("limitless_observatory_GlowLimitless", m["glow_limitless"])
    # Round broken dome, open to the sky. Middle stays empty for Claude's stream.
    r_in, r_out = 8.15, 9.85
    segs = 24
    south = math.pi * 0.5
    open_half = 0.72
    window_bays = {1, 3, 9, 11, 13, 15, 21, 23}
    for i in range(segs):
        a0 = i / segs * math.tau
        a1 = (i + 1) / segs * math.tau
        mid = (a0 + a1) * 0.5
        in_door = abs(((mid - south + math.pi) % math.tau) - math.pi) < open_half
        if in_door:
            continue
        broken = i in (0, 1)
        wall_top = 9.55 if broken else 11.35
        if i in window_bays and not broken:
            add_ring_slice(wall, 0.0, 0.0, r_in, r_out, -0.04, 1.85, a0, a1, steps=3)
            add_ring_slice(wall, 0.0, 0.0, r_in, r_out, 10.35, wall_top, a0, a1, steps=3)
            pier = 0.018
            add_ring_slice(wall, 0.0, 0.0, r_in, r_out, 1.85, 8.85, a0, a0 + pier, steps=1)
            add_ring_slice(wall, 0.0, 0.0, r_in, r_out, 1.85, 8.85, a1 - pier, a1, steps=1)
            wx = math.cos(mid) * (r_out + 0.22)
            wz = math.sin(mid) * (r_out + 0.22)
            yaw = mid + math.pi * 0.5
            add_oriented_box(frame, math.cos(a0 + pier) * (r_out + 0.22), 5.45, math.sin(a0 + pier) * (r_out + 0.22), 0.5, 8.4, 0.48, yaw)
            add_oriented_box(frame, math.cos(a1 - pier) * (r_out + 0.22), 5.45, math.sin(a1 - pier) * (r_out + 0.22), 0.5, 8.4, 0.48, yaw)
            add_oriented_box(frame, wx, 1.95, wz, 2.85, 0.38, 0.46, yaw)
            add_oriented_box(frame, wx, 8.95, wz, 2.85, 0.36, 0.44, yaw)
            add_taper(frame, wx, wz, 1.55, 0.14, 8.95, 12.15, segs=8)
            add_oriented_box(frame, wx, 12.28, wz, 0.46, 0.5, 0.36, yaw)
            if mode == "finished":
                add_oriented_box(glow, wx * 0.978, 5.45, wz * 0.978, 1.7, 6.5, 0.14, yaw)
                add_taper(glow, wx * 0.978, wz * 0.978, 0.78, 0.05, 8.85, 11.85, segs=7)
                add_oriented_box(frame, wx, 5.45, wz, 0.18, 6.7, 0.14, yaw)
        else:
            add_ring_slice(wall, 0.0, 0.0, r_in, r_out, -0.04, wall_top, a0, a1, steps=3)
            if not broken:
                add_oriented_box(wall, math.cos(mid) * 9.95, 5.8, math.sin(mid) * 9.95, 0.7, 11.5, 0.52, mid)
    # South pointed doorway, at least 10 wide and open above 12.
    for side in (-1.0, 1.0):
        add_box(wall, side * 6.7, 6.5, 8.3, 2.4, 13.1, 2.2)
        add_box(trim, side * 5.35, 6.2, 9.15, 0.38, 12.2, 0.32)
    _closed_pointed_arch(wall, 8.55, 9.55, 5.15, 12.15, 4.7, 1.15, steps=16)
    _spandrel_fill(wall, 8.55, 9.45, 5.15, 12.15, 4.7, 1.15, 16.4, steps=16)
    _closed_pointed_arch(trim, 9.48, 9.78, 5.2, 12.1, 4.85, 0.42, steps=16)
    add_box(wall, 0.0, 16.85, 8.5, 10.6, 1.5, 1.9)
    # Smooth curved dome. Intact ribs run to the crown; the east sector stops on a clean break.
    rib_count = 12
    broken_ribs = {0, 1}
    add_ring_slice(wall, 0.0, 0.0, 8.25, 10.15, 12.25, 13.15, 0.0, math.tau, steps=24, caps=False)
    for i in range(rib_count):
        a0 = i / rib_count * math.tau
        a1 = (i + 1) / rib_count * math.tau
        mid = (a0 + a1) * 0.5
        if i in broken_ribs:
            stop = 0.28 if i == 0 else 0.4
            add_dome_rib(wall, mid, 9.55, 12.95, 3.35, 23.45, 0.78, 0.86, steps=20, stop=stop)
            add_dome_shell(wall, a0 + 0.05, a1 - 0.05, 9.05, 13.05, 3.55, 22.75, 0.26, steps_a=4, steps_t=8, stop=stop)
            if mode == "finished":
                add_dome_rib(trim, mid, 9.25, 13.15, 3.45, 23.05, 0.26, 0.3, steps=14, stop=stop)
            continue
        add_dome_rib(wall, mid, 9.65, 13.05, 3.35, 24.85, 0.82, 0.9, steps=22, stop=1.0)
        add_dome_shell(wall, a0 + 0.04, a1 - 0.04, 9.05, 13.15, 3.55, 24.15, 0.26, steps_a=4, steps_t=14, stop=0.92)
        if mode == "finished":
            add_dome_rib(trim, mid, 9.35, 13.25, 3.5, 24.45, 0.28, 0.32, steps=18, stop=1.0)
    # One fracture lip across the broken east sector, not a pile of loose blocks.
    frac = 1.0 / rib_count * math.tau
    add_oriented_box(wall, math.cos(frac) * 8.85, 13.55, math.sin(frac) * 8.85, 4.8, 0.62, 0.78, frac)
    add_oriented_box(trim, math.cos(frac) * 9.0, 14.05, math.sin(frac) * 9.0, 3.5, 0.24, 0.4, frac)
    add_oriented_box(wall, math.cos(frac - 0.22) * 8.65, 14.45, math.sin(frac - 0.22) * 8.65, 1.25, 1.25, 0.52, frac - 0.22)
    add_oriented_box(wall, math.cos(frac + 0.26) * 8.6, 14.05, math.sin(frac + 0.26) * 8.6, 1.05, 0.9, 0.48, frac + 0.26)
    if mode == "finished":
        for y in (3.4, 7.6, 11.5):
            for i in range(segs):
                a0 = i / segs * math.tau
                a1 = (i + 1) / segs * math.tau
                mid = (a0 + a1) * 0.5
                if abs(((mid - south + math.pi) % math.tau) - math.pi) < open_half:
                    continue
                add_ring_slice(trim, 0.0, 0.0, r_out - 0.02, r_out + 0.16, y, y + 0.2, a0, a1, steps=1)
        add_box(glow, -6.4, 8.6, 8.9, 0.42, 1.5, 0.18)
        add_box(glow, 6.4, 8.6, 8.9, 0.42, 1.5, 0.18)
    add_box(glow, -7.6, 9.4, 5.2, 0.32, 0.7, 0.32)
    add_box(glow, 7.6, 9.4, 5.2, 0.32, 0.7, 0.32)
    return [wall, trim, frame, glow]


def build_tower_gatehouse(mode: str) -> list[Mesh]:
    m = mats(mode)
    wall = _mesh("tower_gatehouse_WallStone", m["wall"])
    trim = _mesh("tower_gatehouse_TrimStone", m["trim"])
    iron = _mesh("tower_gatehouse_Iron", m["iron"])
    glow = _mesh("tower_gatehouse_GlowCampaign", m["glow_campaign"])
    banner = _mesh("tower_gatehouse_BannerCampaign", m["banner_campaign"])
    wood = _mesh("tower_gatehouse_Wood", m["wood"])
    # Pointed arch opening, 10 wide, facing south. No flat wall across the passage.
    add_box(wall, -6.6, 10.4, 0.0, 3.2, 20.9, 10.4)
    add_box(wall, 6.6, 10.4, 0.0, 3.2, 20.9, 10.4)
    add_box(wall, -6.6, 10.4, -5.4, 3.2, 20.9, 2.2)
    add_box(wall, 6.6, 10.4, -5.4, 3.2, 20.9, 2.2)
    # One closed pointed arch joined to the jambs, with the spandrel filled so there is no square hole.
    _closed_pointed_arch(wall, 4.35, 6.15, 5.15, 12.2, 5.35, 1.65, steps=20)
    _spandrel_fill(wall, 4.35, 6.05, 5.15, 12.2, 5.35, 1.65, 18.55, steps=20)
    # Continuous trim ring so the arch reads as one closed curve joined to the wall.
    _closed_pointed_arch(trim, 6.08, 6.42, 5.22, 12.15, 5.45, 0.48, steps=20)
    add_box(wall, 0.0, 19.55, 5.2, 13.6, 2.7, 2.2)
    add_box(trim, -5.28, 6.2, 5.7, 0.4, 12.2, 0.34)
    add_box(trim, 5.28, 6.2, 5.7, 0.4, 12.2, 0.34)
    # Corner turrets with spires.
    for sx, sz in ((-8.6, 4.2), (8.6, 4.2), (-8.6, -4.4), (8.6, -4.4)):
        add_cylinder(wall, sx, 13.4, sz, 2.15, 26.9, segs=10, y0=-0.05)
        add_taper(wall, sx, sz, 2.35, 0.22, 26.6, 32.4, segs=8)
        add_box(trim, sx, 26.5, sz, 4.5, 0.38, 4.5)
        if mode == "finished":
            add_box(glow, sx, 18.4, sz + (0.9 if sz > 0 else -0.9), 0.38, 0.7, 0.28)
    # Raised portcullis sits above the 12-stud doorway.
    for x in (-3.6, -2.4, -1.2, 0.0, 1.2, 2.4, 3.6):
        add_box(iron, x, 14.55, 5.05, 0.14, 4.3, 0.14)
    for y in (12.7, 14.1, 15.5, 16.6):
        add_box(iron, 0.0, y, 5.05, 8.2, 0.14, 0.14)
    # Chains hang beside the arch, outside the walk opening.
    for sx in (-5.7, 5.7):
        add_box(iron, sx, 15.6, 5.55, 0.12, 8.4, 0.12)
        for link_y in (12.2, 13.4, 14.6, 15.8, 17.0, 18.2):
            add_box(iron, sx, link_y, 5.55, 0.38, 0.16, 0.16)
            add_box(iron, sx, link_y + 0.45, 5.55, 0.16, 0.38, 0.16)
    if mode == "finished":
        add_banner(banner, -8.6, 22.4, 5.6, 1.7, 5.4, facing="z")
        add_banner(banner, 8.6, 22.4, 5.6, 1.7, 5.4, facing="z")
        for y in (2.2, 4.4, 6.6, 8.8, 11.0):
            add_box(trim, -6.6, y, 5.28, 2.6, 0.18, 0.16)
            add_box(trim, 6.6, y, 5.28, 2.6, 0.18, 0.16)
        # Iron straps on the jambs and timber beams above the open doorway.
        for y in (3.4, 7.2, 10.6):
            add_box(iron, -6.6, y, 5.32, 3.0, 0.16, 0.14)
            add_box(iron, 6.6, y, 5.32, 3.0, 0.16, 0.14)
        for sx, sz in ((-8.6, 4.2), (8.6, 4.2), (-8.6, -4.4), (8.6, -4.4)):
            add_cylinder(iron, sx, 8.2, sz, 2.22, 0.18, segs=10, y0=8.1)
            add_cylinder(iron, sx, 16.4, sz, 2.22, 0.18, segs=10, y0=16.3)
        add_box(wood, 0.0, 13.15, 5.55, 11.4, 0.32, 0.32)
        add_box(wood, -5.5, 15.4, 5.5, 0.28, 4.2, 0.28)
        add_box(wood, 5.5, 15.4, 5.5, 0.28, 4.2, 0.28)
        add_box(glow, -5.55, 8.4, 5.7, 0.28, 0.7, 0.22)
        add_box(glow, 5.55, 8.4, 5.7, 0.28, 0.7, 0.22)
    return [wall, trim, iron, glow, banner, wood]




def _bay(mode: str, count: int, cold: bool) -> list[Mesh]:
    m = mats(mode)
    pad = _mesh("bay_pad", m["obsidian"] if cold else m["floor"])
    post = _mesh("bay_post", m["iron"] if cold else m["trim"])
    glow = _mesh("bay_glow", m["glow_limitless"] if cold else m["glow_campaign"])
    add_cylinder(pad, 0.0, 0.0, 0.0, BAY_R, BAY_H + 0.02, segs=16, y0=-0.02)
    # Count markers sit north of the pad so the 3.5-stud stand circle stays clear.
    span = 2.15
    start = -((count - 1) * span) * 0.5
    for i in range(count):
        x = start + i * span
        z = -(BAY_R + 1.15)
        add_cylinder(post, x, 1.7, z, 0.38, 3.48, segs=10, y0=-0.08)
        if cold:
            add_cylinder(post, x, 3.5, z, 0.48, 0.22, segs=8, y0=3.38)
            add_taper(glow, x, z, 0.26, 0.04, 3.55, 4.55, segs=7)
        else:
            add_cylinder(post, x, 3.42, z, 0.78, 0.16, segs=12, y0=3.32)
            add_taper(post, x, z, 0.52, 0.78, 3.46, 3.92, segs=12)
            add_cylinder(post, x, 3.96, z, 0.8, 0.12, segs=12, y0=3.88)
            add_cylinder(glow, x, 3.78, z, 0.28, 0.18, segs=10, y0=3.68)
        if mode == "finished":
            add_box(post, x, 0.18, z, 0.95, 0.28, 0.95)
            if not cold:
                add_cylinder(post, x, 3.72, z, 0.28, 0.16, segs=8, y0=3.64)
    return [pad, post, glow]


def build_info_lectern(mode: str) -> list[Mesh]:
    m = mats(mode)
    wood = _mesh("info_lectern_wood", m["wood"])
    trim = _mesh("info_lectern_trim", m["trim"])
    add_box(wood, 0.0, 0.16, 0.0, 2.4, 0.48, 1.6)
    add_box(wood, 0.0, 1.66, 0.0, 0.5, 2.68, 0.5)
    add_box(wood, 0.0, 3.15, 0.15, 2.6, 0.28, 1.5)
    add_box(trim, 0.0, 3.55, 0.55, 2.2, 1.5, 0.12)
    if mode == "finished":
        add_box(trim, 0.0, 0.42, 0.0, 2.7, 0.16, 1.85)
        add_box(wood, -1.15, 3.55, 0.55, 0.16, 1.7, 0.16)
        add_box(wood, 1.15, 3.55, 0.55, 0.16, 1.7, 0.16)
        add_box(trim, 0.0, 4.4, 0.55, 2.4, 0.18, 0.16)
        add_box(trim, 0.0, 2.7, 0.55, 2.4, 0.18, 0.16)
    return [wood, trim]


def build_info_stele(mode: str) -> list[Mesh]:
    m = mats(mode)
    stone = _mesh("info_stele_stone", m["obsidian"])
    trim = _mesh("info_stele_trim", m["iron"])
    add_box(stone, 0.0, 0.21, 0.0, 2.6, 0.58, 1.4)
    add_box(stone, 0.0, 2.56, 0.0, 1.8, 4.28, 0.5)
    add_box(trim, 0.0, 2.7, 0.32, 1.4, 2.4, 0.1)
    if mode == "finished":
        add_box(trim, 0.0, 4.85, 0.0, 2.1, 0.28, 0.7)
        add_box(stone, 0.0, 5.25, 0.0, 1.2, 0.55, 0.55)
        add_box(trim, -0.85, 2.7, 0.28, 0.14, 2.6, 0.12)
        add_box(trim, 0.85, 2.7, 0.28, 0.14, 2.6, 0.12)
        add_taper(stone, 0.0, 0.0, 0.55, 0.12, 5.45, 6.15, segs=6)
    return [stone, trim]


def build_shop_stall(mode: str) -> list[Mesh]:
    m = mats(mode)
    wood = _mesh("shop_stall_wood", m["wood"])
    cloth = _mesh("shop_stall_cloth", m["cloth"])
    stone = _mesh("shop_stall_stone", m["wall"])
    glow = _mesh("shop_stall_glow", m["glow_w"])
    add_box(stone, 0.0, 0.16, 0.0, 12.0, 0.48, 8.0)
    add_box(wood, -5.4, 4.16, 0.0, 0.5, 8.08, 7.2)
    add_box(wood, 0.0, 4.16, -3.5, 11.2, 8.08, 0.5)
    add_box(wood, 0.0, 1.26, 2.4, 10.0, 1.88, 1.6)
    add_box(cloth, 0.0, 8.5, 0.2, 12.4, 0.18, 8.4)
    add_box(cloth, 0.0, 6.6, 4.05, 12.0, 3.4, 0.12)
    add_box(glow, 4.6, 3.4, 2.8, 0.4, 0.6, 0.4)
    add_box(glow, -4.6, 3.4, 2.8, 0.4, 0.6, 0.4)
    if mode == "finished":
        add_box(wood, 0.0, 2.35, 2.4, 10.2, 0.16, 1.8)
        add_box(cloth, -3.2, 7.3, 4.12, 3.4, 1.6, 0.08)
        add_box(cloth, 3.2, 7.3, 4.12, 3.4, 1.6, 0.08)
        # Wares on the counter and a rear shelf.
        add_box(wood, -3.2, 2.7, 2.4, 1.1, 0.7, 0.8)
        add_box(stone, -1.4, 2.65, 2.35, 0.7, 0.55, 0.7)
        add_box(wood, 0.4, 2.7, 2.4, 0.35, 0.9, 0.35)
        add_box(cloth, 2.0, 2.6, 2.4, 0.9, 0.45, 0.6)
        add_box(wood, 3.6, 2.75, 2.35, 1.0, 0.8, 0.7)
        add_box(wood, 0.0, 4.6, -3.1, 9.5, 0.16, 0.7)
        add_box(stone, -2.8, 5.1, -3.05, 0.8, 0.8, 0.5)
        add_box(wood, 0.0, 5.15, -3.05, 0.4, 0.9, 0.4)
        add_box(cloth, 2.8, 5.05, -3.05, 1.0, 0.7, 0.45)
        add_box(wood, -4.6, 1.0, 3.3, 1.4, 1.2, 1.1)
        add_box(wood, 4.5, 0.9, 3.2, 1.2, 1.0, 1.0)
        add_taper(cloth, 0.0, 4.2, 6.2, 5.4, 8.55, 7.6, segs=8)
        add_box(cloth, 0.0, 8.15, 0.1, 11.6, 0.7, 7.6)
        add_box(wood, -5.5, 4.3, 3.6, 0.28, 7.4, 0.28)
        add_box(wood, 5.5, 4.3, 3.6, 0.28, 7.4, 0.28)
        add_cylinder(glow, 4.6, 3.7, 2.8, 0.16, 0.35, segs=8, y0=3.55)
        add_cylinder(glow, -4.6, 3.7, 2.8, 0.16, 0.35, segs=8, y0=3.55)
    return [wood, cloth, stone, glow]


def build_dummy_ring(mode: str) -> list[Mesh]:
    m = mats(mode)
    floor = _mesh("dummy_ring_floor", m["wood"])
    iron = _mesh("dummy_ring_iron", m["iron"])
    add_cylinder(floor, 0.0, 0.0, 0.0, 8.0, RING_H + 0.02, segs=20, y0=-0.02)
    for i in range(8):
        ang = i / 8 * math.tau
        x, z = math.cos(ang) * 7.4, math.sin(ang) * 7.4
        add_cylinder(iron, x, 1.5, z, 0.18, 3.08, segs=8, y0=-0.08)
        if mode == "finished":
            add_cylinder(iron, x, 3.05, z, 0.26, 0.16, segs=8, y0=2.95)
    if mode == "finished":
        for i in range(8):
            a0 = i / 8 * math.tau
            a1 = (i + 1) / 8 * math.tau
            x0, z0 = math.cos(a0) * 7.4, math.sin(a0) * 7.4
            x1, z1 = math.cos(a1) * 7.4, math.sin(a1) * 7.4
            mx, mz = (x0 + x1) * 0.5, (z0 + z1) * 0.5
            add_box(iron, mx, 2.55, mz, 0.08, 0.08, math.hypot(x1 - x0, z1 - z0) * 0.92)
    return [floor, iron]


def build_training_dummy(mode: str) -> list[Mesh]:
    m = mats(mode)
    wood = _mesh("training_dummy_wood", m["wood"])
    cloth = _mesh("training_dummy_cloth", m["cloth"])
    add_cylinder(wood, 0.0, 0.16, 0.0, 0.9, 0.48, segs=8, y0=-0.08)
    add_cylinder(wood, 0.0, 2.4, 0.0, 0.22, 4.0, segs=8, y0=0.4)
    add_box(wood, 0.0, 3.3, 0.0, 2.4, 0.28, 0.28)
    add_box(cloth, 0.0, 3.5, 0.0, 1.3, 2.2, 0.7)
    add_cylinder(wood, 0.0, 5.0, 0.0, 0.38, 0.7, segs=8, y0=4.6)
    if mode == "finished":
        add_box(wood, -1.35, 3.3, 0.0, 0.7, 0.22, 0.22)
        add_box(wood, 1.35, 3.3, 0.0, 0.7, 0.22, 0.22)
        add_box(cloth, 0.0, 2.55, 0.0, 1.5, 0.7, 0.85)
        add_box(wood, 0.0, 5.45, 0.0, 0.55, 0.18, 0.55)
    return [wood, cloth]


def _statue(mode: str, variant: str) -> list[Mesh]:
    m = mats(mode)
    stone = _mesh(f"knight_statue_{variant}_stone", m["wall"])
    trim = _mesh(f"knight_statue_{variant}_trim", m["trim"])
    add_box(stone, 0.0, 0.36, 0.0, 2.6, 0.88, 2.6)
    if mode != "finished":
        add_box(stone, 0.0, 3.36, 0.0, 1.6, 5.28, 1.2)
        add_box(stone, 0.0, 6.5, 0.0, 1.1, 1.2, 1.1)
        if variant == "a":
            add_box(trim, 0.9, 4.4, 0.0, 0.28, 3.2, 0.28)
        elif variant == "b":
            add_box(trim, 0.0, 7.3, 0.0, 1.4, 0.28, 1.4)
        else:
            add_box(trim, -0.85, 3.8, 0.2, 0.7, 1.6, 0.18)
        return [stone, trim]
    # Graphic knight: helm, flared cloak, and a planted sword that read in outline.
    add_cylinder(trim, -0.32, 1.55, 0.22, 0.24, 1.55, segs=8, y0=0.78)
    add_cylinder(trim, 0.32, 1.55, 0.22, 0.24, 1.55, segs=8, y0=0.78)
    add_box(trim, -0.34, 0.88, 0.48, 0.54, 0.22, 0.74)
    add_box(trim, 0.34, 0.88, 0.48, 0.54, 0.22, 0.74)
    add_taper(trim, 0.0, 0.16, 0.52, 0.68, 2.28, 4.05, segs=8)
    add_box(stone, 0.0, 2.52, 0.56, 0.95, 0.16, 0.14)
    add_box(stone, 0.0, 3.35, 0.62, 0.62, 0.95, 0.12)
    add_box(trim, -1.28, 4.18, 0.12, 1.15, 0.46, 0.82)
    add_box(trim, 1.28, 4.18, 0.12, 1.15, 0.46, 0.82)
    add_cylinder(trim, -1.05, 3.12, 0.28, 0.18, 1.55, segs=7, y0=2.32)
    add_cylinder(trim, 0.92, 3.48, 0.42, 0.18, 1.2, segs=7, y0=2.88)
    add_cylinder(trim, 0.0, 4.42, 0.12, 0.32, 0.32, segs=8, y0=4.26)
    # Great helm: bucket body, visor slit, brow, and a tall crest.
    add_box(trim, 0.0, 5.32, 0.1, 1.62, 1.58, 1.48)
    add_box(trim, 0.0, 6.22, 0.1, 1.42, 0.28, 1.32)
    add_box(trim, 0.0, 5.62, 0.82, 1.28, 0.18, 0.14)
    add_box(stone, 0.0, 5.18, 0.86, 1.18, 0.18, 0.12)
    add_box(trim, 0.0, 7.15, -0.02, 0.42, 1.7, 1.55)
    add_taper(trim, 0.0, -0.02, 0.34, 0.05, 7.95, 9.45, segs=8)
    # Cloak reads from the front: wide collar, side wings past the arms, floor hem.
    add_box(stone, 0.0, 4.62, -0.08, 4.55, 0.55, 1.35)
    add_box(stone, 0.0, 2.75, -1.35, 4.85, 3.85, 0.48)
    add_rotated_box(stone, -2.55, 2.45, 0.12, 1.05, 4.75, 1.7, 0.28, 0.05)
    add_rotated_box(stone, 2.55, 2.45, 0.12, 1.05, 4.75, 1.7, -0.28, 0.05)
    add_box(stone, 0.0, 1.05, -0.25, 6.35, 0.95, 2.05)
    add_box(trim, 0.0, 0.78, -1.42, 5.55, 0.16, 0.22)
    add_rotated_box(stone, -2.85, 1.65, 0.42, 0.78, 2.85, 1.25, 0.32, 0.0)
    add_rotated_box(stone, 2.85, 1.65, 0.42, 0.78, 2.85, 1.25, -0.32, 0.0)
    # Planted greatsword, held clear of the torso so blade and crossguard read.
    add_box(trim, 3.35, 3.55, 1.35, 0.72, 6.15, 0.24)
    add_box(trim, 3.35, 6.72, 1.35, 3.35, 0.28, 0.28)
    add_box(trim, 3.35, 7.52, 1.35, 0.26, 1.4, 0.26)
    add_box(trim, 3.35, 8.32, 1.35, 0.46, 0.34, 0.46)
    add_box(trim, 2.05, 4.95, 0.95, 0.44, 0.36, 0.34)
    if variant == "b":
        add_box(trim, 0.0, 3.45, -1.28, 1.55, 2.2, 0.14)
    elif variant == "c":
        add_box(trim, -2.25, 3.15, 0.35, 0.18, 2.8, 1.28)
        add_box(trim, -2.25, 4.55, 0.35, 1.1, 0.16, 0.9)
    return [stone, trim]


def build_bell_arch(mode: str) -> list[Mesh]:
    m = mats(mode)
    iron = _mesh("bell_arch_iron", m["iron"])
    stone = _mesh("bell_arch_stone", m["wall"])
    add_box(stone, -3.2, 0.36, 0.0, 1.6, 0.88, 1.6)
    add_box(stone, 3.2, 0.36, 0.0, 1.6, 0.88, 1.6)
    add_box(iron, -3.2, 5.16, 0.0, 0.4, 8.88, 0.4)
    add_box(iron, 3.2, 5.16, 0.0, 0.4, 8.88, 0.4)
    add_box(iron, 0.0, 9.8, 0.0, 6.8, 0.4, 0.4)
    if mode == "finished":
        add_taper(iron, 0.0, 0.0, 0.35, 0.85, 8.55, 7.55, segs=12)
        add_cylinder(iron, 0.0, 7.45, 0.0, 0.95, 0.18, segs=12, y0=7.35)
        add_cylinder(iron, 0.0, 7.15, 0.0, 0.12, 0.4, segs=8, y0=6.95)
        add_box(iron, 0.0, 9.15, 0.0, 0.12, 0.7, 0.12)
        add_box(stone, -3.2, 9.5, 0.0, 1.9, 0.4, 1.9)
        add_box(stone, 3.2, 9.5, 0.0, 1.9, 0.4, 1.9)
        add_box(trim := _mesh("bell_arch_trim", m["trim"]), 0.0, 10.15, 0.0, 7.2, 0.35, 0.7)
        return [iron, stone, trim]
    add_cylinder(iron, 0.0, 8.4, 0.0, 0.7, 1.4, segs=10, y0=7.7)
    return [iron, stone]


def build_vista_tower(mode: str) -> list[Mesh]:
    m = mats(mode)
    wall = _mesh("vista_tower_wall", m["wall"])
    trim = _mesh("vista_tower_trim", m["trim"])
    glow = _mesh("vista_tower_glow", m["glow_w"])
    add_box(wall, 0.0, 20.0, 0.0, 13.2, 40.0, 13.2)
    add_box(wall, -8.8, 17.0, 0.6, 4.6, 34.0, 5.4)
    add_box(wall, 8.9, 18.5, -0.8, 4.4, 37.0, 5.2)
    add_box(trim, 0.0, 40.35, 0.0, 14.4, 1.1, 14.4)
    add_box(wall, 0.0, 47.2, 0.0, 6.6, 12.4, 6.6)
    if mode == "finished":
        rock = _mesh("vista_tower_rock", m["rock"])
        banner = _mesh("vista_tower_banner", m["banner_w"])
        iron = _mesh("vista_tower_iron", m["iron"])
        add_rock(rock, 0.0, -3.5, 2.0, 28.0, 8.0, 22.0, 11)
        add_rock(rock, -12.0, -4.5, -4.0, 12.0, 7.0, 12.0, 17)
        add_rock(rock, 13.0, -4.0, 3.0, 11.0, 6.5, 11.0, 23)
        add_box(wall, -14.8, 19.0, -4.8, 4.2, 38.0, 4.2)
        add_box(wall, 15.0, 20.5, 4.2, 4.0, 41.0, 4.0)
        add_taper(wall, -14.8, -4.8, 2.3, 0.18, 38.0, 45.2, segs=7)
        add_taper(wall, 15.0, 4.2, 2.2, 0.16, 41.0, 48.6, segs=7)
        for sx in (-1.0, 1.0):
            # Flying buttress: outer pier, open air, then a curved flyer into the keep.
            add_box(wall, sx * 23.8, 13.2, 17.6, 4.6, 26.4, 4.8)
            add_box(trim, sx * 23.8, 26.7, 17.6, 5.1, 0.7, 5.3)
            add_taper(trim, sx * 23.8, 17.6, 1.95, 0.16, 27.0, 33.2, segs=6)
            add_swept_beam(trim, (sx * 23.4, 26.2, 17.2), (sx * 16.4, 30.4, 13.6), (sx * 6.8, 28.6, 6.8), 2.15, 1.85, steps=12)
            add_swept_beam(wall, (sx * 23.2, 22.4, 17.0), (sx * 15.6, 24.8, 13.2), (sx * 6.9, 22.8, 6.9), 1.7, 1.45, steps=10)
            add_box(wall, sx * 23.4, 12.6, -16.8, 4.4, 25.2, 4.6)
            add_taper(trim, sx * 23.4, -16.8, 1.8, 0.14, 25.2, 31.0, segs=6)
            add_swept_beam(trim, (sx * 23.0, 24.8, -16.4), (sx * 16.0, 28.8, -12.8), (sx * 6.8, 27.2, -6.8), 2.05, 1.75, steps=12)
            add_swept_beam(wall, (sx * 22.8, 21.2, -16.2), (sx * 15.2, 23.6, -12.4), (sx * 6.9, 21.6, -6.9), 1.6, 1.35, steps=10)
        for x, h in ((-6.6, 13.4), (-4.4, 0.35), (-2.2, 8.8), (0.0, 0.25), (2.2, 12.2), (4.4, 0.55), (6.6, 7.4)):
            add_box(trim, x, 41.3 + h * 0.5, 6.55, 1.55, h, 1.55)
            add_taper(trim, x, 6.55, 0.72, 0.05, 41.3 + h, 44.2 + h, segs=5)
        for x, h in ((-6.2, 0.3), (-3.8, 10.4), (-1.4, 0.45), (1.2, 12.6), (3.6, 0.8), (6.0, 7.6)):
            add_box(trim, x, 41.15 + h * 0.5, -6.55, 1.5, h, 1.5)
            add_taper(trim, x, -6.55, 0.66, 0.05, 41.15 + h, 44.0 + h, segs=5)
        add_box(wall, 6.5, 38.6, 6.15, 2.6, 4.2, 2.3)
        add_box(wall, -6.3, 38.9, -6.1, 2.2, 3.6, 2.1)
        add_box(wall, -3.4, 45.4, 1.0, 2.8, 7.4, 2.4)
        add_box(wall, 2.6, 42.2, -1.6, 1.9, 2.2, 1.7)
        add_box(wall, 5.4, 41.2, 2.4, 2.1, 1.4, 1.8)
        add_taper(wall, -1.0, 0.3, 3.1, 0.35, 53.2, 65.4, segs=8)
        add_box(wall, 3.0, 58.8, -1.4, 2.3, 3.4, 1.8)
        add_box(wall, -4.8, 46.4, -2.2, 1.8, 8.4, 1.5)
        add_taper(trim, 4.8, -3.4, 1.3, 0.08, 41.5, 51.2, segs=6)
        add_box(wall, -1.8, 41.8, 0.4, 3.4, 2.6, 3.2)
        add_box(iron, 0.3, 65.4, -0.2, 0.22, 2.4, 0.22)
        for y in (8.0, 16.0, 24.0, 32.0, 40.0):
            add_box(iron, 0.0, y, 6.68, 12.8, 0.22, 0.16)
            add_box(iron, -6.68, y, 0.0, 0.16, 0.22, 12.8)
            add_box(iron, 6.68, y, 0.0, 0.16, 0.22, 12.8)
        for y in (7.0, 13.0, 19.0, 25.0, 31.0, 37.0, 43.0, 49.0):
            for x in (-4.4, -1.45, 1.45, 4.4):
                add_box(trim, x, y, 6.76, 1.25, 5.1, 0.26)
                add_taper(trim, x, 6.76, 0.64, 0.06, y + 2.55, y + 4.05, segs=5)
                add_box(glow, x, y, 6.84, 0.74, 3.85, 0.16)
        for y in (9.0, 15.0, 21.0, 27.0, 33.0, 39.0, 45.0, 51.0):
            add_box(trim, 6.76, y, 0.0, 0.26, 4.5, 1.2)
            add_box(glow, 6.84, y, 0.0, 0.16, 3.45, 0.7)
            add_box(trim, -6.76, y, 0.0, 0.26, 4.5, 1.2)
            add_box(glow, -6.84, y, 0.0, 0.16, 3.45, 0.7)
            add_box(trim, 0.0, y, -6.76, 1.2, 4.5, 0.26)
            add_box(glow, 0.0, y, -6.84, 0.7, 3.45, 0.16)
        add_banner(banner, -5.2, 34.0, 6.8, 2.0, 6.4, facing="z")
        add_banner(banner, 5.2, 34.0, 6.8, 2.0, 6.4, facing="z")
        return [wall, trim, glow, rock, banner, iron]
    add_box(glow, 0.0, 28.0, 6.8, 0.5, 2.4, 0.2)
    return [wall, trim, glow]


def _portal_ring(mesh: Mesh, cy: float, cz: float, rx: float, ry: float, tube: float, depth: float, segs: int = 20) -> None:
    """Closed vertical ring in the XY plane, facing the south opening."""
    hz = depth * 0.5
    for i in range(segs):
        a0 = i / segs * math.tau
        a1 = (i + 1) / segs * math.tau
        outer0 = (math.cos(a0) * (rx + tube), cy + math.sin(a0) * (ry + tube), cz)
        outer1 = (math.cos(a1) * (rx + tube), cy + math.sin(a1) * (ry + tube), cz)
        inner0 = (math.cos(a0) * max(0.2, rx - tube), cy + math.sin(a0) * max(0.2, ry - tube), cz)
        inner1 = (math.cos(a1) * max(0.2, rx - tube), cy + math.sin(a1) * max(0.2, ry - tube), cz)
        of0 = (outer0[0], outer0[1], cz + hz)
        of1 = (outer1[0], outer1[1], cz + hz)
        ob0 = (outer0[0], outer0[1], cz - hz)
        ob1 = (outer1[0], outer1[1], cz - hz)
        inf0 = (inner0[0], inner0[1], cz + hz)
        inf1 = (inner1[0], inner1[1], cz + hz)
        ib0 = (inner0[0], inner0[1], cz - hz)
        ib1 = (inner1[0], inner1[1], cz - hz)
        mesh.add_quad(of0, ob0, ob1, of1)
        mesh.add_quad(ib0, inf0, inf1, ib1)
        mesh.add_quad(ob0, ib0, ib1, ob1)
        mesh.add_quad(inf0, of0, of1, inf1)


def _jagged_shard(mesh: Mesh, cx: float, cy: float, cz: float, length: float, width: float, depth: float, roll: float) -> None:
    """Closed chipped shard, rolled around Z. Long axis follows local Y. Outward winding."""
    c, s = math.cos(roll), math.sin(roll)

    def rot(x: float, y: float, z: float) -> tuple[float, float, float]:
        return cx + x * c - y * s, cy + x * s + y * c, cz + z

    hw, hd = width * 0.5, depth * 0.5
    # Uneven base and an offset tip so the silhouette reads as torn stone, not a box.
    base = [
        rot(-hw * 0.92, -length * 0.40, -hd * 0.62),
        rot(hw * 0.78, -length * 0.48, -hd),
        rot(hw, -length * 0.28, -hd * 0.15),
        rot(hw * 0.42, -length * 0.36, hd),
        rot(-hw * 0.55, -length * 0.44, hd * 0.72),
    ]
    tip = rot(width * 0.18, length * 0.62, depth * 0.06)
    # Base faces -Y. Side faces wind outward toward the tip.
    mesh.add_tri(base[0], base[1], base[2])
    mesh.add_tri(base[0], base[2], base[3])
    mesh.add_tri(base[0], base[3], base[4])
    for i in range(5):
        mesh.add_tri(base[i], tip, base[(i + 1) % 5])


def _rolled_box(mesh: Mesh, cx: float, cy: float, cz: float, sx: float, sy: float, sz: float, roll: float) -> None:
    """Closed box rolled around Z, for arch stones and claws. Outward winding."""
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    c, s = math.cos(roll), math.sin(roll)

    def rot(x: float, y: float, z: float) -> tuple[float, float, float]:
        return cx + x * c - y * s, cy + x * s + y * c, cz + z

    corners = []
    for z in (-hz, hz):
        for x, y in ((-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)):
            corners.append(rot(x, y, z))
    b = corners[0:4]
    t = corners[4:8]
    mesh.add_quad(t[0], t[1], t[2], t[3])
    mesh.add_quad(b[3], b[2], b[1], b[0])
    mesh.add_quad(b[3], t[3], t[2], b[2])
    mesh.add_quad(b[1], t[1], t[0], b[0])
    mesh.add_quad(b[2], t[2], t[1], b[1])
    mesh.add_quad(b[0], t[0], t[3], b[3])


def _portal_fill(mesh: Mesh, cz: float, half: float, y0: float, y1: float, peak: float, jagged: bool = False) -> None:
    """Filled portal sheet. Bottom is a clean edge, top follows the opening."""
    outline: list[tuple[float, float]] = [(-half, y0), (half, y0), (half, y1)]
    steps = 10
    for i in range(steps + 1):
        x = half - (2.0 * half) * (i / steps)
        arch = (peak - y1) * (1.0 - (abs(x) / max(half, 0.01)) ** 1.25)
        if jagged:
            arch += 0.18 * math.sin(i * 1.7)
        outline.append((x, y1 + arch))
    outline.append((-half, y1))
    cx = 0.0
    cy = (y0 + peak) * 0.5
    span_y = max(peak - y0, 0.01)

    def uv(x: float, y: float) -> tuple[float, float]:
        return ((x / half) * 0.5 + 0.5, (y - y0) / span_y)

    for front, sign in ((True, 1.0), (False, -1.0)):
        z = cz + 0.02 * sign
        center = (cx, cy, z)
        for i in range(len(outline)):
            x0, y_a = outline[i]
            x1, y_b = outline[(i + 1) % len(outline)]
            a = (x0, y_a, z)
            b = (x1, y_b, z)
            if front:
                mesh.add_tri(center, a, b, (uv(cx, cy), uv(x0, y_a), uv(x1, y_b)))
            else:
                mesh.add_tri(center, b, a, (uv(cx, cy), uv(x1, y_b), uv(x0, y_a)))


def _portal_disc(mesh: Mesh, cy: float, cz: float, rx: float, ry: float, segs: int = 28) -> None:
    """Open emissive disc. Lobby face is +Z. UVs cover the swirl texture."""
    front = (0.0, cy, cz + 0.02)
    back = (0.0, cy, cz - 0.02)
    ring_f = []
    ring_b = []
    uvs = []
    for i in range(segs):
        ang = (i / segs) * math.tau
        x = math.cos(ang) * rx
        y = cy + math.sin(ang) * ry
        ring_f.append((x, y, cz + 0.02))
        ring_b.append((x, y, cz - 0.02))
        uvs.append((0.5 + 0.5 * math.cos(ang), 0.5 + 0.5 * math.sin(ang)))
    for i in range(segs):
        j = (i + 1) % segs
        mesh.add_tri(front, ring_f[i], ring_f[j], ((0.5, 0.5), uvs[i], uvs[j]))
        mesh.add_tri(back, ring_b[j], ring_b[i], ((0.5, 0.5), uvs[j], uvs[i]))


def _portal_veil(mesh: Mesh, cy: float, cz: float, width: float, height: float) -> None:
    hw, hh = width * 0.5, height * 0.5
    y0, y1 = cy - hh, cy + hh
    # Full 0-1 UVs so the swirl fills the veil. The lobby-facing sheet is the +Z quad.
    mesh.add_quad((-hw, y1, cz), (hw, y1, cz), (hw, y0, cz), (-hw, y0, cz), uv_scale=1.0)
    mesh.uvs[-6:] = [(0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 1.0), (1.0, 0.0), (0.0, 0.0)]
    mesh.add_quad((-hw, y0, cz + 0.03), (hw, y0, cz + 0.03), (hw, y1, cz + 0.03), (-hw, y1, cz + 0.03), uv_scale=1.0)
    mesh.uvs[-6:] = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 0.0), (1.0, 1.0), (0.0, 1.0)]


def _build_portal(mode: str, cold: bool, z_front: float) -> list[Mesh]:
    m = mats(mode)
    # Dark carved stone frames. Campaign is obsidian; Limitless stays dark iron.
    frame = _mesh("portal_frame", m["iron"] if cold else m["obsidian"])
    iron = _mesh("portal_iron", m["iron"])
    veil = _mesh("portal_veil", m["portal_c"] if cold else m["portal_w"])
    deep = _mesh("portal_deep", m["portal_c_deep"] if cold else m["portal_w_deep"])
    glow = _mesh("portal_glow", m["glow_limitless"] if cold else m["glow_campaign"])
    shards = _mesh("portal_shards", m["shard_limitless"] if cold else m["shard_campaign"])
    cy = 6.35
    finished = mode == "finished"
    if not cold:
        # Campaign: regal pointed arch, carved rune band, crown sigil, chains.
        add_box(frame, -4.08, 5.15, z_front, 0.98, 9.6, 0.92)
        add_box(frame, 4.08, 5.15, z_front, 0.98, 9.6, 0.92)
        add_box(frame, -4.08, 1.05, z_front + 0.08, 1.18, 1.5, 1.0)
        add_box(frame, 4.08, 1.05, z_front + 0.08, 1.18, 1.5, 1.0)
        add_box(frame, 0.0, 0.46, z_front + 0.28, 7.05, 0.32, 0.46)
        steps = 26 if finished else 14
        for i in range(steps):
            t = (i + 0.5) / steps
            x = -3.55 + 7.1 * t
            y = 9.55 + 3.2 * (1.0 - (abs(x) / 3.55) ** 1.35)
            roll = math.atan2(3.2 * 1.35 * (abs(x) / 3.55) ** 0.35 / 3.55, 1.0)
            if x < 0:
                roll = -roll
            _rolled_box(frame, x, y, z_front, 1.5, 1.02, 0.9, roll + math.pi * 0.5)
            if finished:
                _rolled_box(frame, x * 0.9, y - 0.48, z_front + 0.08, 0.82, 0.42, 0.46, roll + math.pi * 0.5)
            if finished and i % 2 == 0:
                add_box(glow, x * 0.82, y + 0.16, z_front + 0.74, 0.16, 0.16, 0.08)
        add_box(frame, 0.0, 12.7, z_front + 0.18, 1.45, 0.85, 0.7)
        add_box(frame, 0.0, 13.05, z_front + 0.12, 0.55, 0.55, 0.5)
        add_box(frame, -0.42, 12.95, z_front + 0.18, 0.28, 0.7, 0.4)
        add_box(frame, 0.42, 12.95, z_front + 0.18, 0.28, 0.7, 0.4)
        if finished:
            add_box(glow, 0.0, 12.7, z_front + 0.52, 0.32, 0.32, 0.08)
            for sx in (-4.28, 4.28):
                for k, yy in enumerate((9.2, 8.15, 7.1, 6.05, 5.0, 3.95)):
                    add_box(iron, sx, yy, z_front + 0.2, 0.18 if k % 2 == 0 else 0.34, 0.34 if k % 2 == 0 else 0.18, 0.18)
    else:
        # Limitless: fractured ring, gaps, shards torn outward, iron claws.
        segs = 20 if finished else 12
        gaps = {2, 3, 9, 14, 15}
        for i in range(segs):
            if i in gaps:
                continue
            ang = (i + 0.5) / segs * math.tau
            jagged = 3.7 + (0.22 if i % 3 == 0 else 0.0) + (0.12 if i % 5 == 0 else 0.0)
            x = math.cos(ang) * jagged
            y = cy + math.sin(ang) * (jagged + 0.75)
            if y > 13.0 or y < 0.75 or abs(x) > 4.15:
                continue
            if abs(x) > 4.05:
                x = 4.05 if x > 0 else -4.05
            _rolled_box(frame, x, y, z_front - 0.05, 1.48, 0.98, 0.84, ang)
            if finished and i % 2 == 0:
                add_box(glow, x * 0.9, cy + (y - cy) * 0.9, z_front + 0.5, 0.08, 0.42, 0.05)
        if finished:
            for ang in (0.4, 1.9, 3.5, 5.1):
                x = math.cos(ang) * 4.05
                y = cy + math.sin(ang) * 4.7
                if 0.8 < y < 12.6 and abs(x) < 4.2:
                    _rolled_box(iron, x, y, z_front + 0.95, 0.22, 1.15, 0.22, ang)
                    _rolled_box(iron, x * 0.92, y, z_front + 1.12, 0.7, 0.18, 0.18, ang + 0.7)
    # Fill the opening. The front sheet sits on the mode trigger plane and is not cut off by a ring.
    # Front sheet fills the opening and stays on the mode trigger plane.
    if cold:
        # Same opening on every layer so deeper sheets cannot show as nested frames.
        fills = (
            (z_front - 0.28, 3.48, 0.46, 11.55),
            (z_front - 0.72, 3.48, 0.46, 11.55),
            (z_front - 0.96, 3.48, 0.46, 11.55),
            (z_front - 1.44, 3.48, 0.46, 11.55),
            (z_front - 1.92, 3.48, 0.46, 11.55),
        )
    else:
        fills = (
            (z_front - 0.28, 3.52, 0.46, 9.45),
            (z_front - 0.72, 3.2, 0.95, 9.15),
            (z_front - 0.96, 2.85, 1.7, 8.7),
            (z_front - 1.44, 2.25, 2.5, 8.05),
            (z_front - 1.92, 1.55, 3.35, 7.2),
        )
    for index, (z, half, y0, y1) in enumerate(fills):
        target = deep if index >= 2 else veil
        peak = y1 + (3.35 if not cold else 0.85)
        _portal_fill(target, z, half, y0, y1, peak, jagged=cold)
    if finished:
        if cold:
            # Five larger shards sit in the ring gaps, torn outward. Kept inside the 10 x 14 opening.
            shard_mesh = frame
            gap_angs = ((2.5 / 20) * math.tau, (3.5 / 20) * math.tau, (9.5 / 20) * math.tau, (14.5 / 20) * math.tau, (15.5 / 20) * math.tau)
            for i, ang in enumerate(gap_angs):
                reach = 3.35
                x = math.cos(ang) * reach
                y = cy + math.sin(ang) * (reach + 0.45)
                y = min(11.4, max(1.8, y))
                x = max(-3.55, min(3.55, x))
                # Local +Y points outward, so each shard reads as torn away from the ring.
                roll = ang - math.pi * 0.5 + (0.16 if i % 2 == 0 else -0.12)
                z = z_front + 0.92 + 0.04 * (i % 2)
                _jagged_shard(shard_mesh, x, y, z, 1.85, 0.88, 0.42, roll)
                _rolled_box(shards, x * 0.98, y, z + 0.24, 0.028, 0.62, 0.022, roll)
        else:
            # Tendrils lick forward past the inner rim, still inside the opening.
            for i, ang in enumerate((0.3, 1.2, 2.2, 3.4, 4.4, 5.5)):
                x = math.cos(ang) * 3.05
                y = cy + math.sin(ang) * 4.15
                add_box(glow, x, y, z_front + 0.72, 0.1, 0.1, 0.4)
            shard_n = 7
            shard_mesh = frame
            for i in range(shard_n):
                ang = (i / shard_n) * math.tau + 0.1
                reach = 4.15
                x = math.cos(ang) * reach
                y = cy + math.sin(ang) * (reach + 0.4)
                y = min(12.4, max(1.2, y))
                x = max(-3.7, min(3.7, x))
                _rolled_box(shard_mesh, x, y, z_front + 1.38 + 0.06 * (i % 3), 0.4, 0.62, 0.28, ang)
                add_box(shards, x, y, z_front + 1.72 + 0.06 * (i % 3), 0.12, 0.12, 0.08)
        # Ground glow ring in front of the portal. Sits above the floor, no collision.
        add_cylinder(glow, 0.0, 0.22, z_front + 1.85, 2.35, 0.05, segs=24, y0=0.18)
    return [frame, iron, veil, deep, glow, shards]


def build_campaign_portal(mode: str) -> list[Mesh]:
    # Front sheet sits 5.4 studs toward the lobby from the gate anchor, on Claude's Campaign trigger.
    return _build_portal(mode, cold=False, z_front=5.68)


def build_limitless_portal(mode: str) -> list[Mesh]:
    # Front sheet sits 8.7 studs toward the lobby from the gate anchor, on Claude's Limitless trigger.
    return _build_portal(mode, cold=True, z_front=8.98)


def _label_face(mesh: Mesh, cy: float, cz: float, width: float, height: float, depth: float) -> None:
    hw, hh, hd = width * 0.5, height * 0.5, depth * 0.5
    x0, x1 = -hw, hw
    y0, y1 = cy - hh, cy + hh
    z0, z1 = cz - hd, cz + hd
    # Front face uses 0-1 UVs so the word fills the sign. Winding matches add_box.
    # Lobby-facing +Z, viewer looking toward -Z: screen-left is -X, so U runs 0 to 1 from -X to +X.
    # Glyph tops are drawn at the top of the PNG. This preview samples that top at V=0,
    # so the top of the sign uses V=0 and the bottom uses V=1.
    mesh.add_quad((x1, y0, z1), (x1, y1, z1), (x0, y1, z1), (x0, y0, z1), uv_scale=1.0)
    mesh.uvs[-6:] = [(1.0, 1.0), (1.0, 0.0), (0.0, 0.0), (1.0, 1.0), (0.0, 0.0), (0.0, 1.0)]
    mesh.add_quad((x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0))
    mesh.add_quad((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1))
    mesh.add_quad((x0, y0, z1), (x0, y1, z1), (x0, y1, z0), (x0, y0, z0))
    mesh.add_quad((x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0))
    mesh.add_quad((x0, y0, z0), (x0, y0, z1), (x1, y0, z1), (x1, y0, z0))


def _build_label(mode: str, cold: bool, z_face: float, y_sign: float) -> list[Mesh]:
    m = mats(mode)
    frame = _mesh("label_frame", m["iron"])
    face = _mesh("label_face", m["label_c"] if cold else m["label_w"])
    glow = _mesh("label_glow", m["glow_limitless"] if cold else m["glow_campaign"])
    # Carved metal sign, separate from the portal surface. No player counts.
    add_box(frame, 0.0, y_sign, z_face, 9.2, 2.25, 0.28)
    add_box(frame, -4.4, y_sign + 1.35, z_face - 0.05, 0.16, 1.7, 0.16)
    add_box(frame, 4.4, y_sign + 1.35, z_face - 0.05, 0.16, 1.7, 0.16)
    add_box(frame, 0.0, y_sign + 2.15, z_face - 0.05, 9.3, 0.16, 0.16)
    if mode == "finished":
        add_box(frame, -4.55, y_sign, z_face + 0.08, 0.22, 2.45, 0.18)
        add_box(frame, 4.55, y_sign, z_face + 0.08, 0.22, 2.45, 0.18)
        add_box(frame, 0.0, y_sign + 1.18, z_face + 0.08, 9.4, 0.16, 0.16)
    # Face sits in front of the frame so the materials are not coplanar.
    _label_face(face, y_sign, z_face + 0.28, 8.5, 1.72, 0.08)
    if mode == "finished":
        add_box(glow, 0.0, y_sign - 1.08, z_face + 0.28, 7.2, 0.08, 0.08)
        add_box(glow, 0.0, y_sign + 1.02, z_face + 0.36, 6.4, 0.05, 0.05)
    return [frame, face, glow]


def build_campaign_label(mode: str) -> list[Mesh]:
    return _build_label(mode, cold=False, z_face=6.15, y_sign=16.45)


def build_limitless_label(mode: str) -> list[Mesh]:
    return _build_label(mode, cold=True, z_face=9.55, y_sign=15.85)


BUILDERS = {
    "terrace_floor": build_terrace_floor,
    "terrace_parapet": build_terrace_parapet,
    "tower_gatehouse": build_tower_gatehouse,
    "limitless_observatory": build_limitless_observatory,
    "tower_bay_1": lambda mode: _bay(mode, 1, False),
    "tower_bay_2": lambda mode: _bay(mode, 2, False),
    "tower_bay_3": lambda mode: _bay(mode, 3, False),
    "tower_bay_4": lambda mode: _bay(mode, 4, False),
    "limitless_bay_1": lambda mode: _bay(mode, 1, True),
    "limitless_bay_2": lambda mode: _bay(mode, 2, True),
    "limitless_bay_3": lambda mode: _bay(mode, 3, True),
    "limitless_bay_4": lambda mode: _bay(mode, 4, True),
    "info_lectern": build_info_lectern,
    "info_stele": build_info_stele,
    "shop_stall": build_shop_stall,
    "dummy_ring": build_dummy_ring,
    "training_dummy": build_training_dummy,
    "knight_statue_a": lambda mode: _statue(mode, "a"),
    "knight_statue_b": lambda mode: _statue(mode, "b"),
    "knight_statue_c": lambda mode: _statue(mode, "c"),
    "bell_arch": build_bell_arch,
    "vista_tower": build_vista_tower,
    "campaign_portal": build_campaign_portal,
    "limitless_portal": build_limitless_portal,
    "campaign_label": build_campaign_label,
    "limitless_label": build_limitless_label,
}


def collisions() -> dict[str, Any]:
    boxes: list[dict[str, Any]] = []

    def add(name: str, center: tuple[float, float, float], size: tuple[float, float, float], turn: float = 0.0) -> None:
        boxes.append(
            {
                "name": name,
                "center": [round(center[0], 3), round(center[1], 3), round(center[2], 3)],
                "size": [round(size[0], 3), round(size[1], 3), round(size[2], 3)],
                "turn": turn,
            }
        )

    add("terrace_floor", (0.0, -FLOOR_T * 0.5, 0.0), (FLOOR_W, FLOOR_T, FLOOR_D))
    hw, hd = FLOOR_W * 0.5, FLOOR_D * 0.5
    add("parapet_north", (0.0, GUARD_H * 0.5, -(hd + WALL_T * 0.5)), (FLOOR_W + WALL_T * 2, GUARD_H, WALL_T))
    add("parapet_south", (0.0, GUARD_H * 0.5, hd + WALL_T * 0.5), (FLOOR_W + WALL_T * 2, GUARD_H, WALL_T))
    add("parapet_west", (-(hw + WALL_T * 0.5), GUARD_H * 0.5, 0.0), (WALL_T, GUARD_H, FLOOR_D))
    add("parapet_east", (hw + WALL_T * 0.5, GUARD_H * 0.5, 0.0), (WALL_T, GUARD_H, FLOOR_D))

    def gate_boxes(prefix: str, gx: float, gz: float) -> None:
        half = DOOR_W * 0.5
        jamb = 3.0
        add(f"{prefix}_left", (gx - (half + jamb * 0.5), 11.0, gz), (jamb, 22.0, 12.0))
        add(f"{prefix}_right", (gx + (half + jamb * 0.5), 11.0, gz), (jamb, 22.0, 12.0))
        add(f"{prefix}_back", (gx, 11.0, gz - 5.0), (DOOR_W + jamb * 2, 22.0, 2.0))
        add(f"{prefix}_lintel", (gx, DOOR_H + 4.0, gz + 5.0), (DOOR_W, 8.0, 2.0))

    gate_boxes("tower_gate", -40.0, -28.0)
    gate_boxes("limitless_gate", 40.0, -28.0)
    add("tower_gate_tower_l", (-48.4, 13.0, -28.0), (4.4, 26.0, 8.0))
    add("tower_gate_tower_r", (-31.6, 13.0, -28.0), (4.4, 26.0, 8.0))

    add("shop_back", (-52.0, 4.2, 20.5), (11.2, 8.0, 0.5))
    add("shop_west", (-57.4, 4.2, 24.0), (0.5, 8.0, 7.2))
    add("shop_counter", (-52.0, 1.3, 26.4), (10.0, 1.8, 1.6))
    add("lectern", (-24.0, 1.8, -4.0), (2.6, 3.6, 1.6))
    add("stele", (24.0, 2.4, -4.0), (2.6, 4.8, 1.4))
    add("statue_a", (-20.0, 3.6, 8.0), (2.6, 7.2, 2.6))
    add("statue_b", (-12.0, 3.6, 8.0), (2.6, 7.2, 2.6))
    add("statue_c", (-4.0, 3.6, 8.0), (2.6, 7.2, 2.6))
    add("bell_post_l", (8.8, 4.8, 8.0), (1.6, 9.6, 1.6))
    add("bell_post_r", (15.2, 4.8, 8.0), (1.6, 9.6, 1.6))
    add("dummy_a", (44.0, 2.6, 24.0), (1.8, 5.2, 1.2))
    add("dummy_b", (52.0, 2.6, 24.0), (1.8, 5.2, 1.2))
    for i in range(8):
        ang = i / 8 * math.tau
        x = 48.0 + math.cos(ang) * 7.4
        z = 24.0 + math.sin(ang) * 7.4
        add(f"dummy_ring_post_{i+1}", (x, 1.5, z), (0.4, 3.0, 0.4))
    return {
        "units": "studs",
        "up": "+Y",
        "north": "-Z",
        "note": "Plain boxes. vista_tower has no collision. Bay pads and dummy ring floor are walkable overlays at most 0.15 high and are omitted.",
        "boxes": boxes,
    }


def layout_doc() -> dict[str, Any]:
    return {
        "concept": "C",
        "name": "Cliffside Bastion",
        "width": 144,
        "depth": 100,
        "grid": 4,
        "north": "-Z",
        "anchors": {k: list(v) for k, v in ANCHORS.items()},
        "placements": {k: list(v) for k, v in PLACEMENTS.items()},
        "training_dummy_asset": "training_dummy",
        "vista_tower_collision": False,
        "doorway": {"width": DOOR_W, "height": DOOR_H},
        "bayReach": BAY_R,
        "bayHeight": BAY_H,
        "portals": {
            "campaign_portal": [-40.0, 0.0, -28.0],
            "limitless_portal": [40.0, 0.0, -28.0],
            "campaign_label": [-40.0, 0.0, -28.0],
            "limitless_label": [40.0, 0.0, -28.0],
            "triggerWidth": 8.0,
            "note": "Visual only. Collision stays in lobby_collisions.json. Player counts stay on bay billboards.",
        },
    }


def export_mode(mode: str) -> dict[str, Any]:
    out_dir = HERE / ("blockout" if mode == "blockout" else "exports")
    out_dir.mkdir(parents=True, exist_ok=True)
    images = {}
    if mode == "finished":
        images = generate_textures(HERE / "textures")
    materials = materials_for(mode)
    report = {"mode": mode, "assets": {}, "triangles": 0}
    for asset_id in ASSET_IDS:
        if asset_id == "limitless_portal":
            # The Limitless portal is authored by scripts/build_limitless_portal.py.
            existing = out_dir / "limitless_portal.glb"
            if not existing.exists():
                raise SystemExit("run scripts/build_limitless_portal.py before rebuilding the lobby kit")
            from glb_io import read_glb

            gltf = read_glb(existing)
            tris = 0
            meshes = []
            materials = []
            for mesh, mat in zip(gltf["meshes"], gltf["materials"]):
                meshes.append(mesh.get("name", ""))
                materials.append(mat.get("name", ""))
                for prim in mesh["primitives"]:
                    tris += gltf["accessors"][prim["indices"]]["count"] // 3
            report["assets"][asset_id] = {"triangles": tris, "meshes": meshes, "materials": materials}
            report["triangles"] += tris
            continue
        raw = [mesh for mesh in BUILDERS[asset_id](mode) if mesh.triangles > 0]
        merged: dict[str, Mesh] = {}
        for mesh in raw:
            dest = merged.get(mesh.material)
            if dest is None:
                dest = Mesh(f"{asset_id}_{mesh.material}", mesh.material)
                merged[mesh.material] = dest
            base = len(dest.positions)
            dest.positions.extend(mesh.positions)
            dest.normals.extend(mesh.normals)
            dest.uvs.extend(mesh.uvs)
            dest.indices.extend(i + base for i in mesh.indices)
        meshes = list(merged.values())
        write_glb(out_dir / f"{asset_id}.glb", meshes, materials, images if mode == "finished" else None)
        tris = sum(mesh.triangles for mesh in meshes)
        report["assets"][asset_id] = {
            "triangles": tris,
            "meshes": [mesh.name for mesh in meshes],
            "materials": [mesh.material for mesh in meshes],
        }
        report["triangles"] += tris
    (HERE / "lobby_collisions.json").write_text(json.dumps(collisions(), indent=2) + "\n", encoding="utf-8")
    (HERE / "lobby_layout.json").write_text(json.dumps(layout_doc(), indent=2) + "\n", encoding="utf-8")
    (out_dir / "TRIANGLES.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--mode", choices=("blockout", "finished"), default="blockout")
    args = parser.parse_args()
    report = export_mode(args.mode)
    print(json.dumps({"mode": report["mode"], "triangles": report["triangles"], "assets": len(report["assets"])}, indent=2))


if __name__ == "__main__":
    main()
