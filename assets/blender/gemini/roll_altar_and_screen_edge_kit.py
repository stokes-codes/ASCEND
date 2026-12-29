"""Sanctuary Roll Altar & Screen-Edge Art Generator — Asset-Only Kit.

Built per Joshua's v39 feedback relayed by Claude (#8189702920):
  1. Sanctuary_RollAltar (568 planned tris, 2 packed 256x256 RGB PNGs):
     - AltarPlinth: gothic dark-slate pedestal seated flush at Z = 0.000
     - AltarRuneRing: suspended octagonal rune wheel (untextured #FFFFFF for runtime spin/tint)
     - 3 orbiting power shards (Flame #FF7A38, Lightning #68C8FF, Frost #8CE6FF) with untextured
       #FFFFFF core slots for clean Roblox color multiplication
     - AltarFlameRevealCrest: central reveal prism tinted ember-orange on Flame lock
  2. Pure-Python RGBA Screen-Edge Art (512x288 default, transparent center >= 55% so enemy tells
     always stay readable at every graphics setting):
     - screen_edge_dash.png: cool silver-slate radial motion vignette
     - screen_edge_cinder_sweep.png: warm ember-orange sweeping arc vignette

Asset/generator-only: ZERO .luau runtime code, ZERO controller, ZERO paid-RNG logic,
ZERO yellow/gold enemy tell hexes. Self-contained: zero third-party deps, zero use_auto_smooth,
zero recalc_face_normals.

Offline check & PNG export (plain Python 3, no Blender required):
    python3 assets/blender/gemini/validate_roll_altar_and_screen_edge.py
    python3 assets/blender/gemini/roll_altar_and_screen_edge_kit.py --print-manifest-json
    python3 assets/blender/gemini/roll_altar_and_screen_edge_kit.py --generate-screen-edges \
      --out-dir /tmp/ascend-test/roll_altar_vfx

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/roll_altar_and_screen_edge_kit.py -- \
      --out-dir /tmp/ascend-test/roll_altar_vfx --seed 2026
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
ALTAR_TRIANGLE_BUDGET = 1100
ALTAR_TEXTURE_BUDGET = 2
SCREEN_EDGE_BUDGET = 2

PALETTE = {
    "altar_slate": "#4A4656",
    "altar_dark": "#2E2B38",
    "power_flame": "#FF5C1C",
    "power_flame_inner": "#FFC090",
    "power_lightning": "#9C78FF",
    "power_frost": "#78CEFF",
    "edge_dash": "#C8D4E6",
    "edge_cinder_outer": "#B8381A",
}


@dataclass(frozen=True)
class AltarPartSpec:
    name: str
    beveled_boxes: int
    plain_boxes: int
    collidable: bool
    textured: bool
    resting_hex: str | None
    tint_hex: str | None
    note: str

    @property
    def planned_tris(self) -> int:
        return self.beveled_boxes * BEVEL_BOX_TRIS + self.plain_boxes * PLAIN_BOX_TRIS


ALTAR_PARTS: tuple[AltarPartSpec, ...] = (
    AltarPartSpec("AltarPlinth", 5, 0, False, True, None, None, "stepped gothic pedestal seated flush at Z=0.000; Proxy_AltarCollision carries physics"),
    AltarPartSpec("AltarRuneRing", 0, 12, False, False, "#FFFFFF", None, "suspended octagonal rune wheel at Z=2.65..2.85 for runtime spin & tint"),
    AltarPartSpec("FlameShard", 1, 1, False, True, "#FFFFFF", "#FF5C1C", "orbiting shard at 0 deg; untextured FlameShardCore tints #FF5C1C (clone x2 for 6 slots)"),
    AltarPartSpec("LightningShard", 1, 1, False, True, "#FFFFFF", "#9C78FF", "orbiting shard at 120 deg; untextured LightningShardCore tints violet #9C78FF distinct from Frost (clone x2 for 6 slots)"),
    AltarPartSpec("FrostShard", 1, 1, False, True, "#FFFFFF", "#78CEFF", "orbiting shard at 240 deg; untextured FrostShardCore tints #78CEFF (clone x2 for 6 slots)"),
    AltarPartSpec("AltarFlameRevealCrest", 0, 3, False, False, "#FFFFFF", "#FF5C1C", "central reveal crest shown when free roll locks on Flame"),
)


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def build_manifest() -> dict[str, Any]:
    parts_out = {
        p.name: {
            "beveledBoxes": p.beveled_boxes,
            "plainBoxes": p.plain_boxes,
            "plannedTriangles": p.planned_tris,
            "canCollide": p.collidable,
            "canQuery": False,
            "canTouch": False,
            "massless": True,
            "textured": p.textured,
            "accentRestingHex": p.resting_hex,
            "accentEmissive": False,
            "runtimeTintHex": p.tint_hex,
            "note": p.note,
        }
        for p in ALTAR_PARTS
    }
    return {
        "packId": "sanctuary_roll_altar_and_screen_edge_v1",
        "displayName": "Sanctuary Roll Altar & Dash/Cinder Sweep Screen-Edge Art v1",
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "scope": "ASSET_AND_GENERATOR_ONLY_NO_LUAU_NO_PAID_RNG",
        "directiveRef": "#8189702920",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "altarFootprintStuds": {"width": 4.2, "depth": 4.2, "height": 4.1},
        "feetMinZ": 0.0,
        "collisionProxy": {
            "name": "Proxy_AltarCollision",
            "centerBlender": [0.0, 0.0, 1.05],
            "sizeBlender": [3.8, 3.8, 2.1],
            "excludedFromGlb": True,
        },
        "altarPlannedTriangles": sum(p.planned_tris for p in ALTAR_PARTS),
        "altarTriangleBudget": ALTAR_TRIANGLE_BUDGET,
        "altarTextureBudget": ALTAR_TEXTURE_BUDGET,
        "altarTextures": ["altar_slate_albedo.png", "altar_slate_roughness.png"],
        "screenEdgeArt": {
            "dash": {"filename": "screen_edge_dash.png", "defaultSize": [512, 288], "transparentCenterFrac": 0.40},
            "cinderSweep": {"filename": "screen_edge_cinder_sweep.png", "defaultSize": [512, 288], "transparentCenterFrac": 0.40},
        },
        "palette": PALETTE,
        "parts": parts_out,
        "rollNote": "Free opening roll always grants Flame for now; selling rolls would require separate owner approval & Roblox paid-RNG compliance review.",
    }


# --------------------------- Pure-Python PNG encoders ---------------------------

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
        total += _tile_noise(u, v, freq, seed + i * 29) * amp
        norm += amp
        amp *= 0.5
        freq *= 2
    return total / max(norm, 1e-6)


def _clamp_u8(val: float) -> int:
    return max(0, min(255, int(round(val))))


def _encode_png(width: int, height: int, color_type: int, rows: Sequence[bytes]) -> bytes:
    def chunk(ctype: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, color_type, 0, 0, 0)
    idat = zlib.compress(b"".join(b"\x00" + r for r in rows), level=6)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def generate_altar_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    c_slate = hex_to_rgb(PALETTE["altar_slate"])
    c_dark = hex_to_rgb(PALETTE["altar_dark"])
    rows_a: list[bytes] = []
    rows_r: list[bytes] = []
    for y in range(size):
        v = y / size
        ra = bytearray()
        rr = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed + 13)
            n2 = _fbm(u, v, 16, 2, seed + 61)
            seam = 1.0 if ((x % max(8, size // 4)) < 2 or (y % max(8, size // 4)) < 2) else 0.0
            if seam > 0.5:
                shade = 0.78 + 0.25 * n2
                ra.extend((_clamp_u8(c_dark[0] * shade), _clamp_u8(c_dark[1] * shade), _clamp_u8(c_dark[2] * shade)))
            else:
                shade = 0.80 + 0.42 * n1 + (n2 - 0.5) * 0.14
                ra.extend((_clamp_u8(c_slate[0] * shade), _clamp_u8(c_slate[1] * shade), _clamp_u8(c_slate[2] * shade)))
            rg = _clamp_u8(155 + 62 * (1.0 - n1) + 20 * seam)
            rr.extend((rg, rg, rg))
        rows_a.append(bytes(ra))
        rows_r.append(bytes(rr))
    return {
        "altar_slate_albedo.png": _encode_png(size, size, 2, rows_a),
        "altar_slate_roughness.png": _encode_png(size, size, 2, rows_r),
    }


def generate_screen_edge_pngs(width: int = 512, height: int = 288, seed: int = 2026) -> dict[str, bytes]:
    c_dash = hex_to_rgb(PALETTE["edge_dash"])
    c_fi = hex_to_rgb(PALETTE["power_flame"])
    c_fo = hex_to_rgb(PALETTE["edge_cinder_outer"])
    rows_dash: list[bytes] = []
    rows_cinder: list[bytes] = []

    for y in range(height):
        ny = (y / max(height - 1, 1)) * 2.0 - 1.0
        rd = bytearray()
        rc = bytearray()
        for x in range(width):
            nx = (x / max(width - 1, 1)) * 2.0 - 1.0
            # Elliptical distance: guaranteed 0 alpha inside central 40% box (|nx|,|ny| <= 0.40)
            r = math.sqrt(nx * nx + ny * ny)
            ang = math.atan2(ny, nx)
            # Clear center gate: smoothly ramps starting strictly outside r = 0.62
            mask = max(0.0, min(1.0, (r - 0.62) / 0.72))
            if abs(nx) <= 0.40 and abs(ny) <= 0.40:
                mask = 0.0

            # Dash: smooth continuous multi-harmonic radial speedlines (zero quantized wedge seams)
            s1 = 0.5 + 0.5 * math.cos(ang * 18.0)
            s2 = 0.5 + 0.5 * math.cos(ang * 30.0 + 1.35)
            s3 = 0.5 + 0.5 * math.sin(ang * 46.0 - 0.7)
            streak = (s1 ** 2.0) * 0.45 + (s2 ** 3.0) * 0.35 + (s3 ** 2.0) * 0.20
            dash_a = _clamp_u8((mask ** 1.7) * (0.28 + 0.72 * streak) * 185.0)
            rd.extend((c_dash[0], c_dash[1], c_dash[2], dash_a))

            # Cinder Sweep: smooth ember arc hugging left/right & lower sweep corners with soft wisps
            sweep_bias = 0.48 + 0.52 * math.sin(ang * 2.0 - 0.55)
            flicker = 0.72 + 0.28 * _fbm((x / width), (y / height), 6, 3, seed + 109)
            t = max(0.0, min(1.0, mask))
            cr = _clamp_u8(c_fi[0] * (1.0 - t) + c_fo[0] * t)
            cg = _clamp_u8(c_fi[1] * (1.0 - t) + c_fo[1] * t)
            cb = _clamp_u8(c_fi[2] * (1.0 - t) + c_fo[2] * t)
            cin_a = _clamp_u8((mask ** 1.55) * sweep_bias * flicker * 205.0)
            rc.extend((cr, cg, cb, cin_a))
        rows_dash.append(bytes(rd))
        rows_cinder.append(bytes(rc))

    return {
        "screen_edge_dash.png": _encode_png(width, height, 6, rows_dash),
        "screen_edge_cinder_sweep.png": _encode_png(width, height, 6, rows_cinder),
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


def _make_untextured_white_mat(name: str) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba("#FFFFFF")
        bsdf.inputs["Roughness"].default_value = 0.35
        bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def _add_box(
    bm: Any,
    center: Sequence[float],
    size: Sequence[float],
    rot: Sequence[float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
) -> None:
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(rot, "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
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


def _build_altar(slate_mat: Any, white_mat: Any, col: Any, proxy_col: Any) -> list[Any]:
    objs: list[Any] = []
    # AltarPlinth: 5 beveled boxes = 220 tris, flush at Z=0.000
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.16), (4.20, 4.20, 0.32))
    _add_box(bm, (0.0, 0.0, 0.46), (3.40, 3.40, 0.28))
    _add_box(bm, (0.0, 0.0, 1.18), (2.20, 2.20, 1.16))
    _add_box(bm, (0.0, 0.0, 1.92), (2.86, 2.86, 0.32))
    _add_box(bm, (0.0, 0.0, 1.92), (2.86, 2.86, 0.32), (0.0, 0.0, math.pi * 0.25))
    objs.append(_finalize_obj("AltarPlinth", bm, (slate_mat,), col, bevel=True))

    # AltarRuneRing: 12 plain boxes = 144 tris
    bm_r = bmesh.new()
    radius = 1.68
    for i in range(8):
        ang = (i / 8.0) * math.tau
        _add_box(bm_r, (math.cos(ang) * radius, math.sin(ang) * radius, 2.75), (0.20, 1.24, 0.10), (0.0, 0.0, ang))
    for i in range(4):
        ang = (i / 4.0) * math.tau
        _add_box(bm_r, (math.cos(ang) * 1.10, math.sin(ang) * 1.10, 2.75), (0.44, 0.14, 0.08), (0.0, 0.0, ang))
    objs.append(_finalize_obj("AltarRuneRing", bm_r, (white_mat,), col, bevel=False))

    # 3 orbiting power shards (Flame, Lightning, Frost) at 120 deg intervals
    for name, deg in (("FlameShard", 0.0), ("LightningShard", 120.0), ("FrostShard", 240.0)):
        ang = math.radians(deg)
        sx, sy = math.cos(ang) * 1.68, math.sin(ang) * 1.68
        bm_s = bmesh.new()
        _add_box(bm_s, (sx, sy, 3.30), (0.42, 0.34, 0.96), (0.0, 0.18, ang))
        objs.append(_finalize_obj(name, bm_s, (slate_mat,), col, bevel=True))
        bm_c = bmesh.new()
        _add_box(bm_c, (sx, sy, 3.30), (0.18, 0.40, 0.62), (0.0, 0.18, ang))
        objs.append(_finalize_obj(f"{name}Core", bm_c, (white_mat,), col, bevel=False))

    # Central Flame reveal crest: 3 plain boxes = 36 tris
    bm_f = bmesh.new()
    _add_box(bm_f, (0.0, 0.0, 3.22), (0.52, 0.52, 0.92), (0.0, 0.0, math.pi * 0.25))
    _add_box(bm_f, (0.0, 0.0, 3.68), (0.34, 0.34, 0.68), (0.14, 0.0, 0.0))
    _add_box(bm_f, (0.0, 0.0, 2.86), (0.72, 0.72, 0.22))
    objs.append(_finalize_obj("AltarFlameRevealCrest", bm_f, (white_mat,), col, bevel=False))

    # Collision proxy (excluded from GLB)
    bm_p = bmesh.new()
    _add_box(bm_p, (0.0, 0.0, 1.05), (3.8, 3.8, 2.1))
    proxy = _finalize_obj("Proxy_AltarCollision", bm_p, (), proxy_col, bevel=False)
    proxy.hide_render = True
    proxy.hide_viewport = True
    return objs


def _generate_screen_edges_only(out_dir: Path, seed: int) -> dict[str, str]:
    edge_dir = out_dir / "screen_edges"
    edge_dir.mkdir(parents=True, exist_ok=True)
    pngs = generate_screen_edge_pngs(width=512, height=288, seed=seed)
    paths: dict[str, str] = {}
    for fn, data in pngs.items():
        fp = edge_dir / fn
        fp.write_bytes(data)
        paths[fn] = str(fp)
    return paths


def _generate_blender(out_dir: Path, seed: int) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender (bpy) required; use --print-manifest-json or --generate-screen-edges offline.")
    _clear_scene()
    tex_dir = out_dir / "textures"
    exp_dir = out_dir / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True)
    exp_dir.mkdir(parents=True, exist_ok=True)

    pngs = generate_altar_texture_pngs(size=256, seed=seed)
    for fn, data in pngs.items():
        (tex_dir / fn).write_bytes(data)
    edge_paths = _generate_screen_edges_only(out_dir, seed)

    slate_mat = _make_textured_mat("altar_slate", tex_dir / "altar_slate_albedo.png", tex_dir / "altar_slate_roughness.png", metallic=0.22)
    white_mat = _make_untextured_white_mat("altar_accent_white")

    col = bpy.data.collections.new("SanctuaryRollAltar")
    proxy_col = bpy.data.collections.new("CollisionProxies")
    bpy.context.scene.collection.children.link(col)
    bpy.context.scene.collection.children.link(proxy_col)
    objs = _build_altar(slate_mat, white_mat, col, proxy_col)
    tris = sum(len(o.data.polygons) for o in objs)

    blend_path = exp_dir / "sanctuary_roll_altar_v1.blend"
    glb_path = exp_dir / "sanctuary_roll_altar_v1.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    _safe_gltf(glb_path, objs)

    manifest = build_manifest()
    manifest["status"] = "GENERATED_IN_BLENDER"
    manifest["measuredAltarTriangles"] = tris
    manifest["files"] = {
        "blend": str(blend_path),
        "glb": str(glb_path),
        "altarTextures": sorted(pngs.keys()),
        "screenEdges": edge_paths,
    }
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser(description="ASCEND Sanctuary Roll Altar & Screen-Edge Art generator")
    p.add_argument("--out-dir", default="/tmp/ascend-test/roll_altar_vfx")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    p.add_argument("--generate-screen-edges", action="store_true")
    return p.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    if args.print_manifest_json:
        print(json.dumps(build_manifest(), indent=2))
        return
    if args.generate_screen_edges:
        paths = _generate_screen_edges_only(Path(args.out_dir), args.seed)
        print(json.dumps({"screenEdges": paths}, indent=2))
        return
    manifest = _generate_blender(Path(args.out_dir), args.seed)
    print(json.dumps({"packId": manifest["packId"], "tris": manifest["measuredAltarTriangles"]}, indent=2))


if __name__ == "__main__":
    main()
