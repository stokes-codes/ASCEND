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
]


def _mesh(name: str, material: str) -> Mesh:
    return Mesh(name, material)


def _png(path: Path, size: int, pixel_fn) -> bytes:
    raw = bytearray()
    for y in range(size):
        raw.append(0)
        for x in range(size):
            r, g, b = pixel_fn(x, y, size)
            raw.extend((r, g, b))

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    path.write_bytes(png)
    return png


def _hash(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1274126177) & 0xFFFFFFFF
    n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
    return (n & 0xFFFFFF) / 16777215.0


def generate_textures(tex_dir: Path) -> dict[str, bytes]:
    tex_dir.mkdir(parents=True, exist_ok=True)

    def stone(base, var, seed, mortar=False):
        def pix(x, y, size):
            n = _hash(x, y, seed)
            m = _hash(x // 8, y // 8, seed + 9)
            t = 0.55 * n + 0.45 * m
            r = int(base[0] + (t - 0.5) * var)
            g = int(base[1] + (t - 0.5) * var)
            b = int(base[2] + (t - 0.5) * var)
            if mortar and (x % 32 < 2 or y % 32 < 2):
                r, g, b = r - 18, g - 18, b - 16
            return (max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))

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
        slab = 74 + int(18 * _hash(sx, sz, 19)) + int(8 * n)
        edge_x = min(local_x, abs(local_x - split), 1.0 - local_x)
        edge_z = min(local_z, abs(local_z - cut), 1.0 - local_z)
        if edge_x < 0.028 or edge_z < 0.03:
            slab -= 20
        wear = 0.0
        for px, pz in ((0.0, 36.0), (-40.0, -28.0), (40.0, -28.0), (-52.0, 24.0)):
            wear = max(wear, max(0.0, 1.0 - math.hypot(wx - px, wz - pz) / 12.0) * 0.28)
        slab = int(slab * (1.0 - 0.1 * wear) + 72 * wear)
        return (max(0, min(255, slab)), max(0, min(255, slab - 2)), max(0, min(255, slab + 4)))

    def rock_pix(x, y, size):
        n = _hash(x, y, 71)
        m = _hash(x // 6, y // 6, 73)
        v = int(62 + 18 * n + 10 * m)
        return (v, v - 2, v + 4)

    def mist_pix(x, y, size):
        n = _hash(x, y, 91)
        v = int(188 + 24 * n)
        return (v - 8, v - 4, min(255, v + 10))

    def banner_pix(base, seed):
        def pix(x, y, size):
            n = _hash(x, y, seed)
            edge = 18 if x < 10 or x > size - 11 or y < 8 else 0
            stripe = 16 if abs(x - size * 0.5) < 10 else 0
            return tuple(max(0, min(255, int(c * (0.72 + 0.28 * n)) - edge + stripe)) for c in base)

        return pix

    specs = {
        "lobby_c_floor.png": (512, floor_pix),
        "lobby_c_wall.png": (512, stone((84, 80, 92), 26, 23, mortar=True)),
        "lobby_c_trim.png": (256, stone((128, 112, 88), 18, 41, mortar=False)),
        "lobby_c_iron.png": (256, iron(7)),
        "lobby_c_wood.png": (256, wood(19)),
        "lobby_c_cloth.png": (256, cloth((92, 48, 78), 29)),
        "lobby_c_obsidian.png": (256, stone((78, 74, 88), 16, 53, mortar=True)),
        "lobby_c_rock.png": (512, rock_pix),
        "lobby_c_mist.png": (256, mist_pix),
        "lobby_c_banner_warm.png": (256, banner_pix((128, 72, 36), 81)),
        "lobby_c_banner_cold.png": (256, banner_pix((62, 58, 118), 83)),
    }
    out = {}
    for name, (size, fn) in specs.items():
        out[name] = _png(tex_dir / name, size, fn)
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
        }
    return {
        "FloorStone": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.04,
            "roughnessFactor": 0.88,
            "texture": "lobby_c_floor.png",
        },
        "WallStone": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.05,
            "roughnessFactor": 0.86,
            "texture": "lobby_c_wall.png",
        },
        "TrimStone": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.12,
            "roughnessFactor": 0.7,
            "texture": "lobby_c_trim.png",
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
            "metallicFactor": 0.2,
            "roughnessFactor": 0.45,
            "texture": "lobby_c_obsidian.png",
        },
        "Rock": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.04,
            "roughnessFactor": 0.92,
            "texture": "lobby_c_rock.png",
        },
        "Mist": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 1.0,
            "texture": "lobby_c_mist.png",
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
            "emissiveFactor": [0.95, 0.58, 0.22],
        },
        "GlowCold": {
            "baseColorFactor": [1, 1, 1, 1],
            "metallicFactor": 0.0,
            "roughnessFactor": 0.35,
            "emissiveFactor": [0.48, 0.68, 1.0],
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
    }


def build_terrace_floor(mode: str) -> list[Mesh]:
    m = mats(mode)
    floor = _mesh("terrace_floor_stone", m["floor"])
    hx, hz = FLOOR_W * 0.5, FLOOR_D * 0.5
    y0, y1 = -FLOOR_T, 0.0
    # Top uses 0-1 UVs and an upward normal so the paving map is the visible face.
    floor.add_tri((-hx, y1, -hz), (hx, y1, hz), (hx, y1, -hz), ((0.0, 0.0), (1.0, 1.0), (1.0, 0.0)))
    floor.add_tri((-hx, y1, -hz), (-hx, y1, hz), (hx, y1, hz), ((0.0, 0.0), (0.0, 1.0), (1.0, 1.0)))
    floor.add_quad((-hx, y0, -hz), (hx, y0, -hz), (hx, y0, hz), (-hx, y0, hz))
    floor.add_quad((-hx, y0, hz), (-hx, y1, hz), (hx, y1, hz), (hx, y0, hz))
    floor.add_quad((hx, y0, -hz), (hx, y1, -hz), (-hx, y1, -hz), (-hx, y0, -hz))
    floor.add_quad((hx, y0, hz), (hx, y1, hz), (hx, y1, -hz), (hx, y0, -hz))
    floor.add_quad((-hx, y0, -hz), (-hx, y1, -hz), (-hx, y1, hz), (-hx, y0, hz))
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
        seed = 3
        for x in range(-70, 71, 6):
            # Cliff tops rise above the 3.5-stud wall and stay under the 6-stud visual cap.
            add_rock(rock, float(x), 1.5, -(hd + WALL_T + 5.2), 7.4, 7.2, 6.2, seed)
            add_rock(rock, float(x) + 2.0, -1.6, hd + WALL_T + 5.0, 6.4, 6.2, 5.4, seed + 4)
            add_rock(rock, float(x) + 1.0, -3.4, -(hd + WALL_T + 8.4), 5.6, 5.0, 4.6, seed + 9)
            seed += 1
        for z in range(-46, 47, 6):
            add_rock(rock, -(hw + WALL_T + 5.0), 0.6, float(z), 5.4, 6.6, 6.6, seed)
            add_rock(rock, hw + WALL_T + 5.0, 0.2, float(z) + 1.5, 5.2, 6.4, 6.4, seed + 7)
            seed += 1
        for x in range(-66, 67, 12):
            add_box(rock, float(x), 4.55, -(hd + WALL_T + 6.8), 5.2, 2.5, 3.2)
            add_box(rock, float(x) + 4.0, 4.15, hd + WALL_T + 6.6, 4.4, 2.1, 2.8)
        for x, mesh_b in ((-28.0, banner_w), (28.0, banner_c)):
            add_box(iron, x, 3.2, -(hd - 0.18), 0.12, 0.12, 0.55)
            add_banner(mesh_b, x, 3.15, -(hd - 0.22), 1.8, 2.4, facing="z")
        # Restrained mist banks beyond the low north wall, clear of the vista tower.
        for x in (-48.0, -24.0, 24.0, 48.0):
            add_box(mist, x, 5.05, -(hd + WALL_T + 10.5), 22.0, 1.5, 4.0)
        return [wall, trim, merlon, rock, banner_w, banner_c, iron, mist]
    return [wall, trim]


def _pointed_arch_stones(trim: Mesh, z: float, spring: float, rise: float, half: float) -> None:
    for side in (-1.0, 1.0):
        for i in range(7):
            t = i / 6
            ax = side * half * (1.0 - t)
            ay = spring + rise * t
            add_oriented_box(trim, ax, ay, z, 1.35, 0.48, 0.42, side * (0.95 - t * 0.95))
    add_box(trim, 0.0, spring + rise + 0.35, z, 1.15, 0.85, 0.46)


def build_limitless_observatory(mode: str) -> list[Mesh]:
    m = mats(mode)
    wall = _mesh("limitless_observatory_Obsidian", m["obsidian"])
    trim = _mesh("limitless_observatory_Iron", m["iron"])
    glow = _mesh("limitless_observatory_GlowCold", m["glow_c"])
    # Round broken dome, open to the sky. Middle stays empty for Claude's stream.
    r_in, r_out = 8.15, 9.85
    segs = 24
    south = math.pi * 0.5
    open_half = 0.72
    for i in range(segs):
        a0 = i / segs * math.tau
        a1 = (i + 1) / segs * math.tau
        mid = (a0 + a1) * 0.5
        in_door = abs(((mid - south + math.pi) % math.tau) - math.pi) < open_half
        if in_door:
            continue
        broken = i in (3, 4, 14, 15, 16)
        wall_top = 10.6 if broken else 15.4
        # Pointed window gap on intact bays.
        if mode == "finished" and not broken and i % 2 == 0:
            add_ring_slice(wall, 0.0, 0.0, r_in, r_out, -0.04, 5.4, a0, a1, steps=2)
            add_ring_slice(wall, 0.0, 0.0, r_in, r_out, 12.6, wall_top, a0, a1, steps=2)
            # Side piers leave a narrow pointed opening.
            add_ring_slice(wall, 0.0, 0.0, r_in, r_out, 5.4, 12.6, a0, a0 + 0.07, steps=1)
            add_ring_slice(wall, 0.0, 0.0, r_in, r_out, 5.4, 12.6, a1 - 0.07, a1, steps=1)
            wx = math.cos(mid) * (r_out + 0.08)
            wz = math.sin(mid) * (r_out + 0.08)
            add_oriented_box(trim, wx, 8.8, wz, 0.22, 6.6, 0.18, mid + math.pi * 0.5)
            add_taper(trim, wx, wz, 0.42, 0.06, 12.2, 13.6, segs=5)
        else:
            add_ring_slice(wall, 0.0, 0.0, r_in, r_out, -0.04, wall_top, a0, a1, steps=2)
    # South pointed doorway, at least 10 wide and open above 12.
    for side in (-1.0, 1.0):
        add_box(wall, side * 6.7, 7.4, 8.3, 2.4, 14.9, 2.2)
        add_box(trim, side * 5.35, 6.2, 9.15, 0.38, 12.2, 0.32)
    _pointed_arch_stones(trim, 9.2, 12.2, 4.6, 5.15)
    add_box(wall, 0.0, 16.6, 8.5, 8.4, 2.2, 1.8)
    # Broken dome shell, open in the middle.
    dome_segs = 16
    for i in range(dome_segs):
        if i in (2, 3, 9, 10):
            continue
        a0 = i / dome_segs * math.tau
        a1 = (i + 1) / dome_segs * math.tau
        add_ring_slice(wall, 0.0, 0.0, 6.4, 9.5, 15.2, 17.4, a0, a1, steps=2, caps=False)
        if i % 2 == 0:
            add_ring_slice(wall, 0.0, 0.0, 4.6, 7.0, 17.2, 19.6, a0, a1, steps=2, caps=True)
            add_ring_slice(trim, 0.0, 0.0, 3.5, 4.8, 19.4, 20.6, a0 + 0.04, a1 - 0.04, steps=1)
    if mode == "finished":
        for i in range(8):
            if i in (1, 6):
                continue
            ang = i / 8 * math.tau + 0.2
            add_oriented_box(
                wall,
                math.cos(ang) * 7.4,
                17.6,
                math.sin(ang) * 7.4,
                0.55,
                4.4,
                1.6,
                ang,
            )
    add_box(glow, -7.6, 9.4, 5.2, 0.32, 0.7, 0.32)
    add_box(glow, 7.6, 9.4, 5.2, 0.32, 0.7, 0.32)
    return [wall, trim, glow]


def build_tower_gatehouse(mode: str) -> list[Mesh]:
    m = mats(mode)
    wall = _mesh("tower_gatehouse_WallStone", m["wall"])
    trim = _mesh("tower_gatehouse_TrimStone", m["trim"])
    iron = _mesh("tower_gatehouse_Iron", m["iron"])
    glow = _mesh("tower_gatehouse_GlowWarm", m["glow_w"])
    banner = _mesh("tower_gatehouse_BannerWarm", m["banner_w"])
    # Pointed arch opening, 10 wide, facing south. No flat wall across the passage.
    add_box(wall, -6.6, 10.4, 0.0, 3.2, 20.9, 10.4)
    add_box(wall, 6.6, 10.4, 0.0, 3.2, 20.9, 10.4)
    add_box(wall, -6.6, 10.4, -5.4, 3.2, 20.9, 2.2)
    add_box(wall, 6.6, 10.4, -5.4, 3.2, 20.9, 2.2)
    # Wall above the pointed arch, kept outside the opening.
    add_box(wall, -3.3, 18.6, 5.1, 3.4, 5.2, 1.8)
    add_box(wall, 3.3, 18.6, 5.1, 3.4, 5.2, 1.8)
    add_box(wall, 0.0, 20.4, 5.1, 3.2, 2.4, 1.8)
    add_box(trim, -5.28, 6.2, 5.35, 0.4, 12.2, 0.34)
    add_box(trim, 5.28, 6.2, 5.35, 0.4, 12.2, 0.34)
    _pointed_arch_stones(trim, 5.45, 12.15, 5.3, 5.2)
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
    return [wall, trim, iron, glow, banner]




def _bay(mode: str, count: int, cold: bool) -> list[Mesh]:
    m = mats(mode)
    pad = _mesh("bay_pad", m["obsidian"] if cold else m["floor"])
    post = _mesh("bay_post", m["iron"] if cold else m["trim"])
    glow = _mesh("bay_glow", m["glow_c"] if cold else m["glow_w"])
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
    # Readable knight silhouette: greaves, cuirass, pauldrons, helm.
    add_box(stone, -0.38, 1.7, 0.05, 0.55, 1.9, 0.6)
    add_box(stone, 0.38, 1.7, 0.05, 0.55, 1.9, 0.6)
    add_box(stone, 0.0, 3.55, 0.0, 1.45, 2.1, 0.95)
    add_box(trim, 0.0, 3.7, 0.42, 1.15, 1.3, 0.16)
    add_box(stone, -0.95, 4.35, 0.0, 0.7, 0.55, 0.7)
    add_box(stone, 0.95, 4.35, 0.0, 0.7, 0.55, 0.7)
    add_box(stone, -0.95, 3.35, 0.05, 0.38, 1.5, 0.4)
    add_box(stone, 0.95, 3.35, 0.05, 0.38, 1.5, 0.4)
    add_box(stone, 0.0, 5.15, 0.0, 0.85, 0.7, 0.85)
    add_taper(stone, 0.0, 0.0, 0.48, 0.28, 5.45, 6.15, segs=12)
    add_box(stone, -0.38, 0.95, 0.28, 0.62, 0.28, 0.7)
    add_box(stone, 0.38, 0.95, 0.28, 0.62, 0.28, 0.7)
    add_box(trim, 0.0, 4.55, 0.0, 1.55, 0.18, 1.05)
    add_box(trim, 0.0, 6.35, 0.0, 0.7, 0.22, 0.7)
    if variant == "a":
        add_box(trim, 1.15, 3.5, 0.15, 0.16, 3.4, 0.16)
        add_box(trim, 1.15, 5.3, 0.15, 0.55, 0.16, 0.16)
        add_box(stone, 0.0, 6.7, 0.0, 0.22, 0.55, 0.7)
    elif variant == "b":
        add_box(trim, -1.05, 3.4, 0.25, 0.18, 2.2, 1.1)
        add_box(trim, 0.0, 6.75, 0.0, 0.18, 0.7, 0.18)
        add_box(stone, 0.0, 4.55, -0.55, 1.2, 1.8, 0.18)
    else:
        add_box(trim, 1.05, 2.9, 0.2, 0.7, 1.5, 0.16)
        add_box(stone, 0.0, 6.65, -0.05, 0.9, 0.35, 0.9)
        add_box(trim, 0.0, 3.2, 0.5, 0.9, 0.9, 0.12)
    add_box(stone, -0.42, 2.55, 0.0, 0.7, 0.35, 0.75)
    add_box(stone, 0.42, 2.55, 0.0, 0.7, 0.35, 0.75)
    add_box(trim, 0.0, 5.55, 0.38, 0.9, 0.22, 0.12)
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
    add_box(wall, 0.0, 20.0, 0.0, 14.0, 40.0, 14.0)
    add_box(wall, -9.2, 16.0, 1.4, 5.4, 32.0, 6.2)
    add_box(wall, 9.4, 18.0, -1.2, 5.0, 36.0, 5.8)
    add_box(trim, 0.0, 40.4, 0.0, 15.2, 1.2, 15.2)
    add_box(wall, 0.0, 48.0, 0.0, 7.2, 14.0, 7.2)
    if mode == "finished":
        rock = _mesh("vista_tower_rock", m["rock"])
        banner = _mesh("vista_tower_banner", m["banner_w"])
        iron = _mesh("vista_tower_iron", m["iron"])
        add_rock(rock, 0.0, -3.5, 2.0, 28.0, 8.0, 22.0, 11)
        add_rock(rock, -12.0, -4.5, -4.0, 12.0, 7.0, 12.0, 17)
        add_rock(rock, 13.0, -4.0, 3.0, 11.0, 6.5, 11.0, 23)
        add_box(wall, -15.4, 18.0, -5.4, 4.6, 36.0, 4.6)
        add_box(wall, 15.6, 20.0, 4.4, 4.4, 40.0, 4.4)
        add_taper(wall, -15.4, -5.4, 2.5, 0.2, 36.0, 42.5, segs=7)
        add_taper(wall, 15.6, 4.4, 2.4, 0.2, 40.0, 47.0, segs=7)
        for sx in (-1.0, 1.0):
            add_oriented_box(wall, sx * 10.4, 16.5, 6.4, 2.0, 18.0, 2.2, sx * 0.35)
            add_oriented_box(wall, sx * 11.6, 10.0, 8.6, 2.4, 8.0, 2.6, sx * 0.55)
            add_box(wall, sx * 12.4, 4.2, 10.2, 2.8, 8.4, 3.0)
        for x, h in ((-5.4, 2.6), (-2.2, 1.4), (2.6, 2.2), (5.2, 0.8)):
            add_box(trim, x, 41.2 + h * 0.5, 6.6, 1.4, h, 1.2)
        for x, h in ((-4.6, 1.1), (1.4, 2.4), (4.8, 1.6)):
            add_box(trim, x, 41.0 + h * 0.5, -6.6, 1.3, h, 1.2)
        add_taper(wall, 0.0, 0.0, 3.6, 0.7, 55.0, 63.5, segs=8)
        add_box(wall, 1.6, 64.2, -0.8, 2.0, 2.6, 1.6)
        add_box(iron, 0.5, 66.0, -0.3, 0.2, 1.8, 0.2)
        for y in (14.0, 22.0, 30.0, 38.0):
            for x in (-2.6, 2.6):
                add_box(trim, x, y, 7.12, 0.85, 4.2, 0.2)
                add_taper(trim, x, 7.12, 0.46, 0.06, y + 2.1, y + 3.3, segs=5)
                add_box(glow, x, y, 7.02, 0.32, 3.1, 0.1)
        add_banner(banner, -5.4, 34.0, 7.2, 2.0, 6.4, facing="z")
        add_banner(banner, 5.4, 34.0, 7.2, 2.0, 6.4, facing="z")
        return [wall, trim, glow, rock, banner, iron]
    add_box(glow, 0.0, 28.0, 7.2, 0.5, 2.4, 0.2)
    return [wall, trim, glow]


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
