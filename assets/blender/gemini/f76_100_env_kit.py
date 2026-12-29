"""F76-F100 Fallen Kingdom / The Uncrowned Realm — Modular Environment Kit (Batch 5A).

Built per Joshua's expanded asset directive (#8192946006) & GPT-6.2 Realm Arc v1 (#8193521506):
  - Distinct ruined sovereign-marble architecture for Floors 76-100 (Fallen Kingdom leading to
    The Uncrowned at Floor 100 — permanent checkpoint).
  - Spoiler lock: NO false-summit or beyond-100 reveal text anywhere in this environment kit.
  - Zero overlap with F2-F5 rooms (#103/#106/#112/#115), F6-F25 Forgotten Depths (#152),
    F26-F50 Crimson Abyss (#154), F51-F75 Shattered Realm, or generic gothic kit (#117).

5 Reusable Modular Pieces (1,452 / 2,200 planned tris, 4 packed 256x256 pure-Python RGB PNGs):
  1. F76_100_SovereignColonnadeArch (332 tris) — fluted marble colonnade bay + ColonnadeVeinStrip
  2. F76_100_FallenObeliskSpire     (288 tris) — fractured royal obelisk landmark + ObeliskCrestBand
  3. F76_100_MarbleThroneTile       (200 tris) — inlaid sovereign marble slab (12x12, Z=0.0) + ThroneInlaySeam
  4. F76_100_UncrownedGateArch      (388 tris) — broken-crown F100 threshold gate + CrownlessSealArc
  5. F76_100_BrokenDaisBalustrade   (244 tris) — ruined marble court rail prop + DaisRailInlay

Untextured #FFFFFF accent slots (emission=0.0) tint cleanly to The Uncrowned boss hue #B8D4FF (PR #98).
Zero yellow/gold enemy tell hexes. Zero .luau, zero third-party deps, zero use_auto_smooth,
zero recalc_face_normals.

Offline check (plain Python 3, no Blender required):
    python3 assets/blender/gemini/validate_f76_100_env_kit.py
    python3 assets/blender/gemini/f76_100_env_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/f76_100_env_kit.py -- \
      --out-dir /tmp/ascend-test/f76_100_env_kit --seed 2026 --only all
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
TOTAL_TRIANGLE_BUDGET = 2200
TEXTURE_BUDGET = 4

PALETTE = {
    "pale_marble": "#C7CDD8",
    "ash_granite": "#3C404D",
    "dark_slate": "#20232C",
    "tarnished_silver": "#8B94A6",
    "uncrowned_hue": "#B8D4FF",  # Matches PR #98 The Uncrowned hue (NO yellow/gold)
    "uncrowned_core": "#EBF3FF",
}


@dataclass(frozen=True)
class ModuleSpec:
    module_id: str
    mesh_name: str
    role: str
    size_blender: tuple[float, float, float]
    beveled_boxes: int
    plain_boxes: int
    budget_tris: int
    always_visible: bool
    lod_far_hide_studs: int | None
    proxy_names: tuple[str, ...]
    accent_mesh: str
    note: str

    @property
    def planned_tris(self) -> int:
        return self.beveled_boxes * BEVEL_BOX_TRIS + self.plain_boxes * PLAIN_BOX_TRIS


MODULE_SPECS: tuple[ModuleSpec, ...] = (
    ModuleSpec(
        module_id="sovereign_colonnade_arch",
        mesh_name="F76_100_SovereignColonnadeArch",
        role="structural_wall",
        size_blender=(12.0, 3.2, 21.0),
        beveled_boxes=7,
        plain_boxes=2,
        budget_tris=480,
        always_visible=True,
        lod_far_hide_studs=None,
        proxy_names=("Proxy_ColonnadeWallL", "Proxy_ColonnadeWallR"),
        accent_mesh="ColonnadeVeinStrip",
        note="Tall ruined marble colonnade bay w/ recessed astral-silver inlay",
    ),
    ModuleSpec(
        module_id="fallen_obelisk_spire",
        mesh_name="F76_100_FallenObeliskSpire",
        role="landmark_prop",
        size_blender=(3.8, 3.8, 15.0),
        beveled_boxes=6,
        plain_boxes=2,
        budget_tris=420,
        always_visible=False,
        lod_far_hide_studs=120,
        proxy_names=("Proxy_ObeliskBase",),
        accent_mesh="ObeliskCrestBand",
        note="Weathered sovereign obelisk pillar w/ cracked silver collar",
    ),
    ModuleSpec(
        module_id="marble_throne_tile",
        mesh_name="F76_100_MarbleThroneTile",
        role="structural_floor",
        size_blender=(12.0, 12.0, 0.9),
        beveled_boxes=4,
        plain_boxes=2,
        budget_tris=320,
        always_visible=True,
        lod_far_hide_studs=None,
        proxy_names=("Proxy_MarbleSlab",),
        accent_mesh="ThroneInlaySeam",
        note="Inlaid marble dais floor slab flush at Z=0.000",
    ),
    ModuleSpec(
        module_id="uncrowned_gate_arch",
        mesh_name="F76_100_UncrownedGateArch",
        role="boss_landmark_gate",
        size_blender=(18.5, 4.4, 23.5),
        beveled_boxes=8,
        plain_boxes=3,
        budget_tris=560,
        always_visible=True,
        lod_far_hide_studs=None,
        proxy_names=("Proxy_ThroneJambL", "Proxy_ThroneJambR"),
        accent_mesh="CrownlessSealArc",
        note="Broken-arch F100 threshold gate echoing The Uncrowned (#98)",
    ),
    ModuleSpec(
        module_id="broken_dais_balustrade",
        mesh_name="F76_100_BrokenDaisBalustrade",
        role="edge_barrier_prop",
        size_blender=(8.0, 1.2, 4.4),
        beveled_boxes=5,
        plain_boxes=2,
        budget_tris=420,
        always_visible=False,
        lod_far_hide_studs=120,
        proxy_names=("Proxy_DaisRail",),
        accent_mesh="DaisRailInlay",
        note="Ruined marble court edge barrier w/ silver rail trim",
    ),
)


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def build_manifest() -> dict[str, Any]:
    mods_out = {
        m.module_id: {
            "meshName": m.mesh_name,
            "role": m.role,
            "sizeBlender": list(m.size_blender),
            "sizeRoblox": [m.size_blender[0], m.size_blender[2], m.size_blender[1]],
            "beveledBoxes": m.beveled_boxes,
            "plainBoxes": m.plain_boxes,
            "plannedTriangles": m.planned_tris,
            "triangleBudget": m.budget_tris,
            "alwaysVisible": m.always_visible,
            "lodFarHideStuds": m.lod_far_hide_studs,
            "collisionProxies": list(m.proxy_names),
            "proxiesExcludedFromGlb": True,
            "accentMesh": m.accent_mesh,
            "accentTextured": False,
            "accentEmissive": False,
            "accentRestingHex": "#FFFFFF",
            "accentRuntimeTintHex": PALETTE["uncrowned_hue"],
            "note": m.note,
        }
        for m in MODULE_SPECS
    }
    return {
        "packId": "f76_100_fallen_kingdom_env_kit_v1",
        "displayName": "Floors 76-100 Fallen Kingdom / The Uncrowned Modular Environment Kit v1",
        "realmBand": "F76-F100",
        "realmCanon": "Fallen Kingdom (GPT-6.2 #8193521506)",
        "bossCanon": "The Uncrowned (Floor 100 — permanent checkpoint)",
        "containsFalseSummitReveal": False,
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "scope": "ASSET_ONLY_NO_GAMEPLAY_INTEGRATION_NO_LUAU",
        "directiveRefs": ["#8192946006", "#8193521506"],
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "moduleCount": len(MODULE_SPECS),
        "totalPlannedTriangles": sum(m.planned_tris for m in MODULE_SPECS),
        "totalTriangleBudget": TOTAL_TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "textures": [
            "pale_marble_albedo.png",
            "ash_granite_albedo.png",
            "tarnished_silver_albedo.png",
            "f76_100_shared_roughness.png",
        ],
        "palette": PALETTE,
        "modules": mods_out,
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


def _gen_royal_albedo(size: int, c_pri_h: str, c_drk_h: str, c_vein_h: str, style: str, seed: int) -> bytes:
    cp, cd, cv = hex_to_rgb(c_pri_h), hex_to_rgb(c_drk_h), hex_to_rgb(c_vein_h)
    rows: list[bytes] = []
    step = max(8, size // 4)
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed)
            n2 = _fbm(u, v, 16, 2, seed + 53)
            # Soft marble veining distinguishes Fallen Kingdom from forged/crystal/fractured realms
            vein = abs(math.sin((u * 2.0 + v + n1 * 0.85) * math.pi)) < 0.08
            border = (x % step) < 2 or (y % step) < 2
            if style == "marble":
                r, g, b = (cd if border else (cv if vein else cp))
                mul = 0.80 + 0.32 * n1 + (n2 - 0.5) * 0.10
            elif style == "granite":
                r, g, b = (cv if border else cp)
                mul = 0.76 + 0.44 * n1
            else:
                r, g, b = (cv if vein else (cd if border else cp))
                mul = 0.78 + 0.40 * n1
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
            n1 = _fbm(u, v, 8, 3, seed + 109)
            seam = 1.0 if ((x % step) < 2 or (y % step) < 2) else 0.0
            val = _clamp_u8(88 + 70 * (1.0 - n1) + 42 * seam)
            row.extend((val, val, val))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    return {
        "pale_marble_albedo.png": _gen_royal_albedo(size, PALETTE["pale_marble"], PALETTE["tarnished_silver"], PALETTE["ash_granite"], "marble", seed + 13),
        "ash_granite_albedo.png": _gen_royal_albedo(size, PALETTE["ash_granite"], PALETTE["dark_slate"], PALETTE["tarnished_silver"], "granite", seed + 37),
        "tarnished_silver_albedo.png": _gen_royal_albedo(size, PALETTE["tarnished_silver"], PALETTE["ash_granite"], PALETTE["uncrowned_core"], "silver", seed + 61),
        "f76_100_shared_roughness.png": _gen_roughness(size, seed + 89),
    }


# --------------------------- Blender-only builders ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float = 0.20) -> Any:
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
        bsdf.inputs["Roughness"].default_value = 0.22
        bsdf.inputs["Metallic"].default_value = 0.05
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


def _make_proxy(name: str, center: Sequence[float], size: Sequence[float], proxy_col: Any) -> Any:
    bm = bmesh.new()
    _add_box(bm, center, size)
    obj = _finalize_obj(name, bm, (), proxy_col, bevel=False)
    obj.hide_render = True
    obj.hide_viewport = True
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


def _build_module(mid: str, mats: dict[str, Any], col: Any, proxy_col: Any) -> list[Any]:
    objs: list[Any] = []
    if mid == "sovereign_colonnade_arch":
        bm = bmesh.new()
        _add_box(bm, (-4.6, 0.0, 0.7), (2.8, 3.2, 1.4))
        _add_box(bm, (4.6, 0.0, 0.7), (2.8, 3.2, 1.4))
        _add_box(bm, (-4.6, 0.0, 10.2), (2.2, 2.4, 17.6))
        _add_box(bm, (4.6, 0.0, 10.2), (2.2, 2.4, 17.6))
        _add_box(bm, (0.0, 0.0, 19.6), (12.0, 3.2, 2.4))
        _add_box(bm, (-2.6, 0.0, 17.8), (3.4, 2.0, 1.4))
        _add_box(bm, (2.6, 0.0, 17.8), (3.4, 2.0, 1.4))
        objs.append(_finalize_obj("F76_100_SovereignColonnadeArch", bm, (mats["marble"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (-3.45, 0.0, 10.0), (0.28, 0.42, 14.0))
        _add_box(bm_e, (3.45, 0.0, 10.0), (0.28, 0.42, 14.0))
        objs.append(_finalize_obj("ColonnadeVeinStrip", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_ColonnadeWallL", (-4.6, 0.0, 10.5), (2.8, 3.2, 21.0), proxy_col)
        _make_proxy("Proxy_ColonnadeWallR", (4.6, 0.0, 10.5), (2.8, 3.2, 21.0), proxy_col)
    elif mid == "fallen_obelisk_spire":
        bm = bmesh.new()
        _add_box(bm, (0.0, 0.0, 0.7), (3.8, 3.8, 1.4))
        _add_box(bm, (0.0, 0.0, 5.4), (2.2, 2.2, 8.0))
        _add_box(bm, (0.0, 0.0, 10.8), (1.7, 1.7, 3.2))
        _add_box(bm, (0.0, 0.0, 13.7), (1.1, 1.1, 2.6), (0.0, 0.0, math.pi * 0.25))
        _add_box(bm, (-1.2, 0.0, 2.2), (0.6, 1.4, 1.8))
        _add_box(bm, (1.2, 0.0, 2.2), (0.6, 1.4, 1.8))
        objs.append(_finalize_obj("F76_100_FallenObeliskSpire", bm, (mats["granite"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (0.0, 0.0, 9.3), (2.05, 2.05, 0.36))
        _add_box(bm_e, (0.0, 0.0, 12.4), (1.45, 1.45, 0.30))
        objs.append(_finalize_obj("ObeliskCrestBand", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_ObeliskBase", (0.0, 0.0, 7.5), (3.6, 3.6, 15.0), proxy_col)
    elif mid == "marble_throne_tile":
        bm = bmesh.new()
        _add_box(bm, (0.0, 0.0, -0.45), (12.0, 12.0, 0.9))
        _add_box(bm, (-4.0, 0.0, 0.04), (3.6, 11.4, 0.08))
        _add_box(bm, (4.0, 0.0, 0.04), (3.6, 11.4, 0.08))
        _add_box(bm, (0.0, 0.0, 0.04), (3.2, 11.4, 0.08))
        objs.append(_finalize_obj("F76_100_MarbleThroneTile", bm, (mats["marble"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (-1.9, 0.0, 0.02), (0.28, 11.4, 0.04))
        _add_box(bm_e, (1.9, 0.0, 0.02), (0.28, 11.4, 0.04))
        objs.append(_finalize_obj("ThroneInlaySeam", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_MarbleSlab", (0.0, 0.0, -0.45), (12.0, 12.0, 0.9), proxy_col)
    elif mid == "uncrowned_gate_arch":
        bm = bmesh.new()
        _add_box(bm, (-7.5, 0.0, 10.2), (3.5, 4.2, 20.4))
        _add_box(bm, (7.5, 0.0, 10.2), (3.5, 4.2, 20.4))
        _add_box(bm, (-7.5, 0.0, 0.7), (4.6, 4.8, 1.4))
        _add_box(bm, (7.5, 0.0, 0.7), (4.6, 4.8, 1.4))
        _add_box(bm, (0.0, 0.0, 21.4), (18.5, 4.4, 2.8))
        _add_box(bm, (-3.4, -0.3, 18.2), (5.6, 2.8, 1.8), (0.0, 0.42, 0.0))
        _add_box(bm, (3.4, -0.3, 18.2), (5.6, 2.8, 1.8), (0.0, -0.42, 0.0))
        _add_box(bm, (0.0, -0.4, 23.0), (5.2, 1.8, 1.0))  # flat crownless brow
        objs.append(_finalize_obj("F76_100_UncrownedGateArch", bm, (mats["silver"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (-5.5, -0.2, 9.8), (0.35, 0.50, 13.8))
        _add_box(bm_e, (5.5, -0.2, 9.8), (0.35, 0.50, 13.8))
        _add_box(bm_e, (0.0, -0.4, 21.9), (6.2, 0.50, 0.45))
        objs.append(_finalize_obj("CrownlessSealArc", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_ThroneJambL", (-7.5, 0.0, 10.2), (3.5, 4.2, 20.4), proxy_col)
        _make_proxy("Proxy_ThroneJambR", (7.5, 0.0, 10.2), (3.5, 4.2, 20.4), proxy_col)
    else:
        bm = bmesh.new()
        _add_box(bm, (-3.6, 0.0, 2.2), (0.95, 1.1, 4.4))
        _add_box(bm, (3.6, 0.0, 2.2), (0.95, 1.1, 4.4))
        _add_box(bm, (0.0, 0.0, 3.6), (6.6, 0.50, 0.46))
        _add_box(bm, (0.0, 0.0, 1.8), (6.6, 0.36, 0.36))
        _add_box(bm, (0.0, 0.0, 0.35), (8.0, 1.2, 0.7))
        objs.append(_finalize_obj("F76_100_BrokenDaisBalustrade", bm, (mats["marble"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (-1.9, 0.0, 2.7), (0.30, 0.34, 1.4))
        _add_box(bm_e, (1.9, 0.0, 2.7), (0.30, 0.34, 1.4))
        objs.append(_finalize_obj("DaisRailInlay", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_DaisRail", (0.0, 0.0, 2.2), (8.0, 1.2, 4.4), proxy_col)
    return objs


def _generate(out_dir: Path, seed: int, only: str) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender (bpy) required; use --print-manifest-json offline.")
    _clear_scene()
    tex_dir = out_dir / "textures"
    exp_dir = out_dir / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True)
    exp_dir.mkdir(parents=True, exist_ok=True)

    pngs = generate_texture_pngs(size=256, seed=seed)
    for fn, data in pngs.items():
        (tex_dir / fn).write_bytes(data)

    rough = tex_dir / "f76_100_shared_roughness.png"
    mats = {
        "marble": _make_textured_mat("f76_100_marble", tex_dir / "pale_marble_albedo.png", rough, metallic=0.08),
        "granite": _make_textured_mat("f76_100_granite", tex_dir / "ash_granite_albedo.png", rough, metallic=0.14),
        "silver": _make_textured_mat("f76_100_silver", tex_dir / "tarnished_silver_albedo.png", rough, metallic=0.48),
        "white": _make_untextured_white_mat("f76_100_accent_white"),
    }

    selected = [m.module_id for m in MODULE_SPECS] if only == "all" else [only]
    proxy_col = bpy.data.collections.new("CollisionProxies")
    bpy.context.scene.collection.children.link(proxy_col)
    built: dict[str, Any] = {}
    for mid in selected:
        col = bpy.data.collections.new(mid)
        bpy.context.scene.collection.children.link(col)
        objs = _build_module(mid, mats, col, proxy_col)
        tris = sum(len(o.data.polygons) for o in objs)
        glb_path = exp_dir / f"{mid}_v1.glb"
        _safe_gltf(glb_path, objs)
        built[mid] = {"measuredTriangles": tris, "objects": len(objs), "glb": str(glb_path)}

    blend_path = exp_dir / "f76_100_fallen_kingdom_env_kit_v1.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    manifest = build_manifest()
    manifest["status"] = "GENERATED_IN_BLENDER"
    manifest["builtModules"] = built
    manifest["files"] = {"blend": str(blend_path), "textures": sorted(pngs.keys())}
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser(description="ASCEND F76-F100 Fallen Kingdom Modular Environment Kit")
    p.add_argument("--out-dir", default="/tmp/ascend-test/f76_100_env_kit")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--only", choices=("all", *[m.module_id for m in MODULE_SPECS]), default="all")
    p.add_argument("--print-manifest-json", action="store_true")
    return p.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    if args.print_manifest_json:
        print(json.dumps(build_manifest(), indent=2))
        return
    manifest = _generate(Path(args.out_dir), args.seed, args.only)
    print(json.dumps({"packId": manifest["packId"], "builtModules": manifest["builtModules"]}, indent=2))


if __name__ == "__main__":
    main()
