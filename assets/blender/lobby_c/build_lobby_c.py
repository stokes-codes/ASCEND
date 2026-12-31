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

from glb_io import Mesh, add_box, add_cylinder, add_disc, write_glb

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
WALL_T, WALL_H, GUARD_H = 2.0, 8.0, 16.0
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

    specs = {
        "lobby_c_floor.png": (512, stone((38, 36, 42), 22, 11, mortar=True)),
        "lobby_c_wall.png": (512, stone((42, 40, 51), 26, 23, mortar=True)),
        "lobby_c_trim.png": (256, stone((90, 78, 62), 18, 41, mortar=False)),
        "lobby_c_iron.png": (256, iron(7)),
        "lobby_c_wood.png": (256, wood(19)),
        "lobby_c_cloth.png": (256, cloth((92, 48, 78), 29)),
        "lobby_c_obsidian.png": (256, stone((20, 19, 26), 14, 53, mortar=False)),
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
        "glow_w": "GlowWarm",
        "glow_c": "GlowCold",
    }


def build_terrace_floor(mode: str) -> list[Mesh]:
    m = mats(mode)
    floor = _mesh("terrace_floor_stone", m["floor"])
    add_box(floor, 0.0, -FLOOR_T * 0.5, 0.0, FLOOR_W, FLOOR_T, FLOOR_D)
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
        for x in range(-68, 69, 8):
            add_box(merlon, float(x), WALL_H + 1.15, -(hd + WALL_T * 0.5), 2.4, 1.3, WALL_T - 0.2)
            add_box(merlon, float(x), WALL_H + 1.15, hd + WALL_T * 0.5, 2.4, 1.3, WALL_T - 0.2)
        for z in range(-44, 45, 8):
            add_box(merlon, -(hw + WALL_T * 0.5), WALL_H + 1.15, float(z), WALL_T - 0.2, 1.3, 2.4)
            add_box(merlon, hw + WALL_T * 0.5, WALL_H + 1.15, float(z), WALL_T - 0.2, 1.3, 2.4)
        return [wall, trim, merlon]
    return [wall, trim]


def _gate_shell(mode: str, cold: bool) -> list[Mesh]:
    m = mats(mode)
    wall = _mesh("gate_wall", m["obsidian"] if cold else m["wall"])
    trim = _mesh("gate_trim", m["trim"] if not cold else m["iron"])
    iron = _mesh("gate_iron", m["iron"])
    glow = _mesh("gate_glow", m["glow_c"] if cold else m["glow_w"])
    # Opening 10 wide, 14 high, facing south (+Z). Depth 12.
    half = DOOR_W * 0.5
    depth = 12.0
    jamb = 3.0
    # Left / right masses
    add_box(wall, -(half + jamb * 0.5), 10.96, 0.0, jamb, 22.08, depth)
    add_box(wall, half + jamb * 0.5, 10.96, 0.0, jamb, 22.08, depth)
    # Back wall behind the opening
    add_box(wall, 0.0, 10.96, -(depth * 0.5 - 1.0), DOOR_W + jamb * 2, 22.08, 2.0)
    # Lintel above the opening, sitting on the jambs
    add_box(wall, 0.0, DOOR_H + 4.0, depth * 0.5 - 1.0, DOOR_W, 8.0, 2.0)
    # Trim proud of the opening, not coplanar with wall faces
    add_box(trim, -(half + 0.18), DOOR_H * 0.5, depth * 0.5 + 0.12, 0.36, DOOR_H, 0.28)
    add_box(trim, half + 0.18, DOOR_H * 0.5, depth * 0.5 + 0.12, 0.36, DOOR_H, 0.28)
    add_box(trim, 0.0, DOOR_H + 0.22, depth * 0.5 + 0.12, DOOR_W + 0.7, 0.4, 0.28)
    if cold:
        # Broken observatory crown
        add_box(wall, -6.4, 23.4, -1.2, 3.2, 2.8, 3.2)
        add_box(wall, 6.2, 24.2, -0.6, 2.6, 4.4, 2.6)
        add_cylinder(glow, 0.0, 16.5, -1.0, 1.1, 8.0, segs=10, y0=12.4)
        add_box(iron, 0.0, 22.2, 0.0, 8.0, 0.4, 8.0)
    else:
        # Gatehouse towers and chain bar
        add_box(wall, -8.4, 12.96, 0.0, 4.4, 26.08, 8.0)
        add_box(wall, 8.4, 12.96, 0.0, 4.4, 26.08, 8.0)
        add_box(iron, 0.0, 12.6, 5.4, 9.2, 0.28, 0.28)
        add_box(glow, -8.4, 20.4, 4.2, 0.7, 0.9, 0.7)
        add_box(glow, 8.4, 20.4, 4.2, 0.7, 0.9, 0.7)
    return [wall, trim, iron, glow]


def build_tower_gatehouse(mode: str) -> list[Mesh]:
    meshes = _gate_shell(mode, cold=False)
    for mesh in meshes:
        mesh.name = mesh.name.replace("gate_", "tower_gatehouse_")
    return meshes


def build_limitless_observatory(mode: str) -> list[Mesh]:
    meshes = _gate_shell(mode, cold=True)
    for mesh in meshes:
        mesh.name = mesh.name.replace("gate_", "limitless_observatory_")
    return meshes


def _bay(mode: str, count: int, cold: bool) -> list[Mesh]:
    m = mats(mode)
    pad = _mesh("bay_pad", m["obsidian"] if cold else m["floor"])
    post = _mesh("bay_post", m["iron"] if cold else m["trim"])
    glow = _mesh("bay_glow", m["glow_c"] if cold else m["glow_w"])
    add_cylinder(pad, 0.0, 0.0, 0.0, BAY_R, BAY_H + 0.02, segs=16, y0=-0.02)
    # Count markers sit north of the pad so the 3.5-stud stand circle stays clear.
    span = 1.8
    start = -((count - 1) * span) * 0.5
    for i in range(count):
        x = start + i * span
        z = -(BAY_R + 1.15)
        add_cylinder(post, x, 1.7, z, 0.38, 3.48, segs=8, y0=-0.08)
        if cold:
            add_cylinder(glow, x, 3.85, z, 0.22, 0.9, segs=6, y0=3.4)
        else:
            add_cylinder(post, x, 3.55, z, 0.5, 0.28, segs=8, y0=3.4)
            add_cylinder(glow, x, 3.95, z, 0.28, 0.5, segs=8, y0=3.68)
    return [pad, post, glow]


def build_info_lectern(mode: str) -> list[Mesh]:
    m = mats(mode)
    wood = _mesh("info_lectern_wood", m["wood"])
    trim = _mesh("info_lectern_trim", m["trim"])
    add_box(wood, 0.0, 0.16, 0.0, 2.4, 0.48, 1.6)
    add_box(wood, 0.0, 1.66, 0.0, 0.5, 2.68, 0.5)
    add_box(wood, 0.0, 3.15, 0.15, 2.6, 0.28, 1.5)
    add_box(trim, 0.0, 3.55, 0.55, 2.2, 1.5, 0.12)
    return [wood, trim]


def build_info_stele(mode: str) -> list[Mesh]:
    m = mats(mode)
    stone = _mesh("info_stele_stone", m["obsidian"])
    trim = _mesh("info_stele_trim", m["iron"])
    add_box(stone, 0.0, 0.21, 0.0, 2.6, 0.58, 1.4)
    add_box(stone, 0.0, 2.56, 0.0, 1.8, 4.28, 0.5)
    add_box(trim, 0.0, 2.7, 0.32, 1.4, 2.4, 0.1)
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
    return [wood, cloth, stone, glow]


def build_dummy_ring(mode: str) -> list[Mesh]:
    m = mats(mode)
    floor = _mesh("dummy_ring_floor", m["wood"])
    iron = _mesh("dummy_ring_iron", m["iron"])
    add_cylinder(floor, 0.0, 0.0, 0.0, 8.0, RING_H + 0.02, segs=20, y0=-0.02)
    for i in range(8):
        ang = i / 8 * math.tau
        x, z = math.cos(ang) * 7.4, math.sin(ang) * 7.4
        add_cylinder(iron, x, 1.5, z, 0.18, 3.08, segs=6, y0=-0.08)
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
    return [wood, cloth]


def _statue(mode: str, variant: str) -> list[Mesh]:
    m = mats(mode)
    stone = _mesh(f"knight_statue_{variant}_stone", m["wall"])
    trim = _mesh(f"knight_statue_{variant}_trim", m["trim"])
    add_box(stone, 0.0, 0.36, 0.0, 2.6, 0.88, 2.6)
    add_box(stone, 0.0, 3.36, 0.0, 1.6, 5.28, 1.2)
    add_box(stone, 0.0, 6.5, 0.0, 1.1, 1.2, 1.1)
    if variant == "a":
        add_box(trim, 0.9, 4.4, 0.0, 0.28, 3.2, 0.28)
    elif variant == "b":
        add_box(trim, 0.0, 7.3, 0.0, 1.4, 0.28, 1.4)
    else:
        add_box(trim, -0.85, 3.8, 0.2, 0.7, 1.6, 0.18)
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
    add_cylinder(iron, 0.0, 8.4, 0.0, 0.7, 1.4, segs=10, y0=7.7)
    return [iron, stone]


def build_vista_tower(mode: str) -> list[Mesh]:
    m = mats(mode)
    wall = _mesh("vista_tower_wall", m["wall"])
    trim = _mesh("vista_tower_trim", m["trim"])
    glow = _mesh("vista_tower_glow", m["glow_w"])
    add_box(wall, 0.0, 17.96, 0.0, 18.0, 36.08, 18.0)
    add_box(wall, -10.0, 13.96, 2.0, 8.0, 28.08, 8.0)
    add_box(wall, 10.0, 15.96, -2.0, 7.0, 32.08, 7.0)
    add_box(trim, 0.0, 37.0, 0.0, 20.0, 2.0, 20.0)
    add_box(wall, 0.0, 46.0, 0.0, 8.0, 16.0, 8.0)
    add_box(glow, 0.0, 28.0, 9.2, 1.4, 2.2, 0.3)
    add_box(glow, -4.0, 22.0, 9.2, 1.2, 1.8, 0.3)
    add_box(glow, 4.0, 24.0, 9.2, 1.2, 1.8, 0.3)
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
