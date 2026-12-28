"""Deterministic Blender 4.x/5.x Python (bpy + bmesh) generator for HollowSentinel (ART-04 / Wave 3A).

Monumental Floor 5 Temporary Encounter — Provisional (aligned with D02, PR #92, PR #94, PR #100,
Claude's Blender 5.3.1 findings, and Joshua's approved VaultWarden bevelled gothic aesthetic):
- Monumental elite silhouette: 9.60 studs tall x 6.40 studs wide (towers clearly over HollowStalker
  5.925, AshCantor 6.60, and VaultWarden 7.20 while fitting Floor 5 Sentinel Well's 28-stud ceiling).
- Distinct fractured gothic sentinel armor (#5A5568 weathered plate over #2B2934 charcoal stone husk,
  #8C8496 pale edge planes, #3A3548 deep iron ribs) with an austere notched monolith helm (no crown
  or canon Floor 25/50/75/100 boss motifs).
- Unobstructed vertical cold Neon Chest slit (#A7B4C2 untextured) seated proud inside an open
  sternum fracture channel (visible from 0, 20, and 40 degree front angles; supports Phase 2/3 glow).
- Ceremonial heavy gothic bar-weapon (SentinelBar) + separate untextured dark-at-rest WeaponGlow
  MeshPart (#3A3642, emission 0.0 at rest — never gold until an active tell).
- ModelLayout.luau 180-deg Y-turn handedness (--handedness game-accurate default mounts SentinelBar
  + WeaponGlow on Blender LeftArm -> game RightArm; --handedness blender-raw optional).
- Compatible with 7-part enemy rig (Torso, Head, LeftArm, RightArm, LeftLeg, RightLeg, Chest) +
  SentinelBar + WeaponGlow = 9 parts (optional --split-shins splits LeftShin/RightShin for future
  1.50 s kneel knee-bend articulation while keeping hip-crouch kneel compatibility by default).
- Completely self-contained (zero overlap with PR #102/#103/#105/#106 or third-party packages).

Usage (Blender 4.x/5.x headless — low-memory geometry-first pass for 8 GB Mac):
    blender --background --factory-startup --python-exit-code 1 \\
        --python assets/blender/gemini/generate_hollow_sentinel.py -- \\
        --out-dir /tmp/ascend-test/hollow_sentinel_v1 --seed 2026

Optional separate bake/render/FBX pass after geometry passes:
    blender --background --factory-startup --python-exit-code 1 \\
        --python assets/blender/gemini/generate_hollow_sentinel.py -- \\
        --out-dir /tmp/ascend-test/hollow_sentinel_v1 --seed 2026 --bake-textures --render --export-fbx

Plain Python 3 offline inspection (no Blender required):
    python3 assets/blender/gemini/generate_hollow_sentinel.py --print-blockout-json
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import math
from pathlib import Path
import random
import sys
from typing import Any, Sequence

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


ASSET_ID = "hollow_sentinel_v1"
DISPLAY_NAME = "HollowSentinel v1 (ART-04 Floor 5 Temporary Encounter — Provisional)"
SENTINEL_TRIANGLE_BUDGET = 8000
REGULAR_ENEMY_BASELINE = 3500
MAX_PARTS_BUDGET = 12

REQUIRED_ENEMY_PARTS: tuple[str, ...] = (
    "Torso",
    "Head",
    "LeftArm",
    "RightArm",
    "LeftLeg",
    "RightLeg",
    "Chest",
)

ENEMY_REFERENCES = {
    "HollowStalker_v2_1": {"height": 5.925, "width": 3.76, "triangles": 3460},
    "AshCantor_v1_proposed": {"height": 6.60, "width": 2.80, "triangles": 2980},
    "VaultWarden_v1_measured": {"height": 7.20, "width": 5.60, "triangles": 3072},
    "R15_nominal": {"height": 5.50, "width": 2.00},
}

PALETTE = {
    "husk": "#2B2934",          # Dark monumental charcoal stone husk (Slate)
    "plate": "#5A5568",         # Fractured weathered sentinel armor plate (CorrodedMetal)
    "plate_dark": "#3A3548",    # Deep iron under-ribs, gorget, weapon haft
    "edge_trim": "#8C8496",     # Pale carved stone/metal edge planes for mobile readability
    "gold_inlay": "#9E7D42",    # Muted aged ceremonial rim accent (dimmer than tell-gold)
    "chest_slit": "#A7B4C2",    # Cold vertical chest slit (untextured Neon; brightens P2/P3)
    "weapon_glow_rest": "#3A3642",  # Dark matte at rest (never gold until active tell)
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


CORE_SENTINEL_PARTS: tuple[PartSpec, ...] = (
    PartSpec(
        name="Torso",
        parent_limb="Torso",
        pivot=(0.0, 0.0, 5.10),
        pivot_note="monumental fractured cuirass center; open sternum channel exposes Chest slit",
        expected_min=(-2.06, -0.98, 2.85),
        expected_max=(2.06, 1.08, 7.95),
        target_tris=1260,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="Head",
        parent_limb="Head",
        pivot=(0.0, -0.08, 7.75),
        pivot_note="neck base seated inside towering gorget; austere notched monolith helm (no crown)",
        expected_min=(-0.78, -0.84, 7.68),
        expected_max=(0.78, 0.78, 9.60),
        target_tris=420,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="LeftArm",
        parent_limb="LeftArm",
        pivot=(-2.15, 0.0, 6.95),
        pivot_note="left shoulder joint; sweeping triple-tiered gothic pauldron & straight hanging arm",
        expected_min=(-2.95, -0.72, 2.15),
        expected_max=(-1.42, 0.72, 7.68),
        target_tris=560,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="RightArm",
        parent_limb="RightArm",
        pivot=(2.15, 0.0, 6.95),
        pivot_note="right shoulder joint; sweeping triple-tiered gothic pauldron & straight hanging arm",
        expected_min=(1.42, -0.72, 2.15),
        expected_max=(2.95, 0.72, 7.68),
        target_tris=560,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="LeftLeg",
        parent_limb="LeftLeg",
        pivot=(-1.02, 0.0, 3.60),
        pivot_note="wide monumental left hip joint; flat armored sabaton clamped to Z=0.0",
        expected_min=(-1.68, -0.82, 0.0),
        expected_max=(-0.36, 0.74, 3.85),
        target_tris=480,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="RightLeg",
        parent_limb="RightLeg",
        pivot=(1.02, 0.0, 3.60),
        pivot_note="wide monumental right hip joint; flat armored sabaton clamped to Z=0.0",
        expected_min=(0.36, -0.82, 0.0),
        expected_max=(1.68, 0.74, 3.85),
        target_tris=480,
        textured=True,
        emissive=False,
    ),
    PartSpec(
        name="Chest",
        parent_limb="Chest",
        pivot=(0.0, -0.96, 5.75),
        pivot_note="unobstructed cold vertical Neon chest slit (#A7B4C2, proud of recessed sternum)",
        expected_min=(-0.11, -1.03, 4.96),
        expected_max=(0.11, -0.89, 6.54),
        target_tris=56,
        textured=False,
        emissive=True,
    ),
)


def make_weapon_specs(handedness: str = "game-accurate") -> tuple[PartSpec, PartSpec]:
    """Return (SentinelBar, WeaponGlow) specs mapped cleanly for ModelLayout.luau's 180-deg Y-turn."""
    if handedness == "game-accurate":
        side = -1.0
        parent = "LeftArm"
        side_note = "Blender LeftArm (= game RightArm after 180 deg Y yaw)"
    elif handedness == "blender-raw":
        side = 1.0
        parent = "RightArm"
        side_note = "raw Blender RightArm"
    else:
        raise ValueError(f"Unsupported handedness: {handedness!r}")

    bx_min, bx_max = sorted((side * 2.24, side * 3.20))
    gx_min, gx_max = sorted((side * 2.38, side * 3.06))
    bar_spec = PartSpec(
        name="SentinelBar",
        parent_limb=parent,
        pivot=(side * 2.15, 0.0, 6.95),
        pivot_note=f"ceremonial heavy gothic bar-weapon welded to {side_note}",
        expected_min=(bx_min, -0.78, 0.12),
        expected_max=(bx_max, 0.68, 7.82),
        target_tris=440,
        textured=True,
        emissive=False,
    )
    glow_spec = PartSpec(
        name="WeaponGlow",
        parent_limb=parent,
        pivot=(side * 2.15, 0.0, 6.95),
        pivot_note=f"separate untextured dark-at-rest weapon warning bands welded to {side_note}",
        expected_min=(gx_min, -0.44, 1.38),
        expected_max=(gx_max, 0.34, 2.32),
        target_tris=88,
        textured=False,
        emissive=False,
        glow_slot="WeaponGlow",
    )
    return bar_spec, glow_spec


def hex_to_linear_rgba(hex_code: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    cleaned = hex_code.lstrip("#")
    if len(cleaned) != 6:
        raise ValueError(f"Invalid hex color: {hex_code!r}")
    srgb = [int(cleaned[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]

    def to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (to_lin(srgb[0]), to_lin(srgb[1]), to_lin(srgb[2]), alpha)


def blender_to_roblox_vec(vec: Sequence[float]) -> list[float]:
    return [round(float(vec[0]), 4), round(float(vec[2]), 4), round(float(-vec[1]), 4)]


def compute_weld_offset_roblox(center_blender: Sequence[float], pivot_blender: Sequence[float]) -> list[float]:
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


def active_part_specs(handedness: str = "game-accurate", split_shins: bool = False) -> list[PartSpec]:
    bar_spec, glow_spec = make_weapon_specs(handedness)
    specs: list[PartSpec] = []
    for s in CORE_SENTINEL_PARTS:
        if split_shins and s.name in ("LeftLeg", "RightLeg"):
            side = -1.0 if s.name == "LeftLeg" else 1.0
            prefix = "Left" if side < 0 else "Right"
            specs.append(
                PartSpec(
                    name=s.name,
                    parent_limb=s.name,
                    pivot=s.pivot,
                    pivot_note=f"upper thigh + knee cop ({prefix}Leg); pair with {prefix}Shin for articulated kneel",
                    expected_min=(s.expected_min[0], s.expected_min[1], 1.72),
                    expected_max=s.expected_max,
                    target_tris=240,
                    textured=True,
                    emissive=False,
                )
            )
            specs.append(
                PartSpec(
                    name=f"{prefix}Shin",
                    parent_limb=s.name,
                    pivot=(side * 1.02, 0.0, 1.85),
                    pivot_note=f"optional lower greave + sabaton pivoted at knee Z=1.85 for 1.50 s phase kneel",
                    expected_min=(s.expected_min[0], s.expected_min[1], 0.0),
                    expected_max=(s.expected_max[0], s.expected_max[1], 1.98),
                    target_tris=240,
                    textured=True,
                    emissive=False,
                )
            )
        else:
            specs.append(s)
    specs.extend([bar_spec, glow_spec])
    return specs


def build_offline_blockout_spec(
    handedness: str = "game-accurate",
    split_shins: bool = False,
) -> dict[str, Any]:
    specs = active_part_specs(handedness=handedness, split_shins=split_shins)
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
        "canonDisclaimer": (
            "Temporary Floor 5 Milestone 1 encounter only. Not one of the four canon major bosses "
            "(Cinderlock F25, Glasscrown F50, Riftmason F75, The Uncrowned F100)."
        ),
        "facingBlender": "-Y",
        "handedness": handedness,
        "kneelMode": "split_shins_11_parts" if split_shins else "standard_hip_crouch_9_parts",
        "partCount": len(specs),
        "maxPartsBudget": MAX_PARTS_BUDGET,
        "plannedTriangles": planned_tris,
        "sentinelBudget": SENTINEL_TRIANGLE_BUDGET,
        "regularEnemyBaseline": REGULAR_ENEMY_BASELINE,
        "withinSentinelBudget": planned_tris <= SENTINEL_TRIANGLE_BUDGET,
        "overallPlannedBounds": bbox_summary(all_min, all_max),
        "referenceComparison": ENEMY_REFERENCES,
        "palette": PALETTE,
        "weldOffsetsRoblox": weld_offsets,
        "parts": parts_payload,
    }


# ---------------------------------------------------------------------------
# Blender 4.x/5.x scene & bevelled gothic builders
# ---------------------------------------------------------------------------

def _require_blender() -> None:
    if not HAS_BLENDER:
        raise RuntimeError(
            "Run inside Blender 4.x/5.x: blender --background --factory-startup --python-exit-code 1 "
            "--python assets/blender/gemini/generate_hollow_sentinel.py -- ..."
        )


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0


def ensure_collection(name: str) -> Any:
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def _set_bsdf(bsdf: Any, names: Sequence[str], value: Any) -> None:
    for name in names:
        if name in bsdf.inputs:
            bsdf.inputs[name].default_value = value
            return


def create_pbr_material(
    name: str,
    base_hex: str,
    *,
    roughness: float = 0.62,
    metallic: float = 0.45,
    noise_scale: float = 10.0,
    bump_strength: float = 0.22,
    accent_hex: str | None = None,
) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 6.0
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

    voronoi = nt.nodes.new("ShaderNodeTexVoronoi")
    voronoi.feature = "DISTANCE_TO_EDGE"
    voronoi.inputs["Scale"].default_value = noise_scale * 0.6
    nt.links.new(tc.outputs["Object"], voronoi.inputs["Vector"])

    base_rgba = hex_to_linear_rgba(base_hex)
    dark_rgba = hex_to_linear_rgba(accent_hex) if accent_hex else (
        base_rgba[0] * 0.68, base_rgba[1] * 0.68, base_rgba[2] * 0.68, 1.0
    )
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = dark_rgba
    mix.inputs["B"].default_value = base_rgba
    nt.links.new(noise.outputs["Fac"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])

    _set_bsdf(bsdf, ("Roughness",), roughness)
    _set_bsdf(bsdf, ("Metallic",), metallic)

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.04
    nt.links.new(voronoi.outputs["Distance"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def create_neon_material(name: str, hex_color: str, strength: float = 2.6) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    rgba = hex_to_linear_rgba(hex_color)
    _set_bsdf(bsdf, ("Base Color",), rgba)
    _set_bsdf(bsdf, ("Roughness",), 0.34)
    _set_bsdf(bsdf, ("Emission Color", "Emission"), rgba)
    _set_bsdf(bsdf, ("Emission Strength",), strength)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def build_materials() -> dict[str, Any]:
    return {
        "Husk": create_pbr_material("Sentinel_Husk_Slate", PALETTE["husk"], roughness=0.84, metallic=0.08, accent_hex="#1B1922"),
        "Plate": create_pbr_material("Sentinel_Plate_CorrodedMetal", PALETTE["plate"], roughness=0.50, metallic=0.70, accent_hex=PALETTE["plate_dark"]),
        "PlateDark": create_pbr_material("Sentinel_PlateDark_Iron", PALETTE["plate_dark"], roughness=0.64, metallic=0.58, accent_hex="#23202D"),
        "EdgeTrim": create_pbr_material("Sentinel_EdgeTrim_Rock", PALETTE["edge_trim"], roughness=0.42, metallic=0.72, accent_hex="#696373"),
        "GoldInlay": create_pbr_material("Sentinel_CeremonialRim", PALETTE["gold_inlay"], roughness=0.44, metallic=0.76, accent_hex="#6E562C"),
        "Chest": create_neon_material("Sentinel_ChestSlit_Neon", "#FFFFFF", strength=0.0),
        "WeaponGlow": create_neon_material("WeaponGlow", "#FFFFFF", strength=0.0),
    }


def _add_box(
    bm: Any,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    *,
    mat_idx: int = 0,
    bevel: float = 0.05,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    taper_top: tuple[float, float] = (1.0, 1.0),
) -> list[Any]:
    sx, sy, sz = size
    mat = Matrix.Translation(center) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    for v in verts:
        x, y, z = v.co.x * sx, v.co.y * sy, v.co.z * sz
        if v.co.z > 0.0:
            x *= taper_top[0]
            y *= taper_top[1]
        v.co = mat @ Vector((x, y, z))
    faces = list({f for v in verts for f in v.link_faces})
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        res_bev = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
        all_box_faces = list({*faces, *res_bev.get("faces", [])})
    else:
        all_box_faces = faces
    c_vec = Vector(center)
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
) -> list[Any]:
    mat = Matrix.Translation(center)
    res = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segments, radius1=radius_bottom, radius2=radius_top, depth=height
    )
    verts = res["verts"]
    for v in verts:
        v.co = mat @ v.co
    c_vec = Vector(center)
    for f in {f for v in verts for f in v.link_faces}:
        f.material_index = mat_idx
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - c_vec) < 0.0:
            f.normal_flip()
    return verts


def _apply_wear(bm: Any, rng: random.Random, amplitude: float = 0.012) -> None:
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
) -> Any:
    # Per-primitive convex outward normals are enforced in _add_box / _add_prism; avoid global multi-island inversion.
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
        poly.use_smooth = False
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = (px, py, pz)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    collection.objects.link(obj)
    return obj


def build_torso(mats: dict[str, Any], col: Any, rng: random.Random) -> Any:
    """Monumental fractured sentinel cuirass with open vertical sternum channel for cold Chest slit."""
    bm = bmesh.new()
    # 0=Husk, 1=Plate, 2=PlateDark, 3=EdgeTrim, 4=GoldInlay
    part_mats = [mats["Husk"], mats["Plate"], mats["PlateDark"], mats["EdgeTrim"], mats["GoldInlay"]]

    # Recessed monumental inner stone core (front kept at Y=-0.68 so Chest slit at Y=-0.96 is unobstructed).
    _add_box(bm, (0.0, 0.06, 5.55), (2.72, 1.48, 3.60), mat_idx=0, bevel=0.09, taper_top=(1.16, 1.04))
    _add_box(bm, (0.0, 0.02, 3.60), (2.48, 1.38, 1.36), mat_idx=2, bevel=0.08, taper_top=(1.06, 1.02))

    # Split left/right fractured cuirass halves framing open sternum fracture (X in [-0.15, +0.15]).
    for side in (-1.0, 1.0):
        # Upper monumental breastplate slab (asymmetric crack offset on right upper edge)
        z_shift = 0.08 if side > 0 else 0.0
        _add_box(
            bm,
            (side * 0.96, -0.54, 6.08 + z_shift),
            (1.60, 0.72, 1.82),
            mat_idx=1,
            bevel=0.08,
            rot_euler=(0.06, side * -0.05, side * -0.10),
            taper_top=(1.10, 0.90),
        )
        # Pale edge-plane vertical sternum channel frame flanking Chest slit
        _add_box(bm, (side * 0.22, -0.88, 5.75), (0.14, 0.16, 1.72), mat_idx=3, bevel=0.02)
        # Layered fractured lower rib plates
        _add_box(
            bm,
            (side * 0.88, -0.46, 4.72),
            (1.48, 0.66, 0.88),
            mat_idx=2,
            bevel=0.06,
            rot_euler=(0.04, 0.0, side * -0.06),
        )
        # Towering gothic mantle buttresses anchored solidly into shoulder collar
        _add_box(
            bm,
            (side * 1.42, 0.28, 7.22),
            (0.84, 0.92, 1.42),
            mat_idx=1,
            bevel=0.06,
            rot_euler=(-0.10, side * -0.14, 0.0),
            taper_top=(0.82, 0.88),
        )
        # Heavy armored battle-skirt tassets
        _add_box(
            bm,
            (side * 1.34, -0.18, 3.45),
            (0.92, 1.12, 1.18),
            mat_idx=1,
            bevel=0.05,
            rot_euler=(0.0, side * 0.12, 0.0),
            taper_top=(0.88, 0.94),
        )

    # Heavy gothic backplate + tall dorsal monolith spine ridge
    _add_box(bm, (0.0, 0.68, 5.82), (2.96, 0.68, 2.86), mat_idx=1, bevel=0.09, taper_top=(1.12, 0.92))
    _add_box(bm, (0.0, 0.96, 6.08), (0.44, 0.28, 2.55), mat_idx=3, bevel=0.04)

    # Massive waist girdle + aged ceremonial bronze/gold rim buckle + center groin plate
    _add_box(bm, (0.0, 0.0, 4.02), (2.96, 1.68, 0.44), mat_idx=2, bevel=0.05)
    _add_box(bm, (0.0, -0.82, 4.02), (0.72, 0.22, 0.56), mat_idx=4, bevel=0.03)
    _add_box(bm, (0.0, -0.72, 3.30), (0.88, 0.24, 0.96), mat_idx=1, bevel=0.04, taper_top=(1.12, 1.0))

    # High armored gorget ring cradling neck base
    _add_box(bm, (0.0, 0.18, 7.42), (2.78, 1.56, 0.88), mat_idx=1, bevel=0.07, taper_top=(0.94, 0.92))
    _add_box(bm, (0.0, -0.58, 7.22), (1.72, 0.42, 0.56), mat_idx=3, bevel=0.04)

    _apply_wear(bm, rng, amplitude=0.014)
    return _finalize_mesh_object("Torso", bm, (0.0, 0.0, 5.10), part_mats, col)


def build_head(mats: dict[str, Any], col: Any, rng: random.Random) -> Any:
    """Tall narrow mitred gothic monolith spire-helm (reaches Z = 9.60; distinct from VaultWarden bucket helm, zero crown)."""
    bm = bmesh.new()
    part_mats = [mats["Plate"], mats["PlateDark"], mats["EdgeTrim"], mats["Husk"], mats["GoldInlay"]]

    _add_prism(bm, (0.0, -0.06, 7.88), 0.42, 0.36, 0.56, segments=8, mat_idx=3)
    # Narrow tapered inner mitre-helm core
    _add_box(bm, (0.0, -0.06, 8.52), (1.04, 1.18, 1.24), mat_idx=0, bevel=0.07, taper_top=(0.68, 0.72))
    # Tall swept cathedral spire peak reaching exact 9.60 studs
    _add_box(bm, (0.0, -0.02, 9.24), (0.64, 0.88, 0.72), mat_idx=2, bevel=0.05, taper_top=(0.28, 0.42))
    # Twin swept vertical cheek-blades framing the austere vertical obsidian visor groove
    for side in (-1.0, 1.0):
        _add_box(
            bm,
            (side * 0.44, -0.52, 8.56),
            (0.28, 0.36, 1.38),
            mat_idx=2,
            bevel=0.03,
            rot_euler=(0.08, side * -0.10, side * -0.18),
            taper_top=(0.60, 0.80),
        )
    # Deep narrow vertical monolith visor groove (no eyes, distinct tall spire read)
    _add_box(bm, (0.0, -0.66, 8.56), (0.16, 0.16, 1.12), mat_idx=3, bevel=0.015)
    # Subtle bronze/gold center brow seam accent
    _add_box(bm, (0.0, -0.54, 9.10), (0.18, 0.16, 0.36), mat_idx=4, bevel=0.02)

    _apply_wear(bm, rng, amplitude=0.008)
    return _finalize_mesh_object("Head", bm, (0.0, -0.08, 7.75), part_mats, col)


def build_arm(name: str, side: float, mats: dict[str, Any], col: Any, rng: random.Random) -> Any:
    """Tall upward-flared gothic cathedral-buttress shoulder wings & heavy armored arm (distinct vs VaultWarden)."""
    bm = bmesh.new()
    part_mats = [mats["Plate"], mats["PlateDark"], mats["EdgeTrim"], mats["Husk"], mats["GoldInlay"]]
    sx = side * 2.15

    # Anchored base shoulder collar
    _add_box(bm, (sx + side * 0.10, 0.0, 6.86), (1.18, 1.24, 0.76), mat_idx=1, bevel=0.06, taper_top=(0.88, 0.88))
    # Tall angled cathedral-buttress shoulder wing rising to Z = 8.15 (unmistakable elite silhouette from the front!)
    _add_box(
        bm,
        (sx + side * 0.32, 0.0, 7.56),
        (0.58, 1.16, 1.26),
        mat_idx=0,
        bevel=0.05,
        rot_euler=(0.0, side * 0.24, 0.0),
        taper_top=(0.48, 0.78),
    )
    # Inner stepped stone fin anchoring the wing cleanly to the upper collar
    _add_box(
        bm,
        (sx + side * 0.02, 0.0, 7.42),
        (0.42, 0.92, 0.88),
        mat_idx=2,
        bevel=0.04,
        rot_euler=(0.0, side * 0.14, 0.0),
        taper_top=(0.56, 0.82),
    )
    # Outer vertical gold ridge strip along wing edge for dramatic distant readability
    _add_box(
        bm,
        (sx + side * 0.56, 0.0, 7.46),
        (0.18, 0.34, 1.04),
        mat_idx=4,
        bevel=0.02,
        rot_euler=(0.0, side * 0.24, 0.0),
        taper_top=(0.55, 0.72),
    )

    # Upper arm husk + rerebrace
    _add_prism(bm, (sx, 0.0, 5.52), 0.44, 0.48, 1.88, segments=8, mat_idx=3)
    _add_box(bm, (sx + side * 0.06, 0.0, 5.42), (0.94, 0.96, 1.38), mat_idx=1, bevel=0.06)

    # Heavy elbow couter + flared vambrace + armored gauntlet
    _add_box(bm, (sx + side * 0.10, 0.10, 4.48), (1.04, 1.06, 0.58), mat_idx=2, bevel=0.05)
    _add_box(bm, (sx + side * 0.05, -0.02, 3.42), (0.98, 1.02, 1.62), mat_idx=0, bevel=0.07, taper_top=(1.08, 1.06))
    _add_box(bm, (sx + side * 0.02, -0.06, 2.42), (0.84, 0.88, 0.56), mat_idx=1, bevel=0.05)

    _apply_wear(bm, rng, amplitude=0.010)
    return _finalize_mesh_object(name, bm, (sx, 0.0, 6.95), part_mats, col)


def build_leg(
    name: str,
    side: float,
    mats: dict[str, Any],
    col: Any,
    rng: random.Random,
    *,
    split_shins: bool = False,
) -> list[Any]:
    """Monumental planted sentinel leg (single rigid part by default, or Thigh + Shin when --split-shins)."""
    part_mats = [mats["Plate"], mats["PlateDark"], mats["EdgeTrim"], mats["Husk"]]
    lx = side * 1.02
    prefix = "Left" if side < 0 else "Right"

    if not split_shins:
        bm = bmesh.new()
        _add_prism(bm, (lx, 0.0, 2.92), 0.52, 0.58, 1.68, segments=8, mat_idx=3)
        _add_box(bm, (lx, -0.04, 2.96), (1.22, 1.24, 1.56), mat_idx=1, bevel=0.07, taper_top=(1.08, 1.04))
        _add_box(bm, (lx, -0.22, 1.98), (1.18, 1.24, 0.64), mat_idx=2, bevel=0.06)
        _add_box(bm, (lx, -0.02, 1.12), (1.24, 1.26, 1.38), mat_idx=0, bevel=0.07, taper_top=(0.88, 0.90))
        _add_box(bm, (lx, -0.10, 0.28), (1.32, 1.48, 0.56), mat_idx=1, bevel=0.05, taper_top=(0.88, 0.88))
        _add_box(bm, (lx, -0.62, 0.20), (1.12, 0.44, 0.40), mat_idx=2, bevel=0.04)
        _apply_wear(bm, rng, amplitude=0.008)
        min_z = min(v.co.z for v in bm.verts)
        if abs(min_z) > 1e-4:
            for v in bm.verts:
                v.co.z -= min_z
        return [_finalize_mesh_object(name, bm, (lx, 0.0, 3.60), part_mats, col)]

    # Optional split thigh + shin for articulated 1.50 s phase kneel
    bm_up = bmesh.new()
    _add_prism(bm_up, (lx, 0.0, 2.92), 0.52, 0.58, 1.68, segments=8, mat_idx=3)
    _add_box(bm_up, (lx, -0.04, 2.96), (1.22, 1.24, 1.56), mat_idx=1, bevel=0.07, taper_top=(1.08, 1.04))
    _add_box(bm_up, (lx, -0.22, 1.98), (1.18, 1.24, 0.64), mat_idx=2, bevel=0.06)
    _apply_wear(bm_up, rng, amplitude=0.008)
    thigh_obj = _finalize_mesh_object(name, bm_up, (lx, 0.0, 3.60), part_mats, col)

    bm_lo = bmesh.new()
    _add_box(bm_lo, (lx, -0.02, 1.12), (1.24, 1.26, 1.48), mat_idx=0, bevel=0.07, taper_top=(0.88, 0.90))
    _add_box(bm_lo, (lx, -0.10, 0.28), (1.32, 1.48, 0.56), mat_idx=1, bevel=0.05, taper_top=(0.88, 0.88))
    _add_box(bm_lo, (lx, -0.62, 0.20), (1.12, 0.44, 0.40), mat_idx=2, bevel=0.04)
    _apply_wear(bm_lo, rng, amplitude=0.008)
    min_z = min(v.co.z for v in bm_lo.verts)
    if abs(min_z) > 1e-4:
        for v in bm_lo.verts:
            v.co.z -= min_z
    shin_obj = _finalize_mesh_object(f"{prefix}Shin", bm_lo, (lx, 0.0, 1.85), part_mats, col)
    return [thigh_obj, shin_obj]


def build_chest_slit(mats: dict[str, Any], col: Any) -> Any:
    """Tall unobstructed vertical cold Neon chest slit (#A7B4C2, strictly untextured)."""
    bm = bmesh.new()
    _add_box(bm, (0.0, -0.96, 5.75), (0.18, 0.12, 1.56), mat_idx=0, bevel=0.02)
    return _finalize_mesh_object("Chest", bm, (0.0, -0.96, 5.75), [mats["Chest"]], col)


def build_sentinel_bar(
    mats: dict[str, Any],
    col: Any,
    rng: random.Random,
    *,
    side: float = -1.0,
    pivot: tuple[float, float, float] | None = None,
) -> tuple[Any, Any]:
    """Tall two-pronged gothic tuning-fork / halberd-bar blade + pure-white front-visible WeaponGlow channel."""
    bm = bmesh.new()
    part_mats = [mats["PlateDark"], mats["Plate"], mats["EdgeTrim"], mats["GoldInlay"]]
    wx = side * 2.72

    # Long octagonal ceremonial iron shaft (Z = 2.00..7.60)
    _add_prism(bm, (wx, -0.06, 4.80), 0.15, 0.15, 5.60, segments=8, mat_idx=0)
    # Tall sculpted upper finial counterweight reaching Z = 7.82
    _add_box(bm, (wx, -0.06, 7.62), (0.42, 0.42, 0.40), mat_idx=2, bevel=0.04, taper_top=(0.60, 0.60))
    _add_box(bm, (wx, -0.06, 7.18), (0.38, 0.38, 0.18), mat_idx=3, bevel=0.02)
    # Grip guard collars bracketing gauntlet hold
    _add_box(bm, (wx, -0.06, 2.95), (0.44, 0.44, 0.22), mat_idx=2, bevel=0.025)
    # Wide forged crossbar yoke splitting into twin ceremonial prongs (distinct from VaultWarden's cube maul!)
    _add_box(bm, (wx, -0.06, 2.16), (0.96, 0.54, 0.28), mat_idx=2, bevel=0.03)
    # Twin parallel tapered gothic iron prongs descending to Z = 0.12
    for offset in (-0.34, 0.34):
        _add_box(
            bm,
            (wx + offset, -0.06, 1.12),
            (0.24, 0.46, 2.00),
            mat_idx=1,
            bevel=0.035,
            taper_top=(1.08, 1.05),
        )
        # Bevelled front (-Y) edge flange on each prong
        _add_box(bm, (wx + offset, -0.32, 1.12), (0.14, 0.12, 1.88), mat_idx=2, bevel=0.015)

    _apply_wear(bm, rng, amplitude=0.008)
    piv = pivot if pivot is not None else (side * 2.15, 0.0, 6.95)
    bar_obj = _finalize_mesh_object("SentinelBar", bm, piv, part_mats, col)

    # Separate untextured pure-white WeaponGlow energy core seated BETWEEN the twin prongs + front crossbar strip
    # (dark in Studio at rest; glows gold clearly from the front on active tells).
    bm_glow = bmesh.new()
    _add_box(bm_glow, (wx, -0.06, 1.24), (0.28, 0.24, 1.54), mat_idx=0, bevel=0.02)
    _add_box(bm_glow, (wx, -0.36, 2.16), (0.88, 0.12, 0.16), mat_idx=0, bevel=0.015)
    glow_obj = _finalize_mesh_object("WeaponGlow", bm_glow, piv, [mats["WeaponGlow"]], col)

    return bar_obj, glow_obj


def unwrap_shared_atlas(textured_objs: Sequence[Any]) -> None:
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
    kwargs = {
        "filepath": str(filepath),
        "use_selection": True,
        "axis_forward": "-Z",
        "axis_up": "Y",
        "apply_unit_scale": True,
        "bake_space_transform": True,
    }
    bpy.ops.export_scene.fbx(**{k: v for k, v in kwargs.items() if k in rna_props})


def bake_pbr_textures(textured_objs: Sequence[Any], out_dir: Path, size: int = 1024) -> dict[str, str]:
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
    unique_mats = []
    for obj in textured_objs:
        for mat in obj.data.materials:
            if mat and mat.use_nodes and mat not in unique_mats:
                unique_mats.append(mat)

    baked_paths: dict[str, str] = {}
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


def render_previews(out_dir: Path) -> dict[str, str]:
    render_dir = out_dir / "renders"
    render_dir.mkdir(parents=True, exist_ok=True)
    render_col = ensure_collection("RenderRig")

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 28
    scene.render.resolution_x = 960
    scene.render.resolution_y = 960
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("SentinelRenderWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = hex_to_linear_rgba("#1E1D28")
        bg.inputs["Strength"].default_value = 0.65
    scene.world = world

    target = Vector((0.0, 0.0, 4.8))
    for lname, loc, energy, size, lhex in (
        ("KeyLight", (8.0, -10.5, 12.0), 620.0, 6.0, "#EAEFF8"),
        ("RimLight", (-7.5, 8.5, 10.0), 460.0, 5.5, "#B6C8E8"),
        ("FillLight", (-7.0, -7.0, 5.5), 180.0, 7.0, "#7C7498"),
    ):
        ldata = bpy.data.lights.new(name=lname, type="AREA")
        ldata.energy = energy
        ldata.color = hex_to_linear_rgba(lhex)[:3]
        ldata.size = size
        lobj = bpy.data.objects.new(lname, ldata)
        lobj.location = loc
        lobj.rotation_euler = (target - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        render_col.objects.link(lobj)

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    render_col.objects.link(cam_obj)
    scene.camera = cam_obj

    outputs: dict[str, str] = {}
    for view_name, loc in (
        ("front", (0.0, -17.5, 5.2)),
        ("side", (-17.5, 0.0, 5.2)),
        ("back", (0.0, 17.5, 5.2)),
        ("three_quarter", (-12.0, -13.0, 6.2)),
    ):
        cam_obj.location = loc
        cam_obj.rotation_euler = (target - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        path = render_dir / f"{ASSET_ID}_{view_name}.png"
        scene.render.filepath = str(path)
        bpy.ops.render.render(write_still=True)
        outputs[view_name] = str(path.relative_to(out_dir))
    return outputs


def measure_object(obj: Any, parent_limb: str) -> dict[str, Any]:
    mesh = obj.data
    mesh.calc_loop_triangles()
    world_pts = [obj.matrix_world @ v.co for v in mesh.vertices]
    mn = [min(p[i] for p in world_pts) for i in range(3)]
    mx = [max(p[i] for p in world_pts) for i in range(3)]
    box = bbox_summary(mn, mx)
    pivot = [round(float(c), 4) for c in obj.location]
    return {
        "parentLimb": parent_limb,
        "triangles": len(mesh.loop_triangles),
        "vertices": len(mesh.vertices),
        "materials": [m.name for m in mesh.materials if m is not None],
        "pivotBlender": pivot,
        "pivotRoblox": blender_to_roblox_vec(pivot),
        "weldOffsetRoblox": compute_weld_offset_roblox(box["centerBlender"], pivot),
        "bounds": box,
    }


def generate_in_blender(args: argparse.Namespace) -> dict[str, Any]:
    _require_blender()
    rng = random.Random(args.seed)
    out_dir = Path(args.out_dir).resolve()
    exports_dir = out_dir / "exports"
    exports_dir.mkdir(parents=True, exist_ok=True)

    clear_scene()
    col = ensure_collection("HollowSentinel_Visual")
    mats = build_materials()
    bar_spec, _ = make_weapon_specs(args.handedness)
    w_side = 1.0 if bar_spec.parent_limb == "RightArm" else -1.0

    torso = build_torso(mats, col, rng)
    head = build_head(mats, col, rng)
    left_arm = build_arm("LeftArm", -1.0, mats, col, rng)
    right_arm = build_arm("RightArm", 1.0, mats, col, rng)
    left_legs = build_leg("LeftLeg", -1.0, mats, col, rng, split_shins=args.split_shins)
    right_legs = build_leg("RightLeg", 1.0, mats, col, rng, split_shins=args.split_shins)
    chest = build_chest_slit(mats, col)
    bar_obj, glow_obj = build_sentinel_bar(mats, col, rng, side=w_side, pivot=bar_spec.pivot)

    all_objs = [torso, head, left_arm, right_arm, *left_legs, *right_legs, chest, bar_obj, glow_obj]
    parent_map = {name: name for name in REQUIRED_ENEMY_PARTS}
    parent_map["SentinelBar"] = bar_spec.parent_limb
    parent_map["WeaponGlow"] = bar_spec.parent_limb
    if args.split_shins:
        parent_map["LeftShin"] = "LeftLeg"
        parent_map["RightShin"] = "RightLeg"

    untextured = {"Chest", "WeaponGlow"}
    textured_objs = [o for o in all_objs if o.name not in untextured]
    unwrap_shared_atlas(textured_objs)

    baked_textures: dict[str, str] = {}
    if args.bake_textures:
        baked_textures = bake_pbr_textures(textured_objs, out_dir, size=args.texture_size)

    blend_path = exports_dir / f"{ASSET_ID}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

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
        renders = render_previews(out_dir)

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
        "kneelMode": "split_shins_11_parts" if args.split_shins else "standard_hip_crouch_9_parts",
        "blenderVersion": ".".join(str(v) for v in bpy.app.version),
        "seed": args.seed,
        "partCount": len(all_objs),
        "measuredTriangles": total_tris,
        "sentinelBudget": SENTINEL_TRIANGLE_BUDGET,
        "withinSentinelBudget": total_tris <= SENTINEL_TRIANGLE_BUDGET,
        "feetMinZ": round(all_min[2], 4),
        "overallBounds": bbox_summary(all_min, all_max),
        "untexturedRecolorableParts": ["Chest", "WeaponGlow"],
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
    print(f"[HollowSentinel] Generated {total_tris} tris across {len(all_objs)} parts -> {manifest_path}")
    return manifest


def parse_args(argv: Sequence[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="ASCEND ART-04 HollowSentinel Blender 4.x/5.x generator")
    parser.add_argument("--out-dir", default="assets/blender/gemini/hollow_sentinel_v1")
    parser.add_argument("--seed", type=int, default=2026)
    parser.add_argument("--texture-size", type=int, default=1024)
    parser.add_argument("--handedness", choices=("game-accurate", "blender-raw"), default="game-accurate")
    parser.add_argument("--split-shins", action="store_true", help="Export separate knee-pivoted LeftShin/RightShin")
    parser.add_argument("--bake-textures", action="store_true")
    parser.add_argument("--render", action="store_true")
    parser.add_argument("--export-fbx", action="store_true")
    parser.add_argument("--print-blockout-json", action="store_true")
    return parser.parse_args(list(argv))


def main(argv: Sequence[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    if args.print_blockout_json:
        print(
            json.dumps(
                build_offline_blockout_spec(handedness=args.handedness, split_shins=args.split_shins),
                indent=2,
            )
        )
        return 0
    generate_in_blender(args)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
