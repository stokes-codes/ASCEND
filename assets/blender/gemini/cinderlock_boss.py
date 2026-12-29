"""Cinderlock (Floor 25 Boss — Forgotten Depths) — Rig-Ready Blender 4.x/5.x Generator (Batch 2).

Built per Joshua's expanded asset directive (#8192946006) & GPT-6.2 Realm Arc v1 (#8193521506):
  - Forgotten Depths guardian (Floor 25 permanent checkpoint; F100 reveal strictly unmentioned).
  - Massive locked-furnace titan (11.60 H x 7.60 W studs vs HollowSentinel 9.60 H) with chained
    furnace chest vault, twin forge-collar smokestacks, and monumental lock-hammer.
  - Handedness strictly verified (per #109 / #135): model faces -Y in Blender and rotates 180 deg
    around Y in-game to face -Z, so striking game RightArm is Blender LeftArm at X = -2.45.
    Both ForgeHammer and WeaponGlow attach to parentLimb = "LeftArm" (X < 0).
  - Untextured pure-white #FFFFFF slots (FurnaceCore, WeaponGlow, emission=0.0) tint cleanly to
    Cinderlock boss hue #E85A3A (PR #98) at runtime. ZERO yellow/gold enemy tell hexes.
  - Asset-only: ZERO .luau, ZERO animation clips (ASCEND Animator sole owner), ZERO gameplay edits,
    zero third-party deps, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender required):
    python3 assets/blender/gemini/validate_cinderlock_boss.py
    python3 assets/blender/gemini/cinderlock_boss.py --print-blockout-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/cinderlock_boss.py -- \
      --out-dir /tmp/ascend-test/cinderlock_boss --seed 2026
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
    "basalt": "#3E383C",         # Matches F6-25 Forgotten Depths env kit (#152)
    "basalt_dark": "#262226",
    "forged_iron": "#4B4448",
    "soot_trim": "#6B5752",
    "cinderlock_hue": "#E85A3A", # Matches PR #98 boss hue (NO yellow/gold)
    "cinderlock_core": "#FFD0C0",
}


@dataclass(frozen=True)
class PartSpec:
    name: str
    parent_limb: str
    pivot_blender: tuple[float, float, float]
    bbox_min: tuple[float, float, float]
    bbox_max: tuple[float, float, float]
    beveled_boxes: int
    plain_boxes: int
    textured: bool
    resting_hex: str | None = None
    note: str = ""

    @property
    def planned_tris(self) -> int:
        return self.beveled_boxes * BEVEL_BOX_TRIS + self.plain_boxes * PLAIN_BOX_TRIS


PART_SPECS: tuple[PartSpec, ...] = (
    PartSpec("Torso", "Torso", (0.0, 0.0, 5.80), (-2.10, -1.55, 3.20), (2.10, 1.55, 9.40), 8, 0, True, note="locked-furnace vault torso + twin smokestack forge shoulders"),
    PartSpec("Head", "Head", (0.0, -0.35, 9.45), (-1.15, -1.15, 9.20), (1.15, 0.90, 11.60), 4, 0, True, note="iron-grate crucible helm w/ locked brow bars"),
    PartSpec("LeftArm", "LeftArm", (-2.45, 0.0, 7.80), (-3.80, -1.15, 3.00), (-1.95, 1.15, 8.70), 5, 0, True, note="striking arm in Blender -X (= game RightArm after 180 deg Y turn)"),
    PartSpec("RightArm", "RightArm", (2.45, 0.0, 7.80), (1.95, -1.15, 3.00), (3.80, 1.15, 8.70), 5, 0, True, note="off-hand chain-bound arm in Blender +X (= game LeftArm)"),
    PartSpec("LeftLeg", "LeftLeg", (-1.15, 0.0, 3.20), (-1.95, -1.10, 0.00), (-0.35, 1.10, 3.60), 4, 0, True, note="forged bastion greave flush at Z=0.000"),
    PartSpec("RightLeg", "RightLeg", (1.15, 0.0, 3.20), (0.35, -1.10, 0.00), (1.95, 1.10, 3.60), 4, 0, True, note="forged bastion greave flush at Z=0.000"),
    PartSpec("FurnaceCore", "Torso", (0.0, -1.42, 6.20), (-0.70, -1.56, 4.90), (0.70, -1.26, 7.50), 0, 1, False, "#FFFFFF", "untextured pure-white furnace heart; tint #E85A3A at runtime"),
    PartSpec("ChainShackles", "Torso", (0.0, 0.0, 5.80), (-2.30, -1.62, 4.20), (2.30, 1.62, 8.40), 4, 0, True, note="crossed heavy forge lock-chains sealing chest vault"),
    PartSpec("ForgeHammer", "LeftArm", (-2.45, 0.0, 7.80), (-3.55, -1.80, 0.80), (-2.05, 1.40, 4.80), 5, 0, True, note="lock-hammer mounted to Blender LeftArm (-X = game RightArm)"),
    PartSpec("WeaponGlow", "LeftArm", (-2.45, 0.0, 7.80), (-3.35, -1.88, 1.00), (-2.25, -0.42, 2.75), 0, 1, False, "#FFFFFF", "untextured pure-white tell strip on striking game RightArm; tint #E85A3A"),
)


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def compute_weld_offset_roblox(mn: Sequence[float], mx: Sequence[float], pivot: Sequence[float]) -> list[float]:
    return blender_to_roblox_vec((
        (mn[0] + mx[0]) * 0.5 - pivot[0],
        (mn[1] + mx[1]) * 0.5 - pivot[1],
        (mn[2] + mx[2]) * 0.5 - pivot[2],
    ))


def blockout_summary() -> dict[str, Any]:
    parts_out: dict[str, Any] = {}
    weld_out: dict[str, list[float]] = {}
    for p in PART_SPECS:
        w = compute_weld_offset_roblox(p.bbox_min, p.bbox_max, p.pivot_blender)
        weld_out[p.name] = w
        parts_out[p.name] = {
            "parentLimb": p.parent_limb,
            "pivotBlender": list(p.pivot_blender),
            "pivotRoblox": blender_to_roblox_vec(p.pivot_blender),
            "bboxMinBlender": list(p.bbox_min),
            "bboxMaxBlender": list(p.bbox_max),
            "plannedWeldOffsetRoblox": w,
            "beveledBoxes": p.beveled_boxes,
            "plainBoxes": p.plain_boxes,
            "plannedTriangles": p.planned_tris,
            "textured": p.textured,
            "emissive": False,
            "restingHex": p.resting_hex,
            "note": p.note,
        }
    return {
        "assetId": "cinderlock_f25_boss_v1",
        "displayName": "Cinderlock v1 (Floor 25 Boss — Forgotten Depths)",
        "realm": "Forgotten Depths (F6-F25)",
        "bossFloor": 25,
        "isPermanentCheckpoint": True,
        "proposedBossLine": "The forge tests all who pass.",
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "scope": "RIG_READY_MODEL_ONLY_NO_LUAU_NO_CLIPS",
        "directiveRefs": ["#8192946006", "#8193521506"],
        "facingBlender": "-Y",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "heightStuds": 11.60,
        "widthStuds": 7.60,
        "feetMinZ": round(min(p.bbox_min[2] for p in PART_SPECS), 4),
        "plannedTriangles": sum(p.planned_tris for p in PART_SPECS),
        "triangleBudget": TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "textures": [
            "cinderlock_basalt_albedo.png",
            "cinderlock_iron_albedo.png",
            "cinderlock_roughness.png",
        ],
        "palette": PALETTE,
        "parts": parts_out,
        "weldOffsetsRoblox": weld_out,
        "animatorNote": "ASCEND Animator sole owner of motion clips (idle, walk, slam_tell, lock_slam, chain_sweep, phase_unseal, defeat, entrance). Zero clips created here.",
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


def _gen_albedo(size: int, pri_h: str, drk_h: str, trm_h: str, seed: int, riveted: bool) -> bytes:
    cp, cd, ct = hex_to_rgb(pri_h), hex_to_rgb(drk_h), hex_to_rgb(trm_h)
    rows: list[bytes] = []
    step = max(8, size // 4)
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed)
            n2 = _fbm(u, v, 16, 2, seed + 47)
            seam = 1.0 if ((x % step) < 2 or (y % step) < 2) else 0.0
            rivet = 1.0 if (riveted and y % step in (3, 4) and x % max(8, size // 8) in (3, 4)) else 0.0
            r, g, b = (ct if rivet > 0.5 else (cd if seam > 0.5 else cp))
            mul = 0.78 + 0.42 * n1 + (n2 - 0.5) * 0.14
            row.extend((_clamp_u8(r * mul), _clamp_u8(g * mul), _clamp_u8(b * mul)))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def _gen_roughness(size: int, seed: int) -> bytes:
    rows: list[bytes] = []
    step = max(8, size // 4)
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed + 83)
            seam = 1.0 if ((x % step) < 2 or (y % step) < 2) else 0.0
            val = _clamp_u8(130 + 74 * (1.0 - n1) + 24 * seam)
            row.extend((val, val, val))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    return {
        "cinderlock_basalt_albedo.png": _gen_albedo(size, PALETTE["basalt"], PALETTE["basalt_dark"], PALETTE["soot_trim"], seed + 13, False),
        "cinderlock_iron_albedo.png": _gen_albedo(size, PALETTE["forged_iron"], PALETTE["basalt_dark"], PALETTE["soot_trim"], seed + 31, True),
        "cinderlock_roughness.png": _gen_roughness(size, seed + 61),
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
        bsdf.inputs["Roughness"].default_value = 0.35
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


def _build_cinderlock(mats: dict[str, Any], col: Any) -> list[Any]:
    objs: list[Any] = []
    # Torso: 8 beveled boxes = 352 tris
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.22, 6.20), (3.80, 2.40, 4.40))       # furnace chamber back
    _add_box(bm, (0.0, 0.0, 3.80), (3.20, 2.20, 1.20))        # waist
    _add_box(bm, (-1.45, -1.05, 6.20), (1.10, 0.90, 3.80))    # vault door jamb L
    _add_box(bm, (1.45, -1.05, 6.20), (1.10, 0.90, 3.80))     # vault door jamb R
    _add_box(bm, (0.0, -1.05, 8.20), (3.90, 1.00, 0.95))      # chest lintel
    _add_box(bm, (0.0, -1.05, 4.25), (3.90, 1.00, 0.85))      # chest sill
    _add_box(bm, (-1.75, 0.55, 8.75), (0.85, 0.85, 1.65))     # smokestack L
    _add_box(bm, (1.75, 0.55, 8.75), (0.85, 0.85, 1.65))      # smokestack R
    objs.append(_finalize_obj("Torso", bm, (mats["basalt"],), col, bevel=True))

    # Head: 4 beveled boxes = 176 tris
    bm = bmesh.new()
    _add_box(bm, (0.0, -0.25, 10.25), (1.90, 1.75, 1.90))
    _add_box(bm, (0.0, -0.60, 11.20), (2.25, 1.05, 0.80))
    _add_box(bm, (-0.55, -1.10, 10.10), (0.28, 0.25, 1.40))
    _add_box(bm, (0.55, -1.10, 10.10), (0.28, 0.25, 1.40))
    objs.append(_finalize_obj("Head", bm, (mats["iron"],), col, bevel=True))

    # Arms: 2 x 5 beveled boxes = 440 tris
    for name, sx in (("LeftArm", -2.75), ("RightArm", 2.75)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, 7.90), (1.90, 2.00, 1.60), (0.0, sx * -0.06, 0.0))  # pauldron
        _add_box(bm, (sx * 1.02, 0.0, 6.20), (1.25, 1.35, 2.40))
        _add_box(bm, (sx * 1.04, -0.15, 4.30), (1.45, 1.55, 2.10))
        _add_box(bm, (sx * 1.04, -0.20, 3.25), (1.60, 1.65, 0.70))
        _add_box(bm, (sx * 1.06, 0.0, 8.60), (1.30, 1.45, 0.45))
        objs.append(_finalize_obj(name, bm, (mats["basalt"],), col, bevel=True))

    # Legs: 2 x 4 beveled boxes = 352 tris (feet strictly at Z=0.000)
    for name, sx in (("LeftLeg", -1.15), ("RightLeg", 1.15)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, 2.60), (1.35, 1.50, 2.00))
        _add_box(bm, (sx, -0.05, 1.25), (1.45, 1.60, 1.50))
        _add_box(bm, (sx, -0.15, 0.30), (1.58, 1.95, 0.60))
        _add_box(bm, (sx, -0.78, 1.75), (1.10, 0.32, 0.85))
        objs.append(_finalize_obj(name, bm, (mats["iron"],), col, bevel=True))

    # FurnaceCore: 1 plain untextured white box = 12 tris
    bm = bmesh.new()
    _add_box(bm, (0.0, -1.41, 6.20), (1.40, 0.30, 2.60))
    objs.append(_finalize_obj("FurnaceCore", bm, (mats["white"],), col, bevel=False))

    # ChainShackles: 4 beveled boxes = 176 tris
    bm = bmesh.new()
    _add_box(bm, (0.0, -1.45, 6.20), (4.10, 0.34, 0.38), (0.0, 0.56, 0.0))
    _add_box(bm, (0.0, -1.45, 6.20), (4.10, 0.34, 0.38), (0.0, -0.56, 0.0))
    _add_box(bm, (0.0, 1.45, 6.20), (3.80, 0.34, 0.38), (0.0, 0.52, 0.0))
    _add_box(bm, (0.0, 1.45, 6.20), (3.80, 0.34, 0.38), (0.0, -0.52, 0.0))
    objs.append(_finalize_obj("ChainShackles", bm, (mats["iron"],), col, bevel=True))

    # ForgeHammer (striking arm Blender LeftArm X=-2.75 -> game RightArm): 5 beveled = 220 tris
    bm = bmesh.new()
    _add_box(bm, (-2.80, -0.35, 3.05), (0.42, 0.42, 3.50), (0.20, 0.0, 0.0))
    _add_box(bm, (-2.80, -0.95, 1.85), (1.45, 1.80, 1.65), (0.20, 0.0, 0.0))
    _add_box(bm, (-2.80, -1.65, 1.95), (1.15, 0.45, 1.25), (0.20, 0.0, 0.0))
    _add_box(bm, (-2.80, -0.20, 1.75), (1.15, 0.45, 1.25), (0.20, 0.0, 0.0))
    _add_box(bm, (-2.80, 0.10, 4.65), (0.65, 0.65, 0.55), (0.20, 0.0, 0.0))
    objs.append(_finalize_obj("ForgeHammer", bm, (mats["iron"],), col, bevel=True))

    # WeaponGlow: 1 plain untextured white box on Blender LeftArm (-X = game RightArm) = 12 tris
    bm = bmesh.new()
    _add_box(bm, (-2.80, -1.15, 1.88), (1.10, 1.46, 1.75), (0.20, 0.0, 0.0))
    objs.append(_finalize_obj("WeaponGlow", bm, (mats["white"],), col, bevel=False))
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

    rough = tex_dir / "cinderlock_roughness.png"
    mats = {
        "basalt": _make_textured_mat("cinderlock_basalt", tex_dir / "cinderlock_basalt_albedo.png", rough, metallic=0.14),
        "iron": _make_textured_mat("cinderlock_iron", tex_dir / "cinderlock_iron_albedo.png", rough, metallic=0.58),
        "white": _make_untextured_white_mat("cinderlock_accent_white"),
    }

    col = bpy.data.collections.new("CinderlockBoss")
    bpy.context.scene.collection.children.link(col)
    objs = _build_cinderlock(mats, col)
    tris = sum(len(o.data.polygons) for o in objs)
    min_z = min(min(v.co.z for v in o.data.vertices) for o in objs)

    blend_path = exp_dir / "cinderlock_f25_boss_v1.blend"
    glb_path = exp_dir / "cinderlock_f25_boss_v1.glb"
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
    p = argparse.ArgumentParser(description="ASCEND Cinderlock (F25 Boss) rig-ready generator")
    p.add_argument("--out-dir", default="/tmp/ascend-test/cinderlock_boss")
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
