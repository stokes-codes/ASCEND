"""ART-07 Batch 1 — Procedural Blender 4.x/5.x generator for 3 distinct Forgotten Depths enemies.

Enemies:
  1. CinderHound    (Mobile Skirmisher, F6-F12)   -- low quadruped iron-ribbed ash hound (3.4H x 5.4L)
  2. BrazierAcolyte (Support, F8-F16)             -- tall stooped twin-brazier yoke bearer (6.8H x 4.6W)
  3. IroncladFlayer (Floor 10 Elite, F10/F18)     -- wide horned twin-flail executioner (8.2H x 5.2W)

Self-contained: zero third-party packages, zero use_auto_smooth, zero recalc_face_normals.
Includes pure-Python deterministic 256x256 PBR PNG synthesis packed directly into .blend/.glb.
Tell/chest glow MeshParts remain strictly untextured for clean Roblox runtime Part.Color tinting.

Offline check (plain Python 3, no Blender needed):
    python3 assets/blender/gemini/art07_batch1_enemies.py --enemy all --print-blockout-json

Headless Blender 5.3.1 example:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/art07_batch1_enemies.py -- \
      --enemy all --out-dir /tmp/ascend-test/art07_batch1 --seed 2026
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import math
from pathlib import Path
import struct
import sys
from typing import Any, Sequence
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


TELL_GOLD_HEX = "#F5C542"
DEFAULT_ENEMIES = ("cinder_hound", "brazier_acolyte", "ironclad_flayer")


@dataclass(frozen=True)
class PartSpec:
    name: str
    parent_limb: str
    pivot_blender: tuple[float, float, float]
    bbox_min: tuple[float, float, float]
    bbox_max: tuple[float, float, float]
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
    height_studs: float
    footprint_studs: str
    triangle_budget: int
    texture_budget: int
    palette: dict[str, str]
    parts: tuple[PartSpec, ...]
    animation_poses: dict[str, str]


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    """Convert Blender (X, Y, Z) -> Roblox (X, Z, -Y)."""
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def compute_weld_offset_roblox(mn: Sequence[float], mx: Sequence[float], pivot: Sequence[float]) -> list[float]:
    cx = (mn[0] + mx[0]) * 0.5
    cy = (mn[1] + mx[1]) * 0.5
    cz = (mn[2] + mx[2]) * 0.5
    return blender_to_roblox_vec((cx - pivot[0], cy - pivot[1], cz - pivot[2]))


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def rgb_distance(a: str, b: str) -> float:
    ra, rb = hex_to_rgb(a), hex_to_rgb(b)
    return round(math.sqrt(sum((x - y) ** 2 for x, y in zip(ra, rb))), 2)


ENEMY_SPECS: dict[str, EnemySpec] = {
    "cinder_hound": EnemySpec(
        enemy_id="cinder_hound",
        display_name="CinderHound",
        role="Mobile skirmisher (quadruped)",
        is_elite=False,
        floors_proposed="6-12",
        height_studs=3.40,
        footprint_studs="1.90W x 5.40L",
        triangle_budget=3500,
        texture_budget=4,
        palette={
            "hide": "#2A2528",
            "iron": "#474146",
            "ash_trim": "#6B6163",
            "chest_ember": "#B8491C",
            "jaw_rest": "#363034",
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 1.85), (-0.82, -1.55, 1.15), (0.82, 1.65, 2.75), 760, True, pivot_note="spine-rib center, arched iron ribcage + dorsal fin"),
            PartSpec("Head", "Head", (0.0, -1.45, 2.15), (-0.52, -2.72, 1.48), (0.52, -1.25, 2.78), 440, True, pivot_note="neck hinge inside collar, barred cinder-jaw muzzle"),
            PartSpec("FrontLeftLeg", "FrontLeftLeg", (-0.64, -1.05, 1.60), (-0.95, -1.42, 0.00), (-0.34, -0.68, 1.72), 260, True, pivot_note="front-left shoulder"),
            PartSpec("FrontRightLeg", "FrontRightLeg", (0.64, -1.05, 1.60), (0.34, -1.42, 0.00), (0.95, -0.68, 1.72), 260, True, pivot_note="front-right shoulder"),
            PartSpec("BackLeftLeg", "BackLeftLeg", (-0.62, 1.05, 1.55), (-0.94, 0.65, 0.00), (-0.30, 1.45, 1.68), 260, True, pivot_note="rear-left haunch"),
            PartSpec("BackRightLeg", "BackRightLeg", (0.62, 1.05, 1.55), (0.30, 0.65, 0.00), (0.94, 1.45, 1.68), 260, True, pivot_note="rear-right haunch"),
            PartSpec("TailSpine", "Torso", (0.0, 1.55, 2.05), (-0.22, 1.45, 1.72), (0.22, 2.68, 3.40), 220, True, pivot_note="high-whip counterweight tail"),
            PartSpec("Chest", "Chest", (0.0, -0.82, 1.58), (-0.24, -1.02, 1.38), (0.24, -0.62, 1.78), 64, False, True, "ChestEmber", "#B8491C", "recessed iron chest-grate ember core"),
            PartSpec("JawGlow", "Head", (0.0, -1.45, 2.15), (-0.26, -2.62, 1.76), (0.26, -2.02, 2.02), 56, False, False, "JawGlow", "#FFFFFF", "untextured runtime tell slot inside muzzle"),
        ),
        animation_poses={
            "idle": "low prowling crouch, head sweeps +/-18 deg, tail gently arched",
            "move": "bounding low gallop, spine flexes 14 deg, tail trails flat",
            "attack": "coiled haunch drop -> jaw-first lane pounce -> skid brace",
            "recovery": "front claws splayed wide, ribcage heaving 0.12 studs",
            "stagger": "rears back onto haunches, jaw drops open",
            "defeat": "curls sideways, ember dims to slate, fades to ash",
        },
    ),
    "brazier_acolyte": EnemySpec(
        enemy_id="brazier_acolyte",
        display_name="BrazierAcolyte",
        role="Support (twin-brazier yoke bearer)",
        is_elite=False,
        floors_proposed="8-16",
        height_studs=6.80,
        footprint_studs="4.60W yoke x 1.70D",
        triangle_budget=3500,
        texture_budget=4,
        palette={
            "robe": "#2E2735",
            "iron": "#47414C",
            "trim": "#7D7370",
            "chest_violet": "#8F62C8",
            "brazier_rest": "#3A3442",
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.40), (-0.98, -0.58, 1.55), (0.98, 0.68, 5.45), 820, True, pivot_note="stooped mantle torso with open chest cleft"),
            PartSpec("Head", "Head", (0.0, -0.18, 5.30), (-0.54, -0.68, 5.15), (0.54, 0.48, 6.80), 420, True, pivot_note="hooded barred lantern-cage cowl"),
            PartSpec("LeftArm", "LeftArm", (-1.05, -0.04, 4.78), (-1.45, -0.36, 2.75), (-0.75, 0.30, 5.05), 240, True, pivot_note="left chain-grip arm"),
            PartSpec("RightArm", "RightArm", (1.05, -0.04, 4.78), (0.75, -0.36, 2.75), (1.45, 0.30, 5.05), 240, True, pivot_note="right chain-grip arm"),
            PartSpec("LeftLeg", "LeftLeg", (-0.40, 0.0, 2.15), (-0.68, -0.38, 0.00), (-0.12, 0.36, 2.30), 220, True, pivot_note="left boot under pleated skirt"),
            PartSpec("RightLeg", "RightLeg", (0.40, 0.0, 2.15), (0.12, -0.38, 0.00), (0.68, 0.36, 2.30), 220, True, pivot_note="right boot under pleated skirt"),
            PartSpec("YokeFrame", "Torso", (0.0, 0.05, 5.20), (-2.30, -0.26, 4.92), (2.30, 0.44, 6.18), 340, True, pivot_note="wide arched horizontal shoulder yoke spanning twin braziers"),
            PartSpec("LeftBrazier", "Torso", (-2.02, 0.05, 5.25), (-2.36, -0.30, 3.15), (-1.68, 0.40, 5.28), 260, True, pivot_note="left suspended iron cage brazier on rigid chain rod"),
            PartSpec("RightBrazier", "Torso", (2.02, 0.05, 5.25), (1.68, -0.30, 3.15), (2.36, 0.40, 5.28), 260, True, pivot_note="right suspended iron cage brazier on rigid chain rod"),
            PartSpec("Chest", "Chest", (0.0, -0.52, 4.02), (-0.16, -0.62, 3.74), (0.16, -0.40, 4.30), 56, False, True, "ChestViolet", "#8F62C8", "untextured violet chest crystal"),
            PartSpec("BrazierGlow", "Torso", (0.0, 0.05, 5.25), (-2.20, -0.15, 3.55), (2.20, 0.25, 4.05), 88, False, False, "BrazierGlow", "#FFFFFF", "untextured dual-brazier core tell slot"),
        ),
        animation_poses={
            "idle": "stooped 8 deg under yoke, twin braziers sway gently +/-6 deg",
            "move": "slow solemn cadence, minimal shoulder twist",
            "attack": "kneels slightly, lifts yoke high while flaring dual BrazierGlow gold",
            "recovery": "arms slack, braziers drift inward",
            "stagger": "yoke pitches sharply 22 deg left, breaks active tether immediately",
            "defeat": "braziers kiss stone, glow extinguishes, robe fades upward to ash",
        },
    ),
    "ironclad_flayer": EnemySpec(
        enemy_id="ironclad_flayer",
        display_name="IroncladFlayer",
        role="Floor 10 elite / twin-flail heavy sweeper",
        is_elite=True,
        floors_proposed="10 (special), 18",
        height_studs=8.20,
        footprint_studs="5.20W x 2.60D",
        triangle_budget=4500,
        texture_budget=4,
        palette={
            "husk": "#262126",
            "armor": "#4C4549",
            "armor_dark": "#332E33",
            "trim": "#7E736E",
            "chest_ember": "#B8491C",
            "flail_rest": "#383236",
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 4.10), (-1.68, -0.96, 2.25), (1.68, 1.02, 6.45), 980, True, pivot_note="broad riveted kiln-grate torso"),
            PartSpec("Head", "Head", (0.0, -0.14, 6.35), (-0.78, -0.82, 6.18), (0.78, 0.68, 8.20), 460, True, pivot_note="horned executioner iron helm"),
            PartSpec("LeftArm", "LeftArm", (-1.92, 0.0, 5.75), (-2.60, -0.66, 3.05), (-1.38, 0.64, 6.72), 460, True, pivot_note="asymmetric horned left pauldron + arm"),
            PartSpec("RightArm", "RightArm", (1.92, 0.0, 5.75), (1.38, -0.66, 3.05), (2.60, 0.64, 6.48), 440, True, pivot_note="broad spiked right pauldron + arm"),
            PartSpec("LeftLeg", "LeftLeg", (-0.82, 0.0, 2.90), (-1.36, -0.58, 0.00), (-0.28, 0.56, 3.10), 340, True, pivot_note="heavy plated left leg"),
            PartSpec("RightLeg", "RightLeg", (0.82, 0.0, 2.90), (0.28, -0.58, 0.00), (1.36, 0.56, 3.10), 340, True, pivot_note="heavy plated right leg"),
            PartSpec("LeftFlail", "LeftArm", (-1.92, 0.0, 5.75), (-2.55, -0.62, 0.85), (-1.45, 0.52, 3.35), 340, True, pivot_note="chained left morningstar flail"),
            PartSpec("RightFlail", "RightArm", (1.92, 0.0, 5.75), (1.45, -0.62, 0.85), (2.55, 0.52, 3.35), 340, True, pivot_note="chained right morningstar flail"),
            PartSpec("Chest", "Chest", (0.0, -0.82, 4.78), (-0.34, -0.96, 4.30), (0.34, -0.68, 5.26), 64, False, True, "ChestEmber", "#B8491C", "kiln-grate inner ember core"),
            PartSpec("FlailGlow", "Torso", (0.0, 0.0, 4.10), (-2.42, -0.44, 0.92), (2.42, 0.44, 1.88), 112, False, False, "FlailGlow", "#FFFFFF", "untextured dual flail-head tell slot"),
        ),
        animation_poses={
            "idle": "wide menacing stance, twin flails hanging taut slightly behind knees",
            "move": "heavy alternating stomp, horned pauldrons roll slightly",
            "attack": "arms flare T-wide or cross back -> sweeping twin arc / whirlwind",
            "recovery": "torso bent 18 deg forward, both flails grounded motionless (punish)",
            "stagger": "drops onto wide knee brace, head snaps backward",
            "defeat": "flails drop flat first, grate ember cools to iron, fades to ash",
        },
    ),
}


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
    """Generate 4 deterministic 256x256 RGB PNGs (primary albedo/rough, trim albedo/rough)."""
    spec = ENEMY_SPECS[enemy_id]
    vals = list(spec.palette.values())
    c_main = hex_to_rgb(vals[0])
    c_trim = hex_to_rgb(vals[1])
    seed_off = seed + sum(ord(ch) for ch in enemy_id) * 17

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
            rg0 = _clamp_u8(178 + 52 * (1.0 - n1) + 18 * seam)
            ma.extend((r0, g0, b0))
            mr.extend((rg0, rg0, rg0))

            rivet = 1.0 if (((x % 32) - 16) ** 2 + ((y % 32) - 16) ** 2) < 9 else 0.0
            tshade = 0.80 + 0.42 * n2 + 0.12 * rivet - 0.14 * seam
            r1 = _clamp_u8(c_trim[0] * tshade + rivet * 18)
            g1 = _clamp_u8(c_trim[1] * tshade + rivet * 15)
            b1 = _clamp_u8(c_trim[2] * tshade + rivet * 14)
            rg1 = _clamp_u8(142 + 64 * (1.0 - n2) - 24 * rivet)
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
    feet_min_z = min(p.bbox_min[2] for p in spec.parts)
    total_tris = sum(p.planned_tris for p in spec.parts)
    parts_out: dict[str, Any] = {}
    weld_out: dict[str, list[float]] = {}
    for p in spec.parts:
        weld_r = compute_weld_offset_roblox(p.bbox_min, p.bbox_max, p.pivot_blender)
        weld_out[p.name] = weld_r
        parts_out[p.name] = {
            "parentLimb": p.parent_limb,
            "pivotBlender": list(p.pivot_blender),
            "pivotRoblox": blender_to_roblox_vec(p.pivot_blender),
            "bboxMinBlender": list(p.bbox_min),
            "bboxMaxBlender": list(p.bbox_max),
            "plannedWeldOffsetRoblox": weld_r,
            "targetTriangles": p.planned_tris,
            "textured": p.textured,
            "emissive": p.emissive,
            "glowSlot": p.glow_slot,
            "restingColorHex": p.resting_color_hex,
            "pivotNote": p.pivot_note,
        }
    return {
        "assetId": spec.enemy_id,
        "displayName": spec.display_name,
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "role": spec.role,
        "isElite": spec.is_elite,
        "floorsProposed": spec.floors_proposed,
        "facingBlender": "-Y",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "heightStuds": spec.height_studs,
        "footprintStuds": spec.footprint_studs,
        "feetMinZ": round(feet_min_z, 4),
        "plannedTriangles": total_tris,
        "triangleBudget": spec.triangle_budget,
        "textureBudget": spec.texture_budget,
        "palette": spec.palette,
        "parts": parts_out,
        "weldOffsetsRoblox": weld_out,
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


def _build_cinder_hound(mats: dict[str, Any], col: Any) -> list[Any]:
    objs: list[Any] = []
    pbr = (mats["main"], mats["trim"])
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 1.92), (1.28, 2.75, 1.02), mat_idx=0)
    for ry in (-0.95, -0.45, 0.05, 0.55, 1.00):
        _add_box(bm, (0.0, ry, 1.98), (1.58, 0.22, 1.18), mat_idx=1)
    for sy in (-1.05, -0.35, 0.35, 1.05):
        _add_box(bm, (0.0, sy, 2.58), (0.24, 0.36, 0.42), (0.35, 0.0, 0.0), mat_idx=1)
    objs.append(_finalize_obj("Torso", bm, pbr, col, bevel=True))

    bm = bmesh.new()
    _add_box(bm, (0.0, -1.62, 2.22), (0.94, 0.96, 0.86), mat_idx=0)
    _add_box(bm, (0.0, -2.26, 2.02), (0.68, 0.88, 0.48), mat_idx=1)
    _add_box(bm, (0.0, -2.22, 1.66), (0.62, 0.82, 0.26), (0.14, 0.0, 0.0), mat_idx=0)
    for sx in (-0.34, 0.34):
        _add_box(bm, (sx, -1.52, 2.66), (0.20, 0.42, 0.34), (-0.42, 0.0, 0.0), mat_idx=1)
    objs.append(_finalize_obj("Head", bm, pbr, col, bevel=True))

    for name, sx, sy, top_z in (
        ("FrontLeftLeg", -0.64, -1.05, 1.65),
        ("FrontRightLeg", 0.64, -1.05, 1.65),
        ("BackLeftLeg", -0.62, 1.05, 1.60),
        ("BackRightLeg", 0.62, 1.05, 1.60),
    ):
        bm = bmesh.new()
        _add_box(bm, (sx, sy, top_z * 0.66), (0.44, 0.56, top_z * 0.68), mat_idx=0)
        _add_box(bm, (sx, sy - 0.05, top_z * 0.28), (0.34, 0.42, top_z * 0.56), mat_idx=1)
        _add_box(bm, (sx, sy - 0.14, 0.14), (0.46, 0.64, 0.28), mat_idx=1)
        objs.append(_finalize_obj(name, bm, pbr, col, bevel=True))

    bm = bmesh.new()
    _add_box(bm, (0.0, 1.72, 2.15), (0.30, 0.72, 0.30), (0.55, 0.0, 0.0), mat_idx=0)
    _add_box(bm, (0.0, 2.22, 2.75), (0.22, 0.92, 0.24), (0.85, 0.0, 0.0), mat_idx=1)
    _add_box(bm, (0.0, 2.52, 3.24), (0.36, 0.26, 0.34), (0.35, 0.0, 0.0), mat_idx=1)
    objs.append(_finalize_obj("TailSpine", bm, pbr, col, bevel=True))

    bm = bmesh.new()
    _add_box(bm, (0.0, -0.82, 1.58), (0.46, 0.38, 0.36), mat_idx=0)
    objs.append(_finalize_obj("Chest", bm, (mats["chest"],), col))

    bm = bmesh.new()
    _add_box(bm, (0.0, -2.32, 1.88), (0.48, 0.58, 0.20), mat_idx=0)
    objs.append(_finalize_obj("JawGlow", bm, (mats["glow"],), col))
    return objs


def _build_brazier_acolyte(mats: dict[str, Any], col: Any) -> list[Any]:
    objs: list[Any] = []
    pbr = (mats["main"], mats["trim"])
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.06, 3.45), (1.55, 0.98, 2.75), mat_idx=0)
    _add_box(bm, (0.0, -0.02, 2.25), (1.76, 1.08, 1.38), mat_idx=0)
    _add_box(bm, (0.0, 0.02, 4.92), (1.92, 1.02, 0.72), mat_idx=1)
    for sx in (-0.52, 0.52):
        _add_box(bm, (sx, -0.44, 4.02), (0.44, 0.24, 1.30), mat_idx=1)
    objs.append(_finalize_obj("Torso", bm, pbr, col, bevel=True))

    bm = bmesh.new()
    _add_box(bm, (0.0, -0.10, 5.95), (0.98, 1.06, 1.48), mat_idx=0)
    _add_box(bm, (0.0, -0.58, 5.88), (0.58, 0.22, 0.86), mat_idx=1)
    _add_box(bm, (0.0, -0.12, 6.68), (0.76, 0.82, 0.26), mat_idx=1)
    objs.append(_finalize_obj("Head", bm, pbr, col, bevel=True))

    for name, sx in (("LeftArm", -1.08), ("RightArm", 1.08)):
        bm = bmesh.new()
        _add_box(bm, (sx, -0.04, 4.18), (0.56, 0.58, 1.56), mat_idx=0)
        _add_box(bm, (sx * 1.08, -0.06, 3.16), (0.46, 0.48, 0.84), mat_idx=1)
        objs.append(_finalize_obj(name, bm, pbr, col, bevel=True))

    for name, sx in (("LeftLeg", -0.40), ("RightLeg", 0.40)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, 1.25), (0.52, 0.62, 1.98), mat_idx=0)
        _add_box(bm, (sx, -0.04, 0.16), (0.54, 0.72, 0.32), mat_idx=1)
        objs.append(_finalize_obj(name, bm, pbr, col, bevel=True))

    bm = bmesh.new()
    _add_box(bm, (0.0, 0.05, 5.26), (4.58, 0.42, 0.38), mat_idx=1)
    for sx in (-1.25, 1.25):
        _add_box(bm, (sx, 0.05, 5.72), (0.28, 0.36, 0.92), (0.0, sx * -0.25, 0.0), mat_idx=1)
    _add_box(bm, (0.0, 0.05, 6.08), (2.40, 0.24, 0.24), mat_idx=1)
    objs.append(_finalize_obj("YokeFrame", bm, pbr, col, bevel=True))

    for name, sx in (("LeftBrazier", -2.02), ("RightBrazier", 2.02)):
        bm = bmesh.new()
        _add_cyl(bm, (sx, 0.05, 4.55), 0.07, 1.48, segs=6, mat_idx=1)
        _add_cyl(bm, (sx, 0.05, 3.48), 0.34, 0.66, segs=8, mat_idx=1)
        _add_cyl(bm, (sx, 0.05, 3.92), 0.24, 0.28, segs=8, mat_idx=0)
        objs.append(_finalize_obj(name, bm, pbr, col, bevel=True))

    bm = bmesh.new()
    _add_box(bm, (0.0, -0.50, 4.02), (0.28, 0.22, 0.54), mat_idx=0)
    objs.append(_finalize_obj("Chest", bm, (mats["chest"],), col))

    bm = bmesh.new()
    for sx in (-2.02, 2.02):
        _add_cyl(bm, (sx, 0.05, 3.74), 0.22, 0.42, segs=8, mat_idx=0)
    objs.append(_finalize_obj("BrazierGlow", bm, (mats["glow"],), col))
    return objs


def _build_ironclad_flayer(mats: dict[str, Any], col: Any) -> list[Any]:
    objs: list[Any] = []
    pbr = (mats["main"], mats["trim"])
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.06, 4.45), (3.15, 1.72, 3.45), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 2.65), (2.52, 1.46, 0.92), mat_idx=1)
    for bar_x in (-0.75, -0.38, 0.38, 0.75):
        _add_box(bm, (bar_x, -0.82, 4.78), (0.18, 0.24, 1.24), mat_idx=1)
    _add_box(bm, (0.0, -0.78, 5.45), (2.40, 0.34, 0.42), mat_idx=1)
    objs.append(_finalize_obj("Torso", bm, pbr, col, bevel=True))

    bm = bmesh.new()
    _add_box(bm, (0.0, -0.10, 6.80), (1.28, 1.28, 1.48), mat_idx=0)
    for sx in (-0.62, 0.62):
        _add_box(bm, (sx, -0.12, 7.57), (0.28, 0.36, 0.76), (0.0, sx * -0.45, 0.0), mat_idx=1)
    objs.append(_finalize_obj("Head", bm, pbr, col, bevel=True))

    for name, sx, horn_h in (("LeftArm", -1.96, 0.92), ("RightArm", 1.96, 0.62)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, 5.82), (1.22, 1.26, 1.18), mat_idx=1)
        _add_box(bm, (sx + (0.26 if sx > 0 else -0.26), 0.0, 6.26 + horn_h * 0.22), (0.34, 0.38, horn_h), (0.0, -0.35 if sx > 0 else 0.35, 0.0), mat_idx=1)
        _add_box(bm, (sx, 0.0, 4.18), (0.94, 0.96, 2.28), mat_idx=0)
        objs.append(_finalize_obj(name, bm, pbr, col, bevel=True))

    for name, sx in (("LeftLeg", -0.82), ("RightLeg", 0.82)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, 1.65), (0.98, 1.06, 2.75), mat_idx=0)
        _add_box(bm, (sx, -0.06, 0.22), (1.06, 1.16, 0.44), mat_idx=1)
        objs.append(_finalize_obj(name, bm, pbr, col, bevel=True))

    for name, sx in (("LeftFlail", -1.98), ("RightFlail", 1.98)):
        bm = bmesh.new()
        _add_cyl(bm, (sx, 0.0, 2.38), 0.11, 1.88, segs=6, mat_idx=1)
        _add_box(bm, (sx, 0.0, 1.38), (0.86, 0.86, 0.86), mat_idx=0)
        for sp_rot in ((0.0, 0.78, 0.0), (0.78, 0.0, 0.0)):
            _add_box(bm, (sx, 0.0, 1.38), (1.16, 0.24, 0.24), sp_rot, mat_idx=1)
        objs.append(_finalize_obj(name, bm, pbr, col, bevel=True))

    bm = bmesh.new()
    _add_box(bm, (0.0, -0.82, 4.78), (0.64, 0.28, 0.92), mat_idx=0)
    objs.append(_finalize_obj("Chest", bm, (mats["chest"],), col))

    bm = bmesh.new()
    for sx in (-1.98, 1.98):
        _add_box(bm, (sx, 0.0, 1.38), (0.90, 0.90, 0.42), mat_idx=0)
    objs.append(_finalize_obj("FlailGlow", bm, (mats["glow"],), col))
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
    if enemy_id == "cinder_hound":
        objs = _build_cinder_hound(mats, col)
    elif enemy_id == "brazier_acolyte":
        objs = _build_brazier_acolyte(mats, col)
    else:
        objs = _build_ironclad_flayer(mats, col)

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
    parser = argparse.ArgumentParser(description="ART-07 Batch 1 procedural enemy generator")
    parser.add_argument("--enemy", choices=("all",) + DEFAULT_ENEMIES, default="all")
    parser.add_argument("--out-dir", default="/tmp/ascend-test/art07_batch1")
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
