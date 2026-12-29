"""F26-F50 Crimson Abyss / Glasscrown Realm — Modular Environment Kit (Batch 3A).

Built per Joshua's expanded asset directive (#8192946006) & GPT-6.2 Realm Arc v1 (#8193521506):
  - Distinct ruined crystal-court architecture for Floors 26-50 (Crimson Abyss leading to
    Glasscrown at Floor 50 — permanent checkpoint; F100 reveal strictly unmentioned).
  - Zero overlap with F2-F5 rooms (#103/#106/#112/#115), F6-F25 Forgotten Depths (#152),
    or generic gothic kit (#117).

5 Reusable Modular Pieces (1,464 / 2,200 planned tris, 4 packed 256x256 pure-Python RGB PNGs):
  1. F26_50_CrystalFacetArch    (332 tris) — obsidian pointed-facet wall bay + CrystalVeinStrip
  2. F26_50_CrimsonPrismSpire   (288 tris) — fractured crystal landmark pillar + PrismShardCore
  3. F26_50_ObsidianCourtTile   (200 tris) — polished obsidian court slab (12x12, Z=0.0) + CrystalFissure
  4. F26_50_GlasscrownGateArch  (388 tris) — crowned shard-arch F50 approach gate + GlassSealShard
  5. F26_50_ShatteredBalustrade (256 tris) — ruined crystal-court edge rail prop

Untextured #FFFFFF accent slots (emission=0.0) tint cleanly to Glasscrown boss hue #E04A7A (PR #98).
Zero yellow/gold enemy tell hexes. Zero .luau, zero third-party deps, zero use_auto_smooth,
zero recalc_face_normals.

Offline check (plain Python 3, no Blender required):
    python3 assets/blender/gemini/validate_f26_50_env_kit.py
    python3 assets/blender/gemini/f26_50_env_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/f26_50_env_kit.py -- \
      --out-dir /tmp/ascend-test/f26_50_env_kit --seed 2026 --only all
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
    "obsidian": "#2A2434",
    "obsidian_dark": "#191522",
    "quartz_trim": "#8D86A0",
    "glasscrown_hue": "#E04A7A",  # Matches PR #98 Glasscrown hue (NO yellow/gold)
    "glasscrown_core": "#FFD0E0",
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
        module_id="crystal_facet_arch",
        mesh_name="F26_50_CrystalFacetArch",
        role="structural_wall",
        size_blender=(12.0, 3.0, 19.0),
        beveled_boxes=7,
        plain_boxes=2,
        budget_tris=480,
        always_visible=True,
        lod_far_hide_studs=None,
        proxy_names=("Proxy_CrystalWall",),
        accent_mesh="CrystalVeinStrip",
        note="Faceted obsidian wall bay w/ recessed crimson crystal conduits",
    ),
    ModuleSpec(
        module_id="crimson_prism_spire",
        mesh_name="F26_50_CrimsonPrismSpire",
        role="landmark_prop",
        size_blender=(3.6, 3.6, 13.5),
        beveled_boxes=6,
        plain_boxes=2,
        budget_tris=420,
        always_visible=False,
        lod_far_hide_studs=120,
        proxy_names=("Proxy_PrismBase",),
        accent_mesh="PrismShardCore",
        note="Shattered obsidian spire cradling twin tilted crimson prisms",
    ),
    ModuleSpec(
        module_id="obsidian_court_tile",
        mesh_name="F26_50_ObsidianCourtTile",
        role="structural_floor",
        size_blender=(12.0, 12.0, 0.8),
        beveled_boxes=4,
        plain_boxes=2,
        budget_tris=320,
        always_visible=True,
        lod_far_hide_studs=None,
        proxy_names=("Proxy_CourtSlab",),
        accent_mesh="CrystalFissure",
        note="Obsidian court floor slab flush at Z=0.000 w/ diagonal crystal channels",
    ),
    ModuleSpec(
        module_id="glasscrown_gate_arch",
        mesh_name="F26_50_GlasscrownGateArch",
        role="boss_landmark_gate",
        size_blender=(17.0, 4.2, 21.5),
        beveled_boxes=8,
        plain_boxes=3,
        budget_tris=560,
        always_visible=True,
        lod_far_hide_studs=None,
        proxy_names=("Proxy_GlassJambL", "Proxy_GlassJambR"),
        accent_mesh="GlassSealShard",
        note="Crowned shard-arch F50 threshold gate echoing Glasscrown (#98)",
    ),
    ModuleSpec(
        module_id="shattered_balustrade",
        mesh_name="F26_50_ShatteredBalustrade",
        role="edge_barrier_prop",
        size_blender=(8.0, 1.2, 4.2),
        beveled_boxes=5,
        plain_boxes=3,
        budget_tris=420,
        always_visible=False,
        lod_far_hide_studs=120,
        proxy_names=("Proxy_GlassRail",),
        accent_mesh="RailPrismTick",
        note="Ruined crystal-court edge rail w/ inlaid shard markers",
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
            "accentRuntimeTintHex": PALETTE["glasscrown_hue"],
            "note": m.note,
        }
        for m in MODULE_SPECS
    }
    return {
        "packId": "f26_50_crimson_abyss_env_kit_v1",
        "displayName": "Floors 26-50 Crimson Abyss / Glasscrown Modular Environment Kit v1",
        "realmBand": "F26-F50",
        "realmCanon": "Crimson Abyss (GPT-6.2 #8193521506)",
        "bossCanon": "Glasscrown (Floor 50 — permanent checkpoint; F100 reveal strictly unmentioned)",
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "scope": "ASSET_ONLY_NO_GAMEPLAY_INTEGRATION_NO_LUAU",
        "directiveRefs": ["#8192946006", "#8193521506"],
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "moduleCount": len(MODULE_SPECS),
        "totalPlannedTriangles": sum(m.planned_tris for m in MODULE_SPECS),
        "totalTriangleBudget": TOTAL_TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "textures": [
            "obsidian_court_albedo.png",
            "quartz_trim_albedo.png",
            "crimson_crystal_albedo.png",
            "f26_50_shared_roughness.png",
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


def _gen_facet_albedo(size: int, c_pri_h: str, c_drk_h: str, c_trm_h: str, style: str, seed: int) -> bytes:
    cp, cd, ct = hex_to_rgb(c_pri_h), hex_to_rgb(c_drk_h), hex_to_rgb(c_trm_h)
    rows: list[bytes] = []
    step = max(8, size // 4)
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed)
            diag = abs((x - y) % step) < 2 or abs((x + y) % step) < 2
            if style == "obsidian":
                r, g, b = (cd if diag else cp)
                mul = 0.78 + 0.48 * n1
            elif style == "quartz":
                edge = (x % step) < 2 or (y % step) < 2
                r, g, b = (ct if not edge else cp)
                mul = 0.80 + 0.38 * n1
            else:
                r, g, b = (ct if diag else cp)
                mul = 0.76 + 0.50 * n1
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
            n1 = _fbm(u, v, 8, 3, seed + 101)
            diag = 1.0 if abs((x - y) % step) < 2 else 0.0
            val = _clamp_u8(78 + 72 * (1.0 - n1) + 34 * diag)
            row.extend((val, val, val))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    return {
        "obsidian_court_albedo.png": _gen_facet_albedo(size, PALETTE["obsidian"], PALETTE["obsidian_dark"], PALETTE["quartz_trim"], "obsidian", seed + 17),
        "quartz_trim_albedo.png": _gen_facet_albedo(size, PALETTE["obsidian"], PALETTE["obsidian_dark"], PALETTE["quartz_trim"], "quartz", seed + 31),
        "crimson_crystal_albedo.png": _gen_facet_albedo(size, PALETTE["obsidian"], PALETTE["obsidian_dark"], PALETTE["glasscrown_hue"], "crystal", seed + 53),
        "f26_50_shared_roughness.png": _gen_roughness(size, seed + 79),
    }


# --------------------------- Blender-only builders ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float = 0.25) -> Any:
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
        bsdf.inputs["Roughness"].default_value = 0.20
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
    if mid == "crystal_facet_arch":
        bm = bmesh.new()
        _add_box(bm, (0.0, 0.0, 0.6), (12.0, 3.0, 1.2))
        _add_box(bm, (-4.6, 0.0, 9.4), (2.6, 2.6, 16.4))
        _add_box(bm, (4.6, 0.0, 9.4), (2.6, 2.6, 16.4))
        _add_box(bm, (0.0, 0.8, 9.4), (7.0, 1.0, 16.4))
        _add_box(bm, (0.0, 0.0, 17.8), (12.0, 3.0, 2.4))
        _add_box(bm, (-2.0, -0.4, 14.8), (3.8, 1.8, 1.6), (0.0, 0.56, 0.0))
        _add_box(bm, (2.0, -0.4, 14.8), (3.8, 1.8, 1.6), (0.0, -0.56, 0.0))
        objs.append(_finalize_obj("F26_50_CrystalFacetArch", bm, (mats["obsidian"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (-1.8, 0.1, 8.2), (0.35, 0.45, 9.4))
        _add_box(bm_e, (1.8, 0.1, 8.2), (0.35, 0.45, 9.4))
        objs.append(_finalize_obj("CrystalVeinStrip", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_CrystalWall", (0.0, 0.0, 9.5), (12.0, 3.0, 19.0), proxy_col)
    elif mid == "crimson_prism_spire":
        bm = bmesh.new()
        _add_box(bm, (0.0, 0.0, 0.6), (3.6, 3.6, 1.2))
        _add_box(bm, (0.0, 0.0, 5.2), (1.8, 1.8, 8.0))
        _add_box(bm, (-1.1, 0.0, 6.2), (0.6, 1.2, 6.4), (0.0, -0.14, 0.0))
        _add_box(bm, (1.1, 0.0, 6.2), (0.6, 1.2, 6.4), (0.0, 0.14, 0.0))
        _add_box(bm, (0.0, 0.0, 10.6), (2.4, 2.4, 1.4))
        _add_box(bm, (0.0, 0.0, 12.2), (1.2, 1.2, 2.6), (0.0, 0.0, math.pi * 0.25))
        objs.append(_finalize_obj("F26_50_CrimsonPrismSpire", bm, (mats["quartz"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (-0.7, -0.8, 9.4), (0.55, 0.55, 3.6), (0.12, -0.18, 0.0))
        _add_box(bm_e, (0.7, 0.8, 9.4), (0.55, 0.55, 3.6), (-0.12, 0.18, 0.0))
        objs.append(_finalize_obj("PrismShardCore", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_PrismBase", (0.0, 0.0, 6.75), (3.2, 3.2, 13.5), proxy_col)
    elif mid == "obsidian_court_tile":
        bm = bmesh.new()
        _add_box(bm, (0.0, 0.0, -0.4), (12.0, 12.0, 0.8))
        _add_box(bm, (-4.2, 0.0, 0.04), (3.2, 11.6, 0.08))
        _add_box(bm, (4.2, 0.0, 0.04), (3.2, 11.6, 0.08))
        _add_box(bm, (0.0, 0.0, 0.04), (3.2, 11.6, 0.08))
        objs.append(_finalize_obj("F26_50_ObsidianCourtTile", bm, (mats["obsidian"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (0.0, 0.0, 0.02), (0.35, 11.4, 0.04), (0.0, 0.0, math.pi * 0.25))
        _add_box(bm_e, (0.0, 0.0, 0.02), (0.35, 11.4, 0.04), (0.0, 0.0, -math.pi * 0.25))
        objs.append(_finalize_obj("CrystalFissure", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_CourtSlab", (0.0, 0.0, -0.4), (12.0, 12.0, 0.8), proxy_col)
    elif mid == "glasscrown_gate_arch":
        bm = bmesh.new()
        _add_box(bm, (-6.8, 0.0, 9.5), (3.2, 4.0, 19.0))
        _add_box(bm, (6.8, 0.0, 9.5), (3.2, 4.0, 19.0))
        _add_box(bm, (-6.8, 0.0, 0.6), (4.2, 4.6, 1.2))
        _add_box(bm, (6.8, 0.0, 0.6), (4.2, 4.6, 1.2))
        _add_box(bm, (0.0, 0.0, 19.4), (17.0, 4.2, 3.0))
        _add_box(bm, (-2.8, -0.3, 16.4), (5.4, 2.8, 2.0), (0.0, 0.56, 0.0))
        _add_box(bm, (2.8, -0.3, 16.4), (5.4, 2.8, 2.0), (0.0, -0.56, 0.0))
        _add_box(bm, (0.0, -0.4, 20.8), (4.8, 1.6, 1.4))
        objs.append(_finalize_obj("F26_50_GlasscrownGateArch", bm, (mats["crystal"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (-4.9, -0.2, 9.2), (0.35, 0.45, 12.2))
        _add_box(bm_e, (4.9, -0.2, 9.2), (0.35, 0.45, 12.2))
        _add_box(bm_e, (0.0, -0.4, 21.1), (0.90, 0.55, 2.6))
        objs.append(_finalize_obj("GlassSealShard", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_GlassJambL", (-6.8, 0.0, 9.5), (3.2, 4.0, 19.0), proxy_col)
        _make_proxy("Proxy_GlassJambR", (6.8, 0.0, 9.5), (3.2, 4.0, 19.0), proxy_col)
    else:
        bm = bmesh.new()
        _add_box(bm, (-3.6, 0.0, 2.1), (0.85, 0.95, 4.2))
        _add_box(bm, (3.6, 0.0, 2.1), (0.85, 0.95, 4.2))
        _add_box(bm, (0.0, 0.0, 3.3), (6.5, 0.42, 0.42))
        _add_box(bm, (0.0, 0.0, 1.7), (6.5, 0.34, 0.34))
        _add_box(bm, (0.0, 0.0, 0.3), (7.9, 1.1, 0.6))
        objs.append(_finalize_obj("F26_50_ShatteredBalustrade", bm, (mats["quartz"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (-1.8, 0.0, 2.5), (0.28, 0.28, 1.4))
        _add_box(bm_e, (0.0, 0.0, 2.5), (0.28, 0.28, 1.8))
        _add_box(bm_e, (1.8, 0.0, 2.5), (0.28, 0.28, 1.4))
        objs.append(_finalize_obj("RailPrismTick", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_GlassRail", (0.0, 0.0, 2.1), (8.0, 1.2, 4.2), proxy_col)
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

    rough = tex_dir / "f26_50_shared_roughness.png"
    mats = {
        "obsidian": _make_textured_mat("f26_50_obsidian", tex_dir / "obsidian_court_albedo.png", rough, metallic=0.18),
        "quartz": _make_textured_mat("f26_50_quartz", tex_dir / "quartz_trim_albedo.png", rough, metallic=0.36),
        "crystal": _make_textured_mat("f26_50_crystal", tex_dir / "crimson_crystal_albedo.png", rough, metallic=0.22),
        "white": _make_untextured_white_mat("f26_50_accent_white"),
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

    blend_path = exp_dir / "f26_50_crimson_abyss_env_kit_v1.blend"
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
    p = argparse.ArgumentParser(description="ASCEND F26-F50 Crimson Abyss Modular Environment Kit")
    p.add_argument("--out-dir", default="/tmp/ascend-test/f26_50_env_kit")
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
