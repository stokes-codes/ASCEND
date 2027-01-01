"""F6-F25 Ashen Forge / Cinderlock Realm — Modular Environment Kit (Batch 1).

Built per Joshua's expanded asset-production directive (#8192946006, post-F5 asset hold lifted for
asset/animation authoring ONLY — zero gameplay integration, zero live changes, zero uploads):
  - Distinct realm architecture for Floors 6-25 (Ashen Forge leading to Cinderlock at Floor 25).
  - Zero overlap with F2-F5 room scripts (#103/#106/#112/#115), generic gothic kit (#117),
    or F6-F25 Batch 1 enemy scripts (#126).

5 Reusable Modular Pieces (1,392 / 2,080 planned tris, 4 packed 256x256 pure-Python RGB PNGs):
  1. F6_25_AshenArchSegment   (320 tris) — recessed furnace flue wall bay (12W x 18H x 2.8D)
  2. F6_25_EmberBrazierPillar (276 tris) — forged basalt/iron brazier pillar + EmberCore (#FF5C1C)
  3. F6_25_FurnaceFloorTile   (200 tris) — slotted basalt grating tile (12x12, Z=0.0) + SlagGlow (#B8381A)
  4. F6_25_CinderlockGateFrame(376 tris) — monumental F25 approach gate (16W x 20H x 4D) + GateRuneSeal (#E85A3A)
  5. F6_25_SlagChainBarrier   (220 tris) — suspended forged-iron balustrade prop for abyss edges

Self-contained: zero third-party deps, zero use_auto_smooth, zero recalc_face_normals,
zero yellow/gold enemy tell hexes.

Offline check (plain Python 3, no Blender required):
    python3 assets/blender/gemini/validate_f6_25_env_kit.py
    python3 assets/blender/gemini/f6_25_env_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/f6_25_env_kit.py -- \
      --out-dir /tmp/ascend-test/f6_25_env_kit --seed 2026 --only all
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
TOTAL_TRIANGLE_BUDGET = 2080
TEXTURE_BUDGET = 4

PALETTE = {
    "basalt": "#3E383C",
    "basalt_dark": "#262226",
    "forged_iron": "#4B4448",
    "soot_trim": "#6B5752",
    "ember_accent": "#FF5C1C",     # matches #149 Flame hue
    "slag_deep": "#B8381A",        # recessed slag channel hue
    "cinderlock_hue": "#E85A3A",   # matches PR #98 Cinderlock boss hue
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
    accent_mesh: str | None
    accent_tint_hex: str | None
    note: str

    @property
    def planned_tris(self) -> int:
        return self.beveled_boxes * BEVEL_BOX_TRIS + self.plain_boxes * PLAIN_BOX_TRIS


MODULE_SPECS: tuple[ModuleSpec, ...] = (
    ModuleSpec(
        module_id="ashen_arch_segment",
        mesh_name="F6_25_AshenArchSegment",
        role="structural_wall",
        size_blender=(12.0, 2.8, 18.0),
        beveled_boxes=7,
        plain_boxes=1,
        budget_tris=480,
        always_visible=True,
        lod_far_hide_studs=None,
        proxy_names=("Proxy_ArchWall",),
        accent_mesh="FlueEmberStrip",
        accent_tint_hex="#B8381A",
        note="Modular wall bay w/ recessed furnace flue arch & narrow ember vent",
    ),
    ModuleSpec(
        module_id="ember_brazier_pillar",
        mesh_name="F6_25_EmberBrazierPillar",
        role="landmark_prop",
        size_blender=(3.2, 3.2, 11.5),
        beveled_boxes=6,
        plain_boxes=1,
        budget_tris=400,
        always_visible=False,
        lod_far_hide_studs=120,
        proxy_names=("Proxy_BrazierBase",),
        accent_mesh="BrazierEmberCore",
        accent_tint_hex="#FF5C1C",
        note="Forged basalt/iron brazier pillar (zero baked PointLight; runtime light optional high preset)",
    ),
    ModuleSpec(
        module_id="furnace_floor_tile",
        mesh_name="F6_25_FurnaceFloorTile",
        role="structural_floor",
        size_blender=(12.0, 12.0, 0.8),
        beveled_boxes=4,
        plain_boxes=2,
        budget_tris=320,
        always_visible=True,
        lod_far_hide_studs=None,
        proxy_names=("Proxy_FloorSlab",),
        accent_mesh="SlagChannelGlow",
        accent_tint_hex="#B8381A",
        note="Slotted basalt grating tile flush at Z=0.000 w/ deep recessed slag vents",
    ),
    ModuleSpec(
        module_id="cinderlock_gate_frame",
        mesh_name="F6_25_CinderlockGateFrame",
        role="boss_landmark_gate",
        size_blender=(16.0, 4.0, 20.0),
        beveled_boxes=8,
        plain_boxes=2,
        budget_tris=560,
        always_visible=True,
        lod_far_hide_studs=None,
        proxy_names=("Proxy_GateJambL", "Proxy_GateJambR"),
        accent_mesh="GateRuneSeal",
        accent_tint_hex="#E85A3A",
        note="Monumental F25 approach arch echoing Cinderlock (#98) hue; 9.6-stud clear opening",
    ),
    ModuleSpec(
        module_id="slag_chain_barrier",
        mesh_name="F6_25_SlagChainBarrier",
        role="edge_barrier_prop",
        size_blender=(8.0, 1.0, 3.8),
        beveled_boxes=5,
        plain_boxes=0,
        budget_tris=320,
        always_visible=False,
        lod_far_hide_studs=120,
        proxy_names=("Proxy_Barrier",),
        accent_mesh=None,
        accent_tint_hex=None,
        note="Forged-iron stanchion & chain barrier framing drop-offs (zero collision gap)",
    ),
)


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def build_manifest() -> dict[str, Any]:
    mods_out: dict[str, Any] = {}
    for m in MODULE_SPECS:
        mods_out[m.module_id] = {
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
            "accentTextured": False if m.accent_mesh else None,
            "accentEmissive": False if m.accent_mesh else None,
            "accentRestingHex": "#FFFFFF" if m.accent_mesh else None,
            "accentRuntimeTintHex": m.accent_tint_hex,
            "note": m.note,
        }
    return {
        "packId": "f6_25_ashen_forge_env_kit_v1",
        "displayName": "Floors 6-25 Ashen Forge / Cinderlock Modular Environment Kit v1",
        "realmBand": "F6-F25",
        "bossCanon": "Cinderlock (Floor 25 — permanent checkpoint; F100 false summit strictly unmentioned)",
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "scope": "ASSET_ONLY_NO_GAMEPLAY_INTEGRATION_NO_LUAU",
        "directiveRef": "#8192946006",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "moduleCount": len(MODULE_SPECS),
        "totalPlannedTriangles": sum(m.planned_tris for m in MODULE_SPECS),
        "totalTriangleBudget": TOTAL_TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "textures": [
            "basalt_ash_albedo.png",
            "forged_iron_albedo.png",
            "slag_grate_albedo.png",
            "f6_25_shared_roughness.png",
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


def _gen_albedo(size: int, c_pri_h: str, c_drk_h: str, c_trm_h: str, pattern: str, seed: int) -> bytes:
    cp, cd, ct = hex_to_rgb(c_pri_h), hex_to_rgb(c_drk_h), hex_to_rgb(c_trm_h)
    rows: list[bytes] = []
    step = max(8, size // 4)
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed)
            n2 = _fbm(u, v, 16, 2, seed + 53)
            if pattern == "basalt":
                seam = 1.0 if ((y % step) < 2 or ((x + (y // step) * (step // 2)) % step) < 2) else 0.0
                r, g, b = (cd if seam > 0.5 else cp)
                mul = (0.76 + 0.44 * n1) if seam < 0.5 else (0.75 + 0.25 * n2)
            elif pattern == "iron":
                rivet = 1.0 if (y % step in (3, 4) and x % max(8, size // 8) in (3, 4)) else 0.0
                seam = 1.0 if ((x % step) < 2 or (y % step) < 2) else 0.0
                r, g, b = (ct if rivet > 0.5 else (cd if seam > 0.5 else cp))
                mul = 0.80 + 0.40 * n1
            else:
                slot = 1.0 if ((x % max(6, size // 8)) < 3 and (y % max(8, size // 4)) >= 2) else 0.0
                r, g, b = (cd if slot > 0.5 else cp)
                mul = 0.72 + 0.48 * n1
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
            n1 = _fbm(u, v, 8, 3, seed + 91)
            seam = 1.0 if ((x % step) < 2 or (y % step) < 2) else 0.0
            val = _clamp_u8(140 + 70 * (1.0 - n1) + 25 * seam)
            row.extend((val, val, val))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    return {
        "basalt_ash_albedo.png": _gen_albedo(size, PALETTE["basalt"], PALETTE["basalt_dark"], PALETTE["soot_trim"], "basalt", seed + 11),
        "forged_iron_albedo.png": _gen_albedo(size, PALETTE["forged_iron"], PALETTE["basalt_dark"], PALETTE["soot_trim"], "iron", seed + 29),
        "slag_grate_albedo.png": _gen_albedo(size, PALETTE["basalt"], PALETTE["basalt_dark"], PALETTE["soot_trim"], "grate", seed + 47),
        "f6_25_shared_roughness.png": _gen_roughness(size, seed + 67),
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
    if mid == "ashen_arch_segment":
        bm = bmesh.new()
        _add_box(bm, (0.0, 0.0, 0.6), (12.0, 2.8, 1.2))      # plinth
        _add_box(bm, (-4.6, 0.0, 9.0), (2.8, 2.4, 15.6))    # pier L
        _add_box(bm, (4.6, 0.0, 9.0), (2.8, 2.4, 15.6))     # pier R
        _add_box(bm, (0.0, 0.7, 9.0), (6.8, 1.0, 15.6))     # recessed back
        _add_box(bm, (0.0, 0.0, 16.8), (12.0, 2.8, 2.4))    # cornice
        _add_box(bm, (-1.8, -0.3, 14.0), (3.4, 1.8, 1.8), (0.0, 0.42, 0.0))
        _add_box(bm, (1.8, -0.3, 14.0), (3.4, 1.8, 1.8), (0.0, -0.42, 0.0))
        objs.append(_finalize_obj("F6_25_AshenArchSegment", bm, (mats["basalt"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (0.0, 0.1, 7.6), (0.7, 0.25, 7.8))
        objs.append(_finalize_obj("FlueEmberStrip", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_ArchWall", (0.0, 0.0, 9.0), (12.0, 2.8, 18.0), proxy_col)
    elif mid == "ember_brazier_pillar":
        bm = bmesh.new()
        _add_box(bm, (0.0, 0.0, 0.5), (3.2, 3.2, 1.0))
        _add_box(bm, (0.0, 0.0, 4.8), (1.9, 1.9, 7.6))
        _add_box(bm, (0.0, 0.0, 9.1), (2.8, 2.8, 1.0))
        _add_box(bm, (-1.1, 0.0, 10.4), (0.4, 2.0, 1.6))
        _add_box(bm, (1.1, 0.0, 10.4), (0.4, 2.0, 1.6))
        _add_box(bm, (0.0, 0.0, 11.2), (2.6, 2.6, 0.5))
        objs.append(_finalize_obj("F6_25_EmberBrazierPillar", bm, (mats["iron"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (0.0, 0.0, 10.2), (1.3, 1.3, 1.2))
        objs.append(_finalize_obj("BrazierEmberCore", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_BrazierBase", (0.0, 0.0, 5.75), (3.0, 3.0, 11.5), proxy_col)
    elif mid == "furnace_floor_tile":
        bm = bmesh.new()
        _add_box(bm, (0.0, 0.0, -0.4), (12.0, 12.0, 0.8))
        _add_box(bm, (-4.2, 0.0, 0.04), (3.2, 11.6, 0.08))
        _add_box(bm, (4.2, 0.0, 0.04), (3.2, 11.6, 0.08))
        _add_box(bm, (0.0, 0.0, 0.04), (3.2, 11.6, 0.08))
        objs.append(_finalize_obj("F6_25_FurnaceFloorTile", bm, (mats["grate"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (-2.1, 0.0, 0.02), (0.45, 11.2, 0.04))
        _add_box(bm_e, (2.1, 0.0, 0.02), (0.45, 11.2, 0.04))
        objs.append(_finalize_obj("SlagChannelGlow", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_FloorSlab", (0.0, 0.0, -0.4), (12.0, 12.0, 0.8), proxy_col)
    elif mid == "cinderlock_gate_frame":
        bm = bmesh.new()
        _add_box(bm, (-6.4, 0.0, 9.0), (3.2, 3.8, 18.0))   # jamb L
        _add_box(bm, (6.4, 0.0, 9.0), (3.2, 3.8, 18.0))    # jamb R
        _add_box(bm, (-6.4, 0.0, 0.6), (4.0, 4.4, 1.2))    # plinth L
        _add_box(bm, (6.4, 0.0, 0.6), (4.0, 4.4, 1.2))     # plinth R
        _add_box(bm, (0.0, 0.0, 18.4), (16.0, 4.0, 3.2))   # lintel
        _add_box(bm, (-2.6, -0.3, 15.6), (5.0, 2.8, 2.0), (0.0, 0.48, 0.0))
        _add_box(bm, (2.6, -0.3, 15.6), (5.0, 2.8, 2.0), (0.0, -0.48, 0.0))
        _add_box(bm, (0.0, -0.4, 19.6), (4.2, 1.8, 1.8))   # crown keystone
        objs.append(_finalize_obj("F6_25_CinderlockGateFrame", bm, (mats["basalt"],), col, bevel=True))
        bm_e = bmesh.new()
        _add_box(bm_e, (-4.7, -0.2, 8.6), (0.35, 0.45, 11.4))
        _add_box(bm_e, (4.7, -0.2, 8.6), (0.35, 0.45, 11.4))
        objs.append(_finalize_obj("GateRuneSeal", bm_e, (mats["white"],), col, bevel=False))
        _make_proxy("Proxy_GateJambL", (-6.4, 0.0, 9.0), (3.2, 3.8, 18.0), proxy_col)
        _make_proxy("Proxy_GateJambR", (6.4, 0.0, 9.0), (3.2, 3.8, 18.0), proxy_col)
    else:
        bm = bmesh.new()
        _add_box(bm, (-3.5, 0.0, 1.9), (0.9, 0.9, 3.8))
        _add_box(bm, (3.5, 0.0, 1.9), (0.9, 0.9, 3.8))
        _add_box(bm, (0.0, 0.0, 2.9), (6.4, 0.35, 0.35))
        _add_box(bm, (0.0, 0.0, 1.6), (6.4, 0.30, 0.30))
        _add_box(bm, (0.0, 0.0, 0.3), (7.8, 1.0, 0.6))
        objs.append(_finalize_obj("F6_25_SlagChainBarrier", bm, (mats["iron"],), col, bevel=True))
        _make_proxy("Proxy_Barrier", (0.0, 0.0, 1.9), (8.0, 1.0, 3.8), proxy_col)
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

    rough = tex_dir / "f6_25_shared_roughness.png"
    mats = {
        "basalt": _make_textured_mat("f6_25_basalt", tex_dir / "basalt_ash_albedo.png", rough, metallic=0.12),
        "iron": _make_textured_mat("f6_25_iron", tex_dir / "forged_iron_albedo.png", rough, metallic=0.58),
        "grate": _make_textured_mat("f6_25_grate", tex_dir / "slag_grate_albedo.png", rough, metallic=0.32),
        "white": _make_untextured_white_mat("f6_25_accent_white"),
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

    blend_path = exp_dir / "f6_25_ashen_forge_env_kit_v1.blend"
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
    p = argparse.ArgumentParser(description="ASCEND F6-F25 Ashen Forge Modular Environment Kit")
    p.add_argument("--out-dir", default="/tmp/ascend-test/f6_25_env_kit")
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
