"""ART-07 Batch 3 — Procedural Blender 4.x/5.x generator for 3 Forgotten Depths enemies.

Matches ART-07 Roster Plan (#125):
  1. KilnReaver   (Melee bruiser, F11-F24)   -- V-torso w/ chimney vents & twin spiked furnace gauntlets
  2. CinderScribe (Ranged caster, F12-F24)   -- slender scribe w/ dorsal caged tablet & stylus-dagger
  3. SlagSower    (Area-control, F9-F19)     -- squat kiln tender w/ slung iron slag ladle

Built on the single-source PART_SHAPES architecture verified in #126 @ b34dbb2 & #161 @ 65e2b15:
  - Single-source PART_SHAPES drives both Blender geometry and exact pre-bevel rotated-shape bounds.
  - Emits plannedWeldOffsetRoblox, plannedWeldOffsetFromParentLimbRoblox, and accessoryPivotMinusParentPivotRoblox.
  - Zero self-parenting Chest (all Chest -> Torso); all tell glows exposed outside opaque geometry.
  - Verified Blender handedness: faces -Y (turns 180 deg Y in-game to face -Z), so
    Blender LeftArm (X < 0) = game RightArm, Blender RightArm (X > 0) = game LeftArm.
  - Zero .luau, zero animation clips, zero yellow/gold tells, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender needed):
    python3 assets/blender/gemini/validate_art07_batch3.py
    python3 assets/blender/gemini/art07_batch3_enemies.py --enemy all --print-blockout-json

Headless Blender 5.3.1 example:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/art07_batch3_enemies.py -- \
      --enemy all --out-dir /tmp/ascend-test/art07_batch3 --seed 2026
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import math
from pathlib import Path
import struct
import sys
from typing import Any, Sequence, Union
import zlib

try:
    import bmesh  # type: ignore[import-not-found]
    import bpy  # type: ignore[import-not-found]
    from mathutils import Euler, Matrix, Vector  # type: ignore[import-not-found]

    IN_BLENDER = True
except ImportError:
    bmesh = None  # type: ignore[assignment]
    bpy = None  # type: ignore[assignment]
    Euler = Matrix = Vector = None  # type: ignore[assignment]
    IN_BLENDER = False


DEFAULT_ENEMIES = ("kiln_reaver", "cinder_scribe", "slag_sower")
BoxShape = tuple[str, tuple[float, float, float], tuple[float, float, float], tuple[float, float, float], int]
CylShape = tuple[str, tuple[float, float, float], float, float, int, tuple[float, float, float], int]
ShapeEntry = Union[BoxShape, CylShape]


def _box(center: tuple[float, float, float], size: tuple[float, float, float], rot: tuple[float, float, float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> BoxShape:
    return ("box", center, size, rot, mat_idx)


def _cyl(center: tuple[float, float, float], radius: float, depth: float, segs: int = 8, rot: tuple[float, float, float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> CylShape:
    return ("cyl", center, radius, depth, segs, rot, mat_idx)


def _biped_leg(sx: float, thigh_h: float, boot_h: float, w: float, d: float) -> tuple[ShapeEntry, ...]:
    return (
        _box((sx, 0.0, boot_h + thigh_h * 0.5), (w, d, thigh_h), mat_idx=0),
        _box((sx, -0.08, boot_h * 0.5), (w * 1.08, d * 1.24, boot_h), mat_idx=1),
    )


def _reaver_arm(sx: float) -> tuple[ShapeEntry, ...]:
    return (
        _box((sx, 0.0, 4.78), (0.94, 0.98, 1.32), mat_idx=1),        # heavy shoulder cuff
        _box((sx * 1.04, -0.06, 3.68), (0.86, 0.90, 1.15), mat_idx=0), # thick bicep
        _box((sx * 1.06, -0.18, 2.58), (1.06, 1.18, 1.18), mat_idx=1), # oversized furnace gauntlet
    )


PART_SHAPES: dict[str, dict[str, tuple[ShapeEntry, ...]]] = {
    "kiln_reaver": {
        "Torso": (
            _box((0.0, 0.06, 3.90), (2.48, 1.36, 2.75), mat_idx=0),       # broad V-shaped torso
            _box((0.0, 0.0, 2.35), (1.92, 1.18, 0.85), mat_idx=1),        # narrow waist belt
            _box((0.0, 0.04, 5.25), (2.78, 1.44, 0.62), mat_idx=1),       # shoulder yoke
            _cyl((-1.08, 0.52, 5.72), 0.24, 1.22, segs=6, mat_idx=1),     # left chimney vent
            _cyl((1.08, 0.52, 5.72), 0.24, 1.22, segs=6, mat_idx=1),      # right chimney vent
        ),
        "Head": (
            _box((0.0, -0.10, 6.18), (1.06, 1.08, 1.28), mat_idx=0),
            _box((0.0, -0.60, 6.14), (0.72, 0.22, 0.82), mat_idx=1),
            _box((0.0, -0.12, 6.94), (0.94, 0.98, 0.32), mat_idx=1),      # maxZ=7.10
        ),
        "LeftArm": _reaver_arm(-1.66),
        "RightArm": _reaver_arm(1.66),
        "LeftLeg": _biped_leg(-0.68, 1.62, 0.42, 0.78, 0.86),             # feet flush at Z=0.000
        "RightLeg": _biped_leg(0.68, 1.62, 0.42, 0.78, 0.86),
        # Exposed forward of torso yoke (minY=-0.88 < Torso minY=-0.71)
        "Chest": (_box((0.0, -0.72, 3.95), (0.56, 0.32, 0.78), mat_idx=0),),
        # Exposed furnace gauntlet knuckles protruding past fists (front minY=-0.92 < -0.77, outer X)
        "LeftGauntletGlow": (_box((-1.80, -0.34, 2.48), (1.16, 1.16, 0.48), mat_idx=0),),
        "RightGauntletGlow": (_box((1.80, -0.34, 2.48), (1.16, 1.16, 0.48), mat_idx=0),),
    },
    "cinder_scribe": {
        "Torso": (
            _box((0.0, 0.02, 3.55), (1.28, 0.84, 2.45), mat_idx=0),       # slender vertical frame
            _box((0.0, 0.0, 2.05), (1.46, 0.92, 1.32), mat_idx=0),        # long narrow skirt
            _box((0.0, 0.02, 4.82), (1.52, 0.88, 0.48), mat_idx=1),       # narrow collar
        ),
        "Head": (
            _box((0.0, -0.06, 5.68), (0.82, 0.88, 1.24), mat_idx=0),
            _box((0.0, -0.46, 5.64), (0.52, 0.18, 0.80), mat_idx=1),      # parchment-stone mask
            _box((0.0, -0.08, 6.38), (0.66, 0.72, 0.24), mat_idx=1),      # maxZ=6.50
        ),
        "LeftArm": (
            _box((-0.94, 0.0, 4.18), (0.44, 0.46, 1.18), mat_idx=0),
            _box((-0.98, -0.10, 3.16), (0.38, 0.42, 0.96), mat_idx=1),
        ),
        "RightArm": (
            _box((0.94, 0.0, 4.18), (0.44, 0.46, 1.18), mat_idx=0),
            _box((0.98, -0.10, 3.16), (0.38, 0.42, 0.96), mat_idx=1),
        ),
        "LeftLeg": _biped_leg(-0.34, 1.28, 0.30, 0.42, 0.54),             # feet flush at Z=0.000
        "RightLeg": _biped_leg(0.34, 1.28, 0.30, 0.42, 0.54),
        # Caged ledger/tablet clearly behind Torso (maxY=0.46) and arms (maxY=0.23): minY=0.66 -> +0.20 clear!
        "BackTablet": (
            _box((0.0, 0.84, 4.15), (1.72, 0.36, 2.52), mat_idx=0),
            _box((0.0, 0.84, 5.45), (1.84, 0.40, 0.24), mat_idx=1),
            _box((0.0, 0.84, 2.85), (1.84, 0.40, 0.24), mat_idx=1),
            _box((-0.82, 0.84, 4.15), (0.20, 0.40, 2.60), mat_idx=1),
            _box((0.82, 0.84, 4.15), (0.20, 0.40, 2.60), mat_idx=1),
        ),
        # Exposed forward of torso (minY=-0.62 < Torso minY=-0.46)
        "Chest": (_box((0.0, -0.48, 3.65), (0.32, 0.28, 0.58), mat_idx=0),),
        # Stylus-dagger tell strip mounted on Blender LeftArm (-X = game RightArm), clearly visible
        "StylusGlow": (_box((-1.08, -0.58, 3.12), (0.16, 0.92, 0.22), mat_idx=0),),
    },
    "slag_sower": {
        "Torso": (
            _box((0.0, 0.04, 3.18), (2.06, 1.24, 2.25), mat_idx=0),       # squat furnace-apron body
            _box((0.0, 0.0, 2.02), (1.84, 1.14, 0.72), mat_idx=1),
            _box((0.0, 0.02, 4.44), (2.26, 1.30, 0.54), mat_idx=1),
        ),
        "Head": (
            _box((0.0, -0.10, 5.26), (1.02, 1.06, 1.22), mat_idx=0),
            _box((0.0, -0.58, 5.22), (0.68, 0.20, 0.74), mat_idx=1),
            _box((0.0, -0.12, 6.02), (0.98, 1.02, 0.36), mat_idx=1),      # broad cowl brim (maxZ=6.20)
        ),
        "LeftArm": (
            _box((-1.36, 0.0, 3.92), (0.64, 0.68, 1.22), mat_idx=0),
            _box((-1.42, -0.12, 2.86), (0.58, 0.64, 1.04), mat_idx=1),
        ),
        "RightArm": (
            _box((1.36, 0.0, 3.92), (0.64, 0.68, 1.22), mat_idx=0),
            _box((1.42, -0.12, 2.86), (0.58, 0.64, 1.04), mat_idx=1),
        ),
        "LeftLeg": _biped_leg(-0.56, 1.48, 0.38, 0.68, 0.76),             # feet flush at Z=0.000
        "RightLeg": _biped_leg(0.56, 1.48, 0.38, 0.68, 0.76),
        # Slung iron slag ladle mounted on Blender LeftArm (-X = game RightArm)
        "SlagLadle": (
            _box((-1.42, -0.68, 2.68), (0.20, 1.48, 0.20), (0.0, 0.0, 0.0), mat_idx=1),  # ladle handle
            _cyl((-1.42, -1.52, 2.52), 0.48, 0.56, segs=8, mat_idx=1),                   # slag cup (top Z=2.80)
        ),
        # Exposed forward of torso (minY=-0.81 < Torso minY=-0.68)
        "Chest": (_box((0.0, -0.65, 3.25), (0.48, 0.32, 0.64), mat_idx=0),),
        # Exposed slag glow mounding cleanly above ladle rim (maxZ=3.02 > 2.80, radius 0.42)
        "LadleGlow": (_cyl((-1.42, -1.52, 2.86), 0.42, 0.32, segs=8, mat_idx=0),),
    },
}


@dataclass(frozen=True)
class PartSpec:
    name: str
    parent_limb: str
    pivot_blender: tuple[float, float, float]
    planned_tris: int
    textured: bool
    emissive: bool = False
    glow_slot: str | None = None
    resting_color_hex: str | None = None
    pivot_note: str = ""


@dataclass(frozen=True)
class EnemySpec:
    enemy_id: str
    display_name: str
    role: str
    is_elite: bool
    floors_proposed: str
    triangle_budget: int
    texture_budget: int
    palette: dict[str, str]
    parts: tuple[PartSpec, ...]
    animation_poses: dict[str, str]


ENEMY_SPECS: dict[str, EnemySpec] = {
    "kiln_reaver": EnemySpec(
        enemy_id="kiln_reaver",
        display_name="KilnReaver",
        role="Melee bruiser (chimney vents + spiked gauntlets)",
        is_elite=False,
        floors_proposed="11-24",
        triangle_budget=3500,
        texture_budget=4,
        palette={
            "kiln_iron": "#352F33",
            "plate": "#50474B",
            "soot_trim": "#74625A",
            "chest_ember": "#B8491C",
            "gauntlet_rest": "#3D3539",
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.90), 880, True, pivot_note="V-shaped torso w/ twin dorsal chimney vents"),
            PartSpec("Head", "Head", (0.0, -0.10, 5.56), 420, True, pivot_note="vented bruiser helm"),
            PartSpec("LeftArm", "LeftArm", (-1.66, 0.0, 4.95), 420, True, pivot_note="left furnace-gauntlet arm (game RightArm after 180 deg Y turn)"),
            PartSpec("RightArm", "RightArm", (1.66, 0.0, 4.95), 420, True, pivot_note="right furnace-gauntlet arm (game LeftArm after 180 deg Y turn)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.68, 0.0, 2.04), 290, True, pivot_note="thick slag-encrusted boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.68, 0.0, 2.04), 290, True, pivot_note="thick slag-encrusted boot flush at Z=0.000"),
            PartSpec("Chest", "Torso", (0.0, -0.72, 3.95), 56, False, True, "ChestEmber", "#B8491C", "exposed kiln grate core (parent=Torso)"),
            PartSpec("LeftGauntletGlow", "LeftArm", (-1.66, 0.0, 4.95), 62, False, False, "LeftGauntletGlow", "#FFFFFF", "exposed left gauntlet knuckle tell (tint #E21E34)"),
            PartSpec("RightGauntletGlow", "RightArm", (1.66, 0.0, 4.95), 62, False, False, "RightGauntletGlow", "#FFFFFF", "exposed right gauntlet knuckle tell (tint #E21E34)"),
        ),
        animation_poses={
            "idle": "prizefighter stance, elbows out, slow chimney exhaust rhythm",
            "move": "grounded stomping shuffle, minimal bob",
            "attack": "locks both gauntlets high -> circular twin furnace slam (crimson #E21E34)",
            "recovery": "arms shake out low, vents exhale quiet soot wisps",
            "stagger": "crossed arms knocked wide, chest grate exposed",
            "defeat": "tips forward, vents extinguish, collapses to cooling cinder",
        },
    ),
    "cinder_scribe": EnemySpec(
        enemy_id="cinder_scribe",
        display_name="CinderScribe",
        role="Ranged caster (caged dorsal ledger + stylus-dagger)",
        is_elite=False,
        floors_proposed="12-24",
        triangle_budget=3500,
        texture_budget=4,
        palette={
            "robe": "#2A2E38",
            "iron": "#464C59",
            "parchment_trim": "#8B93A3",
            "chest_blue": "#4B7AA8",
            "stylus_rest": "#363D4A",
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.55), 760, True, pivot_note="slender vertical caster frame"),
            PartSpec("Head", "Head", (0.0, -0.06, 5.08), 390, True, pivot_note="pale-masked scribe helm"),
            PartSpec("LeftArm", "LeftArm", (-0.94, 0.0, 4.62), 240, True, pivot_note="stylus arm (-X = game RightArm after 180 deg Y turn)"),
            PartSpec("RightArm", "RightArm", (0.94, 0.0, 4.62), 240, True, pivot_note="off-hand arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.34, 0.0, 1.58), 210, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.34, 0.0, 1.58), 210, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("BackTablet", "Torso", (0.0, 0.84, 4.15), 610, True, pivot_note="caged dorsal ledger clear +0.20 Y behind Torso/arms"),
            PartSpec("Chest", "Torso", (0.0, -0.48, 3.65), 56, False, True, "ChestBlue", "#4B7AA8", "exposed cold-blue rune core (parent=Torso)"),
            PartSpec("StylusGlow", "LeftArm", (-0.94, 0.0, 4.62), 64, False, False, "StylusGlow", "#FFFFFF", "exposed stylus blade tell on LeftArm (tint #78CEFF)"),
        ),
        animation_poses={
            "idle": "erect posture, tablet steady behind spine, stylus arm poised",
            "move": "smooth hovering drift with gentle vertical cadence",
            "attack": "rapid horizontal glyph trace -> frost-blue (#78CEFF) line volley",
            "recovery": "lowers stylus to chest, brief punish window",
            "stagger": "shoulders snap back, stylus dips wide",
            "defeat": "tablet cracks into dust squares, figure fades downward",
        },
    ),
    "slag_sower": EnemySpec(
        enemy_id="slag_sower",
        display_name="SlagSower",
        role="Area-control (slung iron slag hopper ladle)",
        is_elite=False,
        floors_proposed="9-19",
        triangle_budget=3500,
        texture_budget=4,
        palette={
            "apron": "#2E2726",
            "iron": "#4D4441",
            "copper_trim": "#7A5D52",
            "chest_ember": "#B8491C",
            "ladle_rest": "#3A3230",
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.18), 840, True, pivot_note="squat furnace-apron frame"),
            PartSpec("Head", "Head", (0.0, -0.10, 4.72), 420, True, pivot_note="broad-brimmed protective foundry cowl"),
            PartSpec("LeftArm", "LeftArm", (-1.36, 0.0, 4.38), 310, True, pivot_note="ladle arm (-X = game RightArm after 180 deg Y turn)"),
            PartSpec("RightArm", "RightArm", (1.36, 0.0, 4.38), 290, True, pivot_note="counterweight arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.56, 0.0, 1.86), 280, True, pivot_note="heavy boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.56, 0.0, 1.86), 280, True, pivot_note="heavy boot flush at Z=0.000"),
            PartSpec("SlagLadle", "LeftArm", (-1.36, 0.0, 4.38), 400, True, pivot_note="long-handled iron slag ladle on Blender LeftArm"),
            PartSpec("Chest", "Torso", (0.0, -0.65, 3.25), 56, False, True, "ChestEmber", "#B8491C", "exposed kiln ember core (parent=Torso)"),
            PartSpec("LadleGlow", "LeftArm", (-1.36, 0.0, 4.38), 64, False, False, "LadleGlow", "#FFFFFF", "exposed slag mound above cup rim (tint #FF5C1C)"),
        ),
        animation_poses={
            "idle": "wide grounded stance, ladle level at hip height",
            "move": "waddling deliberate march, ladle swings smoothly forward",
            "attack": "pulls ladle back -> arcs molten ember (#FF5C1C) puddle onto floor marker",
            "recovery": "ladle dipped low empty, open shoulder punish",
            "stagger": "tilts sideways, ladle shakes empty",
            "defeat": "ladle drops flat, embers cool to grey slag",
        },
    ),
}


def _rot_xyz(pt: Sequence[float], rx: float, ry: float, rz: float) -> tuple[float, float, float]:
    x, y, z = pt[0], pt[1], pt[2]
    cx, sx = math.cos(rx), math.sin(rx)
    y, z = y * cx - z * sx, y * sx + z * cx
    cy, sy = math.cos(ry), math.sin(ry)
    x, z = x * cy + z * sy, -x * sy + z * cy
    cz, sz = math.cos(rz), math.sin(rz)
    x, y = x * cz - y * sz, x * sz + y * cz
    return (x, y, z)


def _reconstruct_shapes_bounds(shapes: Sequence[ShapeEntry]) -> tuple[list[float], list[float]]:
    pts: list[tuple[float, float, float]] = []
    for sh in shapes:
        if sh[0] == "box":
            _, (cx, cy, cz), (sx, sy, sz), (rx, ry, rz), _ = sh
            hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
            for dx in (-hx, hx):
                for dy in (-hy, hy):
                    for dz in (-hz, hz):
                        ox, oy, oz = _rot_xyz((dx, dy, dz), rx, ry, rz)
                        pts.append((cx + ox, cy + oy, cz + oz))
        else:
            _, (cx, cy, cz), radius, depth, segs, (rx, ry, rz), _ = sh
            hz = depth * 0.5
            for i in range(segs):
                ang = (2.0 * math.pi * i) / segs
                px, py = radius * math.cos(ang), radius * math.sin(ang)
                for dz in (-hz, hz):
                    ox, oy, oz = _rot_xyz((px, py, dz), rx, ry, rz)
                    pts.append((cx + ox, cy + oy, cz + oz))
    mn = [round(min(pt[i] for pt in pts), 4) for i in range(3)]
    mx = [round(max(pt[i] for pt in pts), 4) for i in range(3)]
    return mn, mx


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4) + 0.0, round(float(v[2]), 4) + 0.0, round(float(-v[1]), 4) + 0.0]


def compute_weld_offset_roblox(mn: Sequence[float], mx: Sequence[float], pivot: Sequence[float]) -> list[float]:
    return blender_to_roblox_vec((
        (mn[0] + mx[0]) * 0.5 - pivot[0],
        (mn[1] + mx[1]) * 0.5 - pivot[1],
        (mn[2] + mx[2]) * 0.5 - pivot[2],
    ))


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# --------------------------- Pure-Python deterministic PNG textures ---------------------------

def _hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _tile_noise(u: float, v: float, freq: int, seed: int) -> float:
    x, y = u * freq, v * freq
    x0, y0 = int(math.floor(x)) % freq, int(math.floor(y)) % freq
    x1, y1 = (x0 + 1) % freq, (y0 + 1) % freq
    tx, ty = x - math.floor(x), y - math.floor(y)
    sx, sy = tx * tx * (3.0 - 2.0 * tx), ty * ty * (3.0 - 2.0 * ty)
    c00, c10 = _hash2(x0, y0, seed), _hash2(x1, y0, seed)
    c01, c11 = _hash2(x0, y1, seed), _hash2(x1, y1, seed)
    return (c00 * (1.0 - sx) + c10 * sx) * (1.0 - sy) + (c01 * (1.0 - sx) + c11 * sx) * sy


def _fbm(u: float, v: float, base_freq: int, octaves: int, seed: int) -> float:
    total = norm = 0.0
    amp, freq = 0.5, base_freq
    for i in range(octaves):
        total += _tile_noise(u, v, freq, seed + i * 31) * amp
        norm += amp
        amp *= 0.5
        freq *= 2
    return total / max(norm, 1e-6)


def _clamp_u8(val: float) -> int:
    return max(0, min(255, int(round(val))))


def _encode_png_rgb(width: int, height: int, rows: Sequence[bytes]) -> bytes:
    def chunk(ctype: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    idat = zlib.compress(b"".join(b"\x00" + r for r in rows), level=6)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def generate_texture_pngs(enemy_id: str, size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    spec = ENEMY_SPECS[enemy_id]
    vals = list(spec.palette.values())
    c_main = hex_to_rgb(vals[0])
    c_trim = hex_to_rgb(vals[1])
    seed_off = seed + sum(ord(ch) for ch in enemy_id) * 23

    rows_ma: list[bytes] = []
    rows_mr: list[bytes] = []
    rows_ta: list[bytes] = []
    rows_tr: list[bytes] = []
    for y in range(size):
        v = y / size
        ma = bytearray()
        mr = bytearray()
        ta = bytearray()
        tr = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed_off)
            n2 = _fbm(u, v, 16, 2, seed_off + 97)
            seam = 1.0 if ((x % 64) < 2 or (y % 64) < 2) else 0.0
            shade = 0.78 + 0.44 * n1 - 0.16 * seam
            r0 = _clamp_u8(c_main[0] * shade + (n2 - 0.5) * 14)
            g0 = _clamp_u8(c_main[1] * shade + (n2 - 0.5) * 12)
            b0 = _clamp_u8(c_main[2] * shade + (n2 - 0.5) * 14)
            rg0 = _clamp_u8(168 + 58 * (1.0 - n1) + 20 * seam)
            ma.extend((r0, g0, b0))
            mr.extend((rg0, rg0, rg0))

            rivet = 1.0 if (((x % 32) - 16) ** 2 + ((y % 32) - 16) ** 2) < 9 else 0.0
            tshade = 0.80 + 0.42 * n2 + 0.12 * rivet - 0.14 * seam
            r1 = _clamp_u8(c_trim[0] * tshade + rivet * 18)
            g1 = _clamp_u8(c_trim[1] * tshade + rivet * 15)
            b1 = _clamp_u8(c_trim[2] * tshade + rivet * 14)
            rg1 = _clamp_u8(134 + 68 * (1.0 - n2) - 24 * rivet)
            ta.extend((r1, g1, b1))
            tr.extend((rg1, rg1, rg1))
        rows_ma.append(bytes(ma))
        rows_mr.append(bytes(mr))
        rows_ta.append(bytes(ta))
        rows_tr.append(bytes(tr))
    return {
        f"{enemy_id}_main_albedo.png": _encode_png_rgb(size, size, rows_ma),
        f"{enemy_id}_main_roughness.png": _encode_png_rgb(size, size, rows_mr),
        f"{enemy_id}_trim_albedo.png": _encode_png_rgb(size, size, rows_ta),
        f"{enemy_id}_trim_roughness.png": _encode_png_rgb(size, size, rows_tr),
    }


def blockout_summary(enemy_id: str) -> dict[str, Any]:
    spec = ENEMY_SPECS[enemy_id]
    shapes_map = PART_SHAPES[enemy_id]
    spec_by_name = {p.name: p for p in spec.parts}
    parts_out: dict[str, Any] = {}
    weld_out: dict[str, list[float]] = {}
    weld_from_parent_out: dict[str, list[float]] = {}
    piv_deltas_out: dict[str, list[float]] = {}
    all_mins: list[list[float]] = []
    all_maxs: list[list[float]] = []

    for p in spec.parts:
        mn, mx = _reconstruct_shapes_bounds(shapes_map[p.name])
        all_mins.append(mn)
        all_maxs.append(mx)
        parent_piv = spec_by_name[p.parent_limb].pivot_blender
        w_part = compute_weld_offset_roblox(mn, mx, p.pivot_blender)
        w_parent = compute_weld_offset_roblox(mn, mx, parent_piv)
        p_delta = blender_to_roblox_vec((
            p.pivot_blender[0] - parent_piv[0],
            p.pivot_blender[1] - parent_piv[1],
            p.pivot_blender[2] - parent_piv[2],
        ))
        weld_out[p.name] = w_part
        weld_from_parent_out[p.name] = w_parent
        piv_deltas_out[p.name] = p_delta
        parts_out[p.name] = {
            "parentLimb": p.parent_limb,
            "pivotBlender": list(p.pivot_blender),
            "pivotRoblox": blender_to_roblox_vec(p.pivot_blender),
            "bboxMinBlender": mn,
            "bboxMaxBlender": mx,
            "plannedWeldOffsetRoblox": w_part,
            "plannedWeldOffsetFromParentLimbRoblox": w_parent,
            "accessoryPivotMinusParentPivotRoblox": p_delta,
            "targetTriangles": p.planned_tris,
            "textured": p.textured,
            "emissive": p.emissive,
            "glowSlot": p.glow_slot,
            "restingColorHex": p.resting_color_hex,
            "pivotNote": p.pivot_note,
        }

    width = round(max(mx[0] for mx in all_maxs) - min(mn[0] for mn in all_mins), 4)
    depth = round(max(mx[1] for mx in all_maxs) - min(mn[1] for mn in all_mins), 4)
    height = round(max(mx[2] for mx in all_maxs), 4)
    feet_min_z = round(min(mn[2] for mn in all_mins), 4)
    return {
        "assetId": spec.enemy_id,
        "displayName": spec.display_name,
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "boundsBasis": "EXACT_PRE_BEVEL_ROTATED_SHAPE_BOUNDS",
        "role": spec.role,
        "isElite": spec.is_elite,
        "floorsProposed": spec.floors_proposed,
        "facingBlender": "-Y",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "widthStuds": width,
        "depthStuds": depth,
        "heightStuds": height,
        "footprintStuds": f"{width:.3f}W x {depth:.3f}D",
        "feetMinZ": feet_min_z,
        "plannedTriangles": sum(p.planned_tris for p in spec.parts),
        "triangleBudget": spec.triangle_budget,
        "textureBudget": spec.texture_budget,
        "palette": spec.palette,
        "parts": parts_out,
        "weldOffsetsRoblox": weld_out,
        "weldOffsetsFromParentLimbRoblox": weld_from_parent_out,
        "accessoryPivotDeltasRoblox": piv_deltas_out,
        "animationPoses": spec.animation_poses,
    }


# --------------------------- Blender-only builders ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float = 0.22) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if not bsdf:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (2.0, 2.0, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
    ia = bpy.data.images.load(str(albedo_path), check_existing=True)
    ia.colorspace_settings.name = "sRGB"
    ia.pack()
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = ia
    nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    ir = bpy.data.images.load(str(rough_path), check_existing=True)
    ir.colorspace_settings.name = "Non-Color"
    ir.pack()
    tr = nt.nodes.new("ShaderNodeTexImage")
    tr.image = ir
    nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    return mat


def _make_untextured_mat(name: str, hex_code: str, emission_strength: float = 0.0, roughness: float = 0.55) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba(hex_code)
        bsdf.inputs["Roughness"].default_value = roughness
        if emission_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = _hex_rgba(hex_code)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def _add_box(bm: Any, center: Sequence[float], size: Sequence[float], rot: Sequence[float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
    mat = Matrix.Translation(Vector(center)) @ Euler(rot, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def _add_cyl(bm: Any, center: Sequence[float], radius: float, depth: float, segs: int = 8, rot: Sequence[float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
    mat = Matrix.Translation(Vector(center)) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=radius, radius2=radius, depth=depth, matrix=mat)
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def _finalize_obj(name: str, bm: Any, mats: Sequence[Any], col: Any, bevel: bool = False) -> Any:
    if bevel:
        edges = list(bm.edges)
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=0.025, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv].uv = (co.x * 0.5, co.y * 0.5)
            elif ax >= ay:
                loop[uv].uv = (co.y * 0.5, co.z * 0.5)
            else:
                loop[uv].uv = (co.x * 0.5, co.z * 0.5)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    return obj


def _build_enemy(enemy_id: str, mats: dict[str, Any], col: Any) -> list[Any]:
    spec = ENEMY_SPECS[enemy_id]
    shapes_map = PART_SHAPES[enemy_id]
    pbr = (mats["main"], mats["trim"])
    objs: list[Any] = []
    for p in spec.parts:
        bm = bmesh.new()
        for sh in shapes_map[p.name]:
            if sh[0] == "box":
                _, center, size, rot, mat_idx = sh
                _add_box(bm, center, size, rot, mat_idx=mat_idx)
            else:
                _, center, radius, depth, segs, rot, mat_idx = sh
                _add_cyl(bm, center, radius, depth, segs=segs, rot=rot, mat_idx=mat_idx)
        part_mats = pbr if p.textured else ((mats["chest"],) if p.name == "Chest" else (mats["glow"],))
        objs.append(_finalize_obj(p.name, bm, part_mats, col, bevel=p.textured))
    return objs


def _safe_gltf(path: Path, objs: Sequence[Any]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    kw: dict[str, Any] = {
        "filepath": str(path),
        "export_format": "GLB",
        "use_selection": True,
        "export_yup": True,
        "export_apply": True,
    }
    if "export_materials" in bpy.ops.export_scene.gltf.get_rna_type().properties:
        kw["export_materials"] = "EXPORT"
    bpy.ops.export_scene.gltf(**kw)


def _generate_one(enemy_id: str, out_dir: Path, seed: int) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender (bpy) is required for mesh generation; use --print-blockout-json offline.")
    _clear_scene()
    spec = ENEMY_SPECS[enemy_id]
    ed = out_dir / enemy_id
    tex_dir = ed / "textures"
    exp_dir = ed / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True)
    exp_dir.mkdir(parents=True, exist_ok=True)

    pngs = generate_texture_pngs(enemy_id, size=256, seed=seed)
    for fn, data in pngs.items():
        (tex_dir / fn).write_bytes(data)

    vals = list(spec.palette.values())
    chest_hex = vals[3]
    mats = {
        "main": _make_textured_mat(f"{enemy_id}_main", tex_dir / f"{enemy_id}_main_albedo.png", tex_dir / f"{enemy_id}_main_roughness.png", metallic=0.18),
        "trim": _make_textured_mat(f"{enemy_id}_trim", tex_dir / f"{enemy_id}_trim_albedo.png", tex_dir / f"{enemy_id}_trim_roughness.png", metallic=0.42),
        "chest": _make_untextured_mat(f"{enemy_id}_chest", chest_hex, emission_strength=2.4, roughness=0.35),
        "glow": _make_untextured_mat(f"{enemy_id}_tell_glow", "#FFFFFF", emission_strength=0.0, roughness=0.55),
    }

    col = bpy.data.collections.new(enemy_id)
    bpy.context.scene.collection.children.link(col)
    objs = _build_enemy(enemy_id, mats, col)

    tris = sum(len(o.data.polygons) for o in objs)
    min_z = min(min(v.co.z for v in o.data.vertices) for o in objs)
    blend_path = exp_dir / f"{enemy_id}.blend"
    glb_path = exp_dir / f"{enemy_id}.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    _safe_gltf(glb_path, objs)

    manifest = blockout_summary(enemy_id)
    manifest["status"] = "GENERATED_IN_BLENDER"
    manifest["measuredTriangles"] = tris
    manifest["measuredFeetMinZ"] = round(float(min_z), 4)
    manifest["files"] = {"blend": str(blend_path), "glb": str(glb_path), "textures": sorted(pngs.keys())}
    (ed / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="ART-07 Batch 3 procedural enemy generator")
    parser.add_argument("--enemy", choices=("all",) + DEFAULT_ENEMIES, default="all")
    parser.add_argument("--out-dir", default="/tmp/ascend-test/art07_batch3")
    parser.add_argument("--seed", type=int, default=2026)
    parser.add_argument("--print-blockout-json", action="store_true")
    return parser.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    targets = list(DEFAULT_ENEMIES) if args.enemy == "all" else [args.enemy]
    if args.print_blockout_json:
        payload = {eid: blockout_summary(eid) for eid in targets}
        print(json.dumps(payload, indent=2))
        return
    out_dir = Path(args.out_dir)
    results = [_generate_one(eid, out_dir, args.seed) for eid in targets]
    print(json.dumps({"generated": [r["assetId"] for r in results], "count": len(results)}, indent=2))


if __name__ == "__main__":
    main()
