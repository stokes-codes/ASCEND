"""Riftmason (Floor 75 Boss — Shattered Realm) — Rig-Ready Blender 4.x/5.x Generator (Batch 4B).

Built per Joshua's expanded asset directive (#8192946006) & GPT-6.2 Realm Arc v1 (#8193521506):
  - Shattered Realm architect-colossus (Floor 75 permanent checkpoint; F100 reveal strictly unmentioned).
  - Monumental fractured-masonry titan (13.20 H x 9.00 W studs vs Glasscrown 12.40 H and
    Cinderlock 11.60 H) with hovering keystone shoulder-arches, mitered plumb-line helm, and
    square-headed rift chisel-maul.
  - Handedness strictly verified (per #109 / #135 / #153): model faces -Y in Blender and rotates
    180 deg around Y in-game to face -Z, so striking game RightArm is Blender LeftArm (X < 0).
    Both RiftTrowelMaul and WeaponGlow attach to parentLimb = "LeftArm" (X < 0).
  - Untextured pure-white #FFFFFF slots (RiftCore, PlumbGlow, WeaponGlow, emission=0.0) tint
    cleanly to Riftmason boss hue #A45BFF (PR #98) at runtime. ZERO yellow/gold enemy tell hexes.
  - Asset-only: ZERO .luau, ZERO animation clips (ASCEND Animator sole owner), ZERO gameplay edits,
    zero third-party deps, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender required):
    python3 assets/blender/gemini/validate_riftmason_boss.py
    python3 assets/blender/gemini/riftmason_boss.py --print-blockout-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/riftmason_boss.py -- \
      --out-dir /tmp/ascend-test/riftmason_boss --seed 2026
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


BEVEL_BOX_TRIS = 44
PLAIN_BOX_TRIS = 12
TRIANGLE_BUDGET = 6000
TEXTURE_BUDGET = 3

PALETTE = {
    "rift_slate": "#323442",       # Matches F51-75 Shattered Realm env kit
    "void_stone": "#1B1C26",
    "silver_mortar": "#7A7F94",
    "riftmason_hue": "#A45BFF",    # Matches PR #98 boss hue (NO yellow/gold)
    "riftmason_core": "#DEC8FF",
}


@dataclass(frozen=True)
class PartSpec:
    name: str
    parent_limb: str
    pivot_blender: tuple[float, float, float]
    beveled_boxes: int
    plain_boxes: int
    textured: bool
    resting_hex: str | None = None
    note: str = ""

    @property
    def planned_tris(self) -> int:
        return self.beveled_boxes * BEVEL_BOX_TRIS + self.plain_boxes * PLAIN_BOX_TRIS


BoxTuple = tuple[tuple[float, float, float], tuple[float, float, float], tuple[float, float, float]]


def _make_arm_boxes(sx: float) -> tuple[BoxTuple, ...]:
    return (
        ((sx, 0.0, 8.70), (1.75, 1.90, 1.55), (0.0, 0.0, 0.0)),
        ((sx * 1.02, 0.0, 6.70), (1.20, 1.32, 2.55), (0.0, 0.0, 0.0)),
        ((sx * 1.04, -0.14, 4.75), (1.42, 1.52, 2.25), (0.0, 0.0, 0.0)),
        ((sx * 1.04, -0.20, 3.85), (1.58, 1.62, 0.65), (0.0, 0.0, 0.0)),
    )


def _make_leg_boxes(sx: float) -> tuple[BoxTuple, ...]:
    return (
        ((sx, 0.0, 3.10), (1.35, 1.50, 2.00), (0.0, 0.0, 0.0)),
        ((sx, -0.05, 1.40), (1.46, 1.60, 1.65), (0.0, 0.0, 0.0)),
        ((sx, -0.14, 0.30), (1.60, 1.98, 0.60), (0.0, 0.0, 0.0)),
        ((sx, -0.78, 2.05), (1.05, 0.30, 0.90), (0.0, 0.0, 0.0)),
    )


PART_BOXES: dict[str, tuple[BoxTuple, ...]] = {
    "Torso": (
        ((0.0, 0.25, 7.10), (3.90, 2.40, 4.90), (0.0, 0.0, 0.0)),
        ((0.0, 0.0, 4.40), (3.10, 2.20, 1.20), (0.0, 0.0, 0.0)),
        ((-1.45, -0.95, 7.20), (1.30, 1.10, 4.30), (0.0, 0.0, 0.0)),
        ((1.45, -0.95, 7.20), (1.30, 1.10, 4.30), (0.0, 0.0, 0.0)),
        ((0.0, -0.60, 9.80), (4.40, 1.45, 1.15), (0.0, 0.0, 0.0)),
        ((0.0, -0.65, 5.05), (4.00, 1.35, 0.85), (0.0, 0.0, 0.0)),
        ((-1.80, 0.40, 9.65), (0.95, 1.20, 1.45), (0.0, -0.14, 0.0)),
        ((1.80, 0.40, 9.65), (0.95, 1.20, 1.45), (0.0, 0.14, 0.0)),
    ),
    "Head": (
        ((0.0, -0.20, 11.20), (1.85, 1.65, 1.85), (0.0, 0.0, 0.0)),
        ((0.0, -0.30, 12.60), (0.85, 0.85, 1.20), (0.0, 0.0, math.pi * 0.25)),
        ((-0.82, -0.35, 11.85), (0.52, 0.68, 1.15), (0.0, 0.0, 0.0)),
        ((0.82, -0.35, 11.85), (0.52, 0.68, 1.15), (0.0, 0.0, 0.0)),
        ((0.0, -0.95, 11.20), (1.10, 0.28, 1.45), (0.0, 0.0, 0.0)),
    ),
    "LeftArm": _make_arm_boxes(-2.90),
    "RightArm": _make_arm_boxes(2.90),
    "LeftLeg": _make_leg_boxes(-1.15),
    "RightLeg": _make_leg_boxes(1.15),
    # Shifted +0.50 in Blender +Y for dynamic shoulder clearance (#8206148571: minY=1.525 vs maul_tell peak 1.47475 -> +0.05025 clear)
    "FloatingKeystones": (
        ((-3.65, 2.00, 10.65), (1.70, 0.95, 2.60), (0.0, -0.18, 0.0)),
        ((3.65, 2.00, 10.65), (1.70, 0.95, 2.60), (0.0, 0.18, 0.0)),
        ((-3.15, 2.00, 8.35), (1.35, 0.85, 1.50), (0.0, 0.12, 0.0)),
        ((3.15, 2.00, 8.35), (1.35, 0.85, 1.50), (0.0, -0.12, 0.0)),
    ),
    "RiftTrowelMaul": (
        ((-2.90, -0.35, 3.30), (0.40, 0.40, 4.10), (0.18, 0.0, 0.0)),
        ((-2.90, -1.00, 1.85), (1.45, 1.95, 1.75), (0.18, 0.0, 0.0)),
        ((-2.90, -1.75, 1.95), (1.15, 0.48, 1.35), (0.18, 0.0, 0.0)),
        ((-2.90, -0.15, 1.75), (1.15, 0.48, 1.35), (0.18, 0.0, 0.0)),
        ((-2.90, 0.18, 5.25), (0.72, 0.72, 0.65), (0.18, 0.0, 0.0)),
    ),
    "RiftCore": (((0.0, -1.25, 7.10), (1.04, 0.34, 2.30), (0.0, 0.0, 0.0)),),
    "PlumbGlow": (((0.0, -1.02, 11.45), (0.36, 0.24, 1.60), (0.0, 0.0, 0.0)),),
    "WeaponGlow": (((-2.90, -1.30, 1.98), (1.10, 1.50, 1.85), (0.18, 0.0, 0.0)),),
}


PART_SPECS: tuple[PartSpec, ...] = (
    PartSpec("Torso", "Torso", (0.0, 0.0, 6.90), 8, 0, True, note="fractured split-keystone torso w/ masonry collar blocks"),
    PartSpec("Head", "Head", (0.0, -0.25, 10.45), 5, 0, True, note="mitered architect-mask helm w/ suspended plumb-crest reaching Z=13.20"),
    PartSpec("LeftArm", "LeftArm", (-2.65, 0.0, 8.70), 4, 0, True, note="striking arm in Blender -X (= game RightArm after 180 deg Y turn)"),
    PartSpec("RightArm", "RightArm", (2.65, 0.0, 8.70), 4, 0, True, note="off-hand mason arm in Blender +X (= game LeftArm)"),
    PartSpec("LeftLeg", "LeftLeg", (-1.15, 0.0, 3.80), 4, 0, True, note="monolithic stone pillar greave flush at Z=0.000"),
    PartSpec("RightLeg", "RightLeg", (1.15, 0.0, 3.80), 4, 0, True, note="monolithic stone pillar greave flush at Z=0.000"),
    PartSpec("FloatingKeystones", "Torso", (0.0, 1.85, 9.80), 4, 0, True, note="hovering flank arch-stones (shifted +0.50 Y for dynamic shoulder clearance, minY=1.525)"),
    PartSpec("RiftTrowelMaul", "LeftArm", (-2.65, 0.0, 8.70), 5, 0, True, note="square keystone chisel-maul mounted to Blender LeftArm (-X = game RightArm)"),
    PartSpec("RiftCore", "Torso", (0.0, -1.25, 7.10), 0, 1, False, "#FFFFFF", "untextured pure-white torso seam core; tint #A45BFF at runtime"),
    PartSpec("PlumbGlow", "Head", (0.0, -1.02, 11.45), 0, 1, False, "#FFFFFF", "untextured pure-white helm plumb-line; tint #A45BFF at runtime"),
    PartSpec("WeaponGlow", "LeftArm", (-2.65, 0.0, 8.70), 0, 1, False, "#FFFFFF", "untextured pure-white maul rift edge on game RightArm; tint #A45BFF"),
)


def _rot_xyz(pt: Sequence[float], rx: float, ry: float, rz: float) -> tuple[float, float, float]:
    x, y, z = pt[0], pt[1], pt[2]
    cx, sx = math.cos(rx), math.sin(rx)
    y, z = y * cx - z * sx, y * sx + z * cx
    cy, sy = math.cos(ry), math.sin(ry)
    x, z = x * cy + z * sy, -x * sy + z * cy
    cz, sz = math.cos(rz), math.sin(rz)
    x, y = x * cz - y * sz, x * sz + y * cz
    return (x, y, z)


def _reconstruct_boxes_bounds(boxes: Sequence[BoxTuple]) -> tuple[list[float], list[float]]:
    pts: list[tuple[float, float, float]] = []
    for (cx, cy, cz), (sx, sy, sz), (rx, ry, rz) in boxes:
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        for dx in (-hx, hx):
            for dy in (-hy, hy):
                for dz in (-hz, hz):
                    ox, oy, oz = _rot_xyz((dx, dy, dz), rx, ry, rz)
                    pts.append((cx + ox, cy + oy, cz + oz))
    mn = [round(min(pt[i] for pt in pts), 4) for i in range(3)]
    mx = [round(max(pt[i] for pt in pts), 4) for i in range(3)]
    return mn, mx


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4) + 0.0, round(float(v[2]), 4) + 0.0, round(float(-v[1]), 4) + 0.0]


def compute_weld_offset_roblox(mn: Sequence[float], mx: Sequence[float], pivot: Sequence[float]) -> list[float]:
    return blender_to_roblox_vec((
        (mn[0] + mx[0]) * 0.5 - pivot[0],
        (mn[1] + mx[1]) * 0.5 - pivot[1],
        (mn[2] + mx[2]) * 0.5 - pivot[2],
    ))


def blockout_summary() -> dict[str, Any]:
    spec_by_name = {p.name: p for p in PART_SPECS}
    parts_out: dict[str, Any] = {}
    weld_out: dict[str, list[float]] = {}
    weld_from_parent_out: dict[str, list[float]] = {}
    piv_deltas_out: dict[str, list[float]] = {}
    all_mins: list[list[float]] = []
    all_maxs: list[list[float]] = []
    for p in PART_SPECS:
        mn, mx = _reconstruct_boxes_bounds(PART_BOXES[p.name])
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
            "beveledBoxes": p.beveled_boxes,
            "plainBoxes": p.plain_boxes,
            "plannedTriangles": p.planned_tris,
            "textured": p.textured,
            "emissive": False,
            "restingHex": p.resting_hex,
            "note": p.note,
        }
    return {
        "assetId": "riftmason_f75_boss_v1",
        "displayName": "Riftmason v1 (Floor 75 Boss — Shattered Realm)",
        "realm": "Shattered Realm (F51-F75)",
        "bossFloor": 75,
        "isPermanentCheckpoint": True,
        "proposedBossLine": "The path is yours to mend.",
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "scope": "RIG_READY_MODEL_ONLY_NO_LUAU_NO_CLIPS",
        "boundsBasis": "EXACT_PRE_BEVEL_ROTATED_BOX_CORNERS",
        "directiveRefs": ["#8192946006", "#8193521506"],
        "facingBlender": "-Y",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "heightStuds": round(max(mx[2] for mx in all_maxs), 4),
        "widthStuds": round(max(mx[0] for mx in all_maxs) - min(mn[0] for mn in all_mins), 4),
        "feetMinZ": round(min(mn[2] for mn in all_mins), 4),
        "plannedTriangles": sum(p.planned_tris for p in PART_SPECS),
        "triangleBudget": TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "textures": [
            "riftmason_slate_albedo.png",
            "riftmason_mortar_albedo.png",
            "riftmason_roughness.png",
        ],
        "palette": PALETTE,
        "parts": parts_out,
        "weldOffsetsRoblox": weld_out,
        "weldOffsetsFromParentLimbRoblox": weld_from_parent_out,
        "accessoryPivotDeltasRoblox": piv_deltas_out,
        "animatorNote": "ASCEND Animator sole owner of motion clips (idle, march, maul_tell, rift_slam, seam_mend, fracture_phase, defeat, entrance). Zero clips created here.",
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
        total += _tile_noise(u, v, freq, seed + i * 37) * amp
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


def _gen_masonry_albedo(size: int, pri_h: str, drk_h: str, trm_h: str, seed: int, dressed: bool) -> bytes:
    cp, cd, ct = hex_to_rgb(pri_h), hex_to_rgb(drk_h), hex_to_rgb(trm_h)
    rows: list[bytes] = []
    rh = max(6, size // 8)
    cw = max(8, size // 4)
    for y in range(size):
        v = y / size
        off = (cw // 2) if ((y // rh) % 2 == 1) else 0
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed)
            n2 = _fbm(u, v, 16, 2, seed + 47)
            joint = (y % rh) < 2 or ((x + off) % cw) < 2
            chisel = dressed and n2 > 0.74
            r, g, b = (cd if joint else (ct if chisel else cp))
            mul = 0.76 + 0.44 * n1 + (n2 - 0.5) * 0.14
            row.extend((_clamp_u8(r * mul), _clamp_u8(g * mul), _clamp_u8(b * mul)))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def _gen_roughness(size: int, seed: int) -> bytes:
    rows: list[bytes] = []
    rh = max(6, size // 8)
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed + 91)
            joint = 1.0 if ((y % rh) < 2) else 0.0
            val = _clamp_u8(122 + 78 * (1.0 - n1) + 34 * joint)
            row.extend((val, val, val))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    return {
        "riftmason_slate_albedo.png": _gen_masonry_albedo(size, PALETTE["rift_slate"], PALETTE["void_stone"], PALETTE["silver_mortar"], seed + 23, False),
        "riftmason_mortar_albedo.png": _gen_masonry_albedo(size, PALETTE["silver_mortar"], PALETTE["rift_slate"], PALETTE["riftmason_core"], seed + 41, True),
        "riftmason_roughness.png": _gen_roughness(size, seed + 79),
    }


# --------------------------- Blender-only builders ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if not bsdf:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.5, 1.5, 1.0)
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


def _make_untextured_white_mat(name: str) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba("#FFFFFF")
        bsdf.inputs["Roughness"].default_value = 0.28
        bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def _add_box(bm: Any, center: Sequence[float], size: Sequence[float], rot: Sequence[float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
    mat = Matrix.Translation(Vector(center)) @ Euler(rot, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def _finalize_obj(name: str, bm: Any, mats: Sequence[Any], col: Any, bevel: bool = False) -> Any:
    if bevel:
        edges = list(bm.edges)
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=0.04, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv].uv = (co.x * 0.25, co.y * 0.25)
            elif ax >= ay:
                loop[uv].uv = (co.y * 0.25, co.z * 0.25)
            else:
                loop[uv].uv = (co.x * 0.25, co.z * 0.25)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    return obj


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


def _build_riftmason(mats: dict[str, Any], col: Any) -> list[Any]:
    mat_for = {
        "Torso": mats["slate"],
        "Head": mats["mortar"],
        "LeftArm": mats["slate"],
        "RightArm": mats["slate"],
        "LeftLeg": mats["slate"],
        "RightLeg": mats["slate"],
        "FloatingKeystones": mats["mortar"],
        "RiftTrowelMaul": mats["mortar"],
        "RiftCore": mats["white"],
        "PlumbGlow": mats["white"],
        "WeaponGlow": mats["white"],
    }
    objs: list[Any] = []
    for spec in PART_SPECS:
        bm = bmesh.new()
        for center, size, rot in PART_BOXES[spec.name]:
            _add_box(bm, center, size, rot)
        objs.append(_finalize_obj(spec.name, bm, (mat_for[spec.name],), col, bevel=(spec.beveled_boxes > 0)))
    return objs


def _generate(out_dir: Path, seed: int) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender (bpy) required; use --print-blockout-json offline.")
    _clear_scene()
    tex_dir = out_dir / "textures"
    exp_dir = out_dir / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True)
    exp_dir.mkdir(parents=True, exist_ok=True)

    pngs = generate_texture_pngs(size=256, seed=seed)
    for fn, data in pngs.items():
        (tex_dir / fn).write_bytes(data)

    rough = tex_dir / "riftmason_roughness.png"
    mats = {
        "slate": _make_textured_mat("riftmason_slate", tex_dir / "riftmason_slate_albedo.png", rough, metallic=0.14),
        "mortar": _make_textured_mat("riftmason_mortar", tex_dir / "riftmason_mortar_albedo.png", rough, metallic=0.32),
        "white": _make_untextured_white_mat("riftmason_accent_white"),
    }

    col = bpy.data.collections.new("RiftmasonBoss")
    bpy.context.scene.collection.children.link(col)
    objs = _build_riftmason(mats, col)
    tris = sum(len(o.data.polygons) for o in objs)
    min_z = min(min(v.co.z for v in o.data.vertices) for o in objs)

    blend_path = exp_dir / "riftmason_f75_boss_v1.blend"
    glb_path = exp_dir / "riftmason_f75_boss_v1.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    _safe_gltf(glb_path, objs)

    manifest = blockout_summary()
    manifest["status"] = "GENERATED_IN_BLENDER"
    manifest["measuredTriangles"] = tris
    manifest["measuredFeetMinZ"] = round(float(min_z), 4)
    manifest["files"] = {"blend": str(blend_path), "glb": str(glb_path), "textures": sorted(pngs.keys())}
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser(description="ASCEND Riftmason (F75 Boss) rig-ready generator")
    p.add_argument("--out-dir", default="/tmp/ascend-test/riftmason_boss")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-blockout-json", action="store_true")
    return p.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    if args.print_blockout_json:
        print(json.dumps(blockout_summary(), indent=2))
        return
    manifest = _generate(Path(args.out_dir), args.seed)
    print(json.dumps({"assetId": manifest["assetId"], "tris": manifest["measuredTriangles"]}, indent=2))


if __name__ == "__main__":
    main()
