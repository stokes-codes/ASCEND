"""ART-07 Batch 9 — Procedural Blender 4.x/5.x generator for Shattered Realm (F51-F75) Batch 2.

Completes all 7 / 7 Shattered Realm (F51-F75) archetypes from ART-07 Roster Plan (#125):
  1. KeystoneGuard  (Shield guardian, F54-F70)     -- movable pillar shield & stone chisel mace
  2. MortarBinder   (Support, F56-F72)             -- twin dorsal mortar slabs w/ split glows
  3. RiftTiller     (Area-control, F57-F74)        -- fracture spade & dorsal cairn rack
  4. SurveyorArchon (Elite / Miniboss, F60/F70)    -- tall architect w/ 3 split arch-fins & rule staff

Built on the single-source PART_SHAPES architecture verified in #126-#167:
  - Single-source PART_SHAPES drives both Blender geometry and exact pre-bevel rotated-shape bounds.
  - Emits plannedWeldOffsetRoblox, plannedWeldOffsetFromParentLimbRoblox, and accessoryPivotMinusParentPivotRoblox.
  - Zero self-parenting Chest (all Chest -> Torso); all multi-element tell glows split into independent #FFFFFF slots.
  - Verified Blender handedness: faces -Y (turns 180 deg Y in-game to face -Z), so
    Blender LeftArm (X < 0) = game RightArm, Blender RightArm (X > 0) = game LeftArm.
  - Zero .luau, zero animation clips, zero yellow/gold tells, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender needed):
    python3 assets/blender/gemini/validate_art07_batch9.py
    python3 assets/blender/gemini/art07_batch9_enemies.py --enemy all --print-blockout-json

Headless Blender 5.3.1 example:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/art07_batch9_enemies.py -- \\
      --enemy all --out-dir /tmp/ascend-test/art07_batch9 --seed 2026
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


DEFAULT_ENEMIES = ("keystone_guard", "mortar_binder", "rift_tiller", "surveyor_archon")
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
        _box((sx, -0.06, boot_h * 0.5), (w * 1.08, d * 1.24, boot_h), mat_idx=1),
    )


PART_SHAPES: dict[str, dict[str, tuple[ShapeEntry, ...]]] = {
    "keystone_guard": {
        "Torso": (
            _box((0.0, 0.0, 4.22), (2.00, 1.14, 2.78), mat_idx=0),         # maxY=0.57
            _box((0.0, 0.0, 2.68), (1.76, 1.02, 0.86), mat_idx=1),
            _box((0.0, 0.0, 5.62), (2.22, 1.20, 0.54), mat_idx=1),         # maxY=0.60, maxZ=5.89
        ),
        "Head": (
            _box((0.0, -0.06, 6.46), (0.90, 0.94, 1.20), mat_idx=0),       # minZ=5.86 overlaps collar
            _box((0.0, -0.52, 6.42), (0.56, 0.16, 0.72), mat_idx=1),
            _box((0.0, -0.06, 7.18), (0.78, 0.82, 0.36), mat_idx=1),       # flat keystone cap (maxZ=7.36)
        ),
        "LeftArm": (
            _box((-1.44, 0.0, 4.92), (0.58, 0.62, 1.32), mat_idx=0),
            _box((-1.50, -0.08, 3.74), (0.54, 0.58, 1.16), mat_idx=1),     # X=-1.77..-1.23, Y=-0.37..+0.21
        ),
        "RightArm": (
            _box((1.44, 0.0, 4.92), (0.58, 0.62, 1.32), mat_idx=0),
            _box((1.50, -0.08, 3.74), (0.54, 0.58, 1.16), mat_idx=1),      # X=+1.23..+1.77, Y=-0.37..+0.21
        ),
        "LeftLeg": _biped_leg(-0.56, 1.82, 0.42, 0.64, 0.72),
        "RightLeg": _biped_leg(0.56, 1.82, 0.42, 0.64, 0.72),
        # Movable keystone pillar shield flush on Blender RightArm (+X = game LeftArm)
        "KeystoneShield": (
            _box((1.88, -0.18, 3.76), (0.36, 1.38, 2.52), mat_idx=0),      # overlaps forearm X=+1.70..+1.77
            _box((2.04, -0.18, 4.94), (0.24, 1.50, 0.36), mat_idx=1),      # broad keystone cap
            _box((2.04, -0.18, 2.56), (0.24, 1.34, 0.38), mat_idx=1),      # plinth base
        ),
        # Stone chisel mace on Blender LeftArm (-X = game RightArm)
        "ChiselMace": (
            _box((-1.50, -0.44, 3.48), (0.18, 0.54, 0.18), mat_idx=1),     # overlaps forearm Y=-0.37..-0.17
            _box((-1.50, -1.08, 3.48), (0.30, 0.90, 0.30), mat_idx=0),
        ),
        "Chest": (_box((0.0, -0.66, 4.30), (0.44, 0.28, 0.66), mat_idx=0),),
        "ShieldGlow": (_box((2.14, -0.18, 3.76), (0.18, 1.04, 1.72), mat_idx=0),),
        "MaceGlow": (_box((-1.50, -1.64, 3.48), (0.34, 0.42, 0.34), mat_idx=0),),
    },
    "mortar_binder": {
        "Torso": (
            _box((0.0, 0.0, 3.62), (1.32, 0.86, 2.50), mat_idx=0),         # maxY=0.43
            _box((0.0, 0.0, 1.90), (1.56, 0.94, 1.58), mat_idx=0),         # maxY=0.47
            _box((0.0, 0.0, 4.96), (1.52, 0.92, 0.52), mat_idx=1),         # maxY=0.46, maxZ=5.22
        ),
        "Head": (
            _box((0.0, -0.04, 5.78), (0.80, 0.84, 1.18), mat_idx=0),       # minZ=5.19 overlaps collar
            _box((0.0, -0.44, 5.74), (0.50, 0.16, 0.72), mat_idx=1),
            _box((0.0, -0.04, 6.50), (0.68, 0.72, 0.36), mat_idx=1),       # maxZ=6.68
        ),
        "LeftArm": (
            _box((-0.98, 0.0, 4.28), (0.40, 0.44, 1.16), mat_idx=0),
            _box((-1.02, -0.08, 3.28), (0.38, 0.42, 0.96), mat_idx=1),
        ),
        "RightArm": (
            _box((0.98, 0.0, 4.28), (0.40, 0.44, 1.16), mat_idx=0),
            _box((1.02, -0.08, 3.28), (0.38, 0.42, 0.96), mat_idx=1),
        ),
        "LeftLeg": _biped_leg(-0.32, 1.36, 0.30, 0.38, 0.48),
        "RightLeg": _biped_leg(0.32, 1.36, 0.30, 0.38, 0.48),
        # Twin dorsal floating mortar slabs clear behind Torso/arms (minY=0.77 > 0.47 -> +0.30 Y clear!)
        "MortarSlabs": (
            _box((0.0, 0.89, 4.22), (2.36, 0.22, 0.26), mat_idx=1),
            _box((-1.06, 0.89, 5.38), (0.42, 0.24, 2.12), mat_idx=0),
            _box((1.06, 0.89, 5.38), (0.42, 0.24, 2.12), mat_idx=0),
        ),
        "Chest": (_box((0.0, -0.51, 3.70), (0.34, 0.28, 0.56), mat_idx=0),),
        # Split independent mortar-slab glow strips proud in -Y
        "LeftSlabGlow": (_box((-1.06, 0.89, 5.42), (0.20, 0.44, 1.48), mat_idx=0),),
        "RightSlabGlow": (_box((1.06, 0.89, 5.42), (0.20, 0.44, 1.48), mat_idx=0),),
    },
    "rift_tiller": {
        "Torso": (
            _box((0.0, 0.0, 3.98), (1.94, 1.12, 2.70), mat_idx=0),         # maxY=0.56
            _box((0.0, 0.0, 2.44), (1.70, 1.00, 0.82), mat_idx=1),
            _box((0.0, 0.0, 5.34), (2.16, 1.18, 0.54), mat_idx=1),         # maxY=0.59, maxZ=5.61
        ),
        "Head": (
            _box((0.0, -0.06, 6.18), (0.88, 0.92, 1.22), mat_idx=0),       # minZ=5.57 overlaps collar
            _box((0.0, -0.50, 6.14), (0.54, 0.16, 0.72), mat_idx=1),
            _box((0.0, -0.06, 6.90), (0.76, 0.80, 0.34), mat_idx=1),       # maxZ=7.07
        ),
        "LeftArm": (
            _box((-1.42, 0.0, 4.66), (0.58, 0.62, 1.28), mat_idx=0),
            _box((-1.48, -0.08, 3.50), (0.54, 0.58, 1.14), mat_idx=1),     # X=-1.75..-1.21, Y=-0.37..+0.21
        ),
        "RightArm": (
            _box((1.42, 0.0, 4.66), (0.58, 0.62, 1.28), mat_idx=0),
            _box((1.48, -0.08, 3.50), (0.54, 0.58, 1.14), mat_idx=1),
        ),
        "LeftLeg": _biped_leg(-0.54, 1.68, 0.40, 0.62, 0.70),
        "RightLeg": _biped_leg(0.54, 1.68, 0.40, 0.62, 0.70),
        # Dorsal cairn rack clear behind Torso/arms (minY=0.88 > 0.59 -> +0.29 Y clear!)
        "TillerCairn": (
            _box((0.0, 1.00, 4.32), (1.92, 0.24, 0.30), mat_idx=1),
            _box((-0.70, 1.02, 5.20), (0.40, 0.24, 1.56), mat_idx=0),
            _box((0.0, 1.02, 5.44), (0.44, 0.24, 1.98), mat_idx=1),
            _box((0.70, 1.02, 5.20), (0.40, 0.24, 1.56), mat_idx=0),
        ),
        # Broad fracture spade on Blender LeftArm (-X = game RightArm)
        "RiftSpade": (
            _box((-1.48, -0.52, 3.26), (0.18, 0.72, 0.18), mat_idx=1),     # overlaps forearm Y=-0.37..-0.16
            _cyl((-1.48, -1.46, 3.26), 0.10, 1.96, segs=6, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1),
            _box((-1.48, -2.42, 3.26), (1.06, 0.76, 0.28), mat_idx=0),     # wide fracture blade
        ),
        "Chest": (_box((0.0, -0.64, 4.08), (0.44, 0.28, 0.64), mat_idx=0),),
        "SpadeGlow": (_box((-1.48, -2.84, 3.26), (1.12, 0.30, 0.34), mat_idx=0),),
    },
    "surveyor_archon": {
        "Torso": (
            _box((0.0, 0.0, 4.92), (2.36, 1.24, 3.48), mat_idx=0),         # maxY=0.62
            _box((0.0, 0.0, 2.78), (2.54, 1.32, 1.50), mat_idx=0),         # maxY=0.66
            _box((0.0, 0.0, 6.80), (2.74, 1.34, 0.68), mat_idx=1),         # maxY=0.67, maxZ=7.14
        ),
        "Head": (
            _box((0.0, -0.06, 7.74), (1.04, 1.06, 1.32), mat_idx=0),       # minZ=7.08 overlaps collar
            _box((0.0, -0.56, 7.70), (0.64, 0.18, 0.86), mat_idx=1),
            _box((0.0, -0.06, 8.66), (0.98, 0.98, 0.68), mat_idx=1),       # tall stepped crown (maxZ=9.00)
        ),
        "LeftArm": (
            _box((-1.72, 0.0, 5.90), (0.68, 0.70, 1.54), mat_idx=0),
            _box((-1.78, -0.10, 4.56), (0.62, 0.64, 1.34), mat_idx=1),     # X=-2.09..-1.47, Y=-0.42..+0.22
        ),
        "RightArm": (
            _box((1.72, 0.0, 5.90), (0.68, 0.70, 1.54), mat_idx=0),
            _box((1.78, -0.10, 4.56), (0.62, 0.64, 1.34), mat_idx=1),
        ),
        "LeftLeg": _biped_leg(-0.68, 2.16, 0.48, 0.74, 0.84),
        "RightLeg": _biped_leg(0.68, 2.16, 0.48, 0.74, 0.84),
        # 3 floating keystone arch-fins clear behind Torso/arms (minY=0.97 > 0.67 -> +0.30 Y clear!)
        "ArchonFins": (
            _box((0.0, 1.09, 5.26), (2.86, 0.24, 0.30), mat_idx=1),
            _box((-1.34, 1.11, 6.52), (0.50, 0.24, 2.86), mat_idx=0),
            _box((0.0, 1.11, 7.00), (0.58, 0.26, 3.68), mat_idx=1),
            _box((1.34, 1.11, 6.52), (0.50, 0.24, 2.86), mat_idx=0),
        ),
        # Tall surveyor rule staff on Blender LeftArm (-X = game RightArm)
        "SurveyorRule": (
            _box((-1.78, -0.50, 4.28), (0.18, 0.56, 0.20), mat_idx=1),     # overlaps forearm Y=-0.42..-0.22
            _cyl((-1.78, -0.78, 4.68), 0.12, 6.44, segs=8, mat_idx=1),     # Z=1.46..7.90
            _box((-1.78, -0.78, 7.72), (0.54, 0.54, 0.74), mat_idx=0),     # keystone rule head
        ),
        "Chest": (_box((0.0, -0.74, 5.08), (0.50, 0.32, 0.74), mat_idx=0),),
        # 3 independent split arch-fin glows proud in -Y of ArchonFins
        "LeftArchGlow": (_box((-1.34, 1.11, 6.56), (0.20, 0.48, 2.04), mat_idx=0),),
        "CenterArchGlow": (_box((0.0, 1.11, 7.04), (0.22, 0.52, 2.60), mat_idx=0),),
        "RightArchGlow": (_box((1.34, 1.11, 6.56), (0.20, 0.48, 2.04), mat_idx=0),),
        "RuleGlow": (_box((-1.78, -0.98, 8.12), (0.58, 0.46, 0.54), mat_idx=0),),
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
    "keystone_guard": EnemySpec(
        enemy_id="keystone_guard",
        display_name="KeystoneGuard",
        role="Shield guardian (movable keystone pillar shield + chisel mace)",
        is_elite=False,
        floors_proposed="54-70",
        triangle_budget=3500,
        texture_budget=4,
        palette={"obsidian": "#2B2C38", "slate": "#4B4E63", "pale_trim": "#9A9FB0", "chest_seam": "#7B5BC4", "rest": "#3E3B52"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 4.22), 760, True, pivot_note="broad masonry cuirass"),
            PartSpec("Head", "Head", (0.0, -0.06, 5.86), 340, True, pivot_note="flat keystone helm"),
            PartSpec("LeftArm", "LeftArm", (-1.44, 0.0, 5.58), 250, True, pivot_note="mace arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.44, 0.0, 5.58), 250, True, pivot_note="shield arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.56, 0.0, 2.24), 220, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.56, 0.0, 2.24), 220, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("KeystoneShield", "RightArm", (1.44, 0.0, 5.58), 500, True, pivot_note="movable pillar shield flush on RightArm"),
            PartSpec("ChiselMace", "LeftArm", (-1.44, 0.0, 5.58), 240, True, pivot_note="stone chisel mace on LeftArm"),
            PartSpec("Chest", "Torso", (0.0, -0.66, 4.30), 56, False, True, "ChestSeam", "#7B5BC4", "stitched violet seam core (parent=Torso)"),
            PartSpec("ShieldGlow", "RightArm", (1.44, 0.0, 5.58), 64, False, False, "ShieldGlow", "#FFFFFF", "outer shield seam tell (tint #A45BFF)"),
            PartSpec("MaceGlow", "LeftArm", (-1.44, 0.0, 5.58), 60, False, False, "MaceGlow", "#FFFFFF", "mace tip tell (tint #A45BFF)"),
        ),
        animation_poses={
            "idle": "braced square stance, pillar shield steady on RightArm",
            "move": "heavy piston march",
            "attack": "shield plants -> violet (#A45BFF) chisel-mace slam",
            "recovery": "shield drifts wide opening flank",
            "stagger": "shield pushed aside, torso seam exposed",
            "defeat": "plants pillar upright, dissolves to slate dust",
        },
    ),
    "mortar_binder": EnemySpec(
        enemy_id="mortar_binder",
        display_name="MortarBinder",
        role="Support (twin dorsal mortar slabs w/ split glows)",
        is_elite=False,
        floors_proposed="56-72",
        triangle_budget=3500,
        texture_budget=4,
        palette={"obsidian": "#272A36", "slate": "#494D63", "pale_trim": "#9A9FB0", "chest_seam": "#7B5BC4", "rest": "#3C3A52"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.62), 720, True, pivot_note="slender geomancer robe"),
            PartSpec("Head", "Head", (0.0, -0.04, 5.19), 360, True, pivot_note="angular hooded cap"),
            PartSpec("LeftArm", "LeftArm", (-0.98, 0.0, 4.86), 230, True, pivot_note="channel arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (0.98, 0.0, 4.86), 230, True, pivot_note="channel arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.32, 0.0, 1.66), 190, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.32, 0.0, 1.66), 190, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("MortarSlabs", "Torso", (0.0, 0.89, 4.92), 540, True, pivot_note="twin dorsal mortar slabs clear +0.30 Y"),
            PartSpec("Chest", "Torso", (0.0, -0.51, 3.70), 56, False, True, "ChestSeam", "#7B5BC4", "stitched violet seam core (parent=Torso)"),
            PartSpec("LeftSlabGlow", "Torso", (-1.06, 0.89, 5.42), 52, False, False, "LeftSlabGlow", "#FFFFFF", "independent left slab tell (tint #A45BFF)"),
            PartSpec("RightSlabGlow", "Torso", (1.06, 0.89, 5.42), 52, False, False, "RightSlabGlow", "#FFFFFF", "independent right slab tell (tint #A45BFF)"),
        ),
        animation_poses={
            "idle": "upright poised stance, twin slabs hovering steadily",
            "move": "smooth hovering glide",
            "attack": "arms lift -> violet (#A45BFF) seam-shield channel",
            "recovery": "arms drop low, slabs dim",
            "stagger": "rebounds backward breaking channel",
            "defeat": "slabs crack into slate flakes, fades cleanly",
        },
    ),
    "rift_tiller": EnemySpec(
        enemy_id="rift_tiller",
        display_name="RiftTiller",
        role="Area-control (fracture spade + dorsal cairn rack)",
        is_elite=False,
        floors_proposed="57-74",
        triangle_budget=3500,
        texture_budget=4,
        palette={"obsidian": "#2D2A3A", "slate": "#4E4A66", "pale_trim": "#9A9FB0", "chest_seam": "#7B5BC4", "rest": "#413C56"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.98), 780, True, pivot_note="heavy mason torso"),
            PartSpec("Head", "Head", (0.0, -0.06, 5.57), 360, True, pivot_note="angular mason helm"),
            PartSpec("LeftArm", "LeftArm", (-1.42, 0.0, 5.30), 260, True, pivot_note="spade arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.42, 0.0, 5.30), 260, True, pivot_note="balance arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.54, 0.0, 2.08), 220, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.54, 0.0, 2.08), 220, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("TillerCairn", "Torso", (0.0, 1.02, 5.02), 460, True, pivot_note="dorsal cairn rack clear +0.29 Y"),
            PartSpec("RiftSpade", "LeftArm", (-1.42, 0.0, 5.30), 380, True, pivot_note="broad fracture spade on LeftArm"),
            PartSpec("Chest", "Torso", (0.0, -0.64, 4.08), 56, False, True, "ChestSeam", "#7B5BC4", "stitched violet seam core (parent=Torso)"),
            PartSpec("SpadeGlow", "LeftArm", (-1.42, 0.0, 5.30), 64, False, False, "SpadeGlow", "#FFFFFF", "spade edge tell (tint #A45BFF)"),
        ),
        animation_poses={
            "idle": "grounded wide stance, spade low beside knee",
            "move": "heavy deliberate stride",
            "attack": "lifts spade high -> violet (#A45BFF) floor-fracture slam",
            "recovery": "spade braced in stone, wide punish window",
            "stagger": "knocked backward, cairn tilts",
            "defeat": "collapses into cooling obsidian rubble",
        },
    ),
    "surveyor_archon": EnemySpec(
        enemy_id="surveyor_archon",
        display_name="SurveyorArchon",
        role="Elite / Miniboss (3 split arch-fins + surveyor rule staff)",
        is_elite=True,
        floors_proposed="60, 70",
        triangle_budget=4500,
        texture_budget=4,
        palette={"obsidian": "#242533", "slate": "#474A66", "pale_trim": "#9A9FB0", "chest_seam": "#7B5BC4", "rest": "#3A3752"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 4.92), 980, True, pivot_note="towering architect cuirass"),
            PartSpec("Head", "Head", (0.0, -0.06, 7.08), 460, True, pivot_note="tall stepped keystone crown"),
            PartSpec("LeftArm", "LeftArm", (-1.72, 0.0, 6.67), 340, True, pivot_note="staff arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.72, 0.0, 6.67), 340, True, pivot_note="measure arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.68, 0.0, 2.64), 280, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.68, 0.0, 2.64), 280, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("ArchonFins", "Torso", (0.0, 1.11, 6.18), 660, True, pivot_note="3 floating keystone arch-fins clear +0.30 Y"),
            PartSpec("SurveyorRule", "LeftArm", (-1.72, 0.0, 6.67), 520, True, pivot_note="ceremonial surveyor rule staff on LeftArm"),
            PartSpec("Chest", "Torso", (0.0, -0.74, 5.08), 56, False, True, "ChestSeam", "#7B5BC4", "stitched violet seam core (parent=Torso)"),
            PartSpec("LeftArchGlow", "Torso", (-1.34, 1.11, 6.56), 44, False, False, "LeftArchGlow", "#FFFFFF", "independent left arch tell (tint #A45BFF)"),
            PartSpec("CenterArchGlow", "Torso", (0.0, 1.11, 7.04), 44, False, False, "CenterArchGlow", "#FFFFFF", "independent center arch tell (tint #A45BFF)"),
            PartSpec("RightArchGlow", "Torso", (1.34, 1.11, 6.56), 44, False, False, "RightArchGlow", "#FFFFFF", "independent right arch tell (tint #A45BFF)"),
            PartSpec("RuleGlow", "LeftArm", (-1.72, 0.0, 6.67), 72, False, False, "RuleGlow", "#FFFFFF", "staff finial tell (tint #A45BFF)"),
        ),
        animation_poses={
            "idle": "tall rigid posture, rule staff vertical",
            "move": "unhurried commanding glide",
            "attack": "arch fins flare left-to-right violet (#A45BFF) -> sweeping lane verdict",
            "recovery": "rule grounded momentarily, fins dim",
            "stagger": "drops slightly, braces staff",
            "defeat": "fins extinguish sequentially, dissolves into slate dust",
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
    seed_off = seed + sum(ord(ch) for ch in enemy_id) * 47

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
            seam = 1.0 if ((x % 48) < 2 or (y % 48) < 2) else 0.0
            shade = 0.72 + 0.56 * n1 + 0.22 * seam
            r0 = _clamp_u8(c_main[0] * shade + (n2 - 0.5) * 20)
            g0 = _clamp_u8(c_main[1] * shade + (n2 - 0.5) * 18)
            b0 = _clamp_u8(c_main[2] * shade + (n2 - 0.5) * 24)
            rg0 = _clamp_u8(158 + 56 * (1.0 - n1) - 18 * seam)
            ma.extend((r0, g0, b0))
            mr.extend((rg0, rg0, rg0))

            edge = 1.0 if ((x % 32) < 2 or (y % 32) < 2) else 0.0
            tshade = 0.78 + 0.46 * n2 + 0.16 * edge
            r1 = _clamp_u8(c_trim[0] * tshade + edge * 20)
            g1 = _clamp_u8(c_trim[1] * tshade + edge * 18)
            b1 = _clamp_u8(c_trim[2] * tshade + edge * 24)
            rg1 = _clamp_u8(116 + 68 * (1.0 - n2) - 24 * edge)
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


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float = 0.18) -> Any:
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
        "main": _make_textured_mat(f"{enemy_id}_main", tex_dir / f"{enemy_id}_main_albedo.png", tex_dir / f"{enemy_id}_main_roughness.png", metallic=0.14),
        "trim": _make_textured_mat(f"{enemy_id}_trim", tex_dir / f"{enemy_id}_trim_albedo.png", tex_dir / f"{enemy_id}_trim_roughness.png", metallic=0.36),
        "chest": _make_untextured_mat(f"{enemy_id}_chest", chest_hex, emission_strength=2.5, roughness=0.32),
        "glow": _make_untextured_mat(f"{enemy_id}_tell_glow", "#FFFFFF", emission_strength=0.0, roughness=0.50),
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
    parser = argparse.ArgumentParser(description="ART-07 Batch 9 (Shattered Realm 2) procedural enemy generator")
    parser.add_argument("--enemy", choices=("all",) + DEFAULT_ENEMIES, default="all")
    parser.add_argument("--out-dir", default="/tmp/ascend-test/art07_batch9")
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
