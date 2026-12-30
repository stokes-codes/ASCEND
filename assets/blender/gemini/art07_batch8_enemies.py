"""ART-07 Batch 8 — Procedural Blender 4.x/5.x generator for Shattered Realm (F51-F75) Batch 1.

Matches ART-07 Roster Plan (#125) Shattered Realm visual language (floating obsidian masonry slabs,
geometric stitched violet seams #7B5BC4, pale slate trim #9A9FB0, Riftmason tell family #A45BFF):
  1. SeamCutter      (Rift-line melee, F51-F64)        -- angular obsidian slab-runner w/ rift cleaver
  2. PlumblineCaster (Geometric beam caster, F53-F68)  -- monolith caster w/ dorsal plumb-frame & split glows
  3. ShardStrider    (Blink-step skirmisher, F55-F72)  -- lean strider w/ twin shard-vanes & rift blades

Built on the single-source PART_SHAPES architecture verified in #126-#166:
  - Single-source PART_SHAPES drives both Blender geometry and exact pre-bevel rotated-shape bounds.
  - Emits plannedWeldOffsetRoblox, plannedWeldOffsetFromParentLimbRoblox, and accessoryPivotMinusParentPivotRoblox.
  - Zero self-parenting Chest (all Chest -> Torso); multi-element tell glows split into independent #FFFFFF slots.
  - Verified Blender handedness: faces -Y (turns 180 deg Y in-game to face -Z), so
    Blender LeftArm (X < 0) = game RightArm, Blender RightArm (X > 0) = game LeftArm.
  - Zero .luau, zero animation clips, zero yellow/gold tells, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender needed):
    python3 assets/blender/gemini/validate_art07_batch8.py
    python3 assets/blender/gemini/art07_batch8_enemies.py --enemy all --print-blockout-json

Headless Blender 5.3.1 example:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/art07_batch8_enemies.py -- \\
      --enemy all --out-dir /tmp/ascend-test/art07_batch8 --seed 2026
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


DEFAULT_ENEMIES = ("seam_cutter", "plumbline_caster", "shard_strider")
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


def _rift_blade(side: float) -> tuple[ShapeEntry, ...]:
    sx = side * 1.06
    return (
        _box((sx, -0.40, 3.06), (0.14, 0.44, 0.14), mat_idx=1),  # grip overlaps forearm Y=-0.30..-0.18
        _box((sx, -0.74, 3.06), (0.28, 0.24, 0.26), mat_idx=1),  # angular notch guard
        _box((sx, -1.26, 3.06), (0.12, 0.88, 0.22), mat_idx=0),  # obsidian rift blade (minY=-1.70)
    )


PART_SHAPES: dict[str, dict[str, tuple[ShapeEntry, ...]]] = {
    "seam_cutter": {
        "Torso": (
            _box((0.0, 0.0, 3.92), (1.76, 1.04, 2.70), mat_idx=0),         # angular obsidian torso (maxY=0.52)
            _box((0.0, 0.0, 2.40), (1.56, 0.94, 0.80), mat_idx=1),
            _box((0.0, 0.0, 5.26), (1.98, 1.12, 0.54), mat_idx=1),         # maxY=0.56, maxZ=5.53
        ),
        "Head": (
            _box((0.0, -0.06, 6.10), (0.86, 0.90, 1.20), mat_idx=0),       # minZ=5.50 overlaps collar
            _box((0.0, -0.50, 6.06), (0.52, 0.16, 0.72), mat_idx=1),
            _box((0.0, -0.06, 6.82), (0.76, 0.80, 0.34), mat_idx=1),       # flat keystone helm (maxZ=6.99)
        ),
        "LeftArm": (
            _box((-1.30, 0.0, 4.54), (0.54, 0.58, 1.28), mat_idx=0),
            _box((-1.36, -0.08, 3.40), (0.50, 0.54, 1.10), mat_idx=1),     # X=-1.61..-1.11, Y=-0.35..+0.19
        ),
        "RightArm": (
            _box((1.30, 0.0, 4.54), (0.54, 0.58, 1.28), mat_idx=0),
            _box((1.36, -0.08, 3.40), (0.50, 0.54, 1.10), mat_idx=1),
        ),
        "LeftLeg": _biped_leg(-0.48, 1.66, 0.38, 0.56, 0.66),
        "RightLeg": _biped_leg(0.48, 1.66, 0.38, 0.56, 0.66),
        # Floating angular dorsal masonry slabs clear behind Torso/arms (minY=0.84 > 0.56 -> +0.28 Y clear!)
        "SlabShoulders": (
            _box((-0.78, 0.96, 5.24), (0.74, 0.24, 1.18), (0.0, -0.14, 0.0), mat_idx=0),
            _box((0.78, 0.96, 5.24), (0.74, 0.24, 1.18), (0.0, 0.14, 0.0), mat_idx=0),
            _box((0.0, 0.98, 4.62), (1.36, 0.22, 0.40), mat_idx=1),
        ),
        # Long geometric rift-line cleaver on Blender LeftArm (-X = game RightArm)
        "SeamCleaver": (
            _box((-1.36, -0.48, 3.16), (0.18, 0.64, 0.18), mat_idx=1),     # grip overlaps forearm Y=-0.35..-0.16
            _box((-1.36, -1.56, 3.16), (0.20, 1.68, 0.54), mat_idx=0),     # square-tipped slab cleaver (minY=-2.40)
            _box((-1.36, -2.02, 3.16), (0.26, 0.44, 0.62), mat_idx=1),
        ),
        "Chest": (_box((0.0, -0.58, 4.02), (0.38, 0.28, 0.64), mat_idx=0),),
        "CleaverGlow": (_box((-1.36, -2.54, 3.16), (0.22, 0.46, 0.58), mat_idx=0),),
    },
    "plumbline_caster": {
        "Torso": (
            _box((0.0, 0.0, 3.74), (1.34, 0.86, 2.54), mat_idx=0),         # monolith caster frame (maxY=0.43)
            _box((0.0, 0.0, 1.98), (1.52, 0.94, 1.48), mat_idx=0),         # maxY=0.47
            _box((0.0, 0.0, 5.06), (1.52, 0.94, 0.54), mat_idx=1),         # maxY=0.47, maxZ=5.33
        ),
        "Head": (
            _box((0.0, -0.04, 5.90), (0.80, 0.84, 1.20), mat_idx=0),       # minZ=5.30 overlaps collar
            _box((0.0, -0.44, 5.86), (0.48, 0.16, 0.72), mat_idx=1),
            _box((0.0, -0.04, 6.64), (0.64, 0.68, 0.44), mat_idx=1),       # angular monolith cap (maxZ=6.86)
        ),
        "LeftArm": (
            _box((-1.04, 0.0, 4.38), (0.42, 0.46, 1.22), mat_idx=0),
            _box((-1.10, -0.08, 3.34), (0.42, 0.46, 1.02), mat_idx=1),     # X=-1.31..-0.89, Y=-0.31..+0.15
        ),
        "RightArm": (
            _box((1.04, 0.0, 4.38), (0.42, 0.46, 1.22), mat_idx=0),
            _box((1.10, -0.08, 3.34), (0.42, 0.46, 1.02), mat_idx=1),
        ),
        "LeftLeg": _biped_leg(-0.36, 1.40, 0.30, 0.40, 0.50),
        "RightLeg": _biped_leg(0.36, 1.40, 0.30, 0.40, 0.50),
        # Suspended geometric plumb-frame clearly behind Torso/arms (minY=0.80 > 0.47 -> +0.33 Y clear!)
        "PlumbFrame": (
            _box((0.0, 0.92, 4.24), (2.40, 0.22, 0.24), mat_idx=1),
            _box((-1.10, 0.92, 5.38), (0.24, 0.24, 2.24), mat_idx=1),
            _box((1.10, 0.92, 5.38), (0.24, 0.24, 2.24), mat_idx=1),
            _box((0.0, 0.92, 6.48), (2.40, 0.22, 0.24), mat_idx=0),
        ),
        # Snapped geometric plumb-staff on Blender LeftArm (-X = game RightArm)
        "PlumbStaff": (
            _box((-1.10, -0.38, 3.16), (0.16, 0.46, 0.16), mat_idx=1),     # grip overlaps forearm Y=-0.31..-0.15
            _cyl((-1.10, -0.64, 4.02), 0.09, 4.84, segs=6, mat_idx=1),     # vertical shaft Z=1.60..6.44
            _box((-1.10, -0.64, 6.32), (0.34, 0.34, 0.44), mat_idx=0),     # square finial
        ),
        "Chest": (_box((0.0, -0.50, 3.84), (0.34, 0.28, 0.58), mat_idx=0),),
        # Split independent plumb-frame glow pillars proud in -Y of PlumbFrame
        "LeftPlumbGlow": (_box((-1.10, 0.92, 5.38), (0.16, 0.44, 1.56), mat_idx=0),),
        "RightPlumbGlow": (_box((1.10, 0.92, 5.38), (0.16, 0.44, 1.56), mat_idx=0),),
        "StaffGlow": (_box((-1.10, -0.64, 6.66), (0.38, 0.38, 0.32), mat_idx=0),),
    },
    "shard_strider": {
        "Torso": (
            _box((0.0, 0.0, 3.48), (1.28, 0.82, 2.30), mat_idx=0),         # lean blink-strider frame (maxY=0.41)
            _box((0.0, 0.0, 2.08), (1.38, 0.86, 0.92), mat_idx=0),         # maxY=0.43
            _box((0.0, 0.0, 4.68), (1.48, 0.92, 0.50), mat_idx=1),         # maxY=0.46, maxZ=4.93
        ),
        "Head": (
            _box((0.0, -0.04, 5.46), (0.76, 0.80, 1.12), mat_idx=0),       # minZ=4.90 overlaps collar
            _box((0.0, -0.42, 5.42), (0.46, 0.16, 0.66), mat_idx=1),
            _box((0.0, -0.02, 6.16), (0.64, 0.72, 0.36), mat_idx=1),       # angular crest (maxZ=6.34)
        ),
        "LeftArm": (
            _box((-1.00, 0.0, 4.14), (0.42, 0.44, 1.14), mat_idx=0),
            _box((-1.06, -0.08, 3.24), (0.40, 0.44, 0.96), mat_idx=1),     # X=-1.26..-0.86, Y=-0.30..+0.14
        ),
        "RightArm": (
            _box((1.00, 0.0, 4.14), (0.42, 0.44, 1.14), mat_idx=0),
            _box((1.06, -0.08, 3.24), (0.40, 0.44, 0.96), mat_idx=1),
        ),
        "LeftLeg": _biped_leg(-0.34, 1.48, 0.30, 0.38, 0.48),
        "RightLeg": _biped_leg(0.34, 1.48, 0.30, 0.38, 0.48),
        # Twin floating shard vanes clearly behind Torso/arms (minY=0.74 > 0.46 -> +0.28 Y clear!)
        "StriderVanes": (
            _box((-0.62, 0.86, 4.02), (0.36, 0.20, 2.08), (0.08, -0.22, 0.0), mat_idx=1),
            _box((0.62, 0.86, 4.02), (0.36, 0.20, 2.08), (0.08, 0.22, 0.0), mat_idx=1),
        ),
        "LeftRiftBlade": _rift_blade(-1.0),
        "RightRiftBlade": _rift_blade(1.0),
        "Chest": (_box((0.0, -0.48, 3.60), (0.32, 0.28, 0.56), mat_idx=0),),
        "LeftBladeGlow": (_box((-1.06, -1.62, 3.06), (0.16, 0.72, 0.24), mat_idx=0),),
        "RightBladeGlow": (_box((1.06, -1.62, 3.06), (0.16, 0.72, 0.24), mat_idx=0),),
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
    "seam_cutter": EnemySpec(
        enemy_id="seam_cutter",
        display_name="SeamCutter",
        role="Rift-line melee (floating obsidian slabs + rift cleaver)",
        is_elite=False,
        floors_proposed="51-64",
        triangle_budget=3500,
        texture_budget=4,
        palette={"obsidian": "#2B2C38", "slate": "#4B4E63", "pale_trim": "#9A9FB0", "chest_seam": "#7B5BC4", "rest": "#3E3B52"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.92), 760, True, pivot_note="angular obsidian torso"),
            PartSpec("Head", "Head", (0.0, -0.06, 5.50), 340, True, pivot_note="flat keystone helm"),
            PartSpec("LeftArm", "LeftArm", (-1.30, 0.0, 5.18), 250, True, pivot_note="cleaver arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.30, 0.0, 5.18), 250, True, pivot_note="balance arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.48, 0.0, 2.04), 220, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.48, 0.0, 2.04), 220, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("SlabShoulders", "Torso", (0.0, 0.96, 5.10), 460, True, pivot_note="dorsal floating masonry slabs clear +0.28 Y"),
            PartSpec("SeamCleaver", "LeftArm", (-1.30, 0.0, 5.18), 360, True, pivot_note="rift-line cleaver on LeftArm"),
            PartSpec("Chest", "Torso", (0.0, -0.58, 4.02), 56, False, True, "ChestSeam", "#7B5BC4", "stitched violet seam core (parent=Torso)"),
            PartSpec("CleaverGlow", "LeftArm", (-1.30, 0.0, 5.18), 64, False, False, "CleaverGlow", "#FFFFFF", "cleaver tip tell (tint #A45BFF)"),
        ),
        animation_poses={
            "idle": "grounded angular stance, cleaver held low right",
            "move": "heavy stepping stride, dorsal slabs hovering steady",
            "attack": "cleaver arcs overhead -> violet (#A45BFF) rift-line chop",
            "recovery": "slab cleaver planted momentarily, torso open",
            "stagger": "knocked backward, dorsal slabs tilt",
            "defeat": "splits silently into cooling slate fragments",
        },
    ),
    "plumbline_caster": EnemySpec(
        enemy_id="plumbline_caster",
        display_name="PlumblineCaster",
        role="Geometric beam caster (dorsal plumb-frame + plumb staff)",
        is_elite=False,
        floors_proposed="53-68",
        triangle_budget=3500,
        texture_budget=4,
        palette={"obsidian": "#272A36", "slate": "#494D63", "pale_trim": "#9A9FB0", "chest_seam": "#7B5BC4", "rest": "#3C3A52"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.74), 740, True, pivot_note="monolith caster frame"),
            PartSpec("Head", "Head", (0.0, -0.04, 5.30), 360, True, pivot_note="angular monolith cap"),
            PartSpec("LeftArm", "LeftArm", (-1.04, 0.0, 4.99), 240, True, pivot_note="staff arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.04, 0.0, 4.99), 240, True, pivot_note="channel arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.36, 0.0, 1.70), 200, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.36, 0.0, 1.70), 200, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("PlumbFrame", "Torso", (0.0, 0.92, 5.38), 520, True, pivot_note="dorsal plumb-frame clear +0.33 Y"),
            PartSpec("PlumbStaff", "LeftArm", (-1.04, 0.0, 4.99), 340, True, pivot_note="vertical plumb staff on LeftArm"),
            PartSpec("Chest", "Torso", (0.0, -0.50, 3.84), 56, False, True, "ChestSeam", "#7B5BC4", "stitched violet seam core (parent=Torso)"),
            PartSpec("LeftPlumbGlow", "Torso", (-1.10, 0.92, 5.38), 48, False, False, "LeftPlumbGlow", "#FFFFFF", "independent left plumb pillar tell (tint #A45BFF)"),
            PartSpec("RightPlumbGlow", "Torso", (1.10, 0.92, 5.38), 48, False, False, "RightPlumbGlow", "#FFFFFF", "independent right plumb pillar tell (tint #A45BFF)"),
            PartSpec("StaffGlow", "LeftArm", (-1.04, 0.0, 4.99), 58, False, False, "StaffGlow", "#FFFFFF", "staff finial tell (tint #A45BFF)"),
        ),
        animation_poses={
            "idle": "rigid geometric posture, vertical staff held steady",
            "move": "smooth hovering glide just over stone",
            "attack": "plumb pillars flare -> snapped violet (#A45BFF) line beam",
            "recovery": "lowers staff slightly, frame dims",
            "stagger": "rebounds backward, frame skews",
            "defeat": "breaks along geometric seams into slate dust",
        },
    ),
    "shard_strider": EnemySpec(
        enemy_id="shard_strider",
        display_name="ShardStrider",
        role="Blink-step skirmisher (twin dorsal shard vanes + rift blades)",
        is_elite=False,
        floors_proposed="55-72",
        triangle_budget=3500,
        texture_budget=4,
        palette={"obsidian": "#2D2A3A", "slate": "#4E4A66", "pale_trim": "#9A9FB0", "chest_seam": "#7B5BC4", "rest": "#413C56"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.48), 700, True, pivot_note="lean blink-strider torso"),
            PartSpec("Head", "Head", (0.0, -0.04, 4.90), 340, True, pivot_note="crested angular helm"),
            PartSpec("LeftArm", "LeftArm", (-1.00, 0.0, 4.71), 230, True, pivot_note="left rift blade arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.00, 0.0, 4.71), 230, True, pivot_note="right rift blade arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.34, 0.0, 1.78), 190, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.34, 0.0, 1.78), 190, True, pivot_note="boot flush at Z=0.000"),
            PartSpec("StriderVanes", "Torso", (0.0, 0.86, 4.02), 460, True, pivot_note="twin floating shard vanes clear +0.28 Y"),
            PartSpec("LeftRiftBlade", "LeftArm", (-1.00, 0.0, 4.71), 230, True, pivot_note="left rift blade on LeftArm"),
            PartSpec("RightRiftBlade", "RightArm", (1.00, 0.0, 4.71), 230, True, pivot_note="right rift blade on RightArm"),
            PartSpec("Chest", "Torso", (0.0, -0.48, 3.60), 56, False, True, "ChestSeam", "#7B5BC4", "stitched violet seam core (parent=Torso)"),
            PartSpec("LeftBladeGlow", "LeftArm", (-1.00, 0.0, 4.71), 52, False, False, "LeftBladeGlow", "#FFFFFF", "left blade tell (tint #A45BFF)"),
            PartSpec("RightBladeGlow", "RightArm", (1.00, 0.0, 4.71), 52, False, False, "RightBladeGlow", "#FFFFFF", "right blade tell (tint #A45BFF)"),
        ),
        animation_poses={
            "idle": "crouched spring stance, dorsal vanes angled outward",
            "move": "quick darting blink-step, blades swept back",
            "attack": "cross-vane flare -> twin violet (#A45BFF) blink slash",
            "recovery": "skids forward open for punish",
            "stagger": "blades forced wide apart",
            "defeat": "vanes scatter into slate shards, body fades cleanly",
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
    seed_off = seed + sum(ord(ch) for ch in enemy_id) * 43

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
    parser = argparse.ArgumentParser(description="ART-07 Batch 8 (Shattered Realm 1) procedural enemy generator")
    parser.add_argument("--enemy", choices=("all",) + DEFAULT_ENEMIES, default="all")
    parser.add_argument("--out-dir", default="/tmp/ascend-test/art07_batch8")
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
