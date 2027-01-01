"""Floor-Advance Gate — Procedural Blender 4.x/5.x gothic archway generator for Floors 1-4.

Replaces the temporary stand-in gate described by Claude in Issue #7 (#8164739659) with a clean,
readable gothic stone archway tuned around the server's 4-stud ground trigger radius:
  - Walkable clear opening: 7.2 studs wide x 10.6 studs tall (no snagging on approach or jump).
  - Grounded stepped plinth resting strictly at Z = 0.000.
  - Pure-Python deterministic 256x256 PBR PNGs packed inside .blend/.glb (4 maps total).
  - Separate untextured pure-white GateSealGlow and flat ground-starting Veil meshes so runtime/VFX can
    show locked, open, crossing, and crossed states cleanly without touching tellGold (#F5C542).

Self-contained: zero third-party deps, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender needed):
    python3 assets/blender/gemini/validate_floor_advance_gate.py
    python3 assets/blender/gemini/floor_advance_gate.py --print-blockout-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/floor_advance_gate.py -- \
      --out-dir /tmp/ascend-test/floor_advance_gate --seed 2026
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
TRIGGER_RADIUS_STUDS = 4.0
OPENING_WIDTH_STUDS = 7.02  # exact clear span between inner GateIronFrame posts (x = +-3.51)
OPENING_HEIGHT_STUDS = 12.25  # pointed arch clear peak beneath GateIronFrame keystone
TRIANGLE_BUDGET = 2800
TEXTURE_BUDGET = 4

PALETTE = {
    "arch_stone": "#48454C",
    "forged_iron": "#2E2B33",
    "stone_trim": "#6B6570",
    "open_violet": "#8F62C8",     # RGB dist 195.3 vs #F5C542
    "threshold_mist": "#C3A2F0",  # RGB dist 184.4 vs #F5C542
    "steel_inactive": "#A7B4C2",  # RGB dist 150.9 vs #F5C542
}


@dataclass(frozen=True)
class GatePartSpec:
    name: str
    bbox_min: tuple[float, float, float]
    bbox_max: tuple[float, float, float]
    planned_tris: int
    textured: bool
    emissive: bool = False
    resting_hex: str | None = None
    note: str = ""


PART_SPECS: tuple[GatePartSpec, ...] = (
    GatePartSpec(
        "GatePlinth",
        (-5.60, -1.65, 0.00),
        (5.60, 1.65, 0.48),
        140,
        True,
        note="low bevelled ground threshold slab; flush at Z=0.000",
    ),
    GatePartSpec(
        "GateArch",
        (-5.66, -1.23, 0.42),
        (5.66, 1.23, 13.80),
        640,
        True,
        note="twin fluted gothic piers (trim flush at inner x=+-3.60) + pointed arch crown",
    ),
    GatePartSpec(
        "GateIronFrame",
        (-3.79, -0.78, 0.42),
        (3.79, 0.78, 12.88),
        316,
        True,
        note="inner wrought-iron arch liner (clear span x=+-3.51 -> 7.02W) + keystone crest",
    ),
    GatePartSpec(
        "GateSconces",
        (-4.86, -1.68, 4.73),
        (4.86, -0.85, 5.69),
        204,
        True,
        note="twin outward iron sconce brackets on front (-Y) pier faces",
    ),
    GatePartSpec(
        "GateSealGlow",
        (-4.68, -1.48, 0.48),
        (4.68, 0.52, 11.40),
        204,
        False,
        True,
        "#8F62C8",
        note="untextured inner rune-band trim + twin sconce flame inserts; tint/dim per locked/open/crossed state",
    ),
    GatePartSpec(
        "Veil",
        (-3.55, -0.04, 0.00),
        (3.55, 0.04, 12.35),
        16,
        False,
        True,
        "#C3A2F0",
        note="pointed-arch flat portal sheet named Veil inside Gate model; faces entrance (-Y), starts at Z=0.000 ground up to Z=12.35 apex",
    ),
)


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def blockout_summary() -> dict[str, Any]:
    min_z = min(p.bbox_min[2] for p in PART_SPECS)
    total_tris = sum(p.planned_tris for p in PART_SPECS)
    parts_out: dict[str, Any] = {}
    for p in PART_SPECS:
        parts_out[p.name] = {
            "bboxMinBlender": list(p.bbox_min),
            "bboxMaxBlender": list(p.bbox_max),
            "bboxMinRoblox": blender_to_roblox_vec((p.bbox_min[0], p.bbox_max[1], p.bbox_min[2])),
            "bboxMaxRoblox": blender_to_roblox_vec((p.bbox_max[0], p.bbox_min[1], p.bbox_max[2])),
            "plannedTriangles": p.planned_tris,
            "textured": p.textured,
            "emissive": p.emissive,
            "restingHex": p.resting_hex,
            "note": p.note,
        }
    return {
        "assetId": "floor_advance_gate_v1",
        "displayName": "Gothic Floor-Advance Gate v1 (Floors 1-4)",
        "robloxModelName": "Gate",
        "veilPartName": "Veil",
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "facingBlender": "-Y",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "triggerRadiusStuds": TRIGGER_RADIUS_STUDS,
        "openingWidthStuds": OPENING_WIDTH_STUDS,
        "openingHeightStuds": OPENING_HEIGHT_STUDS,
        "feetMinZ": round(min_z, 4),
        "estimatedTrianglesBlender": 1520,  # 1,492 measured by Claude at 4d9805f + 4 (arch Veil) + 24 (sconce flames)
        "plannedTriangles": total_tris,
        "triangleBudget": TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "palette": PALETTE,
        "sidePierCollisionProxiesBlender": [
            {"name": "GateLeftPierProxy", "center": [-4.50, 0.0, 5.50], "size": [1.80, 2.20, 11.00]},
            {"name": "GateRightPierProxy", "center": [4.50, 0.0, 5.50], "size": [1.80, 2.20, 11.00]},
        ],
        "parts": parts_out,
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


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    c_stone = hex_to_rgb(PALETTE["arch_stone"])
    c_iron = hex_to_rgb(PALETTE["forged_iron"])
    rows_sa: list[bytes] = []
    rows_sr: list[bytes] = []
    rows_ia: list[bytes] = []
    rows_ir: list[bytes] = []
    for y in range(size):
        v = y / size
        row_idx = int(v * 6)
        sa = bytearray()
        sr = bytearray()
        ia = bytearray()
        ir = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed + 13)
            n2 = _fbm(u, v, 16, 2, seed + 71)
            mortar_h = 1.0 if (y % max(size // 6, 1)) < 2 else 0.0
            stagger = (size // 6) if (row_idx % 2 == 1) else 0
            mortar_v = 1.0 if ((x + stagger) % max(size // 3, 1)) < 2 else 0.0
            mortar = max(mortar_h, mortar_v)
            shade = 0.78 + 0.44 * n1 - 0.24 * mortar
            sa.extend((
                _clamp_u8(c_stone[0] * shade + (n2 - 0.5) * 14),
                _clamp_u8(c_stone[1] * shade + (n2 - 0.5) * 12),
                _clamp_u8(c_stone[2] * shade + (n2 - 0.5) * 16),
            ))
            rg_s = _clamp_u8(192 + 44 * (1.0 - n1) + 20 * mortar)
            sr.extend((rg_s, rg_s, rg_s))

            rivet = 1.0 if (((x % 32) - 16) ** 2 + ((y % 32) - 16) ** 2) < 9 else 0.0
            ishade = 0.80 + 0.40 * n2 + 0.14 * rivet
            ia.extend((
                _clamp_u8(c_iron[0] * ishade + rivet * 18),
                _clamp_u8(c_iron[1] * ishade + rivet * 16),
                _clamp_u8(c_iron[2] * ishade + rivet * 20),
            ))
            rg_i = _clamp_u8(122 + 56 * (1.0 - n2) - 22 * rivet)
            ir.extend((rg_i, rg_i, rg_i))
        rows_sa.append(bytes(sa))
        rows_sr.append(bytes(sr))
        rows_ia.append(bytes(ia))
        rows_ir.append(bytes(ir))
    return {
        "gate_stone_albedo.png": _encode_png_rgb(size, size, rows_sa),
        "gate_stone_roughness.png": _encode_png_rgb(size, size, rows_sr),
        "gate_iron_albedo.png": _encode_png_rgb(size, size, rows_ia),
        "gate_iron_roughness.png": _encode_png_rgb(size, size, rows_ir),
    }


# --------------------------- Blender-only builders ---------------------------

def _hex_rgba(h: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), alpha)


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float = 0.05) -> Any:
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


def _make_untextured_mat(name: str, hex_code: str, emission_strength: float = 0.0, alpha: float = 1.0) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba(hex_code, alpha)
        bsdf.inputs["Roughness"].default_value = 0.45
        if alpha < 1.0 and "Alpha" in bsdf.inputs:
            bsdf.inputs["Alpha"].default_value = alpha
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


def _build_gate(mats: dict[str, Any], col: Any) -> list[Any]:
    objs: list[Any] = []
    # GatePlinth (strictly flush Z=0.000)
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.14), (11.20, 3.30, 0.28), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 0.36), (10.60, 2.70, 0.24), mat_idx=0)
    objs.append(_finalize_obj("GatePlinth", bm, (mats["stone"],), col, bevel=True))

    # GateArch (clear opening X in [-3.60, 3.60], Z in [0.48, 11.08])
    bm = bmesh.new()
    for sx in (-4.50, 4.50):
        trim_x = sx + 0.13 if sx > 0 else sx - 0.13
        _add_box(bm, (sx, 0.0, 5.42), (1.80, 2.20, 10.00), mat_idx=0)
        _add_box(bm, (trim_x, 0.0, 1.05), (2.06, 2.46, 1.24), mat_idx=0)
        _add_box(bm, (trim_x, 0.0, 9.95), (2.06, 2.46, 0.90), mat_idx=0)
        # Outer buttress rib
        _add_box(bm, (sx + (0.95 if sx > 0 else -0.95), 0.0, 4.20), (0.62, 1.48, 7.60), mat_idx=0)
    # Pointed gothic arch voussoirs meeting at keystone crown (Z=13.50)
    for side in (-1.0, 1.0):
        for i in range(5):
            t = i / 4.0
            ax = side * (4.10 - t * 3.55)
            az = 10.45 + t * 2.55
            tilt = side * (0.28 + t * 0.42)
            _add_box(bm, (ax, 0.0, az), (1.75, 2.18, 1.15), (0.0, tilt, 0.0), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 13.05), (1.35, 2.38, 1.50), mat_idx=0)
    objs.append(_finalize_obj("GateArch", bm, (mats["stone"],), col, bevel=True))

    # GateIronFrame
    bm = bmesh.new()
    for sx in (-3.65, 3.65):
        _add_box(bm, (sx, 0.0, 5.50), (0.28, 1.18, 10.16), mat_idx=0)
    for side in (-1.0, 1.0):
        _add_box(bm, (side * 2.05, 0.0, 11.42), (3.85, 1.16, 0.34), (0.0, side * 0.46, 0.0), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 12.25), (0.42, 0.62, 1.25), mat_idx=0)
    objs.append(_finalize_obj("GateIronFrame", bm, (mats["iron"],), col, bevel=True))

    # GateSconces
    bm = bmesh.new()
    for sx in (-4.50, 4.50):
        _add_box(bm, (sx, -1.16, 4.85), (0.26, 0.62, 0.24), mat_idx=0)
        _add_box(bm, (sx, -1.32, 5.25), (0.58, 0.58, 0.62), mat_idx=0)
        _add_box(bm, (sx, -1.32, 5.60), (0.72, 0.72, 0.18), mat_idx=0)
    objs.append(_finalize_obj("GateSconces", bm, (mats["iron"],), col, bevel=True))

    # GateSealGlow (untextured inner rune strips + glowing sconce flame inserts)
    bm = bmesh.new()
    for sx in (-3.60, 3.60):
        _add_box(bm, (sx, -0.45, 5.50), (0.14, 0.14, 9.96), mat_idx=0)
        _add_box(bm, (sx, 0.45, 5.50), (0.14, 0.14, 9.96), mat_idx=0)
    for side in (-1.0, 1.0):
        _add_box(bm, (side * 1.98, 0.0, 11.18), (3.55, 0.16, 0.14), (0.0, side * 0.46, 0.0), mat_idx=0)
    for sx in (-4.50, 4.50):
        _add_box(bm, (sx, -1.32, 5.26), (0.30, 0.30, 0.40), mat_idx=0)
    objs.append(_finalize_obj("GateSealGlow", bm, (mats["seal_glow"],), col))

    # Veil (pointed-arch flat portal sheet facing entrance -Y, Z=0.000 up to Z=12.35 apex)
    bm = bmesh.new()
    profile = [(-3.55, 0.00), (3.55, 0.00), (3.55, 10.65), (0.00, 12.35), (-3.55, 10.65)]
    front_v = [bm.verts.new((px, -0.04, pz)) for px, pz in profile]
    back_v = [bm.verts.new((px, 0.04, pz)) for px, pz in profile]
    bm.faces.new(front_v)
    bm.faces.new(list(reversed(back_v)))
    n = len(profile)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([front_v[i], back_v[i], back_v[j], front_v[j]])
    objs.append(_finalize_obj("Veil", bm, (mats["threshold"],), col))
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

    mats = {
        "stone": _make_textured_mat("gate_stone", tex_dir / "gate_stone_albedo.png", tex_dir / "gate_stone_roughness.png", metallic=0.04),
        "iron": _make_textured_mat("gate_iron", tex_dir / "gate_iron_albedo.png", tex_dir / "gate_iron_roughness.png", metallic=0.58),
        "seal_glow": _make_untextured_mat("gate_seal_glow", PALETTE["open_violet"], emission_strength=1.4),
        "threshold": _make_untextured_mat("gate_threshold", PALETTE["threshold_mist"], emission_strength=0.9, alpha=0.35),
    }

    col = bpy.data.collections.new("FloorAdvanceGate")
    bpy.context.scene.collection.children.link(col)
    objs = _build_gate(mats, col)
    tris = sum(len(o.data.polygons) for o in objs)
    min_z = min(min(v.co.z for v in o.data.vertices) for o in objs)

    blend_path = exp_dir / "floor_advance_gate_v1.blend"
    glb_path = exp_dir / "floor_advance_gate_v1.glb"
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
    p = argparse.ArgumentParser(description="Gothic Floor-Advance Gate procedural generator")
    p.add_argument("--out-dir", default="/tmp/ascend-test/floor_advance_gate")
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
