"""ART-07 Batch 11 — Procedural Blender 4.x/5.x generator for Fallen Kingdom (F76-F100) Batch 2.

Completes all 7 / 7 Fallen Kingdom (F76-F100) archetypes AND the entire 35 / 35 F6-F100 enemy roster (#125):
  1. ThroneWarden    (Halberd + kite-shield guardian, F82-F96)
  2. BannerSquire    (Support cadence aura w/ twin dorsal pennants, F84-F98)
  3. CenserSeneschal (Ceremonial pendulum censer ring control, F86-F99)
  4. RegentHollow    (Elite / Miniboss w/ 3 split crown-fins & greatsword, F85/F95)

SPOILER LOCK: containsFalseSummitReveal = false across all enemy metadata, docs & pose text.
Built on the single-source PART_SHAPES architecture verified in #126-#169:
  - Single-source PART_SHAPES drives both Blender geometry and exact pre-bevel rotated-shape bounds.
  - Emits plannedWeldOffsetRoblox, plannedWeldOffsetFromParentLimbRoblox, and accessoryPivotMinusParentPivotRoblox.
  - Zero self-parenting Chest (all Chest -> Torso); all multi-element tell glows split into independent #FFFFFF slots.
  - Verified Blender handedness: faces -Y (turns 180 deg Y in-game to face -Z), so
    Blender LeftArm (X < 0) = game RightArm, Blender RightArm (X > 0) = game LeftArm.
  - Zero .luau, zero animation clips, zero yellow/gold tells, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender needed):
    python3 assets/blender/gemini/validate_art07_batch11.py
    python3 assets/blender/gemini/art07_batch11_enemies.py --enemy all --print-blockout-json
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


DEFAULT_ENEMIES = ("throne_warden", "banner_squire", "censer_seneschal", "regent_hollow")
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
    "throne_warden": {
        "Torso": (
            _box((0.0, 0.0, 4.24), (2.02, 1.14, 2.80), mat_idx=0),
            _box((0.0, 0.0, 2.70), (1.76, 1.02, 0.86), mat_idx=1),
            _box((0.0, 0.0, 5.66), (2.24, 1.20, 0.54), mat_idx=1),         # maxZ=5.93
        ),
        "Head": (
            _box((0.0, -0.06, 6.50), (0.90, 0.94, 1.20), mat_idx=0),       # minZ=5.90 overlaps collar
            _box((0.0, -0.52, 6.46), (0.56, 0.16, 0.72), mat_idx=1),
            _box((0.0, -0.06, 7.22), (0.78, 0.82, 0.36), mat_idx=1),       # maxZ=7.40
        ),
        "LeftArm": (
            _box((-1.46, 0.0, 4.94), (0.58, 0.62, 1.32), mat_idx=0),
            _box((-1.52, -0.08, 3.76), (0.54, 0.58, 1.16), mat_idx=1),     # X=-1.79..-1.25, Y=-0.37..+0.21
        ),
        "RightArm": (
            _box((1.46, 0.0, 4.94), (0.58, 0.62, 1.32), mat_idx=0),
            _box((1.52, -0.08, 3.76), (0.54, 0.58, 1.16), mat_idx=1),      # X=+1.25..+1.79, Y=-0.37..+0.21
        ),
        "LeftLeg": _biped_leg(-0.56, 1.84, 0.42, 0.64, 0.72),
        "RightLeg": _biped_leg(0.56, 1.84, 0.42, 0.64, 0.72),
        # Royal kite shield flush on Blender RightArm (+X = game LeftArm)
        "ThroneShield": (
            _box((1.90, -0.18, 3.78), (0.34, 1.44, 2.48), mat_idx=0),      # overlaps forearm X=+1.73..+1.79
            _box((2.06, -0.18, 4.92), (0.24, 1.16, 0.36), mat_idx=1),
            _box((2.06, -0.18, 2.60), (0.24, 0.88, 0.42), mat_idx=1),
        ),
        # Long halberd on Blender LeftArm (-X = game RightArm)
        "RoyalHalberd": (
            _box((-1.52, -0.44, 3.50), (0.18, 0.56, 0.18), mat_idx=1),     # overlaps forearm Y=-0.37..-0.16
            _cyl((-1.52, -0.68, 4.18), 0.10, 5.24, segs=8, mat_idx=1),     # Z=1.56..6.80
            _box((-1.52, -0.68, 6.46), (0.32, 0.68, 0.82), mat_idx=0),     # halberd axe head
        ),
        "Chest": (_box((0.0, -0.66, 4.32), (0.44, 0.28, 0.66), mat_idx=0),),
        "ShieldGlow": (_box((2.16, -0.18, 3.78), (0.18, 1.06, 1.68), mat_idx=0),),
        "HalberdGlow": (_box((-1.52, -0.96, 6.82), (0.36, 0.52, 0.64), mat_idx=0),),
    },
    "banner_squire": {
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
        # Twin dorsal torn royal pennants clear behind Torso/arms (minY=0.78 > 0.47 -> +0.31 Y clear!)
        "SquireBanners": (
            _box((0.0, 0.90, 4.24), (2.36, 0.22, 0.26), mat_idx=1),
            _box((-1.08, 0.90, 5.42), (0.38, 0.22, 2.24), mat_idx=0),
            _box((1.08, 0.90, 5.42), (0.38, 0.22, 2.24), mat_idx=0),
        ),
        "Chest": (_box((0.0, -0.51, 3.70), (0.34, 0.28, 0.56), mat_idx=0),),
        "LeftBannerGlow": (_box((-1.08, 0.90, 5.46), (0.20, 0.42, 1.56), mat_idx=0),),
        "RightBannerGlow": (_box((1.08, 0.90, 5.46), (0.20, 0.42, 1.56), mat_idx=0),),
    },
    "censer_seneschal": {
        "Torso": (
            _box((0.0, 0.0, 3.90), (1.78, 1.04, 2.96), mat_idx=0),
            _box((0.0, 0.0, 2.12), (1.94, 1.12, 1.48), mat_idx=0),
            _box((0.0, 0.0, 5.48), (2.00, 1.08, 0.54), mat_idx=1),         # maxZ=5.75
        ),
        "Head": (
            _box((0.0, -0.06, 6.32), (0.90, 0.94, 1.24), mat_idx=0),       # minZ=5.70 overlaps collar
            _box((0.0, -0.50, 6.28), (0.58, 0.16, 0.78), mat_idx=1),
            _box((0.0, -0.08, 7.12), (0.78, 0.82, 0.48), mat_idx=1),       # maxZ=7.36
        ),
        "LeftArm": (
            _box((-1.28, 0.0, 4.76), (0.52, 0.56, 1.26), mat_idx=0),
            _box((-1.34, -0.10, 3.66), (0.46, 0.50, 1.10), mat_idx=1),
        ),
        "RightArm": (
            _box((1.28, 0.0, 4.76), (0.52, 0.56, 1.26), mat_idx=0),
            _box((1.34, -0.10, 3.66), (0.46, 0.50, 1.10), mat_idx=1),
        ),
        "LeftLeg": _biped_leg(-0.46, 1.60, 0.36, 0.54, 0.64),
        "RightLeg": _biped_leg(0.46, 1.60, 0.36, 0.54, 0.64),
        "RoyalCenserChain": (
            _box((-1.34, -0.52, 2.80), (0.14, 0.14, 1.24), mat_idx=1),
            _box((-1.34, -0.26, 3.30), (0.14, 0.56, 0.14), mat_idx=1),     # grip overlaps forearm
        ),
        "RoyalCenserHead": (
            _cyl((-1.34, -0.52, 1.78), 0.54, 0.88, segs=8, mat_idx=1),
            _cyl((-1.34, -0.52, 2.30), 0.44, 0.24, segs=8, mat_idx=0),
            _cyl((-1.34, -0.52, 1.30), 0.30, 0.12, segs=8, mat_idx=1),
        ),
        "Chest": (_box((0.0, -0.60, 4.00), (0.40, 0.28, 0.62), mat_idx=0),),
        "CenserGlow": (_cyl((-1.34, -0.52, 1.80), 0.58, 0.34, segs=8, mat_idx=0),),
    },
    "regent_hollow": {
        "Torso": (
            _box((0.0, 0.0, 4.98), (2.38, 1.24, 3.52), mat_idx=0),         # maxY=0.62
            _box((0.0, 0.0, 2.82), (2.56, 1.32, 1.52), mat_idx=0),         # maxY=0.66
            _box((0.0, 0.0, 6.88), (2.76, 1.34, 0.68), mat_idx=1),         # maxY=0.67, maxZ=7.22
        ),
        "Head": (
            _box((0.0, -0.06, 7.82), (1.06, 1.08, 1.32), mat_idx=0),       # minZ=7.16 overlaps collar
            _box((0.0, -0.58, 7.78), (0.64, 0.18, 0.86), mat_idx=1),
            _box((0.0, -0.06, 8.76), (0.98, 0.98, 0.68), mat_idx=1),       # broken royal crown (maxZ=9.10)
        ),
        "LeftArm": (
            _box((-1.74, 0.0, 5.96), (0.68, 0.70, 1.54), mat_idx=0),
            _box((-1.80, -0.10, 4.62), (0.62, 0.64, 1.34), mat_idx=1),     # X=-2.11..-1.49, Y=-0.42..+0.22
        ),
        "RightArm": (
            _box((1.74, 0.0, 5.96), (0.68, 0.70, 1.54), mat_idx=0),
            _box((1.80, -0.10, 4.62), (0.62, 0.64, 1.34), mat_idx=1),
        ),
        "LeftLeg": _biped_leg(-0.68, 2.20, 0.48, 0.74, 0.84),
        "RightLeg": _biped_leg(0.68, 2.20, 0.48, 0.74, 0.84),
        # 3 torn dorsal iron crown-fins clear behind Torso/arms (minY=0.97 > 0.67 -> +0.30 Y clear!)
        "RegentFins": (
            _box((0.0, 1.09, 5.32), (2.88, 0.24, 0.30), mat_idx=1),
            _box((-1.36, 1.11, 6.58), (0.50, 0.24, 2.88), mat_idx=0),
            _box((0.0, 1.11, 7.06), (0.58, 0.26, 3.72), mat_idx=1),
            _box((1.36, 1.11, 6.58), (0.50, 0.24, 2.88), mat_idx=0),
        ),
        # Monumental greatsword on Blender LeftArm (-X = game RightArm)
        "RegentGreatsword": (
            _box((-1.80, -0.50, 4.34), (0.20, 0.58, 0.20), mat_idx=1),     # overlaps forearm Y=-0.42..-0.21
            _box((-1.80, -0.90, 4.34), (0.72, 0.18, 0.28), mat_idx=1),     # wide crossguard
            _box((-1.80, -2.30, 4.34), (0.20, 2.66, 0.46), mat_idx=0),     # massive greatsword blade
        ),
        "Chest": (_box((0.0, -0.74, 5.14), (0.50, 0.32, 0.74), mat_idx=0),),
        "LeftFinGlow": (_box((-1.36, 1.11, 6.62), (0.20, 0.48, 2.04), mat_idx=0),),
        "CenterFinGlow": (_box((0.0, 1.11, 7.10), (0.22, 0.52, 2.62), mat_idx=0),),
        "RightFinGlow": (_box((1.36, 1.11, 6.62), (0.20, 0.48, 2.04), mat_idx=0),),
        "GreatswordGlow": (_box((-1.80, -3.14, 4.34), (0.24, 1.48, 0.50), mat_idx=0),),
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
    "throne_warden": EnemySpec(
        enemy_id="throne_warden",
        display_name="ThroneWarden",
        role="Shield guardian (kite shield + halberd)",
        is_elite=False,
        floors_proposed="82-96",
        triangle_budget=3500,
        texture_budget=4,
        palette={"iron": "#393B47", "marble": "#5C6170", "pale_stone": "#9BA7BD", "chest_steel": "#78A0FF", "rest": "#484D5E"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 4.24), 760, True, pivot_note="broad royal guard cuirass"),
            PartSpec("Head", "Head", (0.0, -0.06, 5.90), 340, True, pivot_note="crowned warden helm"),
            PartSpec("LeftArm", "LeftArm", (-1.46, 0.0, 5.60), 250, True, pivot_note="halberd arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.46, 0.0, 5.60), 250, True, pivot_note="shield arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.56, 0.0, 2.26), 220, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.56, 0.0, 2.26), 220, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("ThroneShield", "RightArm", (1.46, 0.0, 5.60), 460, True, pivot_note="royal kite shield flush on RightArm"),
            PartSpec("RoyalHalberd", "LeftArm", (-1.46, 0.0, 5.60), 380, True, pivot_note="long halberd on LeftArm"),
            PartSpec("Chest", "Torso", (0.0, -0.66, 4.32), 56, False, True, "ChestSteel", "#78A0FF", "cool-steel chest core (parent=Torso)"),
            PartSpec("ShieldGlow", "RightArm", (1.46, 0.0, 5.60), 64, False, False, "ShieldGlow", "#FFFFFF", "outer shield tell (tint #B8D4FF)"),
            PartSpec("HalberdGlow", "LeftArm", (-1.46, 0.0, 5.60), 60, False, False, "HalberdGlow", "#FFFFFF", "halberd head tell (tint #B8D4FF)"),
        ),
        animation_poses={
            "idle": "upright formal guard, shield angled, halberd planted",
            "move": "disciplined advancing march",
            "attack": "shield braces -> pale-blue (#B8D4FF) halberd sweep",
            "recovery": "halberd dipped low opening flank",
            "stagger": "shield forced aside",
            "defeat": "kneels beside halberd, fades to pale ash",
        },
    ),
    "banner_squire": EnemySpec(
        enemy_id="banner_squire",
        display_name="BannerSquire",
        role="Support (twin dorsal pennants w/ split glows)",
        is_elite=False,
        floors_proposed="84-98",
        triangle_budget=3500,
        texture_budget=4,
        palette={"iron": "#363844", "marble": "#5A5F70", "pale_stone": "#9BA7BD", "chest_steel": "#78A0FF", "rest": "#464B5E"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.62), 720, True, pivot_note="slender squire tabard"),
            PartSpec("Head", "Head", (0.0, -0.04, 5.19), 360, True, pivot_note="squire hood"),
            PartSpec("LeftArm", "LeftArm", (-0.98, 0.0, 4.86), 230, True, pivot_note="channel arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (0.98, 0.0, 4.86), 230, True, pivot_note="channel arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.32, 0.0, 1.66), 190, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.32, 0.0, 1.66), 190, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("SquireBanners", "Torso", (0.0, 0.90, 4.92), 540, True, pivot_note="twin dorsal pennants clear +0.31 Y"),
            PartSpec("Chest", "Torso", (0.0, -0.51, 3.70), 56, False, True, "ChestSteel", "#78A0FF", "cool-steel chest core (parent=Torso)"),
            PartSpec("LeftBannerGlow", "Torso", (-1.08, 0.90, 5.46), 52, False, False, "LeftBannerGlow", "#FFFFFF", "independent left pennant tell (tint #B8D4FF)"),
            PartSpec("RightBannerGlow", "Torso", (1.08, 0.90, 5.46), 52, False, False, "RightBannerGlow", "#FFFFFF", "independent right pennant tell (tint #B8D4FF)"),
        ),
        animation_poses={
            "idle": "upright poised stance, banners hanging steady",
            "move": "quiet stately glide",
            "attack": "arms lift -> pale-blue (#B8D4FF) cadence aura pulse",
            "recovery": "arms drop low, pennants dim",
            "stagger": "rebounds backward breaking cadence",
            "defeat": "banners settle downward, disperses into cool ash",
        },
    ),
    "censer_seneschal": EnemySpec(
        enemy_id="censer_seneschal",
        display_name="CenserSeneschal",
        role="Area-control (ceremonial pendulum censer)",
        is_elite=False,
        floors_proposed="86-99",
        triangle_budget=3500,
        texture_budget=4,
        palette={"iron": "#3B3C49", "marble": "#5F6373", "pale_stone": "#9BA7BD", "chest_steel": "#78A0FF", "rest": "#4A4E60"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.90), 780, True, pivot_note="tall seneschal mantle"),
            PartSpec("Head", "Head", (0.0, -0.06, 5.70), 380, True, pivot_note="peaked seneschal hood"),
            PartSpec("LeftArm", "LeftArm", (-1.28, 0.0, 5.39), 260, True, pivot_note="censer arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.28, 0.0, 5.39), 260, True, pivot_note="counterbalance arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.46, 0.0, 1.96), 220, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.46, 0.0, 1.96), 220, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RoyalCenserChain", "LeftArm", (-1.28, 0.0, 5.39), 260, True, pivot_note="chain link descending from LeftArm"),
            PartSpec("RoyalCenserHead", "LeftArm", (-1.34, -0.52, 2.30), 480, True, pivot_note="independent pendulum pivot on censer"),
            PartSpec("Chest", "Torso", (0.0, -0.60, 4.00), 56, False, True, "ChestSteel", "#78A0FF", "cool-steel chest core (parent=Torso)"),
            PartSpec("CenserGlow", "LeftArm", (-1.34, -0.52, 2.30), 84, False, False, "CenserGlow", "#FFFFFF", "vent band tell (tint #B8D4FF)"),
        ),
        animation_poses={
            "idle": "bowed stately stance, censer swaying low",
            "move": "slow ceremonial stalk",
            "attack": "overhead swing -> pale-blue (#B8D4FF) pendulum sweep ring",
            "recovery": "censer drags wide open for punish",
            "stagger": "steps back, censer swings inward",
            "defeat": "censer settles quietly onto stone",
        },
    ),
    "regent_hollow": EnemySpec(
        enemy_id="regent_hollow",
        display_name="RegentHollow",
        role="Elite / Miniboss (3 split iron crown-fins + greatsword)",
        is_elite=True,
        floors_proposed="85, 95",
        triangle_budget=4500,
        texture_budget=4,
        palette={"iron": "#30323E", "marble": "#555A6B", "pale_stone": "#9BA7BD", "chest_steel": "#78A0FF", "rest": "#424658"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 4.98), 980, True, pivot_note="towering hollow regent cuirass"),
            PartSpec("Head", "Head", (0.0, -0.06, 7.16), 460, True, pivot_note="broken hollow royal crown"),
            PartSpec("LeftArm", "LeftArm", (-1.74, 0.0, 6.73), 340, True, pivot_note="greatsword arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.74, 0.0, 6.73), 340, True, pivot_note="command arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.68, 0.0, 2.68), 280, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.68, 0.0, 2.68), 280, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RegentFins", "Torso", (0.0, 1.11, 6.24), 660, True, pivot_note="3 dorsal crown-fins clear +0.30 Y"),
            PartSpec("RegentGreatsword", "LeftArm", (-1.74, 0.0, 6.73), 520, True, pivot_note="monumental greatsword on LeftArm"),
            PartSpec("Chest", "Torso", (0.0, -0.74, 5.14), 56, False, True, "ChestSteel", "#78A0FF", "cool-steel chest core (parent=Torso)"),
            PartSpec("LeftFinGlow", "Torso", (-1.36, 1.11, 6.62), 44, False, False, "LeftFinGlow", "#FFFFFF", "independent left fin tell (tint #B8D4FF)"),
            PartSpec("CenterFinGlow", "Torso", (0.0, 1.11, 7.10), 44, False, False, "CenterFinGlow", "#FFFFFF", "independent center fin tell (tint #B8D4FF)"),
            PartSpec("RightFinGlow", "Torso", (1.36, 1.11, 6.62), 44, False, False, "RightFinGlow", "#FFFFFF", "independent right fin tell (tint #B8D4FF)"),
            PartSpec("GreatswordGlow", "LeftArm", (-1.74, 0.0, 6.73), 72, False, False, "GreatswordGlow", "#FFFFFF", "greatsword tip tell (tint #B8D4FF)"),
        ),
        animation_poses={
            "idle": "tall dignified stance, greatsword held low right",
            "move": "unhurried commanding stride",
            "attack": "crown fins flare left-to-right pale-blue (#B8D4FF) -> sweeping greatsword combo",
            "recovery": "blade grounded momentarily, fins dim",
            "stagger": "drops to one knee brace",
            "defeat": "fins dim sequentially, dissolves into pale stone ash",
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
    seed_off = seed + sum(ord(ch) for ch in enemy_id) * 59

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
            vein = 1.0 if ((x + y * 2) % 64) < 2 else 0.0
            shade = 0.72 + 0.56 * n1 + 0.20 * vein
            r0 = _clamp_u8(c_main[0] * shade + (n2 - 0.5) * 20)
            g0 = _clamp_u8(c_main[1] * shade + (n2 - 0.5) * 18)
            b0 = _clamp_u8(c_main[2] * shade + (n2 - 0.5) * 24)
            rg0 = _clamp_u8(146 + 56 * (1.0 - n1) - 18 * vein)
            ma.extend((r0, g0, b0))
            mr.extend((rg0, rg0, rg0))

            edge = 1.0 if ((x % 32) < 2 or (y % 32) < 2) else 0.0
            tshade = 0.78 + 0.46 * n2 + 0.16 * edge
            r1 = _clamp_u8(c_trim[0] * tshade + edge * 20)
            g1 = _clamp_u8(c_trim[1] * tshade + edge * 18)
            b1 = _clamp_u8(c_trim[2] * tshade + edge * 22)
            rg1 = _clamp_u8(108 + 64 * (1.0 - n2) - 24 * edge)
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
        "containsFalseSummitReveal": False,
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


def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float = 0.24) -> Any:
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


def _make_untextured_mat(name: str, hex_code: str, emission_strength: float = 0.0, roughness: float = 0.50) -> Any:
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
        "main": _make_textured_mat(f"{enemy_id}_main", tex_dir / f"{enemy_id}_main_albedo.png", tex_dir / f"{enemy_id}_main_roughness.png", metallic=0.22),
        "trim": _make_textured_mat(f"{enemy_id}_trim", tex_dir / f"{enemy_id}_trim_albedo.png", tex_dir / f"{enemy_id}_trim_roughness.png", metallic=0.38),
        "chest": _make_untextured_mat(f"{enemy_id}_chest", chest_hex, emission_strength=2.5, roughness=0.30),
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
    parser = argparse.ArgumentParser(description="ART-07 Batch 11 (Fallen Kingdom 2) procedural enemy generator")
    parser.add_argument("--enemy", choices=("all",) + DEFAULT_ENEMIES, default="all")
    parser.add_argument("--out-dir", default="/tmp/ascend-test/art07_batch11")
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
