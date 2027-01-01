"""F1-F5 Matching Progression Swords Kit — Procedural Blender 4.x/5.x generator.

Built per Joshua's v40 feedback relayed by Claude (#8191752470):
  "three sword models that fit the three armor sets, held in the right hand,
   asset or generator only in a draft PR."

Matches the 3 armor tiers in PR #137 (`f1_5_armor_kit.py`):
  1. AshenGuard_Sword    (Tier 1, ashen_guard)    — 3.60 stud broadsword, 220 tris
  2. SanctuaryIron_Sword (Tier 2, sanctuary_iron) — 4.20 stud gothic longsword (+BladeRuneStrip), 276 tris
  3. SentinelPlate_Sword (Tier 3, sentinel_plate) — 4.68 stud notched greatsword (+BladeCoreSlit), 320 tris

Constraints:
  - Right-hand grip: R15 RightHand / RightGripAttachment; R6 Right Arm fallback.
  - Grip origin strictly at Blender (0, 0, 0), blade extending along +Z (up from hilt).
  - Visual overlays only: CanCollide=false, CanQuery=false, CanTouch=false, Massless=true.
  - Zero combat, damage, hitbox, range, or timing changes.
  - Untextured accent slots (BladeRuneStrip, BladeCoreSlit) export pure white #FFFFFF
    (emission=0.0) for clean Roblox runtime tinting aligned to #149 power hues:
    Flame #FF5C1C, Lightning #9C78FF (violet — distinct from Frost), Frost #78CEFF.
  - Zero yellow/gold enemy tell hexes. Zero third-party deps, zero use_auto_smooth,
    zero recalc_face_normals.

Offline check (plain Python 3, no Blender required):
    python3 assets/blender/gemini/validate_f1_5_swords.py
    python3 assets/blender/gemini/f1_5_swords_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/f1_5_swords_kit.py -- \
      --out-dir /tmp/ascend-test/f1_5_swords --seed 2026 --only all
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
SWORD_TRIANGLE_BUDGET = 420
TEXTURE_BUDGET = 4
MOBILE_LOD_HIDE_STUDS = 70

TIER_PALETTES: dict[str, dict[str, str]] = {
    "ashen_guard": {
        "primary": "#4E4A56",
        "dark": "#2F2C38",
        "trim": "#7C6A54",  # muted bronze matching #137
    },
    "sanctuary_iron": {
        "primary": "#5A6070",
        "dark": "#363B48",
        "trim": "#92A0B2",  # brushed steel matching #137
    },
    "sentinel_plate": {
        "primary": "#5A5568",  # matches #137 & HollowSentinel (#109)
        "dark": "#3A3548",
        "trim": "#A7B4C2",  # cold iron matching #137
    },
}

# Aligned to #149 runtime power hues (per Original Astra #8191896921)
RUNTIME_POWER_TINTS: dict[str, str] = {
    "flame": "#FF5C1C",
    "lightning": "#9C78FF",
    "frost": "#78CEFF",
}


@dataclass(frozen=True)
class SwordSpec:
    sword_id: str
    name: str
    tier_id: str
    tier: int
    length_studs: float
    beveled_boxes: int
    plain_boxes: int
    albedo_texture: str
    accent_mesh: str | None
    blade_bbox_min: tuple[float, float, float]
    blade_bbox_max: tuple[float, float, float]
    note: str

    @property
    def planned_tris(self) -> int:
        return self.beveled_boxes * BEVEL_BOX_TRIS + self.plain_boxes * PLAIN_BOX_TRIS


SWORD_SPECS: tuple[SwordSpec, ...] = (
    SwordSpec(
        sword_id="ashen_guard_sword",
        name="AshenGuard_Sword",
        tier_id="ashen_guard",
        tier=1,
        length_studs=3.60,
        beveled_boxes=5,
        plain_boxes=0,
        albedo_texture="ashen_sword_albedo.png",
        accent_mesh=None,
        blade_bbox_min=(-0.48, -0.14, -0.62),
        blade_bbox_max=(0.48, 0.14, 2.98),
        note="Weathered soot-slate short broadsword w/ bronze crossguard matching Ashen Guard (#137)",
    ),
    SwordSpec(
        sword_id="sanctuary_iron_sword",
        name="SanctuaryIron_Sword",
        tier_id="sanctuary_iron",
        tier=2,
        length_studs=4.20,
        beveled_boxes=6,
        plain_boxes=1,
        albedo_texture="sanctuary_sword_albedo.png",
        accent_mesh="BladeRuneStrip",
        blade_bbox_min=(-0.62, -0.15, -0.72),
        blade_bbox_max=(0.62, 0.15, 3.48),
        note="Brushed gothic longsword w/ flared quillons & untextured #FFFFFF BladeRuneStrip",
    ),
    SwordSpec(
        sword_id="sentinel_plate_sword",
        name="SentinelPlate_Sword",
        tier_id="sentinel_plate",
        tier=3,
        length_studs=4.68,
        beveled_boxes=7,
        plain_boxes=1,
        albedo_texture="sentinel_sword_albedo.png",
        accent_mesh="BladeCoreSlit",
        blade_bbox_min=(-0.74, -0.18, -0.82),
        blade_bbox_max=(0.74, 0.18, 3.86),
        note="Notched monolith greatsword echoing HollowSentinel (#109) & Sentinel Plate (#137) w/ untextured #FFFFFF BladeCoreSlit (split blades end at 2.28 + 3.16/2 = 3.86)",
    ),
)


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def build_manifest() -> dict[str, Any]:
    swords_out: dict[str, Any] = {}
    for s in SWORD_SPECS:
        swords_out[s.sword_id] = {
            "meshName": s.name,
            "armorTierId": s.tier_id,
            "tier": s.tier,
            "lengthStuds": s.length_studs,
            "hand": "Right",
            "r15Part": "RightHand",
            "r15Attachment": "RightGripAttachment",
            "r6Part": "Right Arm",
            "gripOriginBlender": [0.0, 0.0, 0.0],
            "gripOriginRoblox": blender_to_roblox_vec((0.0, 0.0, 0.0)),
            "bladeDirectionBlender": "+Z",
            "bboxMinBlender": list(s.blade_bbox_min),
            "bboxMaxBlender": list(s.blade_bbox_max),
            "beveledBoxes": s.beveled_boxes,
            "plainBoxes": s.plain_boxes,
            "plannedTriangles": s.planned_tris,
            "triangleBudget": SWORD_TRIANGLE_BUDGET,
            "albedoTexture": s.albedo_texture,
            "roughnessTexture": "swords_shared_roughness.png",
            "palette": TIER_PALETTES[s.tier_id],
            "accentMesh": s.accent_mesh,
            "accentTextured": False if s.accent_mesh else None,
            "accentEmissive": False if s.accent_mesh else None,
            "accentRestingHex": "#FFFFFF" if s.accent_mesh else None,
            "canCollide": False,
            "canQuery": False,
            "canTouch": False,
            "massless": True,
            "mobileLodHideStuds": MOBILE_LOD_HIDE_STUDS,
            "note": s.note,
        }
    return {
        "packId": "f1_5_progression_swords_kit_v1",
        "displayName": "ASCEND F1-F5 Matching Progression Swords Kit v1",
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "scope": "ASSET_ONLY_NO_LUAU_NO_COMBAT_CHANGES",
        "directiveRef": "#8191752470",
        "matchesArmorPr": "#137 @ ad8bd8b",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "swordCount": len(SWORD_SPECS),
        "totalPlannedTriangles": sum(s.planned_tris for s in SWORD_SPECS),
        "perSwordTriangleBudget": SWORD_TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "textures": [
            "ashen_sword_albedo.png",
            "sanctuary_sword_albedo.png",
            "sentinel_sword_albedo.png",
            "swords_shared_roughness.png",
        ],
        "runtimePowerTints": RUNTIME_POWER_TINTS,
        "importNote": "Crossguard spans Blender X while SwordShapes.luau stand-in spans Roblox Z — apply 90 deg Y turn on import and align RightGripAttachment vs fixed RightHand/Right Arm weld.",
        "swords": swords_out,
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


def _generate_sword_albedo(size: int, primary_hex: str, dark_hex: str, trim_hex: str, seed: int) -> bytes:
    c_pri = hex_to_rgb(primary_hex)
    c_drk = hex_to_rgb(dark_hex)
    c_trm = hex_to_rgb(trim_hex)
    rows: list[bytes] = []
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed)
            brush = _fbm(u * 0.25, v, 16, 2, seed + 43)
            edge = 1.0 if (u < 0.14 or u > 0.86) else 0.0
            fuller = 1.0 if (0.44 <= u <= 0.56) else 0.0
            if edge > 0.5:
                r, g, b = c_trm
                mul = 0.88 + 0.26 * brush
            elif fuller > 0.5:
                r, g, b = c_drk
                mul = 0.84 + 0.24 * n1
            else:
                r, g, b = c_pri
                mul = 0.78 + 0.42 * n1 + (brush - 0.5) * 0.14
            row.extend((_clamp_u8(r * mul), _clamp_u8(g * mul), _clamp_u8(b * mul)))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def _generate_roughness(size: int, seed: int) -> bytes:
    rows: list[bytes] = []
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed + 97)
            edge = 1.0 if (u < 0.14 or u > 0.86) else 0.0
            val = _clamp_u8(88 + 68 * (1.0 - n1) - 22 * edge)
            row.extend((val, val, val))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    return {
        "ashen_sword_albedo.png": _generate_sword_albedo(size, **{"primary_hex": TIER_PALETTES["ashen_guard"]["primary"], "dark_hex": TIER_PALETTES["ashen_guard"]["dark"], "trim_hex": TIER_PALETTES["ashen_guard"]["trim"]}, seed=seed + 7),
        "sanctuary_sword_albedo.png": _generate_sword_albedo(size, **{"primary_hex": TIER_PALETTES["sanctuary_iron"]["primary"], "dark_hex": TIER_PALETTES["sanctuary_iron"]["dark"], "trim_hex": TIER_PALETTES["sanctuary_iron"]["trim"]}, seed=seed + 23),
        "sentinel_sword_albedo.png": _generate_sword_albedo(size, **{"primary_hex": TIER_PALETTES["sentinel_plate"]["primary"], "dark_hex": TIER_PALETTES["sentinel_plate"]["dark"], "trim_hex": TIER_PALETTES["sentinel_plate"]["trim"]}, seed=seed + 41),
        "swords_shared_roughness.png": _generate_roughness(size, seed + 59),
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
            bmesh.ops.bevel(bm, geom=edges, offset=0.015, segments=1, affect="EDGES", clamp_overlap=True)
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


def _build_ashen_sword(mat: Any, col: Any) -> list[Any]:
    # 5 beveled boxes = 220 tris, length 3.60 studs (Z = -0.62 .. 2.98)
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -0.48), (0.26, 0.22, 0.28))  # pommel
    _add_box(bm, (0.0, 0.0, 0.00), (0.14, 0.16, 0.72))   # grip centered at (0,0,0)
    _add_box(bm, (0.0, 0.0, 0.44), (0.94, 0.22, 0.18))   # straight bronze crossguard
    _add_box(bm, (0.0, 0.0, 1.56), (0.34, 0.10, 2.08))   # broad weathered blade
    _add_box(bm, (0.0, 0.0, 2.74), (0.20, 0.08, 0.48))   # tapered tip
    return [_finalize_obj("AshenGuard_Sword", bm, (mat,), col, bevel=True)]


def _build_sanctuary_sword(mat: Any, white_mat: Any, col: Any) -> list[Any]:
    # 6 beveled boxes (264 tris) + plain BladeRuneStrip (12 tris) = 276 tris (Z = -0.72 .. 3.48)
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -0.56), (0.28, 0.24, 0.32))
    _add_box(bm, (0.0, 0.0, 0.00), (0.14, 0.16, 0.84))
    _add_box(bm, (0.0, 0.0, 0.50), (1.18, 0.24, 0.20))
    _add_box(bm, (-0.48, 0.0, 0.62), (0.24, 0.18, 0.28), (0.0, -0.35, 0.0))
    _add_box(bm, (0.48, 0.0, 0.62), (0.24, 0.18, 0.28), (0.0, 0.35, 0.0))
    _add_box(bm, (0.0, 0.0, 2.02), (0.36, 0.11, 2.92))
    obj_s = _finalize_obj("SanctuaryIron_Sword", bm, (mat,), col, bevel=True)

    bm_r = bmesh.new()
    _add_box(bm_r, (0.0, 0.0, 1.72), (0.10, 0.13, 1.84))
    obj_r = _finalize_obj("BladeRuneStrip", bm_r, (white_mat,), col, bevel=False)
    return [obj_s, obj_r]


def _build_sentinel_sword(mat: Any, white_mat: Any, col: Any) -> list[Any]:
    # 7 beveled boxes (308 tris) + plain BladeCoreSlit (12 tris) = 320 tris (Z = -0.82 .. 3.86)
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -0.66), (0.34, 0.28, 0.32))
    _add_box(bm, (0.0, 0.0, 0.00), (0.16, 0.18, 1.00))
    _add_box(bm, (0.0, 0.0, 0.58), (1.42, 0.30, 0.24))
    _add_box(bm, (-0.58, 0.0, 0.74), (0.28, 0.24, 0.42), (0.0, -0.26, 0.0))
    _add_box(bm, (0.58, 0.0, 0.74), (0.28, 0.24, 0.42), (0.0, 0.26, 0.0))
    _add_box(bm, (-0.20, 0.0, 2.28), (0.28, 0.12, 3.16))  # split monolith edge L
    _add_box(bm, (0.20, 0.0, 2.28), (0.28, 0.12, 3.16))   # split monolith edge R
    obj_s = _finalize_obj("SentinelPlate_Sword", bm, (mat,), col, bevel=True)

    bm_c = bmesh.new()
    _add_box(bm_c, (0.0, 0.0, 2.18), (0.14, 0.14, 2.66))
    obj_c = _finalize_obj("BladeCoreSlit", bm_c, (white_mat,), col, bevel=False)
    return [obj_s, obj_c]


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

    rough_path = tex_dir / "swords_shared_roughness.png"
    white_mat = _make_untextured_white_mat("sword_accent_white")
    selected = [s.sword_id for s in SWORD_SPECS] if only == "all" else [only]

    built: dict[str, Any] = {}
    for sid in selected:
        spec = next(s for s in SWORD_SPECS if s.sword_id == sid)
        metallic = 0.30 if spec.tier == 1 else (0.65 if spec.tier == 2 else 0.50)
        mat = _make_textured_mat(f"sword_{sid}", tex_dir / spec.albedo_texture, rough_path, metallic=metallic)
        col = bpy.data.collections.new(spec.name)
        bpy.context.scene.collection.children.link(col)
        if sid == "ashen_guard_sword":
            objs = _build_ashen_sword(mat, col)
        elif sid == "sanctuary_iron_sword":
            objs = _build_sanctuary_sword(mat, white_mat, col)
        else:
            objs = _build_sentinel_sword(mat, white_mat, col)
        tris = sum(len(o.data.polygons) for o in objs)
        glb_path = exp_dir / f"{sid}_v1.glb"
        _safe_gltf(glb_path, objs)
        built[sid] = {"measuredTriangles": tris, "objects": len(objs), "glb": str(glb_path)}

    blend_path = exp_dir / "f1_5_progression_swords_v1.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    manifest = build_manifest()
    manifest["status"] = "GENERATED_IN_BLENDER"
    manifest["builtSwords"] = built
    manifest["files"] = {"blend": str(blend_path), "textures": sorted(pngs.keys())}
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser(description="ASCEND F1-F5 Matching Progression Swords Kit generator")
    p.add_argument("--out-dir", default="/tmp/ascend-test/f1_5_swords")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--only", choices=("all", "ashen_guard_sword", "sanctuary_iron_sword", "sentinel_plate_sword"), default="all")
    p.add_argument("--print-manifest-json", action="store_true")
    return p.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    if args.print_manifest_json:
        print(json.dumps(build_manifest(), indent=2))
        return
    manifest = _generate(Path(args.out_dir), args.seed, args.only)
    print(json.dumps({"packId": manifest["packId"], "builtSwords": manifest["builtSwords"]}, indent=2))


if __name__ == "__main__":
    main()
