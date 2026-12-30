"""ART-07 Batch 2 — Procedural Blender 4.x/5.x generator for 3 Forgotten Depths enemies.

Matches ART-07 Roster Plan (#125):
  1. SootCleaver   (Melee pursuer, F6-F14)   -- hunched iron-cleaver laborer (LeftArm -> game RightArm)
  2. AshBellCantor (Ranged caster, F7-F18)   -- crooked belfry stave + hanging bell + exposed clapper glow
  3. GrateBulwark  (Shield guardian, F8-F17) -- squat curved furnace-grate tower shield (RightArm -> game LeftArm)

Built from scratch on the battle-tested single-source PART_SHAPES architecture (#126/#155/#157/#159):
  - Single-source PART_SHAPES drives both Blender geometry and exact pre-bevel rotated-shape bounds.
  - Emits plannedWeldOffsetRoblox, plannedWeldOffsetFromParentLimbRoblox, and accessoryPivotMinusParentPivotRoblox.
  - Zero self-parenting Chest (all Chest -> Torso); all tell glows exposed outside opaque geometry.
  - Verified Blender handedness: model faces -Y (turns 180 deg Y in-game to face -Z), so
    Blender LeftArm (X < 0) = game RightArm (striking), Blender RightArm (X > 0) = game LeftArm (shield).
  - Zero .luau, zero animation clips, zero yellow/gold tells, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender needed):
    python3 assets/blender/gemini/validate_art07_batch2.py
    python3 assets/blender/gemini/art07_batch2_enemies.py --enemy all --print-blockout-json

Headless Blender 5.3.1 example:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/art07_batch2_enemies.py -- \
      --enemy all --out-dir /tmp/ascend-test/art07_batch2 --seed 2026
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


DEFAULT_ENEMIES = ("soot_cleaver", "ash_bell_cantor", "grate_bulwark")
BoxShape = tuple[str, tuple[float, float, float], tuple[float, float, float], tuple[float, float, float], int]
CylShape = tuple[str, tuple[float, float, float], float, float, int, tuple[float, float, float], int]
ShapeEntry = Union[BoxShape, CylShape]


def _box(center: tuple[float, float, float], size: tuple[float, float, float], rot: tuple[float, float, float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> BoxShape:
    return ("box", center, size, rot, mat_idx)


def _cyl(center: tuple[float, float, float], radius: float, depth: float, segs: int = 8, rot: tuple[float, float, float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> CylShape:
    return ("cyl", center, radius, depth, segs, rot, mat_idx)


def _biped_arm(sx: float, z_top: float, w: float, d: float, upper_h: float, fore_h: float) -> tuple[ShapeEntry, ...]:
    return (
        _box((sx, 0.0, z_top - upper_h * 0.5), (w, d, upper_h), mat_idx=0),
        _box((sx * 1.04, -0.06, z_top - upper_h - fore_h * 0.45), (w * 0.90, d * 0.92, fore_h), mat_idx=1),
    )


def _biped_leg(sx: float, thigh_h: float, boot_h: float, w: float, d: float) -> tuple[ShapeEntry, ...]:
    return (
        _box((sx, 0.0, boot_h + thigh_h * 0.5), (w, d, thigh_h), mat_idx=0),
        _box((sx, -0.08, boot_h * 0.5), (w * 1.08, d * 1.24, boot_h), mat_idx=1),
    )


PART_SHAPES: dict[str, dict[str, tuple[ShapeEntry, ...]]] = {
    "soot_cleaver": {
        "Torso": (
            _box((0.0, 0.04, 3.35), (1.92, 1.18, 2.30), mat_idx=0),     # hunched laborer torso
            _box((0.0, 0.0, 2.15), (1.68, 1.08, 0.72), mat_idx=1),      # charred apron belt
            _box((0.0, -0.18, 4.62), (1.58, 1.12, 0.44), mat_idx=1),    # crooked iron neck collar
            _box((-0.56, -0.52, 3.45), (0.34, 0.24, 1.40), mat_idx=1),  # rib brace L
            _box((0.56, -0.52, 3.45), (0.34, 0.24, 1.40), mat_idx=1),   # rib brace R
        ),
        "Head": (
            _box((0.0, -0.20, 5.45), (0.98, 1.02, 1.26), mat_idx=0),
            _box((0.0, -0.68, 5.42), (0.64, 0.22, 0.76), mat_idx=1),    # iron grate mask
            _box((0.0, -0.18, 6.22), (0.86, 0.90, 0.36), mat_idx=1),    # flat helm brow (maxZ=6.40)
        ),
        "LeftArm": _biped_arm(-1.26, 4.55, 0.62, 0.66, 1.30, 1.15),     # striking arm (-X = game RightArm)
        "RightArm": _biped_arm(1.26, 4.55, 0.62, 0.66, 1.30, 1.15),     # off-hand arm (+X = game LeftArm)
        "LeftLeg": _biped_leg(-0.52, 1.56, 0.38, 0.62, 0.68),           # feet flush at Z=0.000
        "RightLeg": _biped_leg(0.52, 1.56, 0.38, 0.62, 0.68),           # feet flush at Z=0.000
        # Heavy square soot-black butcher cleaver on Blender LeftArm (-X = game RightArm)
        "Cleaver": (
            _box((-1.32, -0.32, 2.30), (0.20, 0.22, 1.18), (0.18, 0.0, 0.0), mat_idx=1),  # handle
            _box((-1.32, -0.78, 1.38), (0.24, 1.08, 1.62), (0.18, 0.0, 0.0), mat_idx=0),  # broad square blade
            _box((-1.32, -0.44, 2.02), (0.30, 0.44, 0.24), (0.18, 0.0, 0.0), mat_idx=1),  # bolster collar
        ),
        # Exposed forward of torso & neck collar (minY=-0.80 < Torso minY=-0.74)
        "Chest": (_box((0.0, -0.64, 3.45), (0.48, 0.32, 0.64), mat_idx=0),),
        # Exposed strip protruding past cleaver blade leading edge (minY < Cleaver minY, wider X)
        "WeaponGlow": (_box((-1.32, -1.16, 1.34), (0.28, 0.46, 1.72), (0.18, 0.0, 0.0), mat_idx=0),),
    },
    "ash_bell_cantor": {
        "Torso": (
            _box((0.0, 0.02, 3.65), (1.42, 0.94, 2.55), mat_idx=0),
            _box((0.0, 0.0, 2.05), (1.68, 1.06, 1.48), mat_idx=0),      # pleated ash skirt hem
            _box((0.0, 0.0, 4.95), (1.66, 0.98, 0.56), mat_idx=1),      # shoulder mantle
            _box((-0.44, -0.42, 3.85), (0.34, 0.20, 1.24), mat_idx=1),
            _box((0.44, -0.42, 3.85), (0.34, 0.20, 1.24), mat_idx=1),
        ),
        "Head": (
            _box((0.0, -0.08, 5.88), (0.90, 0.94, 1.34), mat_idx=0),
            _box((0.0, -0.52, 5.82), (0.56, 0.20, 0.84), mat_idx=1),
            _box((0.0, -0.10, 6.66), (0.72, 0.78, 0.28), mat_idx=1),    # maxZ=6.80
        ),
        "LeftArm": _biped_arm(-1.02, 4.82, 0.50, 0.52, 1.22, 1.05),     # stave arm (-X = game RightArm)
        "RightArm": _biped_arm(1.02, 4.82, 0.50, 0.52, 1.22, 1.05),
        "LeftLeg": _biped_leg(-0.38, 1.30, 0.34, 0.48, 0.60),           # feet flush at Z=0.000
        "RightLeg": _biped_leg(0.38, 1.30, 0.34, 0.48, 0.60),
        # Asymmetrical crooked belfry iron stave mounted to Blender LeftArm (-X = game RightArm)
        "BellStave": (
            _cyl((-1.18, -0.22, 3.35), 0.10, 5.40, segs=6, mat_idx=1),  # vertical iron shaft
            _box((-1.18, -0.22, 6.18), (0.28, 0.28, 0.52), mat_idx=1),  # crook collar
            _box((-1.42, -0.52, 6.32), (0.62, 0.78, 0.24), mat_idx=1),  # forward crook cantilever
        ),
        # Cracked hanging bell under stave crook (child of LeftArm w/ own sway pivot at (-1.58, -0.78, 6.20))
        "HangingBell": (
            _cyl((-1.58, -0.78, 5.95), 0.06, 0.50, segs=6, mat_idx=1),  # suspension rod
            _cyl((-1.58, -0.78, 5.45), 0.34, 0.56, segs=8, mat_idx=0),  # bell body
            _cyl((-1.58, -0.78, 5.10), 0.48, 0.20, segs=8, mat_idx=1),  # flared rim (minZ=5.00)
        ),
        # Exposed forward of mantle ribs (minY=-0.62 < ribs -0.52)
        "Chest": (_box((0.0, -0.48, 3.85), (0.34, 0.28, 0.60), mat_idx=0),),
        # Exposed violet clapper glow hanging cleanly below bell rim (minZ=4.68 < rim minZ=5.00)
        "BellGlow": (_cyl((-1.58, -0.78, 4.90), 0.22, 0.44, segs=8, mat_idx=0),),
    },
    "grate_bulwark": {
        "Torso": (
            _box((0.0, 0.08, 3.85), (2.55, 1.56, 2.75), mat_idx=0),     # wide squat bastion torso
            _box((0.0, 0.0, 2.25), (2.20, 1.38, 0.88), mat_idx=1),      # waist plate
            _box((0.0, 0.0, 5.45), (2.78, 1.62, 0.68), mat_idx=1),      # heavy yoke gorget
            _box((-0.78, -0.68, 3.95), (0.42, 0.24, 1.48), mat_idx=1),
            _box((0.78, -0.68, 3.95), (0.42, 0.24, 1.48), mat_idx=1),
        ),
        "Head": (
            _box((0.0, -0.10, 6.40), (1.16, 1.18, 1.36), mat_idx=0),
            _box((0.0, -0.64, 6.38), (0.76, 0.22, 0.86), mat_idx=1),
            _box((0.0, -0.12, 7.22), (1.02, 1.06, 0.36), mat_idx=1),    # maxZ=7.40
        ),
        "LeftArm": _biped_arm(-1.68, 5.15, 0.82, 0.86, 1.42, 1.25),     # bare battering arm (-X = game RightArm)
        "RightArm": _biped_arm(1.68, 5.15, 0.82, 0.86, 1.42, 1.25),     # shield arm (+X = game LeftArm)
        "LeftLeg": _biped_leg(-0.74, 1.62, 0.42, 0.84, 0.92),           # feet flush at Z=0.000
        "RightLeg": _biped_leg(0.74, 1.62, 0.42, 0.84, 0.92),
        # Curved furnace-grate tower shield bolted to Blender RightArm (+X = game LeftArm)
        "GrateShield": (
            _box((1.95, -0.86, 2.75), (1.92, 0.36, 4.45), (0.0, 0.0, -0.18), mat_idx=0),
            _box((1.12, -0.64, 2.75), (0.58, 0.34, 4.25), (0.0, 0.0, 0.24), mat_idx=1),   # inner curved wing
            _box((2.76, -0.98, 2.75), (0.58, 0.34, 4.25), (0.0, 0.0, -0.42), mat_idx=1),  # outer curved wing
            _box((1.95, -0.92, 4.86), (2.06, 0.46, 0.42), (0.0, 0.0, -0.18), mat_idx=1),  # top rim
            _box((1.95, -0.92, 0.64), (2.06, 0.46, 0.42), (0.0, 0.0, -0.18), mat_idx=1),  # bottom rim
        ),
        # Exposed forward of torso & gorget (minY=-0.94 < Torso minY=-0.81)
        "Chest": (_box((0.0, -0.78, 3.95), (0.56, 0.32, 0.82), mat_idx=0),),
        # Exposed vertical furnace bars protruding clearly in front of GrateShield face
        "ShieldGlow": (
            _box((1.62, -1.08, 2.75), (0.20, 0.28, 3.25), (0.0, 0.0, -0.18), mat_idx=0),
            _box((2.24, -1.19, 2.75), (0.20, 0.28, 3.25), (0.0, 0.0, -0.18), mat_idx=0),
        ),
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
    "soot_cleaver": EnemySpec(
        enemy_id="soot_cleaver",
        display_name="SootCleaver",
        role="Melee pursuer (butcher cleaver laborer)",
        is_elite=False,
        floors_proposed="6-14",
        triangle_budget=3500,
        texture_budget=4,
        palette={
            "apron": "#2D292E",
            "iron": "#4B444A",
            "soot_trim": "#6E625E",
            "chest_ember": "#B8491C",
            "cleaver_rest": "#383236",
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.35), 820, True, pivot_note="hunched laborer torso w/ crooked neck collar"),
            PartSpec("Head", "Head", (0.0, -0.18, 4.88), 420, True, pivot_note="iron-grate masked helm"),
            PartSpec("LeftArm", "LeftArm", (-1.26, 0.0, 4.45), 280, True, pivot_note="striking arm (-X = game RightArm after 180 deg Y turn)"),
            PartSpec("RightArm", "RightArm", (1.26, 0.0, 4.45), 260, True, pivot_note="off-hand arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.52, 0.0, 1.94), 260, True, pivot_note="heavy boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.52, 0.0, 1.94), 260, True, pivot_note="heavy boot flush at Z=0.000"),
            PartSpec("Cleaver", "LeftArm", (-1.26, 0.0, 4.45), 320, True, pivot_note="heavy square cleaver on Blender LeftArm (game RightArm)"),
            PartSpec("Chest", "Torso", (0.0, -0.64, 3.45), 56, False, True, "ChestEmber", "#B8491C", "exposed ember chest grate (parent=Torso)"),
            PartSpec("WeaponGlow", "LeftArm", (-1.26, 0.0, 4.45), 64, False, False, "WeaponGlow", "#FFFFFF", "exposed leading-edge strip on game RightArm"),
        ),
        animation_poses={
            "idle": "slouched 12 deg forward, cleaver hanging low on striking side",
            "move": "limping heavy stride, cleaver tip hovering 0.2 studs above floor",
            "attack": "two-step shoulder twist -> overhead chop -> heavy overshoot",
            "recovery": "blade momentarily grounded, flank exposed for punish",
            "stagger": "rebounds backward off heel, cleaver drops wide",
            "defeat": "kneels, cleaver dissolves into soot motes first",
        },
    ),
    "ash_bell_cantor": EnemySpec(
        enemy_id="ash_bell_cantor",
        display_name="AshBellCantor",
        role="Ranged caster (belfry stave + hanging bell)",
        is_elite=False,
        floors_proposed="7-18",
        triangle_budget=3500,
        texture_budget=4,
        palette={
            "robe": "#30283A",
            "iron": "#484252",
            "tarnished_trim": "#7F7785",
            "chest_violet": "#8F62C8",
            "bell_rest": "#3E3848",
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.55), 780, True, pivot_note="robed upright caster torso w/ pleated skirt"),
            PartSpec("Head", "Head", (0.0, -0.10, 5.28), 400, True, pivot_note="hooded cowl w/ iron visor"),
            PartSpec("LeftArm", "LeftArm", (-1.02, 0.0, 4.72), 250, True, pivot_note="stave arm (-X = game RightArm after 180 deg Y turn)"),
            PartSpec("RightArm", "RightArm", (1.02, 0.0, 4.72), 250, True, pivot_note="off-hand arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.38, 0.0, 1.64), 220, True, pivot_note="boot under skirt flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.38, 0.0, 1.64), 220, True, pivot_note="boot under skirt flush at Z=0.000"),
            PartSpec("BellStave", "LeftArm", (-1.02, 0.0, 4.72), 340, True, pivot_note="crooked belfry iron stave on Blender LeftArm"),
            PartSpec("HangingBell", "LeftArm", (-1.58, -0.78, 6.20), 340, True, pivot_note="cracked iron bell riding LeftArm w/ local sway pivot"),
            PartSpec("Chest", "Torso", (0.0, -0.48, 3.85), 56, False, True, "ChestViolet", "#8F62C8", "exposed violet chest crystal (parent=Torso)"),
            PartSpec("BellGlow", "HangingBell", (-1.58, -0.78, 6.20), 64, False, False, "BellGlow", "#FFFFFF", "exposed clapper glow below bell rim (tint #9822FF)"),
        ),
        animation_poses={
            "idle": "upright, stave planted, hanging bell sways gently +/-6 deg",
            "move": "measured gliding walk with stave angled diagonally",
            "attack": "raises stave overhead, BellGlow flares violet (#9822FF) before toll strike",
            "recovery": "bell swings free on crook, steadies grip with both hands",
            "stagger": "drops stave against hip, muted recoil",
            "defeat": "final quiet chime pose, stave tips over and dissolves to ash",
        },
    ),
    "grate_bulwark": EnemySpec(
        enemy_id="grate_bulwark",
        display_name="GrateBulwark",
        role="Shield guardian (curved furnace-grate tower shield)",
        is_elite=False,
        floors_proposed="8-17",
        triangle_budget=3500,
        texture_budget=4,
        palette={
            "plate": "#2F343D",
            "iron": "#484D58",
            "trim": "#767E8A",
            "chest_blue": "#4B7AA8",
            "shield_rest": "#353A44",
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.85), 860, True, pivot_note="squat wide bastion torso"),
            PartSpec("Head", "Head", (0.0, -0.10, 5.82), 400, True, pivot_note="flat-crowned bastion helm"),
            PartSpec("LeftArm", "LeftArm", (-1.68, 0.0, 5.05), 320, True, pivot_note="bare battering arm (-X = game RightArm after 180 deg Y turn)"),
            PartSpec("RightArm", "RightArm", (1.68, 0.0, 5.05), 320, True, pivot_note="shield arm (+X = game LeftArm after 180 deg Y turn)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.74, 0.0, 2.04), 280, True, pivot_note="heavy greave flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.74, 0.0, 2.04), 280, True, pivot_note="heavy greave flush at Z=0.000"),
            PartSpec("GrateShield", "RightArm", (1.68, 0.0, 5.05), 520, True, pivot_note="curved furnace-grate tower shield on Blender RightArm (game LeftArm)"),
            PartSpec("Chest", "Torso", (0.0, -0.78, 3.95), 56, False, True, "ChestBlue", "#4B7AA8", "exposed cold-blue core (parent=Torso)"),
            PartSpec("ShieldGlow", "RightArm", (1.68, 0.0, 5.05), 84, False, False, "ShieldGlow", "#FFFFFF", "exposed vertical grate bars (tint #18D6B0)"),
        ),
        animation_poses={
            "idle": "rear foot braced wide, curved grate angled across shield flank",
            "move": "heavy piston march, shield held upright and steady",
            "attack": "steps back -> straight frontal shield bash flaring ShieldGlow teal (#18D6B0)",
            "recovery": "shield drifts wide exposing side ribs for punish",
            "stagger": "shield forced outward, torso reels backward",
            "defeat": "plants grate upright as final silhouette, body fades behind it",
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
    seed_off = seed + sum(ord(ch) for ch in enemy_id) * 19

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
            rg0 = _clamp_u8(170 + 56 * (1.0 - n1) + 20 * seam)
            ma.extend((r0, g0, b0))
            mr.extend((rg0, rg0, rg0))

            rivet = 1.0 if (((x % 32) - 16) ** 2 + ((y % 32) - 16) ** 2) < 9 else 0.0
            tshade = 0.80 + 0.42 * n2 + 0.12 * rivet - 0.14 * seam
            r1 = _clamp_u8(c_trim[0] * tshade + rivet * 18)
            g1 = _clamp_u8(c_trim[1] * tshade + rivet * 15)
            b1 = _clamp_u8(c_trim[2] * tshade + rivet * 14)
            rg1 = _clamp_u8(136 + 68 * (1.0 - n2) - 24 * rivet)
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
    parser = argparse.ArgumentParser(description="ART-07 Batch 2 procedural enemy generator")
    parser.add_argument("--enemy", choices=("all",) + DEFAULT_ENEMIES, default="all")
    parser.add_argument("--out-dir", default="/tmp/ascend-test/art07_batch2")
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
