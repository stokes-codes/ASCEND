"""Deterministic Blender 4.x Python (bpy + bmesh) generator for VaultWarden (ART-04 / Wave 2A).

Visual & Gameplay Alignment (PR #94 ENEMY_ARCHETYPES.md, PR #92, PR #100, Claude ART-03 Rig Contract):
- Heavy armored guardian: 7.20 studs tall x 5.60 studs wide including rectangular slab shield
  on LeftArm and blunt vault-maul on RightArm (widest regular enemy; towers over HollowStalker
  5.925 x 3.76 and AshCantor 6.60 x 2.80, smaller than Floor 5 HollowSentinel).
- Layered gothic vault-plate armor (#56515F CorrodedMetal) over charcoal husk (#2A2833 Slate),
  lighter metal rim planes (#8A8178 Metal) on shield and maul for mobile silhouette readability,
  dark violet recessed shield panel (#3A2A5C Slate), and nearly closed chest plate with a thin
  vertical cold slit (#A7B4C2 untextured Neon).
- Compatible with ASCEND's 7-part rigid enemy rig (Torso, Head, LeftArm, RightArm, LeftLeg,
  RightLeg, Chest) plus two parent-tagged rigid equipment meshes:
    * VaultShield (parentLimb = "LeftArm") — aligned so WardenGuard (0.50 s raise + 1.20 s hold)
      covers the chest slit without torso clipping or hiding floor tells.
    * VaultMaul   (parentLimb = "RightArm") — hangs low in neutral pose for WardenSlam (0.95 s)
      and WardenSweep (0.75 s), with a dedicated untextured WeaponGlow slot for wind-up tinting.
  Pass --merge-equipment to bake VaultShield into LeftArm and VaultMaul into RightArm for a
  strict 7-mesh export.
- Completely self-contained (zero dependency on PR #102 common.py or third-party packages).
- Visual only: zero hitboxes, collision hulls, or baked VFX.

Usage (Blender 4.x headless):
    blender --background --python assets/blender/gemini/generate_vault_warden.py -- \
        --out-dir /tmp/ascend-test/vault_warden_v1 \
        --seed 2026 --bake-textures --render --export-fbx

Plain Python 3 offline inspection (no Blender required):
    python3 assets/blender/gemini/generate_vault_warden.py --print-blockout-json
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import math
from pathlib import Path
import random
import sys
from typing import Any, Iterable, Sequence

try:
    import bpy  # type: ignore
    import bmesh  # type: ignore
    from mathutils import Euler, Matrix, Vector  # type: ignore

    HAS_BLENDER = True
except ImportError:
    bpy = None  # type: ignore
    bmesh = None  # type: ignore
    Euler = None  # type: ignore
    Matrix = None  # type: ignore
    Vector = None  # type: ignore
    HAS_BLENDER = False


ASSET_ID = "vault_warden_v1"
DISPLAY_NAME = "VaultWarden v1 (ART-04 Provisional)"
STALKER_BASELINE_BUDGET = 3500
WARDEN_PROPOSED_BUDGET = 5000
MAX_PARTS_BUDGET = 11  # 7 core + VaultShield + VaultMaul + separate tintable ShieldGlow & WeaponGlow

REQUIRED_ENEMY_PARTS: tuple[str, ...] = (
    "Torso",
    "Head",
    "LeftArm",
    "RightArm",
    "LeftLeg",
    "RightLeg",
    "Chest",
)

# Reference enemy footprints for scale comparison render & manifest reporting.
ENEMY_REFERENCES = {
    "HollowStalker_v2_1": {"height": 5.925, "width": 3.76, "triangles": 3460},
    "AshCantor_v1_proposed": {"height": 6.60, "width": 2.80, "triangles": 3394},
    "R15_nominal": {"height": 5.50, "width": 2.00},
}

PALETTE = {
    "body": "#2A2833",         # Charcoal hollow husk (Slate)
    "plate": "#56515F",        # Layered gothic vault-plate armor (CorrodedMetal)
    "plate_dark": "#3A3642",   # Recessed plate seams, gorget lining, joints
    "shield_rim": "#8A8178",   # Lighter metal rim planes on shield & maul (Metal)
    "shield_face": "#3A2A5C",  # Recessed gothic slab shield panel (Slate)
    "chest_slit": "#A7B4C2",   # Cold vertical chest slit (Neon, untextured)
    "shield_glow_rest": "#3A3642",  # Dark matte at rest; recolored by runtime during WardenGuard
    "weapon_glow_rest": "#3A3642",  # Dark matte at rest (never gold at rest); recolored gold on Slam/Sweep tells
}


@dataclass(frozen=True)
class PartSpec:
    name: str
    parent_limb: str
    pivot: tuple[float, float, float]
    pivot_note: str
    expected_min: tuple[float, float, float]
    expected_max: tuple[float, float, float]
    target_tris: int
    textured: bool = True
    emissive: bool = False
    glow_slot: str | None = None


# Authoritative blockout measurements shared with Claude (G01), Astra, and Animator.
# Coordinates in Blender space: 1 unit = 1 stud, Z up, facing -Y, feet resting at Z = 0.0.
CORE_WARDEN_PARTS: tuple[PartSpec, ...] = (
    PartSpec(
        name="Torso",
        parent_limb="Torso",
        pivot=(0.0, 0.0, 3.80),
        pivot_note="armored pelvis-cuirass center reference",
        expected_min=(-1.52, -0.84, 2.10),
        expected_max=(1.52, 0.88, 5.92),
        target_tris=980,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="Head",
        parent_limb="Head",
        pivot=(0.0, -0.08, 5.75),
        pivot_note="neck base seated inside armored gorget",
        expected_min=(-0.62, -0.72, 5.68),
        expected_max=(0.62, 0.64, 7.20),
        target_tris=340,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="LeftArm",
        parent_limb="LeftArm",
        pivot=(-1.62, 0.0, 5.20),
        pivot_note="left shoulder joint; straight hanging neutral pose (shield bearer)",
        expected_min=(-2.12, -0.52, 1.55),
        expected_max=(-1.12, 0.52, 5.65),
        target_tris=440,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="RightArm",
        parent_limb="RightArm",
        pivot=(1.62, 0.0, 5.20),
        pivot_note="right shoulder joint; straight hanging neutral pose (maul bearer)",
        expected_min=(1.12, -0.52, 1.55),
        expected_max=(2.12, 0.52, 5.65),
        target_tris=440,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="LeftLeg",
        parent_limb="LeftLeg",
        pivot=(-0.78, 0.0, 2.65),
        pivot_note="wide planted left hip joint; flat sabaton resting at Z=0.0",
        expected_min=(-1.32, -0.62, 0.0),
        expected_max=(-0.24, 0.56, 2.82),
        target_tris=380,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="RightLeg",
        parent_limb="RightLeg",
        pivot=(0.78, 0.0, 2.65),
        pivot_note="wide planted right hip joint; flat sabaton resting at Z=0.0",
        expected_min=(0.24, -0.62, 0.0),
        expected_max=(1.32, 0.56, 2.82),
        target_tris=380,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="Chest",
        parent_limb="Chest",
        pivot=(0.0, -0.78, 4.35),
        pivot_note="thin vertical cold chest-slit center (untextured Neon #A7B4C2)",
        expected_min=(-0.09, -0.82, 3.87),
        expected_max=(0.09, -0.73, 4.83),
        target_tris=48,
        textured=False,
        emissive=True,
    ),
)

def make_equipment_specs(handedness: str = "game-accurate") -> tuple[PartSpec, PartSpec, PartSpec, PartSpec]:
    """Return (VaultShield, VaultMaul, ShieldGlow, WeaponGlow) specs for the chosen handedness.

    Per ModelLayout.luau, enemies face Blender -Y and are turned 180 deg around Y in Roblox
    (-X, Z, Y) to face -Z, which swaps Blender LeftArm <-> game RightArm.
    - 'game-accurate' (default): mounts VaultShield + ShieldGlow on Blender RightArm (+X -> game LeftArm)
      and VaultMaul + WeaponGlow on Blender LeftArm (-X -> game RightArm), matching PR #94 in-game.
    - 'blender-raw': mounts VaultShield + ShieldGlow on Blender LeftArm (-X) and VaultMaul + WeaponGlow on RightArm (+X).
    """
    if handedness == "game-accurate":
        s_sign, m_sign = 1.0, -1.0
        s_parent, m_parent = "RightArm", "LeftArm"
    elif handedness == "blender-raw":
        s_sign, m_sign = -1.0, 1.0
        s_parent, m_parent = "LeftArm", "RightArm"
    else:
        raise ValueError(f"Unsupported handedness: {handedness!r}")

    s_min_x, s_max_x = sorted((s_sign * 2.04, s_sign * 2.79))
    sg_min_x, sg_max_x = sorted((s_sign * 2.73, s_sign * 2.80))
    m_min_x, m_max_x = sorted((m_sign * 1.56, m_sign * 2.80))
    wg_min_x, wg_max_x = sorted((m_sign * 1.75, m_sign * 2.61))

    shield_spec = PartSpec(
        name="VaultShield",
        parent_limb=s_parent,
        pivot=(s_sign * 1.62, 0.0, 5.20),
        pivot_note=(
            f"welds to Blender {s_parent} ({'game LeftArm after 180 deg Y yaw' if handedness == 'game-accurate' else 'raw Blender LeftArm'}); "
            "clears torso chest plate during WardenGuard"
        ),
        expected_min=(s_min_x, -1.16, 0.88),
        expected_max=(s_max_x, 0.60, 4.78),
        target_tris=200,
        textured=True,
        emissive=False,
    )
    shield_glow_spec = PartSpec(
        name="ShieldGlow",
        parent_limb=s_parent,
        pivot=(s_sign * 1.62, 0.0, 5.20),
        pivot_note=(
            f"separate untextured tintable shield accent welded to {s_parent}; dark at rest, tinted on WardenGuard"
        ),
        expected_min=(sg_min_x, -0.60, 2.13),
        expected_max=(sg_max_x, 0.04, 3.77),
        target_tris=40,
        textured=False,
        emissive=False,
        glow_slot="ShieldGlow",
    )
    maul_spec = PartSpec(
        name="VaultMaul",
        parent_limb=m_parent,
        pivot=(m_sign * 1.62, 0.0, 5.20),
        pivot_note=(
            f"welds to Blender {m_parent} ({'game RightArm after 180 deg Y yaw' if handedness == 'game-accurate' else 'raw Blender RightArm'}); "
            "low resting head clears Z=0 for Slam/Sweep anticipation"
        ),
        expected_min=(m_min_x, -0.76, 0.08),
        expected_max=(m_max_x, 0.62, 4.58),
        target_tris=180,
        textured=True,
        emissive=False,
    )
    weapon_glow_spec = PartSpec(
        name="WeaponGlow",
        parent_limb=m_parent,
        pivot=(m_sign * 1.62, 0.0, 5.20),
        pivot_note=(
            f"separate untextured tintable maul collar welded to {m_parent}; dark at rest (never gold), tinted gold on Slam/Sweep tells"
        ),
        expected_min=(wg_min_x, -0.49, 1.29),
        expected_max=(wg_max_x, 0.37, 1.39),
        target_tris=40,
        textured=False,
        emissive=False,
        glow_slot="WeaponGlow",
    )
    return shield_spec, maul_spec, shield_glow_spec, weapon_glow_spec


VAULT_SHIELD_SPEC, VAULT_MAUL_SPEC, SHIELD_GLOW_SPEC, WEAPON_GLOW_SPEC = make_equipment_specs("game-accurate")


def hex_to_linear_rgba(hex_code: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    """Convert #RRGGBB sRGB hex color to linear RGBA for Blender shader nodes."""
    cleaned = hex_code.lstrip("#")
    if len(cleaned) != 6:
        raise ValueError(f"Invalid hex color: {hex_code!r}")
    srgb = [int(cleaned[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]

    def to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (to_lin(srgb[0]), to_lin(srgb[1]), to_lin(srgb[2]), alpha)


def blender_to_roblox_vec(vec: Sequence[float]) -> list[float]:
    """Convert Blender (X, Y, Z up, -Y forward) vector to Roblox (X, Y-up, Z)."""
    return [round(float(vec[0]), 4), round(float(vec[2]), 4), round(float(-vec[1]), 4)]


def compute_weld_offset_roblox(
    center_blender: Sequence[float],
    pivot_blender: Sequence[float],
) -> list[float]:
    """Compute mesh center minus joint pivot in Roblox (X, Y-up, Z) studs."""
    delta = (
        float(center_blender[0]) - float(pivot_blender[0]),
        float(center_blender[1]) - float(pivot_blender[1]),
        float(center_blender[2]) - float(pivot_blender[2]),
    )
    return blender_to_roblox_vec(delta)


def bbox_summary(mn: Sequence[float], mx: Sequence[float]) -> dict[str, list[float]]:
    size = [round(float(mx[i]) - float(mn[i]), 4) for i in range(3)]
    center = [round((float(mn[i]) + float(mx[i])) * 0.5, 4) for i in range(3)]
    return {
        "minBlender": [round(float(v), 4) for v in mn],
        "maxBlender": [round(float(v), 4) for v in mx],
        "sizeBlender": size,
        "sizeRoblox": [size[0], size[2], size[1]],
        "centerBlender": center,
        "centerRoblox": blender_to_roblox_vec(center),
    }


def active_part_specs(merge_equipment: bool = False, handedness: str = "game-accurate") -> list[PartSpec]:
    shield_spec, maul_spec, shield_glow_spec, weapon_glow_spec = make_equipment_specs(handedness)
    if not merge_equipment:
        return list(CORE_WARDEN_PARTS) + [shield_spec, maul_spec, shield_glow_spec, weapon_glow_spec]
    merged: list[PartSpec] = []
    for spec in CORE_WARDEN_PARTS:
        if spec.name == shield_spec.parent_limb:
            merged.append(
                PartSpec(
                    name=spec.name,
                    parent_limb=spec.parent_limb,
                    pivot=spec.pivot,
                    pivot_note=spec.pivot_note + " (with merged VaultShield)",
                    expected_min=(
                        min(spec.expected_min[0], shield_spec.expected_min[0]),
                        min(spec.expected_min[1], shield_spec.expected_min[1]),
                        min(spec.expected_min[2], shield_spec.expected_min[2]),
                    ),
                    expected_max=(
                        max(spec.expected_max[0], shield_spec.expected_max[0]),
                        max(spec.expected_max[1], shield_spec.expected_max[1]),
                        max(spec.expected_max[2], shield_spec.expected_max[2]),
                    ),
                    target_tris=spec.target_tris + shield_spec.target_tris,
                    textured=True,
                    emissive=False,
                )
            )
        elif spec.name == maul_spec.parent_limb:
            merged.append(
                PartSpec(
                    name=spec.name,
                    parent_limb=spec.parent_limb,
                    pivot=spec.pivot,
                    pivot_note=spec.pivot_note + " (with merged VaultMaul)",
                    expected_min=(
                        min(spec.expected_min[0], maul_spec.expected_min[0]),
                        min(spec.expected_min[1], maul_spec.expected_min[1]),
                        min(spec.expected_min[2], maul_spec.expected_min[2]),
                    ),
                    expected_max=(
                        max(spec.expected_max[0], maul_spec.expected_max[0]),
                        max(spec.expected_max[1], maul_spec.expected_max[1]),
                        max(spec.expected_max[2], maul_spec.expected_max[2]),
                    ),
                    target_tris=spec.target_tris + maul_spec.target_tris,
                    textured=True,
                    emissive=False,
                )
            )
        else:
            merged.append(spec)
    # ShieldGlow and WeaponGlow always remain separate untextured MeshParts so Roblox can tint whole parts cleanly.
    merged.extend([shield_glow_spec, weapon_glow_spec])
    return merged


def build_offline_blockout_spec(
    merge_equipment: bool = False,
    handedness: str = "game-accurate",
) -> dict[str, Any]:
    """Build deterministic planned manifest without Blender for CI / G01 / Astra review."""
    specs = active_part_specs(merge_equipment=merge_equipment, handedness=handedness)
    all_min = [min(s.expected_min[i] for s in specs) for i in range(3)]
    all_max = [max(s.expected_max[i] for s in specs) for i in range(3)]
    planned_tris = sum(s.target_tris for s in specs)

    parts_payload: dict[str, Any] = {}
    weld_offsets: dict[str, list[float]] = {}
    for s in specs:
        box = bbox_summary(s.expected_min, s.expected_max)
        weld = compute_weld_offset_roblox(box["centerBlender"], s.pivot)
        weld_offsets[s.name] = weld
        parts_payload[s.name] = {
            "parentLimb": s.parent_limb,
            "pivotBlender": [round(v, 4) for v in s.pivot],
            "pivotRoblox": blender_to_roblox_vec(s.pivot),
            "pivotNote": s.pivot_note,
            "weldOffsetRoblox": weld,
            "plannedBounds": box,
            "targetTris": s.target_tris,
            "textured": s.textured,
            "emissive": s.emissive,
            "glowSlot": s.glow_slot,
        }

    return {
        "assetId": ASSET_ID,
        "displayName": DISPLAY_NAME,
        "status": "PROVISIONAL_PLANNED_BLOCKOUT_UNVERIFIED_IN_BLENDER",
        "facingBlender": "-Y",
        "handedness": handedness,
        "handednessNote": (
            "Matches HollowStalker in ModelLayout.luau: Blender -Y is turned 180 deg around Y in-game "
            "(-X, Z, Y) to face -Z, swapping Blender LeftArm/RightArm. In default game-accurate mode, "
            "VaultShield mounts to Blender RightArm (= game LeftArm) and VaultMaul to Blender LeftArm (= game RightArm)."
        ),
        "units": "1 Blender unit = 1 Roblox stud (Z-up, facing -Y, feet at Z=0)",
        "robloxAxisConversion": "Roblox(X, Y, Z) = Blender(X, Z, -Y)",
        "equipmentMode": "merged_arms_9_parts" if merge_equipment else "split_11_parts",
        "partCount": len(specs),
        "maxPartsBudget": MAX_PARTS_BUDGET,
        "plannedTriangles": planned_tris,
        "stalkerBaselineBudget": STALKER_BASELINE_BUDGET,
        "wardenProposedBudget": WARDEN_PROPOSED_BUDGET,
        "withinStalkerBaselineBudget": planned_tris <= STALKER_BASELINE_BUDGET,
        "withinWardenProposedBudget": planned_tris <= WARDEN_PROPOSED_BUDGET,
        "overallPlannedBounds": bbox_summary(all_min, all_max),
        "referenceComparison": ENEMY_REFERENCES,
        "palette": PALETTE,
        "guardClearanceNotes": {
            "WardenGuard": (
                "LeftArm shoulder pivot (-1.62, 0.0, 5.20); VaultShield face sits along outer-left "
                "forearm (X in [-2.80, -2.04], Z in [0.88, 4.78]) so raising LeftArm forward/inward "
                "places the slab cleanly in front of the chest slit (Y=-0.78) without torso clip "
                "and >= 0.88 studs above floor tells."
            ),
            "WardenSlam_Sweep": (
                "VaultMaul hangs low along RightArm (Z in [0.08, 4.58]) with lighter #8A8178 rim "
                "plates and untextured WeaponGlow bands for 0.95 s Slam and 0.75 s Sweep readability."
            ),
        },
        "weldOffsetsRoblox": weld_offsets,
        "parts": parts_payload,
    }


# ---------------------------------------------------------------------------
# Blender 4.x scene & procedural bmesh builders (only executed under Blender)
# ---------------------------------------------------------------------------

def _require_blender() -> None:
    if not HAS_BLENDER:
        raise RuntimeError(
            "This action requires Blender 4.x (bpy/bmesh). Run via: "
            "blender --background --python assets/blender/gemini/generate_vault_warden.py -- ..."
        )


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def ensure_collection(name: str, parent: Any | None = None) -> Any:
    if name in bpy.data.collections:
        col = bpy.data.collections[name]
    else:
        col = bpy.data.collections.new(name)
        if parent is None:
            bpy.context.scene.collection.children.link(col)
        else:
            parent.children.link(col)
    return col


def _set_principled_input(bsdf: Any, names: Sequence[str], value: Any) -> None:
    for name in names:
        if name in bsdf.inputs:
            bsdf.inputs[name].default_value = value
            return


def create_pbr_material(
    name: str,
    base_hex: str,
    *,
    roughness: float = 0.65,
    metallic: float = 0.0,
    noise_scale: float = 12.0,
    bump_strength: float = 0.18,
    accent_hex: str | None = None,
) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (520, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (220, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-680, 0)

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.location = (-440, 120)
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.6
    nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])

    voronoi = nt.nodes.new("ShaderNodeTexVoronoi")
    voronoi.location = (-440, -140)
    voronoi.feature = "DISTANCE_TO_EDGE"
    voronoi.inputs["Scale"].default_value = noise_scale * 0.65
    nt.links.new(tex_coord.outputs["Object"], voronoi.inputs["Vector"])

    base_rgba = hex_to_linear_rgba(base_hex)
    dark_rgba = hex_to_linear_rgba(accent_hex) if accent_hex else (
        base_rgba[0] * 0.68,
        base_rgba[1] * 0.68,
        base_rgba[2] * 0.68,
        1.0,
    )

    mix_col = nt.nodes.new("ShaderNodeMix")
    mix_col.data_type = "RGBA"
    mix_col.location = (-80, 180)
    mix_col.inputs["A"].default_value = dark_rgba
    mix_col.inputs["B"].default_value = base_rgba
    nt.links.new(noise.outputs["Fac"], mix_col.inputs["Factor"])
    nt.links.new(mix_col.outputs["Result"], bsdf.inputs["Base Color"])

    rough_map = nt.nodes.new("ShaderNodeMapRange")
    rough_map.location = (-80, -10)
    rough_map.inputs["From Min"].default_value = 0.2
    rough_map.inputs["From Max"].default_value = 0.8
    rough_map.inputs["To Min"].default_value = max(0.08, roughness - 0.12)
    rough_map.inputs["To Max"].default_value = min(0.98, roughness + 0.12)
    nt.links.new(noise.outputs["Fac"], rough_map.inputs["Value"])
    nt.links.new(rough_map.outputs["Result"], bsdf.inputs["Roughness"])

    _set_principled_input(bsdf, ("Metallic",), metallic)

    bump = nt.nodes.new("ShaderNodeBump")
    bump.location = (-40, -210)
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.04
    nt.links.new(voronoi.outputs["Distance"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def create_neon_material(name: str, hex_color: str, strength: float = 2.6) -> Any:
    """Untextured emissive material so Roblox Neon parts can be recolored at runtime."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (320, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (0, 0)
    rgba = hex_to_linear_rgba(hex_color)
    _set_principled_input(bsdf, ("Base Color",), rgba)
    _set_principled_input(bsdf, ("Roughness",), 0.32)
    _set_principled_input(bsdf, ("Emission Color", "Emission"), rgba)
    _set_principled_input(bsdf, ("Emission Strength",), strength)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def build_materials() -> dict[str, Any]:
    return {
        "Body": create_pbr_material(
            "Warden_Body_Slate",
            PALETTE["body"],
            roughness=0.84,
            metallic=0.05,
            noise_scale=14.0,
            bump_strength=0.18,
            accent_hex="#1B1922",
        ),
        "Plate": create_pbr_material(
            "Warden_Plate_CorrodedMetal",
            PALETTE["plate"],
            roughness=0.52,
            metallic=0.68,
            noise_scale=9.5,
            bump_strength=0.22,
            accent_hex=PALETTE["plate_dark"],
        ),
        "PlateDark": create_pbr_material(
            "Warden_PlateDark_Iron",
            PALETTE["plate_dark"],
            roughness=0.64,
            metallic=0.58,
            noise_scale=12.0,
            bump_strength=0.20,
            accent_hex="#23202A",
        ),
        "ShieldRim": create_pbr_material(
            "Warden_Rim_Metal",
            PALETTE["shield_rim"],
            roughness=0.38,
            metallic=0.82,
            noise_scale=10.0,
            bump_strength=0.14,
            accent_hex="#69625C",
        ),
        "ShieldFace": create_pbr_material(
            "Warden_ShieldFace_Slate",
            PALETTE["shield_face"],
            roughness=0.72,
            metallic=0.14,
            noise_scale=11.0,
            bump_strength=0.16,
            accent_hex="#261B3E",
        ),
        # Untextured pure-white (#FFFFFF) mesh materials so Roblox Part.Color multiplies cleanly
        # without darkening (set resting Studio Part.Color from PALETTE: Chest=#A7B4C2, Glows=#3A3642).
        "Chest": create_neon_material("Warden_ChestSlit_Neon", "#FFFFFF", strength=0.0),
        "ShieldGlow": create_neon_material("ShieldGlow", "#FFFFFF", strength=0.0),
        "WeaponGlow": create_neon_material("WeaponGlow", "#FFFFFF", strength=0.0),
    }


def _add_box(
    bm: Any,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    *,
    mat_idx: int = 0,
    bevel: float = 0.0,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    taper_top: tuple[float, float] = (1.0, 1.0),
) -> list[Any]:
    sx, sy, sz = size
    mat = (
        Matrix.Translation(center)
        @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    )
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    for v in verts:
        x = v.co.x * sx
        y = v.co.y * sy
        z = v.co.z * sz
        if v.co.z > 0.0:
            x *= taper_top[0]
            y *= taper_top[1]
        v.co = mat @ Vector((x, y, z))

    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx

    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            segments=1,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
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
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    scale_xy: tuple[float, float] = (1.0, 1.0),
) -> list[Any]:
    mat = (
        Matrix.Translation(center)
        @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    )
    res = bmesh.ops.create_cone(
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
        v.co = mat @ Vector((v.co.x * scale_xy[0], v.co.y * scale_xy[1], v.co.z))
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
    return verts


def _apply_subtle_wear(bm: Any, rng: random.Random, amplitude: float = 0.014) -> None:
    if amplitude <= 0.0:
        return
    for v in bm.verts:
        if v.co.z <= 0.02:
            continue
        v.co.x += rng.uniform(-amplitude, amplitude)
        v.co.y += rng.uniform(-amplitude, amplitude)
        v.co.z += rng.uniform(-amplitude * 0.5, amplitude * 0.5)


def _finalize_mesh_object(
    name: str,
    bm: Any,
    pivot: tuple[float, float, float],
    materials: Sequence[Any],
    collection: Any,
    *,
    flat_shading: bool = True,
) -> Any:
    """Create mesh object with pivot as origin, clean normals, transforms applied."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    px, py, pz = pivot
    shift = Vector((px, py, pz))
    for v in bm.verts:
        v.co -= shift

    mesh = bpy.data.meshes.new(f"{name}_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    for mat in materials:
        mesh.materials.append(mat)

    for poly in mesh.polygons:
        poly.use_smooth = not flat_shading
    mesh.update()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = (px, py, pz)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    collection.objects.link(obj)
    return obj


def build_torso(mats: dict[str, Any], col: Any, rng: random.Random) -> Any:
    """Broad layered gothic vault-plate cuirass with nearly closed chest slit recess."""
    bm = bmesh.new()
    # Material slots: 0=Body, 1=Plate, 2=PlateDark, 3=ShieldRim
    part_mats = [mats["Body"], mats["Plate"], mats["PlateDark"], mats["ShieldRim"]]

    # Core charcoal husk torso
    _add_box(bm, (0.0, 0.04, 4.05), (2.20, 1.18, 2.70), mat_idx=0, bevel=0.08, taper_top=(1.12, 1.04))
    # Armored abdomen / pelvis block
    _add_box(bm, (0.0, 0.02, 2.60), (2.06, 1.12, 0.96), mat_idx=2, bevel=0.06, taper_top=(1.04, 1.02))

    # Nearly closed left & right breastplates framing thin vertical cold chest slit at X in [-0.09, 0.09]
    for side in (-1.0, 1.0):
        # Upper breastplate slab
        _add_box(
            bm,
            (side * 0.72, -0.44, 4.55),
            (1.22, 0.62, 1.38),
            mat_idx=1,
            bevel=0.06,
            rot_euler=(0.06, side * -0.05, side * -0.09),
            taper_top=(1.08, 0.92),
        )
        # Lighter bevelled chest-rim strip for mobile silhouette readability
        _add_box(
            bm,
            (side * 0.16, -0.74, 4.35),
            (0.11, 0.14, 1.12),
            mat_idx=3,
            bevel=0.02,
        )
        # Layered mid-rib plate
        _add_box(
            bm,
            (side * 0.66, -0.34, 3.55),
            (1.16, 0.56, 0.72),
            mat_idx=2,
            bevel=0.05,
            rot_euler=(0.04, 0.0, side * -0.06),
        )
        # Heavy hip tasset flaps
        _add_box(
            bm,
            (side * 1.02, -0.18, 2.52),
            (0.68, 0.86, 0.84),
            mat_idx=1,
            bevel=0.04,
            rot_euler=(0.0, side * 0.10, 0.0),
            taper_top=(0.90, 0.95),
        )

    # Recessed dark backplate & dorsal spine ridge
    _add_box(bm, (0.0, 0.54, 4.38), (2.28, 0.56, 2.10), mat_idx=1, bevel=0.08, taper_top=(1.10, 0.92))
    _add_box(bm, (0.0, 0.78, 4.55), (0.34, 0.22, 1.85), mat_idx=3, bevel=0.03)

    # Thick armored belt + gothic buckle
    _add_box(bm, (0.0, 0.0, 2.98), (2.36, 1.38, 0.34), mat_idx=2, bevel=0.04)
    _add_box(bm, (0.0, -0.68, 2.98), (0.56, 0.18, 0.44), mat_idx=3, bevel=0.03)
    # Front groin tabard plate
    _add_box(bm, (0.0, -0.58, 2.46), (0.68, 0.18, 0.74), mat_idx=1, bevel=0.03, taper_top=(1.12, 1.0))

    # High armored gorget / collar protecting neck base
    _add_box(bm, (0.0, 0.18, 5.56), (2.26, 1.24, 0.68), mat_idx=1, bevel=0.06, taper_top=(0.96, 0.94))
    _add_box(bm, (0.0, -0.46, 5.42), (1.36, 0.36, 0.46), mat_idx=3, bevel=0.03)

    _apply_subtle_wear(bm, rng, amplitude=0.012)
    return _finalize_mesh_object("Torso", bm, (0.0, 0.0, 3.80), part_mats, col)


def build_head(mats: dict[str, Any], col: Any, rng: random.Random) -> Any:
    """Heavy flat-browed gothic vault helm seated inside the gorget (top at Z=7.20)."""
    bm = bmesh.new()
    part_mats = [mats["Plate"], mats["PlateDark"], mats["ShieldRim"], mats["Body"]]

    # Armored neck cylinder
    _add_prism(bm, (0.0, -0.06, 5.90), 0.36, 0.34, 0.44, segments=8, mat_idx=3)
    # Main blocky gothic great-helm
    _add_box(bm, (0.0, -0.06, 6.46), (1.06, 1.12, 1.12), mat_idx=0, bevel=0.08, taper_top=(0.92, 0.90))
    # Angular visor brow plate
    _add_box(bm, (0.0, -0.52, 6.56), (1.16, 0.34, 0.42), mat_idx=2, bevel=0.04, rot_euler=(0.14, 0.0, 0.0))
    # Dark recessed eye-slit backing
    _add_box(bm, (0.0, -0.58, 6.38), (0.86, 0.14, 0.14), mat_idx=3, bevel=0.01)
    # Lower jaw faceplate
    _add_box(bm, (0.0, -0.48, 6.08), (0.94, 0.34, 0.50), mat_idx=1, bevel=0.05, taper_top=(1.08, 1.0))
    # Crown crest ridge reaching exact 7.20 studs
    _add_box(bm, (0.0, -0.02, 7.06), (0.24, 1.04, 0.28), mat_idx=2, bevel=0.03, taper_top=(0.68, 0.88))

    _apply_subtle_wear(bm, rng, amplitude=0.008)
    return _finalize_mesh_object("Head", bm, (0.0, -0.08, 5.75), part_mats, col)


def build_arm(
    name: str,
    side: float,
    mats: dict[str, Any],
    col: Any,
    rng: random.Random,
) -> Any:
    """Heavy layered armored arm hanging straight down from shoulder pivot."""
    bm = bmesh.new()
    part_mats = [mats["Plate"], mats["PlateDark"], mats["ShieldRim"], mats["Body"]]
    sx = side * 1.62

    # Layered gothic pauldron (two overlapping slabs + metal trim)
    _add_box(
        bm,
        (sx + side * 0.04, 0.0, 5.26),
        (0.96, 1.02, 0.78),
        mat_idx=0,
        bevel=0.07,
        rot_euler=(0.0, side * -0.14, 0.0),
        taper_top=(0.86, 0.88),
    )
    _add_box(
        bm,
        (sx + side * 0.16, 0.0, 4.74),
        (0.84, 0.90, 0.46),
        mat_idx=1,
        bevel=0.05,
        rot_euler=(0.0, side * -0.08, 0.0),
    )
    _add_box(
        bm,
        (sx + side * 0.12, 0.0, 5.56),
        (0.24, 0.94, 0.16),
        mat_idx=2,
        bevel=0.02,
    )

    # Upper arm husk + rerebrace
    _add_prism(bm, (sx, 0.0, 4.08), 0.34, 0.38, 1.38, segments=8, mat_idx=3)
    _add_box(bm, (sx + side * 0.05, 0.0, 4.02), (0.72, 0.72, 1.04), mat_idx=1, bevel=0.05)

    # Heavy elbow couter
    _add_box(bm, (sx + side * 0.08, 0.08, 3.32), (0.78, 0.80, 0.44), mat_idx=2, bevel=0.04)

    # Heavy vambrace forearm
    _add_box(
        bm,
        (sx + side * 0.04, -0.02, 2.52),
        (0.76, 0.78, 1.24),
        mat_idx=0,
        bevel=0.06,
        taper_top=(1.08, 1.06),
    )

    # Armored fist / gauntlet
    _add_box(bm, (sx + side * 0.02, -0.04, 1.76), (0.64, 0.68, 0.42), mat_idx=1, bevel=0.04)

    _apply_subtle_wear(bm, rng, amplitude=0.008)
    return _finalize_mesh_object(name, bm, (sx, 0.0, 5.20), part_mats, col)


def build_leg(
    name: str,
    side: float,
    mats: dict[str, Any],
    col: Any,
    rng: random.Random,
) -> Any:
    """Wide planted armored leg with heavy greave and flat sabaton resting at Z = 0.0."""
    bm = bmesh.new()
    part_mats = [mats["Plate"], mats["PlateDark"], mats["ShieldRim"], mats["Body"]]
    lx = side * 0.78

    # Upper thigh under-armor + cuisse plate
    _add_prism(bm, (lx, 0.0, 2.15), 0.40, 0.46, 1.24, segments=8, mat_idx=3)
    _add_box(bm, (lx, -0.04, 2.18), (0.94, 0.94, 1.18), mat_idx=1, bevel=0.06, taper_top=(1.08, 1.04))

    # Heavy gothic knee cop
    _add_box(bm, (lx, -0.18, 1.48), (0.90, 0.96, 0.48), mat_idx=2, bevel=0.05)

    # Flared armored greave
    _add_box(
        bm,
        (lx, -0.02, 0.84),
        (0.96, 0.96, 1.02),
        mat_idx=0,
        bevel=0.06,
        taper_top=(0.90, 0.92),
    )

    # Broad planted sabaton resting cleanly at Z = 0.000
    _add_box(bm, (lx, -0.08, 0.22), (1.04, 1.14, 0.44), mat_idx=1, bevel=0.04, taper_top=(0.88, 0.88))
    _add_box(bm, (lx, -0.48, 0.16), (0.86, 0.34, 0.32), mat_idx=2, bevel=0.03)

    _apply_subtle_wear(bm, rng, amplitude=0.006)
    # Clamp lowest vertices strictly to Z >= 0.0 so feet never sink underground.
    min_z = min(v.co.z for v in bm.verts)
    if abs(min_z) > 1e-4:
        for v in bm.verts:
            v.co.z -= min_z

    return _finalize_mesh_object(name, bm, (lx, 0.0, 2.65), part_mats, col)


def build_chest_slit(mats: dict[str, Any], col: Any) -> Any:
    """Thin vertical cold Neon chest slit (#A7B4C2, strictly untextured)."""
    bm = bmesh.new()
    # Thin beveled vertical bar recessed inside the armored breastplate seam.
    _add_box(bm, (0.0, -0.78, 4.35), (0.14, 0.08, 0.94), mat_idx=0, bevel=0.015)
    return _finalize_mesh_object("Chest", bm, (0.0, -0.78, 4.35), [mats["Chest"]], col)


def build_vault_shield(
    mats: dict[str, Any],
    col: Any,
    rng: random.Random,
    *,
    side: float = 1.0,
    pivot: tuple[float, float, float] | None = None,
) -> tuple[Any, Any]:
    """Rectangular gothic slab shield + separate untextured ShieldGlow accent mesh (outer face |X|=2.80)."""
    bm = bmesh.new()
    # Material slots: 0=ShieldFace, 1=ShieldRim, 2=PlateDark
    part_mats = [mats["ShieldFace"], mats["ShieldRim"], mats["PlateDark"]]

    _add_box(bm, (side * 2.42, -0.28, 2.83), (0.34, 1.62, 3.68), mat_idx=0, bevel=0.04)

    _add_box(bm, (side * 2.56, -0.28, 4.66), (0.34, 1.76, 0.24), mat_idx=1, bevel=0.03)
    _add_box(bm, (side * 2.56, -0.28, 1.00), (0.34, 1.76, 0.24), mat_idx=1, bevel=0.03)
    _add_box(bm, (side * 2.56, -1.04, 2.83), (0.34, 0.24, 3.86), mat_idx=1, bevel=0.03)
    _add_box(bm, (side * 2.56, 0.48, 2.83), (0.34, 0.24, 3.86), mat_idx=1, bevel=0.03)

    _add_box(bm, (side * 2.68, -0.28, 2.83), (0.22, 0.28, 3.44), mat_idx=2, bevel=0.03)
    _add_box(bm, (side * 2.68, -0.28, 2.95), (0.22, 1.48, 0.30), mat_idx=2, bevel=0.03)

    _add_box(bm, (side * 2.14, -0.14, 2.52), (0.24, 0.68, 0.36), mat_idx=2, bevel=0.02)
    _add_box(bm, (side * 2.14, -0.14, 1.84), (0.24, 0.56, 0.26), mat_idx=2, bevel=0.02)

    _apply_subtle_wear(bm, rng, amplitude=0.008)
    piv = pivot if pivot is not None else (side * 1.62, 0.0, 5.20)
    shield_obj = _finalize_mesh_object("VaultShield", bm, piv, part_mats, col)

    # Separate untextured pure-white ShieldGlow MeshPart (set Part.Color dark #3A3642 at rest;
    # tint cleanly in Studio during WardenGuard). Includes a leading front-edge (-Y) strip so
    # players facing VaultWarden clearly read Guard from the front as well as the side!
    bm_glow = bmesh.new()
    _add_box(bm_glow, (side * 2.76, -0.28, 3.72), (0.06, 0.64, 0.09), mat_idx=0, bevel=0.01)
    _add_box(bm_glow, (side * 2.76, -0.28, 2.18), (0.06, 0.64, 0.09), mat_idx=0, bevel=0.01)
    _add_box(bm_glow, (side * 2.58, -1.16, 2.83), (0.28, 0.14, 3.30), mat_idx=0, bevel=0.02)
    shield_glow_obj = _finalize_mesh_object("ShieldGlow", bm_glow, piv, [mats["ShieldGlow"]], col)

    return shield_obj, shield_glow_obj


def build_vault_maul(
    mats: dict[str, Any],
    col: Any,
    rng: random.Random,
    *,
    side: float = -1.0,
    pivot: tuple[float, float, float] | None = None,
) -> tuple[Any, Any]:
    """Blunt gothic vault-maul + separate untextured dark-at-rest WeaponGlow collar mesh."""
    bm = bmesh.new()
    # Material slots: 0=PlateDark, 1=Plate, 2=ShieldRim
    part_mats = [mats["PlateDark"], mats["Plate"], mats["ShieldRim"]]

    _add_prism(bm, (side * 2.12, -0.06, 2.75), 0.13, 0.14, 3.20, segments=8, mat_idx=0)
    _add_box(bm, (side * 2.12, -0.06, 4.44), (0.34, 0.34, 0.28), mat_idx=2, bevel=0.03)
    _add_box(bm, (side * 2.12, -0.06, 2.08), (0.32, 0.32, 0.16), mat_idx=2, bevel=0.02)
    _add_box(bm, (side * 2.12, -0.06, 1.48), (0.32, 0.32, 0.16), mat_idx=2, bevel=0.02)

    _add_box(bm, (side * 2.18, -0.06, 0.72), (1.18, 1.16, 1.18), mat_idx=1, bevel=0.08)
    _add_box(bm, (side * 2.18, -0.66, 0.72), (0.94, 0.18, 0.94), mat_idx=2, bevel=0.03)
    _add_box(bm, (side * 2.18, 0.52, 0.72), (0.94, 0.18, 0.94), mat_idx=2, bevel=0.03)
    _add_box(bm, (side * 2.18, -0.06, 0.14), (0.98, 0.98, 0.14), mat_idx=2, bevel=0.02)

    _apply_subtle_wear(bm, rng, amplitude=0.008)
    piv = pivot if pivot is not None else (side * 1.62, 0.0, 5.20)
    maul_obj = _finalize_mesh_object("VaultMaul", bm, piv, part_mats, col)

    # Separate untextured pure-white WeaponGlow MeshPart (set Part.Color dark #3A3642 at rest;
    # tint gold on active Slam/Sweep tells). Includes a proud wraparound maul-head band AND a
    # front-facing (-Y) striking face plate so players facing VaultWarden see the attack glow clearly!
    bm_glow = bmesh.new()
    _add_box(bm_glow, (side * 2.18, -0.06, 1.28), (1.26, 1.24, 0.14), mat_idx=0, bevel=0.02)
    _add_box(bm_glow, (side * 2.18, -0.75, 0.72), (0.76, 0.10, 0.76), mat_idx=0, bevel=0.02)
    weapon_glow_obj = _finalize_mesh_object("WeaponGlow", bm_glow, piv, [mats["WeaponGlow"]], col)

    return maul_obj, weapon_glow_obj


def merge_object_into(target_obj: Any, source_obj: Any) -> None:
    """Merge source_obj geometry into target_obj preserving world placement and target pivot."""
    bpy.ops.object.select_all(action="DESELECT")
    source_obj.select_set(True)
    target_obj.select_set(True)
    bpy.context.view_layer.objects.active = target_obj
    bpy.ops.object.join()


def unwrap_shared_atlas(textured_objs: Sequence[Any]) -> None:
    """Create non-overlapping smart UV atlas across all textured VaultWarden meshes."""
    if not textured_objs:
        return
    bpy.ops.object.select_all(action="DESELECT")
    for obj in textured_objs:
        if not obj.data.uv_layers:
            obj.data.uv_layers.new(name="UVMap")
        obj.select_set(True)
    bpy.context.view_layer.objects.active = textured_objs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def bake_pbr_textures(textured_objs: Sequence[Any], out_dir: Path, size: int = 1024) -> dict[str, str]:
    """Bake shared 1024x1024 Color, Normal (+Y OpenGL), Roughness, Metalness maps via Cycles CPU."""
    tex_dir = out_dir / "textures"
    tex_dir.mkdir(parents=True, exist_ok=True)

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.render.bake.margin = 4
    scene.render.bake.use_selected_to_active = False

    bpy.ops.object.select_all(action="DESELECT")
    for obj in textured_objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = textured_objs[0]

    bake_specs = (
        ("Color", "DIFFUSE", False, {"use_pass_direct": False, "use_pass_indirect": False, "use_pass_color": True}),
        ("Normal", "NORMAL", True, {"normal_space": "TANGENT", "normal_r": "POS_X", "normal_g": "POS_Y", "normal_b": "POS_Z"}),
        ("Roughness", "ROUGHNESS", True, {}),
        ("Metalness", "GLOSSY", True, {"use_pass_direct": False, "use_pass_indirect": False, "use_pass_color": True}),
    )

    baked_paths: dict[str, str] = {}
    unique_mats = []
    for obj in textured_objs:
        for mat in obj.data.materials:
            if mat and mat.use_nodes and mat not in unique_mats:
                unique_mats.append(mat)

    for suffix, bake_type, is_data, opts in bake_specs:
        img_name = f"{ASSET_ID}_{suffix}"
        img = bpy.data.images.new(img_name, width=size, height=size, alpha=False)
        img.colorspace_settings.name = "Non-Color" if is_data else "sRGB"

        temp_nodes = []
        for mat in unique_mats:
            nt = mat.node_tree
            node = nt.nodes.new("ShaderNodeTexImage")
            node.image = img
            node.select = True
            nt.nodes.active = node
            temp_nodes.append((nt, node))

        for k, v in opts.items():
            if hasattr(scene.render.bake, k):
                setattr(scene.render.bake, k, v)

        bpy.ops.object.bake(type=bake_type)
        out_path = tex_dir / f"{img_name}.png"
        img.filepath_raw = str(out_path)
        img.file_format = "PNG"
        img.save()
        baked_paths[suffix] = str(out_path.relative_to(out_dir))

        for nt, node in temp_nodes:
            nt.nodes.remove(node)

    return baked_paths


def _safe_gltf_export(filepath: Path, objs: Sequence[Any]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    rna_props = bpy.ops.export_scene.gltf.get_rna_type().properties
    kwargs: dict[str, Any] = {
        "filepath": str(filepath),
        "export_format": "GLB",
        "use_selection": True,
        "export_yup": True,
        "export_apply": True,
    }
    if "export_materials" in rna_props:
        kwargs["export_materials"] = "EXPORT"
    bpy.ops.export_scene.gltf(**kwargs)


def _safe_fbx_export(filepath: Path, objs: Sequence[Any]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]

    rna_props = bpy.ops.export_scene.fbx.get_rna_type().properties
    kwargs: dict[str, Any] = {
        "filepath": str(filepath),
        "use_selection": True,
        "axis_forward": "-Z",
        "axis_up": "Y",
        "apply_unit_scale": True,
        "bake_space_transform": True,
    }
    filtered = {k: v for k, v in kwargs.items() if k in rna_props}
    bpy.ops.export_scene.fbx(**filtered)


def _create_ref_wire_box(
    name: str,
    x_offset: float,
    width: float,
    depth: float,
    height: float,
    col: Any,
    hex_color: str,
) -> Any:
    bm = bmesh.new()
    _add_box(bm, (x_offset, 0.0, height * 0.5), (width, depth, height), mat_idx=0)
    mat = create_neon_material(f"Ref_{name}", hex_color, strength=0.6)
    obj = _finalize_mesh_object(name, bm, (x_offset, 0.0, 0.0), [mat], col)
    obj.display_type = "WIRE"
    return obj


def render_previews(all_objs: Sequence[Any], out_dir: Path) -> dict[str, str]:
    """Render 4-angle turntable previews plus Stalker/Cantor scale comparison."""
    render_dir = out_dir / "renders"
    render_dir.mkdir(parents=True, exist_ok=True)
    render_col = ensure_collection("RenderRig")

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.render.resolution_x = 960
    scene.render.resolution_y = 960
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("WardenRenderWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = hex_to_linear_rgba("#1E1B28")
        bg.inputs["Strength"].default_value = 0.65
    scene.world = world

    # Three-point gothic key/rim/fill lighting (not exported in GLB).
    lights = (
        ("KeyLight", "AREA", (6.5, -8.0, 9.0), 420.0, 5.0, "#F5E6D3"),
        ("RimLight", "AREA", (-6.0, 6.5, 7.5), 340.0, 4.5, "#B6C8E8"),
        ("FillLight", "AREA", (-5.5, -5.5, 4.0), 140.0, 6.0, "#8E7BB8"),
    )
    target = Vector((0.0, 0.0, 3.6))
    for lname, ltype, loc, energy, size, lhex in lights:
        ldata = bpy.data.lights.new(name=lname, type=ltype)
        ldata.energy = energy
        ldata.color = hex_to_linear_rgba(lhex)[:3]
        if hasattr(ldata, "size"):
            ldata.size = size
        lobj = bpy.data.objects.new(lname, ldata)
        lobj.location = loc
        direction = target - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        render_col.objects.link(lobj)

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    render_col.objects.link(cam_obj)
    scene.camera = cam_obj

    views = {
        "front": (0.0, -13.5, 4.0),
        "side": (-13.5, 0.0, 4.0),
        "back": (0.0, 13.5, 4.0),
        "three_quarter": (-9.2, -10.0, 5.0),
    }

    outputs: dict[str, str] = {}
    for view_name, loc in views.items():
        cam_obj.location = loc
        direction = target - Vector(loc)
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        path = render_dir / f"{ASSET_ID}_{view_name}.png"
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        outputs[view_name] = str(path.relative_to(out_dir))

    # Scale comparison render with Stalker (5.925 x 3.76) & Cantor (6.60 x 2.80) reference blocks.
    ref_stalker = _create_ref_wire_box("Ref_HollowStalker", -6.2, 3.76, 1.8, 5.925, render_col, "#FFB040")
    ref_cantor = _create_ref_wire_box("Ref_AshCantor", 5.8, 2.80, 1.4, 6.60, render_col, "#966EDC")
    cam_obj.location = (0.0, -21.0, 4.2)
    cam_obj.rotation_euler = (Vector((0.0, 0.0, 3.5)) - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    scale_path = render_dir / f"{ASSET_ID}_scale_comparison.png"
    scene.render.filepath = str(scale_path)
    bpy.ops.render.render(write_still=True)
    outputs["scale_comparison"] = str(scale_path.relative_to(out_dir))

    bpy.data.objects.remove(ref_stalker, do_unlink=True)
    bpy.data.objects.remove(ref_cantor, do_unlink=True)
    return outputs


def measure_object(obj: Any, parent_limb: str) -> dict[str, Any]:
    mesh = obj.data
    mesh.calc_loop_triangles()
    tris = len(mesh.loop_triangles)

    world_pts = [obj.matrix_world @ v.co for v in mesh.vertices]
    mn = [min(p[i] for p in world_pts) for i in range(3)]
    mx = [max(p[i] for p in world_pts) for i in range(3)]
    box = bbox_summary(mn, mx)
    pivot = [round(float(c), 4) for c in obj.location]
    weld = compute_weld_offset_roblox(box["centerBlender"], pivot)

    return {
        "parentLimb": parent_limb,
        "triangles": tris,
        "vertices": len(mesh.vertices),
        "materials": [m.name for m in mesh.materials if m is not None],
        "pivotBlender": pivot,
        "pivotRoblox": blender_to_roblox_vec(pivot),
        "weldOffsetRoblox": weld,
        "bounds": box,
    }


def generate_in_blender(args: argparse.Namespace) -> dict[str, Any]:
    _require_blender()
    rng = random.Random(args.seed)
    out_dir = Path(args.out_dir).resolve()
    exports_dir = out_dir / "exports"
    exports_dir.mkdir(parents=True, exist_ok=True)

    clear_scene()
    col = ensure_collection("VaultWarden_Visual")
    mats = build_materials()

    shield_spec, maul_spec, _, _ = make_equipment_specs(args.handedness)
    s_side = 1.0 if shield_spec.parent_limb == "RightArm" else -1.0
    m_side = 1.0 if maul_spec.parent_limb == "RightArm" else -1.0

    torso = build_torso(mats, col, rng)
    head = build_head(mats, col, rng)
    left_arm = build_arm("LeftArm", -1.0, mats, col, rng)
    right_arm = build_arm("RightArm", 1.0, mats, col, rng)
    left_leg = build_leg("LeftLeg", -1.0, mats, col, rng)
    right_leg = build_leg("RightLeg", 1.0, mats, col, rng)
    chest = build_chest_slit(mats, col)
    shield, shield_glow = build_vault_shield(mats, col, rng, side=s_side, pivot=shield_spec.pivot)
    maul, weapon_glow = build_vault_maul(mats, col, rng, side=m_side, pivot=maul_spec.pivot)

    arm_objs = {"LeftArm": left_arm, "RightArm": right_arm}
    if args.merge_equipment:
        merge_object_into(arm_objs[shield_spec.parent_limb], shield)
        merge_object_into(arm_objs[maul_spec.parent_limb], maul)
        all_objs = [torso, head, left_arm, right_arm, left_leg, right_leg, chest, shield_glow, weapon_glow]
        parent_map = {name: name for name in REQUIRED_ENEMY_PARTS}
        parent_map["ShieldGlow"] = shield_spec.parent_limb
        parent_map["WeaponGlow"] = maul_spec.parent_limb
    else:
        all_objs = [
            torso, head, left_arm, right_arm, left_leg, right_leg, chest,
            shield, maul, shield_glow, weapon_glow,
        ]
        parent_map = {name: name for name in REQUIRED_ENEMY_PARTS}
        parent_map["VaultShield"] = shield_spec.parent_limb
        parent_map["VaultMaul"] = maul_spec.parent_limb
        parent_map["ShieldGlow"] = shield_spec.parent_limb
        parent_map["WeaponGlow"] = maul_spec.parent_limb

    # Chest, ShieldGlow, and WeaponGlow stay strictly untextured so Roblox can recolor whole parts cleanly.
    untextured_names = {"Chest", "ShieldGlow", "WeaponGlow"}
    textured_objs = [o for o in all_objs if o.name not in untextured_names]
    unwrap_shared_atlas(textured_objs)

    baked_textures: dict[str, str] = {}
    if args.bake_textures:
        baked_textures = bake_pbr_textures(textured_objs, out_dir, size=args.texture_size)

    # Save .blend
    blend_path = exports_dir / f"{ASSET_ID}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    # Export GLB (full visual rig + standalone untextured Neon Chest)
    glb_path = exports_dir / f"{ASSET_ID}.glb"
    _safe_gltf_export(glb_path, all_objs)

    chest_glb_path = exports_dir / f"{ASSET_ID}_Chest.glb"
    _safe_gltf_export(chest_glb_path, [chest])

    fbx_rel: str | None = None
    if args.export_fbx:
        fbx_path = exports_dir / f"{ASSET_ID}.fbx"
        _safe_fbx_export(fbx_path, all_objs)
        fbx_rel = str(fbx_path.relative_to(out_dir))

    renders: dict[str, str] = {}
    if args.render:
        renders = render_previews(all_objs, out_dir)

    # Measure actual generated geometry
    bpy.context.view_layer.update()
    measured_parts: dict[str, Any] = {}
    weld_offsets: dict[str, list[float]] = {}
    total_tris = 0
    all_min = [math.inf, math.inf, math.inf]
    all_max = [-math.inf, -math.inf, -math.inf]

    for obj in all_objs:
        info = measure_object(obj, parent_map[obj.name])
        measured_parts[obj.name] = info
        weld_offsets[obj.name] = info["weldOffsetRoblox"]
        total_tris += info["triangles"]
        for i in range(3):
            all_min[i] = min(all_min[i], info["bounds"]["minBlender"][i])
            all_max[i] = max(all_max[i], info["bounds"]["maxBlender"][i])

    manifest = {
        "assetId": ASSET_ID,
        "displayName": DISPLAY_NAME,
        "status": "MEASURED_IN_BLENDER_PROVISIONAL_IMPORT_CANDIDATE",
        "facingBlender": "-Y",
        "handedness": args.handedness,
        "blenderVersion": ".".join(str(v) for v in bpy.app.version),
        "seed": args.seed,
        "equipmentMode": "merged_arms_9_parts" if args.merge_equipment else "split_11_parts",
        "untexturedRecolorableParts": ["Chest", "ShieldGlow", "WeaponGlow"],
        "partCount": len(all_objs),
        "maxPartsBudget": MAX_PARTS_BUDGET,
        "measuredTriangles": total_tris,
        "stalkerBaselineBudget": STALKER_BASELINE_BUDGET,
        "wardenProposedBudget": WARDEN_PROPOSED_BUDGET,
        "withinStalkerBaselineBudget": total_tris <= STALKER_BASELINE_BUDGET,
        "withinWardenProposedBudget": total_tris <= WARDEN_PROPOSED_BUDGET,
        "feetMinZ": round(all_min[2], 4),
        "overallBounds": bbox_summary(all_min, all_max),
        "palette": PALETTE,
        "exports": {
            "blend": str(blend_path.relative_to(out_dir)),
            "glb": str(glb_path.relative_to(out_dir)),
            "chestGlb": str(chest_glb_path.relative_to(out_dir)),
            "fbx": fbx_rel,
        },
        "textures": baked_textures,
        "renders": renders,
        "weldOffsetsRoblox": weld_offsets,
        "parts": measured_parts,
    }

    manifest_path = out_dir / "PROPOSED_IMPORT_MANIFEST.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"[VaultWarden] Generated {total_tris} tris across {len(all_objs)} parts -> {manifest_path}")
    return manifest


def parse_args(argv: Sequence[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="ASCEND ART-04 VaultWarden Blender 4.x generator")
    parser.add_argument("--out-dir", default="assets/blender/gemini/vault_warden_v1", help="Output directory")
    parser.add_argument("--seed", type=int, default=2026, help="Deterministic wear seed")
    parser.add_argument("--texture-size", type=int, default=1024, help="Baked PBR atlas resolution")
    parser.add_argument("--bake-textures", action="store_true", help="Bake 1024x1024 PBR maps via Cycles")
    parser.add_argument("--render", action="store_true", help="Render 4-angle + scale comparison PNGs")
    parser.add_argument("--export-fbx", action="store_true", help="Also export FBX alongside GLB")
    parser.add_argument(
        "--handedness",
        choices=("game-accurate", "blender-raw"),
        default="game-accurate",
        help=(
            "Equipment handedness: 'game-accurate' (default) mounts Shield on Blender RightArm -> game LeftArm "
            "and Maul on Blender LeftArm -> game RightArm after ModelLayout.luau's 180-deg Y yaw"
        ),
    )
    parser.add_argument(
        "--merge-equipment",
        action="store_true",
        help="Merge VaultShield and VaultMaul into their parent arms for strict 7-part export",
    )
    parser.add_argument(
        "--print-blockout-json",
        action="store_true",
        help="Print deterministic offline blockout JSON (no Blender required)",
    )
    return parser.parse_args(list(argv))


def main(argv: Sequence[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    if args.print_blockout_json:
        print(
            json.dumps(
                build_offline_blockout_spec(
                    merge_equipment=args.merge_equipment,
                    handedness=args.handedness,
                ),
                indent=2,
            )
        )
        return 0
    generate_in_blender(args)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
