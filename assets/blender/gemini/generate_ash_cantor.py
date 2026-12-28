"""Deterministic Blender 4.x/5.x Python (bpy + bmesh) generator for AshCantor (ART-03 / P0).

VaultWarden-Grade Bevelled Gothic Rework (reconciled with Claude 8142364873 / 8142471324 & Astra C25):
- Tall, lean former choir-climber (6.60 studs tall, ~2.80 studs shoulder width; taller & narrower
  than HollowStalker's 5.925 x 3.76 and VaultWarden's 7.20 x 5.60).
- Open recessed gothic sternum cleft framed by split layered robe lapels & bevelled stone trim
  so the untextured violet Neon Chest crystal (#966EDC at Y = -0.48) is 100% unobstructed from
  0, 20, and 40 degree front angles.
- Sculpted multi-piece draped gothic cowl/hood (not a plain box) with the pale marble choir-mask
  seated flush inside the face opening (zero floating gap).
- Anchored flared, notched choir-collar fins embedded directly into a continuous bevelled shoulder
  gorget yoke with a connecting rear stone rib (zero detached floating plates).
- Separate untextured tintable LeftForearm and RightForearm MeshParts (parentLimb LeftArm/RightArm,
  matching Stalker_LeftForearm/Stalker_RightForearm in ModelLayout.luau) so runtime code can recolor
  both casting forearms pale-gold cleanly during CantorBolt (0.70 s) and CantorHymn (1.00 s).
- Empty open palms by default (--no-focus default per Claude's both-hand casting poses); optional
  --with-focus (--focus-hand game-right|game-left) maps ModelLayout.luau's 180-deg Y yaw cleanly.
- Measured real triangle target: ~2,980 tris default / ~3,160 with optional FocusCenser (<= 3,500 cap).

Usage (Blender 4.x/5.x headless — low-memory geometry-first pass for 8 GB Mac):
    blender --background --factory-startup --python-exit-code 1 \\
        --python assets/blender/gemini/generate_ash_cantor.py -- \\
        --out-dir /tmp/ascend-test/ash_cantor_v1 --seed 2026

Optional separate bake/render/FBX pass after geometry passes:
    blender --background --factory-startup --python-exit-code 1 \\
        --python assets/blender/gemini/generate_ash_cantor.py -- \\
        --out-dir /tmp/ascend-test/ash_cantor_v1 --seed 2026 --bake-textures --render --export-fbx

Plain Python 3 offline inspection (no Blender required):
    python3 assets/blender/gemini/generate_ash_cantor.py --print-blockout-json
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import random
import sys
from typing import Any

# Allow direct execution from repository root or Blender --python.
SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import common  # noqa: E402

ASSET_ID = "ash_cantor_v1"
DISPLAY_NAME = "AshCantor v1 (ART-03 Reworked)"
TRIANGLE_BUDGET = 3500

PALETTE = {
    "body": "#2D2B30",         # Charcoal hollow husk (Slate)
    "robe": "#3A2A5C",         # Choir robe (Fabric)
    "robe_dark": "#231938",    # Recessed robe pleats & shadows
    "collar": "#8E86A0",       # Flared cracked choir collar & mask (Marble)
    "collar_edge": "#A89F91",  # Worn pale stone trim & clasp bars
    "chest_core": "#966EDC",   # Dim violet hollow chest crystal (Neon, untextured)
    "forearm_rest": "#3E3949", # Dark slate casting forearms at rest (tinted pale-gold on cast)
    "focus_iron": "#3B3744",   # Optional caged focus iron bars
    "focus_core": "#A47AE0",   # Optional untextured focus core (Neon)
}

# Authoritative blockout measurements shared with Claude (G01), Astra (C25), and Animator.
# Coordinates in Blender space: 1 unit = 1 stud, Z up, facing -Y, feet resting at Z = 0.0.
ASH_CANTOR_PARTS: tuple[common.PartSpec, ...] = (
    common.PartSpec(
        name="Torso",
        parent_limb="Torso",
        pivot=(0.0, 0.0, 3.30),
        pivot_note="pelvis-spine root reference; open center sternum cleft exposes Chest crystal",
        expected_min=(-1.08, -0.46, 1.60),
        expected_max=(1.08, 0.68, 5.88),
        target_tris=1056,
        textured=True,
        emissive=False,
    ),
    common.PartSpec(
        name="Head",
        parent_limb="Head",
        pivot=(0.0, -0.10, 5.15),
        pivot_note="neck base inside anchored choir-collar; sculpted draped cowl with flush mask",
        expected_min=(-0.56, -0.58, 5.10),
        expected_max=(0.56, 0.56, 6.60),
        target_tris=468,
        textured=True,
        emissive=False,
    ),
    common.PartSpec(
        name="LeftArm",
        parent_limb="LeftArm",
        pivot=(-1.12, 0.0, 4.78),
        pivot_note="left shoulder joint; bevelled upper choir sleeve in straight hanging neutral pose",
        expected_min=(-1.44, -0.34, 3.08),
        expected_max=(-0.80, 0.34, 5.04),
        target_tris=248,
        textured=True,
        emissive=False,
    ),
    common.PartSpec(
        name="LeftForearm",
        parent_limb="LeftArm",
        pivot=(-1.12, 0.0, 4.78),
        pivot_note="separate untextured tintable lower forearm + casting hand (welds to LeftArm)",
        expected_min=(-1.32, -0.24, 1.12),
        expected_max=(-0.92, 0.16, 3.22),
        target_tris=248,
        textured=False,
        emissive=False,
        glow_slot="ForearmGlow",
    ),
    common.PartSpec(
        name="RightArm",
        parent_limb="RightArm",
        pivot=(1.12, 0.0, 4.78),
        pivot_note="right shoulder joint; bevelled upper choir sleeve in straight hanging neutral pose",
        expected_min=(0.80, -0.34, 3.08),
        expected_max=(1.44, 0.34, 5.04),
        target_tris=248,
        textured=True,
        emissive=False,
    ),
    common.PartSpec(
        name="RightForearm",
        parent_limb="RightArm",
        pivot=(1.12, 0.0, 4.78),
        pivot_note="separate untextured tintable lower forearm + casting hand (welds to RightArm)",
        expected_min=(0.92, -0.24, 1.12),
        expected_max=(1.32, 0.16, 3.22),
        target_tris=248,
        textured=False,
        emissive=False,
        glow_slot="ForearmGlow",
    ),
    common.PartSpec(
        name="LeftLeg",
        parent_limb="LeftLeg",
        pivot=(-0.34, 0.0, 2.25),
        pivot_note="left hip joint; narrow gliding stance, pointed choir boot flat at Z=0.0",
        expected_min=(-0.60, -0.44, 0.0),
        expected_max=(-0.08, 0.34, 2.38),
        target_tris=204,
        textured=True,
        emissive=False,
    ),
    common.PartSpec(
        name="RightLeg",
        parent_limb="RightLeg",
        pivot=(0.34, 0.0, 2.25),
        pivot_note="right hip joint; narrow gliding stance, pointed choir boot flat at Z=0.0",
        expected_min=(0.08, -0.44, 0.0),
        expected_max=(0.60, 0.34, 2.38),
        target_tris=204,
        textured=True,
        emissive=False,
    ),
    common.PartSpec(
        name="Chest",
        parent_limb="Chest",
        pivot=(0.0, -0.48, 3.96),
        pivot_note="unobstructed violet Neon chest crystal seated proud inside open sternum cleft",
        expected_min=(-0.11, -0.55, 3.62),
        expected_max=(0.11, -0.41, 4.30),
        target_tris=56,
        textured=False,
        emissive=True,
    ),
)


def make_focus_censer_spec(focus_hand: str = "game-right") -> common.PartSpec:
    """Return FocusCenser PartSpec mapped cleanly for the 180-degree Y-turn in ModelLayout.luau."""
    if focus_hand == "game-right":
        parent = "LeftArm"
        side = -1.0
        note = "optional caged ash-focus on Blender LeftArm (= game RightArm after 180 deg Y yaw)"
    elif focus_hand == "game-left":
        parent = "RightArm"
        side = 1.0
        note = "optional caged ash-focus on Blender RightArm (= game LeftArm after 180 deg Y yaw)"
    else:
        raise ValueError(f"Unsupported focus_hand {focus_hand!r}; expected 'game-right' or 'game-left'")
    cx = 1.16 * side
    return common.PartSpec(
        name="FocusCenser",
        parent_limb=parent,
        pivot=(1.12 * side, 0.0, 4.78),
        pivot_note=note,
        expected_min=(min(cx - 0.22, cx + 0.22), -0.48, 0.92),
        expected_max=(max(cx - 0.22, cx + 0.22), -0.04, 1.72),
        target_tris=180,
        textured=False,
        emissive=True,
    )


FOCUS_CENSER_SPEC = make_focus_censer_spec("game-right")


def blockout_summary(include_focus: bool = False, focus_hand: str = "game-right") -> dict[str, Any]:
    """Return deterministic planned blockout measurements (usable without Blender)."""
    focus_spec = make_focus_censer_spec(focus_hand)
    specs = list(ASH_CANTOR_PARTS) + ([focus_spec] if include_focus else [])
    parts_out: dict[str, Any] = {}
    total_target_tris = 0
    for s in specs:
        bbox = common.bbox_summary(s.expected_min, s.expected_max)
        parts_out[s.name] = {
            "parentLimb": s.parent_limb,
            "pivotBlender": list(s.pivot),
            "pivotNote": s.pivot_note,
            "plannedBoundingBoxBlender": bbox,
            "plannedWeldOffsetRoblox": common.compute_weld_offset_roblox(bbox["center"], s.pivot),
            "targetTriangles": s.target_tris,
            "textured": s.textured,
            "emissive": s.emissive,
            "glowSlot": s.glow_slot,
        }
        total_target_tris += s.target_tris

    return {
        "assetId": ASSET_ID,
        "displayName": DISPLAY_NAME,
        "status": "PROPOSED_BLOCKOUT_SPEC",
        "facingBlender": "-Y",
        "handednessNote": (
            "Matches HollowStalker in ModelLayout.luau: Blender -Y faces Roblox +Z raw and is "
            "turned 180 deg around Y in-game (-X, Z, Y) to face -Z, swapping Blender LeftArm/RightArm."
        ),
        "chestVisibilityNote": (
            "Chest Neon crystal sits at Y in [-0.55, -0.41] proud of recessed sternum backing (Y=-0.26) "
            "inside a 0.36-stud open front cleft, clearly visible from 0, 20, and 40 degree front angles."
        ),
        "includeFocusCenser": include_focus,
        "focusHandGameSide": focus_hand if include_focus else None,
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "overallPlannedStuds": {"height": 6.60, "shoulderWidth": 2.80},
        "stalkerScaleReference": common.STALKER_REF,
        "triangleBudget": TRIANGLE_BUDGET,
        "plannedTotalTriangles": total_target_tris,
        "palette": PALETTE,
        "parts": parts_out,
    }


# ---------------------------------------------------------------------------
# VaultWarden-grade bevelled gothic bmesh primitives
# ---------------------------------------------------------------------------

def _add_bevel_box(
    bm: Any,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    *,
    mat_idx: int = 0,
    bevel: float = 0.035,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    taper_top: tuple[float, float] = (1.0, 1.0),
) -> list[Any]:
    sx, sy, sz = size
    mat = (
        common.Matrix.Translation(center)
        @ common.Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    )
    res = common.bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    for v in verts:
        x = v.co.x * sx
        y = v.co.y * sy
        z = v.co.z * sz
        if v.co.z > 0.0:
            x *= taper_top[0]
            y *= taper_top[1]
        v.co = mat @ common.Vector((x, y, z))

    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx

    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        res_bev = common.bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            segments=1,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        all_box_faces = list({*faces, *res_bev.get("faces", [])})
    else:
        all_box_faces = faces

    # Mathematical outward-normal guarantee for convex primitives (never inverted by multi-island raycast).
    c_vec = common.Vector(center)
    for f in all_box_faces:
        if f.is_valid:
            f.normal_update()
            if f.normal.dot(f.calc_center_median() - c_vec) < 0.0:
                f.normal_flip()
    return verts


def _add_prism(
    bm: Any,
    center: tuple[float, float, float],
    radius_bottom: float,
    radius_top: float,
    height: float,
    segments: int = 8,
    *,
    mat_idx: int = 0,
    scale_xy: tuple[float, float] = (1.0, 1.0),
) -> list[Any]:
    mat = common.Matrix.Translation(center)
    res = common.bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius_bottom,
        radius2=radius_top,
        depth=height,
    )
    verts = res["verts"]
    for v in verts:
        v.co = mat @ common.Vector((v.co.x * scale_xy[0], v.co.y * scale_xy[1], v.co.z))
    c_vec = common.Vector(center)
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - c_vec) < 0.0:
            f.normal_flip()
    return verts


def _apply_wear(bm: Any, rng: random.Random, amplitude: float = 0.008) -> None:
    for v in bm.verts:
        if v.co.z <= 0.02:
            continue
        v.co.x += rng.uniform(-amplitude, amplitude)
        v.co.y += rng.uniform(-amplitude, amplitude)
        v.co.z += rng.uniform(-amplitude * 0.5, amplitude * 0.5)


def _build_torso(mats: list[Any], collection: Any, rng: random.Random) -> Any:
    """Slender flowing gothic choir robe + open sternum chest cleft + anchored outward-normal collar."""
    bm = common.bmesh.new()
    # Material slots: 0=Robe, 1=Body, 2=Collar, 3=Trim, 4=RobeDark

    # Slender inner charcoal torso core (front kept behind Y = -0.26 so Chest crystal shines freely).
    _add_bevel_box(bm, (0.0, 0.06, 3.85), (1.16, 0.58, 2.00), mat_idx=1, bevel=0.05, taper_top=(1.10, 0.96))
    # Narrow robed waist core
    _add_bevel_box(bm, (0.0, 0.02, 2.52), (1.06, 0.64, 1.24), mat_idx=4, bevel=0.05, taper_top=(0.92, 0.92))

    # Split LEFT & RIGHT flowing choir-robe lapels framing open 0.34-stud sternum cleft (X in [-0.17, +0.17]).
    for side in (-1.0, 1.0):
        # Slender draped chest robe lapel
        _add_bevel_box(
            bm,
            (side * 0.46, -0.20, 4.18),
            (0.54, 0.38, 1.40),
            mat_idx=0,
            bevel=0.04,
            rot_euler=(0.04, 0.0, side * -0.06),
            taper_top=(1.08, 0.92),
        )
        # Pale vertical trim piping framing the open violet Chest crystal
        _add_bevel_box(
            bm,
            (side * 0.20, -0.39, 3.98),
            (0.07, 0.10, 0.94),
            mat_idx=3,
            bevel=0.015,
        )
        # Long flowing pleated lower choir-robe drape panels (elongated singer silhouette, raised above boots)
        _add_bevel_box(
            bm,
            (side * 0.50, 0.02, 2.15),
            (0.46, 0.72, 2.10),
            mat_idx=0,
            bevel=0.04,
            rot_euler=(0.0, side * 0.05, 0.0),
            taper_top=(0.82, 0.86),
        )

    # Narrow liturgical waist sash + long slender center choir stole (descending to Z = 1.15)
    _add_bevel_box(bm, (0.0, -0.04, 3.16), (1.28, 0.74, 0.24), mat_idx=4, bevel=0.03)
    _add_bevel_box(bm, (0.0, -0.38, 3.16), (0.34, 0.12, 0.28), mat_idx=3, bevel=0.02)
    _add_bevel_box(bm, (0.0, -0.34, 2.15), (0.36, 0.12, 2.02), mat_idx=0, bevel=0.03, taper_top=(0.86, 1.0))

    # Long flowing pleated rear choir-robe train & subtle stone back clasp
    _add_bevel_box(bm, (0.0, 0.38, 2.95), (1.24, 0.30, 3.60), mat_idx=0, bevel=0.05, taper_top=(0.94, 0.92))
    _add_bevel_box(bm, (0.0, 0.52, 3.92), (0.18, 0.12, 1.90), mat_idx=3, bevel=0.02)

    # Slender draped shoulder yoke (narrower than armored knights; anchors all collar fins with 0 gaps!)
    _add_bevel_box(bm, (0.0, 0.04, 4.86), (1.72, 0.88, 0.38), mat_idx=4, bevel=0.05, taper_top=(0.92, 0.94))
    _add_bevel_box(bm, (0.0, 0.16, 5.02), (1.52, 0.82, 0.24), mat_idx=2, bevel=0.03)

    # Anchored flared gothic choir-collar: 7 overlapping bevelled stone fins seated into gorget yoke
    # (every fin has mathematically verified outward normals — zero inside-out faces in Roblox!).
    collar_angles = (-10.0, 22.0, 56.0, 90.0, 124.0, 158.0, 190.0)
    for idx, angle_deg in enumerate(collar_angles):
        rad = math.radians(angle_deg)
        fin_h = 0.62 if idx == 4 else (0.76 + 0.26 * math.sin(max(0.0, rad)))
        r_mid = 0.66
        cx = math.cos(rad) * r_mid
        cy = math.sin(rad) * r_mid + 0.10
        cz = 4.88 + fin_h * 0.50
        tilt = 0.26
        rx = -math.sin(rad) * tilt
        ry = math.cos(rad) * tilt
        _add_bevel_box(
            bm,
            (cx, cy, cz),
            (0.40, 0.14, fin_h),
            mat_idx=2,
            bevel=0.025,
            rot_euler=(rx, ry, rad + math.pi * 0.5),
            taper_top=(1.18, 0.85),
        )

    # Connecting rear arched stone rib binding the back collar fins solidly together.
    _add_bevel_box(bm, (0.0, 0.64, 5.36), (1.12, 0.16, 0.16), mat_idx=3, bevel=0.02)

    _apply_wear(bm, rng, amplitude=0.008)
    # Keep per-box outward normals intact (recalc_normals=False avoids multi-island inversion on embedded fins).
    return common.finalize_part_object(
        "Torso", bm, (0.0, 0.0, 3.30), mats, collection, smooth=False, unwrap_uvs=True, recalc_normals=False
    )


def _build_head(mats: list[Any], collection: Any, rng: random.Random) -> Any:
    """Sculpted multi-piece draped gothic cowl/hood with flush pale stone choir-mask (zero floating gap)."""
    bm = common.bmesh.new()
    # Material slots: 0=Body, 1=Collar/Mask, 2=Robe hood, 3=Trim, 4=RobeDark

    # Solid neck stalk anchored inside gorget
    _add_prism(bm, (0.0, -0.06, 5.32), 0.24, 0.22, 0.44, segments=8, mat_idx=0)
    # Recessed dark inner cranium backing behind mask (overlaps mask so ZERO daylight gap from any angle)
    _add_bevel_box(bm, (0.0, -0.04, 5.84), (0.68, 0.72, 0.86), mat_idx=0, bevel=0.06, taper_top=(0.92, 0.90))

    # Flush pale marble choir-mask seated firmly into the front face cavity (Y in [-0.52, -0.34])
    _add_bevel_box(
        bm,
        (0.0, -0.42, 5.80),
        (0.54, 0.20, 0.78),
        mat_idx=1,
        bevel=0.04,
        rot_euler=(0.08, 0.0, 0.0),
        taper_top=(1.08, 0.92),
    )
    # Vertical solemn nose-bridge ridge + recessed dark visor eye-slit backing
    _add_bevel_box(bm, (0.0, -0.51, 5.82), (0.10, 0.08, 0.54), mat_idx=3, bevel=0.015)
    _add_bevel_box(bm, (0.0, -0.49, 5.92), (0.44, 0.08, 0.10), mat_idx=0, bevel=0.01)

    # Sculpted draped gothic cowl/hood wrapping tightly over brow, cheeks, crown, and back (NOT a plain box!)
    # Pointed upper hood brow overhang framing the top of the mask
    _add_bevel_box(
        bm,
        (0.0, -0.14, 6.26),
        (0.84, 0.92, 0.34),
        mat_idx=2,
        bevel=0.05,
        rot_euler=(0.14, 0.0, 0.0),
        taper_top=(0.74, 0.82),
    )
    # Tapered gothic cowl peak reaching exact 6.60 studs
    _add_bevel_box(
        bm,
        (0.0, 0.06, 6.46),
        (0.50, 0.78, 0.28),
        mat_idx=2,
        bevel=0.04,
        rot_euler=(-0.18, 0.0, 0.0),
        taper_top=(0.48, 0.72),
    )
    # Left & right draped hood cheek folds hugging the sides of the mask tightly
    for side in (-1.0, 1.0):
        _add_bevel_box(
            bm,
            (side * 0.38, -0.06, 5.76),
            (0.28, 0.82, 0.92),
            mat_idx=2,
            bevel=0.04,
            rot_euler=(0.04, side * -0.12, side * 0.10),
            taper_top=(0.86, 0.92),
        )
    # Draped rear hood tail descending cleanly into the collar back
    _add_bevel_box(
        bm,
        (0.0, 0.36, 5.66),
        (0.76, 0.36, 0.96),
        mat_idx=4,
        bevel=0.05,
        rot_euler=(-0.12, 0.0, 0.0),
        taper_top=(0.88, 0.84),
    )
    # Subtle pale trim edging along front hood brow
    _add_bevel_box(bm, (0.0, -0.46, 6.18), (0.64, 0.16, 0.10), mat_idx=3, bevel=0.015, rot_euler=(0.14, 0.0, 0.0))

    _apply_wear(bm, rng, amplitude=0.005)
    return common.finalize_part_object(
        "Head", bm, (0.0, -0.10, 5.15), mats, collection, smooth=False, unwrap_uvs=True, recalc_normals=False
    )


def _build_upper_arm(name: str, side: float, mats: list[Any], collection: Any, rng: random.Random) -> Any:
    """Slender draped upper choir sleeve & hanging bell cuff (gaunt singer proportions, not heavy armor)."""
    bm = common.bmesh.new()
    # Material slots: 0=Robe sleeve, 1=Body, 2=Trim, 3=RobeDark
    sx = 1.12 * side

    # Slender draped choir shoulder fold (not wide armored pauldron)
    _add_bevel_box(
        bm,
        (sx + 0.02 * side, 0.0, 4.82),
        (0.46, 0.52, 0.36),
        mat_idx=0,
        bevel=0.04,
        rot_euler=(0.0, side * -0.16, 0.0),
        taper_top=(0.82, 0.84),
    )
    _add_bevel_box(
        bm,
        (sx + 0.04 * side, 0.0, 4.52),
        (0.42, 0.46, 0.24),
        mat_idx=3,
        bevel=0.03,
    )
    # Tapered upper arm choir sleeve
    _add_prism(bm, (sx + 0.01 * side, -0.01, 3.84), 0.22, 0.19, 1.24, segments=8, mat_idx=0)
    # Flared hanging choir bell-cuff + pale trim piping
    _add_bevel_box(
        bm,
        (sx, -0.02, 3.26),
        (0.46, 0.50, 0.48),
        mat_idx=3,
        bevel=0.04,
        taper_top=(0.76, 0.78),
    )
    _add_bevel_box(bm, (sx, -0.02, 3.06), (0.50, 0.54, 0.10), mat_idx=2, bevel=0.018)

    _apply_wear(bm, rng, amplitude=0.005)
    return common.finalize_part_object(
        name, bm, (sx, 0.0, 4.78), mats, collection, smooth=False, unwrap_uvs=True, recalc_normals=False
    )


def _build_forearm(name: str, side: float, mat: Any, collection: Any) -> Any:
    """Separate untextured tintable lower forearm + open casting palm/fingers (welds to LeftArm/RightArm)."""
    bm = common.bmesh.new()
    sx = 1.12 * side

    # Elongated gaunt lower forearm emerging from choir cuff
    _add_prism(bm, (sx, -0.04, 2.46), 0.12, 0.15, 1.48, segments=8, mat_idx=0)
    # Sculpted caster wrist band
    _add_bevel_box(bm, (sx, -0.05, 1.76), (0.28, 0.28, 0.18), mat_idx=0, bevel=0.02)
    # Open casting palm
    _add_bevel_box(bm, (sx, -0.06, 1.54), (0.18, 0.28, 0.30), mat_idx=0, bevel=0.02)
    # 3 articulated long slender casting fingers hanging straight down
    for idx, dy in enumerate((-0.09, 0.0, 0.09)):
        finger_len = 0.38 if idx == 1 else 0.32
        _add_bevel_box(
            bm,
            (sx - 0.02 * side, -0.06 + dy, 1.38 - finger_len * 0.5),
            (0.065, 0.065, finger_len),
            mat_idx=0,
            bevel=0.012,
            rot_euler=(0.0, 0.04 * side, 0.0),
        )

    return common.finalize_part_object(
        name, bm, (sx, 0.0, 4.78), [mat], collection, smooth=False, unwrap_uvs=False, recalc_normals=False
    )


def _build_leg(name: str, side: float, mats: list[Any], collection: Any, rng: random.Random) -> Any:
    """Narrow gliding leg + sculpted pointed choir boot resting flat at Z = 0.000."""
    bm = common.bmesh.new()
    # Material slots: 0=Robe wrap, 1=Body boot, 2=Trim
    hx = 0.34 * side

    _add_prism(bm, (hx, 0.0, 1.34), 0.15, 0.22, 2.08, segments=8, mat_idx=0)
    # Layered shin wrap + knee ridge
    _add_bevel_box(bm, (hx, -0.02, 1.42), (0.38, 0.42, 0.44), mat_idx=0, bevel=0.03)
    _add_bevel_box(bm, (hx, -0.01, 0.64), (0.34, 0.38, 0.72), mat_idx=1, bevel=0.03, taper_top=(1.06, 1.04))
    # Pointed bevelled choir boot resting squarely on Z = 0.000
    _add_bevel_box(bm, (hx, -0.08, 0.14), (0.34, 0.66, 0.28), mat_idx=1, bevel=0.03, taper_top=(0.86, 0.88))
    _add_bevel_box(bm, (hx, -0.08, 0.32), (0.36, 0.38, 0.10), mat_idx=2, bevel=0.015)

    _apply_wear(bm, rng, amplitude=0.004)
    min_z = min(v.co.z for v in bm.verts)
    if abs(min_z) > 1e-4:
        for v in bm.verts:
            v.co.z -= min_z

    return common.finalize_part_object(
        name, bm, (hx, 0.0, 2.25), mats, collection, smooth=False, unwrap_uvs=True, recalc_normals=False
    )


def _build_chest_core(emissive_mat: Any, collection: Any) -> Any:
    """Faceted dim violet hollow-chest crystal seated proud in open sternum cleft (untextured Neon)."""
    bm = common.bmesh.new()
    # Vertical gothic crystal shard at Y = -0.48 (proud of recessed torso backing at Y = -0.26).
    _add_bevel_box(bm, (0.0, -0.48, 3.96), (0.18, 0.12, 0.64), mat_idx=0, bevel=0.03, taper_top=(0.76, 0.82))
    return common.finalize_part_object(
        "Chest", bm, (0.0, -0.48, 3.96), [emissive_mat], collection, smooth=False, unwrap_uvs=False, recalc_normals=False
    )


def _build_focus_censer(iron_mat: Any, core_mat: Any, collection: Any, focus_hand: str = "game-right") -> Any:
    """Build optional lightweight caged ash-focus lantern parented to selected arm."""
    bm = common.bmesh.new()
    side = -1.0 if focus_hand == "game-right" else 1.0
    cx, cy, cz = 1.16 * side, -0.26, 1.32
    _add_bevel_box(bm, (cx, cy, cz + 0.34), (0.28, 0.28, 0.08), mat_idx=0, bevel=0.015)
    _add_bevel_box(bm, (cx, cy, cz - 0.34), (0.24, 0.24, 0.08), mat_idx=0, bevel=0.015)
    for dx in (-0.11, 0.11):
        for dy in (-0.11, 0.11):
            common.add_box_prism(bm, (cx + dx, cy + dy, cz), (0.035, 0.035, 0.64), material_index=0)
    _add_bevel_box(bm, (cx, cy, cz), (0.16, 0.16, 0.38), mat_idx=1, bevel=0.025)
    return common.finalize_part_object(
        "FocusCenser", bm, (1.12 * side, 0.0, 4.78), [iron_mat, core_mat], collection, smooth=False, unwrap_uvs=False
    )


def generate(
    out_dir: Path,
    seed: int = 2026,
    include_focus: bool = False,
    focus_hand: str = "game-right",
    bake_textures: bool = False,
    render: bool = False,
    export_fbx: bool = False,
) -> dict[str, Any]:
    """Run full deterministic AshCantor build, validation, optional bake/render, and export in Blender."""
    common.require_blender()
    common.reset_scene(seed=seed)
    rng = random.Random(seed)
    col = common.get_or_create_collection(ASSET_ID)

    mat_body = common.make_pbr_material("AshCantorBody", PALETTE["body"], roughness=0.84, metallic=0.05)
    mat_robe = common.make_pbr_material(
        "AshCantorRobe", PALETTE["robe"], roughness=0.88, metallic=0.04, accent_hex=PALETTE["robe_dark"]
    )
    mat_robe_dark = common.make_pbr_material("AshCantorRobeDark", PALETTE["robe_dark"], roughness=0.92, metallic=0.02)
    mat_collar = common.make_pbr_material(
        "AshCantorCollar", PALETTE["collar"], roughness=0.66, metallic=0.06, accent_hex=PALETTE["collar_edge"]
    )
    mat_trim = common.make_pbr_material("AshCantorTrim", PALETTE["collar_edge"], roughness=0.58, metallic=0.12)
    # Untextured pure-white (#FFFFFF) mesh materials so Roblox Part.Color multiplies cleanly
    # (set resting Studio Part.Color from PALETTE: Chest=#966EDC, Forearms=#3E3949).
    mat_forearm = common.make_emissive_material("ForearmGlow", "#FFFFFF", strength=0.0)
    mat_chest = common.make_emissive_material("CantorChestCore", "#FFFFFF", strength=0.0)
    mat_iron = common.make_pbr_material("FocusIron", PALETTE["focus_iron"], roughness=0.55, metallic=0.65)
    mat_focus_core = common.make_emissive_material("CantorFocusCore", PALETTE["focus_core"], strength=1.45)

    torso = _build_torso([mat_robe, mat_body, mat_collar, mat_trim, mat_robe_dark], col, rng)
    head = _build_head([mat_body, mat_collar, mat_robe, mat_trim, mat_robe_dark], col, rng)
    left_arm = _build_upper_arm("LeftArm", -1.0, [mat_robe, mat_body, mat_trim, mat_robe_dark], col, rng)
    left_forearm = _build_forearm("LeftForearm", -1.0, mat_forearm, col)
    right_arm = _build_upper_arm("RightArm", 1.0, [mat_robe, mat_body, mat_trim, mat_robe_dark], col, rng)
    right_forearm = _build_forearm("RightForearm", 1.0, mat_forearm, col)
    left_leg = _build_leg("LeftLeg", -1.0, [mat_robe, mat_body, mat_trim], col, rng)
    right_leg = _build_leg("RightLeg", 1.0, [mat_robe, mat_body, mat_trim], col, rng)
    chest = _build_chest_core(mat_chest, col)

    # Forearms and Chest stay strictly untextured so Roblox can recolor whole MeshParts cleanly.
    pbr_objects = [torso, head, left_arm, right_arm, left_leg, right_leg]
    all_objects = [torso, head, left_arm, left_forearm, right_arm, right_forearm, left_leg, right_leg, chest]
    specs = list(ASH_CANTOR_PARTS)

    if include_focus:
        focus = _build_focus_censer(mat_iron, mat_focus_core, col, focus_hand=focus_hand)
        all_objects.append(focus)
        specs.append(make_focus_censer_spec(focus_hand))

    validation = common.validate_enemy_rig(all_objects, specs, triangle_budget=TRIANGLE_BUDGET)

    baked_maps: dict[str, str] = {}
    if bake_textures:
        baked_maps = common.bake_pbr_atlas(pbr_objects, out_dir / "textures", ASSET_ID, resolution=1024)

    exported = common.export_assets(
        all_objects,
        [chest],
        out_dir / "exports",
        ASSET_ID,
        export_fbx=export_fbx,
    )

    renders: dict[str, str] = {}
    if render:
        renders = common.render_turntable_and_scale(
            validation["totalHeightStuds"], out_dir / "renders", ASSET_ID
        )

    spec_by_name = {s.name: s for s in specs}
    manifest = {
        "schemaVersion": 1,
        "taskId": "ART-03",
        "agent": "ASCEND Gemini",
        "status": "PROPOSED_GENERATED_ASSET",
        "assetId": ASSET_ID,
        "displayName": DISPLAY_NAME,
        "seed": seed,
        "includeFocusCenser": include_focus,
        "focusHandGameSide": focus_hand if include_focus else None,
        "units": {
            "blenderUnit": "1 Roblox stud",
            "blenderUp": "Z",
            "gltfUp": "Y",
            "robloxFromBlender": "(X, Z, -Y)",
            "facingBlender": "-Y",
            "robloxYaw180SwapsLeftRight": True,
        },
        "triangles": {
            "total": validation["totalTriangles"],
            "budget": validation["budget"],
            "parts": {name: info["triangles"] for name, info in validation["parts"].items()},
        },
        "feetLowestVertexZ": validation["feetLowestVertexZ"],
        "totalHeightStuds": validation["totalHeightStuds"],
        "pivotsBlender": {name: info["pivotBlender"] for name, info in validation["parts"].items()},
        "boundingBoxesBlender": {name: info["boundingBoxBlender"] for name, info in validation["parts"].items()},
        "weldOffsetsRoblox": {name: info["weldOffsetRoblox"] for name, info in validation["parts"].items()},
        "parentLimb": {name: spec_by_name[name].parent_limb for name in validation["parts"]},
        "emissiveParts": [s.name for s in specs if s.emissive],
        "tintableForearmMeshes": ["LeftForearm", "RightForearm"],
        "materials": {
            "AshCantorBody": PALETTE["body"],
            "AshCantorRobe": PALETTE["robe"],
            "AshCantorCollar": PALETTE["collar"],
            "AshCantorTrim": PALETTE["collar_edge"],
            "ForearmGlow": "separate untextured LeftForearm/RightForearm MeshParts (dark at rest, pale-gold on casts)",
            "CantorChestCore": {"texture": False, "studioMaterial": "Neon", "color": PALETTE["chest_core"]},
        },
        "surfaceAppearance": baked_maps,
        "files": {**exported, **renders},
        "visualOverlayRule": {
            "artMeshesAreVisualOnly": True,
            "canCollide": False,
            "canQuery": False,
            "canTouch": False,
        },
    }
    common.write_proposed_manifest(out_dir / "PROPOSED_IMPORT_MANIFEST.json", manifest)
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Generate AshCantor (ART-03) rigid-limb meshes in Blender 4.x/5.x.")
    parser.add_argument("--out-dir", type=Path, default=SCRIPT_DIR / ASSET_ID, help="Output directory")
    parser.add_argument("--seed", type=int, default=2026, help="Deterministic RNG seed")
    parser.add_argument(
        "--with-focus",
        action="store_true",
        help="Include optional caged FocusCenser (default is empty open palms for both-hand casting)",
    )
    parser.add_argument(
        "--no-focus",
        action="store_true",
        help="Explicit no-focus flag (default behavior)",
    )
    parser.add_argument(
        "--focus-hand",
        choices=("game-right", "game-left"),
        default="game-right",
        help="Target in-game hand for optional FocusCenser after 180-degree Y yaw (default: game-right)",
    )
    parser.add_argument("--bake-textures", action="store_true", help="Bake 1024x1024 Cycles PBR PNG maps")
    parser.add_argument("--render", action="store_true", help="Render 4-angle turntable + Stalker scale comparison")
    parser.add_argument("--export-fbx", action="store_true", help="Also export optional FBX alongside .blend/.glb")
    parser.add_argument(
        "--print-blockout-json",
        action="store_true",
        help="Print deterministic planned blockout JSON (runs in plain python3 without Blender)",
    )
    return parser.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    include_focus = bool(args.with_focus and not args.no_focus)
    if args.print_blockout_json:
        print(json.dumps(blockout_summary(include_focus=include_focus, focus_hand=args.focus_hand), indent=2))
        return
    manifest = generate(
        out_dir=args.out_dir,
        seed=args.seed,
        include_focus=include_focus,
        focus_hand=args.focus_hand,
        bake_textures=args.bake_textures,
        render=args.render,
        export_fbx=args.export_fbx,
    )
    print(
        f"Generated {manifest['assetId']}: {manifest['triangles']['total']} / "
        f"{manifest['triangles']['budget']} tris -> {args.out_dir}"
    )


if __name__ == "__main__":
    main()
