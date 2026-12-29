"""ASCEND F6-F100 Realm Swords Kit — Batch 6 Addendum (#8193003220).

Built per Joshua's expanded asset addendum (#8193003220) & GPT-6.2 Realm Arc v1 (#8193521506).
  - Strictly additive F6-F100 right-hand swords; preserves ALL #137 armor IDs and #150 F1-F5 sword
    IDs (`cinder_edge`, `keepers_oath`, `hollowfang`) untouched.
  - Gripped at Blender (0, 0, 0) for R15 RightHand / RightGripAttachment (R6 Right Arm fallback),
    blade extending along +Z. Import note (per Original Astra #8193040382): Blender +Z -> Roblox +Y;
    apply 90 deg turn around blade axis to align crossguard with SwordShapes.luau Z span.
  - Untextured pure-white #FFFFFF rune/core slots (emission=0.0) tint cleanly to either the realm
    accent (PR #98) OR active #149 power hue: Flame #FF5C1C, Lightning #9C78FF (violet), Frost #78CEFF.
  - Asset-only: ZERO .luau, ZERO stats/prices/hitboxes, ZERO animation clips, ZERO yellow/gold tells,
    containsFalseSummitReveal=False across all gear assets.

Offline check (plain Python 3, no Blender required):
    python3 assets/blender/gemini/validate_f6_100_realm_swords.py
    python3 assets/blender/gemini/f6_100_realm_swords_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/f6_100_realm_swords_kit.py -- \
      --out-dir /tmp/ascend-test/f6_100_realm_swords --seed 2026 --only all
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
TOTAL_TRIANGLE_BUDGET = 2000
TEXTURE_BUDGET = 4

# Aligned strictly to PR #149 active power hues & PR #98 realm hues (ZERO yellow/gold tells)
POWER_SWATCHES = {
    "flame": "#FF5C1C",
    "lightning": "#9C78FF",
    "frost": "#78CEFF",
}

PALETTE = {
    "forge_iron": "#4B4448",
    "obsidian": "#2A2434",
    "rift_slate": "#323442",
    "tarnished_silver": "#8B94A6",
    "dark_core": "#1B1C26",
}


@dataclass(frozen=True)
class SwordSpec:
    sword_id: str
    mesh_name: str
    realm_band: str
    realm_name: str
    paired_armor_concept: str
    length_studs: float
    bbox_min_z: float
    bbox_max_z: float
    beveled_boxes: int
    plain_boxes: int
    budget_tris: int
    accent_mesh: str
    realm_tint_hex: str
    note: str

    @property
    def planned_tris(self) -> int:
        return self.beveled_boxes * BEVEL_BOX_TRIS + self.plain_boxes * PLAIN_BOX_TRIS


SWORD_SPECS: tuple[SwordSpec, ...] = (
    SwordSpec(
        sword_id="forged_brand",
        mesh_name="ForgedBrand_Sword",
        realm_band="F6-F25",
        realm_name="Forgotten Depths",
        paired_armor_concept="forge_plate",
        length_studs=4.50,
        bbox_min_z=-0.80,
        bbox_max_z=3.70,
        beveled_boxes=6,
        plain_boxes=1,
        budget_tris=420,
        accent_mesh="ForgeBrandRune",
        realm_tint_hex="#E85A3A",
        note="Heavy iron-cleaver silhouette echoing Cinderlock (#153)",
    ),
    SwordSpec(
        sword_id="prism_edge",
        mesh_name="PrismEdge_Sword",
        realm_band="F26-F50",
        realm_name="Crimson Abyss",
        paired_armor_concept="crimson_regalia",
        length_studs=4.60,
        bbox_min_z=-0.80,
        bbox_max_z=3.80,
        beveled_boxes=6,
        plain_boxes=1,
        budget_tris=420,
        accent_mesh="PrismEdgeCore",
        realm_tint_hex="#E04A7A",
        note="Faceted obsidian rapier-blade echoing Glasscrown",
    ),
    SwordSpec(
        sword_id="rift_cleaver",
        mesh_name="RiftCleaver_Sword",
        realm_band="F51-F75",
        realm_name="Shattered Realm",
        paired_armor_concept="rift_ward",
        length_studs=4.80,
        bbox_min_z=-0.82,
        bbox_max_z=3.98,
        beveled_boxes=7,
        plain_boxes=1,
        budget_tris=420,
        accent_mesh="RiftCleaverSeam",
        realm_tint_hex="#A45BFF",
        note="Split-fuller slate broadblade echoing Riftmason",
    ),
    SwordSpec(
        sword_id="crownless_blade",
        mesh_name="CrownlessBlade_Sword",
        realm_band="F76-F100",
        realm_name="Fallen Kingdom",
        paired_armor_concept="sovereign_shroud",
        length_studs=5.00,
        bbox_min_z=-0.85,
        bbox_max_z=4.15,
        beveled_boxes=7,
        plain_boxes=1,
        budget_tris=420,
        accent_mesh="CrownlessEdgeCore",
        realm_tint_hex="#B8D4FF",
        note="Slender tapered tarnished-silver blade echoing The Uncrowned",
    ),
)

PRESERVED_F1_5_IDS = ("cinder_edge", "keepers_oath", "hollowfang")
PRESERVED_ARMOR_IDS = ("ashen_guard", "sanctuary_iron", "sentinel_plate")


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def build_manifest() -> dict[str, Any]:
    swords_out = {
        sw.sword_id: {
            "meshName": sw.mesh_name,
            "realmBand": sw.realm_band,
            "realmName": sw.realm_name,
            "pairedArmorConcept": sw.paired_armor_concept,
            "gripAttachmentR15": "RightGripAttachment",
            "gripPartR15": "RightHand",
            "gripPartR6": "Right Arm",
            "gripOriginBlender": [0.0, 0.0, 0.0],
            "bladeAxisBlender": "+Z",
            "importTurnAroundBladeAxisDeg": 90,
            "bboxMinZ": sw.bbox_min_z,
            "bboxMaxZ": sw.bbox_max_z,
            "lengthStuds": sw.length_studs,
            "beveledBoxes": sw.beveled_boxes,
            "plainBoxes": sw.plain_boxes,
            "plannedTriangles": sw.planned_tris,
            "triangleBudget": sw.budget_tris,
            "lodFarHideStuds": 70,
            "accentMesh": sw.accent_mesh,
            "accentTextured": False,
            "accentEmissive": False,
            "accentRestingHex": "#FFFFFF",
            "realmTintHex": sw.realm_tint_hex,
            "note": sw.note,
        }
        for sw in SWORD_SPECS
    }
    return {
        "packId": "f6_100_realm_swords_kit_v1",
        "displayName": "ASCEND F6-F100 Realm Swords Kit v1 (Batch 6 Addendum)",
        "directiveRefs": ["#8193003220", "#8193521506", "#8193040382"],
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "scope": "ASSET_ONLY_NO_LUAU_NO_STATS_NO_PRICES",
        "containsFalseSummitReveal": False,
        "preservedF1_5SwordIds": list(PRESERVED_F1_5_IDS),
        "preservedF1_5ArmorIds": list(PRESERVED_ARMOR_IDS),
        "powerSwatches": POWER_SWATCHES,
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "swordCount": len(SWORD_SPECS),
        "totalPlannedTriangles": sum(sw.planned_tris for sw in SWORD_SPECS),
        "totalTriangleBudget": TOTAL_TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "textures": [
            "forged_brand_albedo.png",
            "prism_edge_albedo.png",
            "rift_cleaver_albedo.png",
            "realm_swords_roughness.png",
        ],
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


def _gen_metal_albedo(size: int, pri_h: str, drk_h: str, edge_h: str, seed: int) -> bytes:
    cp, cd, ce = hex_to_rgb(pri_h), hex_to_rgb(drk_h), hex_to_rgb(edge_h)
    rows: list[bytes] = []
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed)
            brush = _fbm(u * 0.25, v, 16, 2, seed + 41)
            band = abs(u - 0.5) < 0.06
            edge = u < 0.08 or u > 0.92
            r, g, b = (ce if edge else (cd if band else cp))
            mul = 0.78 + 0.36 * n1 + (brush - 0.5) * 0.16
            row.extend((_clamp_u8(r * mul), _clamp_u8(g * mul), _clamp_u8(b * mul)))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def _gen_roughness(size: int, seed: int) -> bytes:
    rows: list[bytes] = []
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed + 83)
            edge = 1.0 if (u < 0.08 or u > 0.92) else 0.0
            val = _clamp_u8(70 + 82 * (1.0 - n1) - 24 * edge)
            row.extend((val, val, val))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    return {
        "forged_brand_albedo.png": _gen_metal_albedo(size, PALETTE["forge_iron"], PALETTE["dark_core"], PALETTE["tarnished_silver"], seed + 13),
        "prism_edge_albedo.png": _gen_metal_albedo(size, PALETTE["obsidian"], PALETTE["dark_core"], PALETTE["tarnished_silver"], seed + 37),
        "rift_cleaver_albedo.png": _gen_metal_albedo(size, PALETTE["rift_slate"], PALETTE["dark_core"], PALETTE["tarnished_silver"], seed + 59),
        "realm_swords_roughness.png": _gen_roughness(size, seed + 89),
    }


# --------------------------- Blender-only builders ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float = 0.65) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if not bsdf:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, 2.0, 1.0)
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
        bsdf.inputs["Roughness"].default_value = 0.18
        bsdf.inputs["Metallic"].default_value = 0.10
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
                loop[uv].uv = (co.x * 0.5 + 0.5, co.y * 0.5 + 0.5)
            elif ax >= ay:
                loop[uv].uv = (co.y * 0.5 + 0.5, co.z * 0.25)
            else:
                loop[uv].uv = (co.x * 0.5 + 0.5, co.z * 0.25)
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


def _build_sword(sw: SwordSpec, mats: dict[str, Any], col: Any) -> list[Any]:
    objs: list[Any] = []
    bm = bmesh.new()
    if sw.sword_id == "forged_brand":
        _add_box(bm, (0.0, 0.0, -0.68), (0.28, 0.28, 0.24))     # pommel minZ=-0.80
        _add_box(bm, (0.0, 0.0, -0.10), (0.14, 0.14, 0.92))     # grip
        _add_box(bm, (0.0, 0.0, 0.42), (0.98, 0.26, 0.22))      # forged guard
        _add_box(bm, (0.0, 0.0, 1.80), (0.46, 0.12, 2.55))      # heavy iron blade
        _add_box(bm, (0.0, 0.0, 3.35), (0.36, 0.10, 0.70))      # clipped cleaver tip (maxZ=3.70)
        _add_box(bm, (0.0, 0.0, 1.00), (0.58, 0.18, 0.42))      # collar bolster
        mat = mats["forge"]
    elif sw.sword_id == "prism_edge":
        _add_box(bm, (0.0, 0.0, -0.68), (0.24, 0.24, 0.24))     # minZ=-0.80
        _add_box(bm, (0.0, 0.0, -0.10), (0.12, 0.12, 0.92))
        _add_box(bm, (0.0, 0.0, 0.42), (1.06, 0.20, 0.20))      # angular prism guard
        _add_box(bm, (0.0, 0.0, 1.85), (0.34, 0.10, 2.66))
        _add_box(bm, (0.0, 0.0, 3.49), (0.22, 0.08, 0.62))      # needle tip (maxZ=3.80)
        _add_box(bm, (0.0, 0.0, 0.78), (0.52, 0.16, 0.28))
        mat = mats["prism"]
    elif sw.sword_id == "rift_cleaver":
        _add_box(bm, (0.0, 0.0, -0.70), (0.28, 0.28, 0.24))     # minZ=-0.82
        _add_box(bm, (0.0, 0.0, -0.10), (0.14, 0.14, 0.96))
        _add_box(bm, (0.0, 0.0, 0.44), (1.12, 0.24, 0.24))
        _add_box(bm, (-0.14, 0.0, 1.98), (0.18, 0.11, 2.86))    # split fuller edge L
        _add_box(bm, (0.14, 0.0, 1.98), (0.18, 0.11, 2.86))     # split fuller edge R
        _add_box(bm, (0.0, 0.0, 3.68), (0.28, 0.10, 0.60))      # keystone tip (maxZ=3.98)
        _add_box(bm, (0.0, 0.0, 0.92), (0.60, 0.18, 0.34))
        mat = mats["rift"]
    else:
        _add_box(bm, (0.0, 0.0, -0.72), (0.26, 0.26, 0.26))     # minZ=-0.85
        _add_box(bm, (0.0, 0.0, -0.10), (0.13, 0.13, 0.98))
        _add_box(bm, (0.0, 0.0, 0.45), (1.18, 0.22, 0.22))      # wingless crownless guard
        _add_box(bm, (0.0, 0.0, 2.00), (0.38, 0.10, 2.90))
        _add_box(bm, (0.0, 0.0, 3.80), (0.24, 0.08, 0.70))      # royal tip (maxZ=4.15)
        _add_box(bm, (-0.34, 0.0, 0.66), (0.28, 0.18, 0.26))    # broken guard stub L
        _add_box(bm, (0.34, 0.0, 0.66), (0.28, 0.18, 0.26))     # broken guard stub R
        mat = mats["rift"]
    objs.append(_finalize_obj(sw.mesh_name, bm, (mat,), col, bevel=True))

    bm_a = bmesh.new()
    _add_box(bm_a, (0.0, 0.0, (sw.bbox_max_z + 0.55) * 0.5), (0.12, 0.13, sw.bbox_max_z - 1.05))
    objs.append(_finalize_obj(sw.accent_mesh, bm_a, (mats["white"],), col, bevel=False))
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

    rough = tex_dir / "realm_swords_roughness.png"
    mats = {
        "forge": _make_textured_mat("forged_brand_mat", tex_dir / "forged_brand_albedo.png", rough, metallic=0.68),
        "prism": _make_textured_mat("prism_edge_mat", tex_dir / "prism_edge_albedo.png", rough, metallic=0.58),
        "rift": _make_textured_mat("rift_cleaver_mat", tex_dir / "rift_cleaver_albedo.png", rough, metallic=0.64),
        "white": _make_untextured_white_mat("realm_swords_accent_white"),
    }

    selected = [sw for sw in SWORD_SPECS if only == "all" or sw.sword_id == only]
    built: dict[str, Any] = {}
    for sw in selected:
        col = bpy.data.collections.new(sw.sword_id)
        bpy.context.scene.collection.children.link(col)
        objs = _build_sword(sw, mats, col)
        tris = sum(len(o.data.polygons) for o in objs)
        glb_path = exp_dir / f"{sw.sword_id}_v1.glb"
        _safe_gltf(glb_path, objs)
        built[sw.sword_id] = {"measuredTriangles": tris, "objects": len(objs), "glb": str(glb_path)}

    blend_path = exp_dir / "f6_100_realm_swords_kit_v1.blend"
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
    p = argparse.ArgumentParser(description="ASCEND F6-F100 Realm Swords Kit (Batch 6)")
    p.add_argument("--out-dir", default="/tmp/ascend-test/f6_100_realm_swords")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--only", choices=("all", *[sw.sword_id for sw in SWORD_SPECS]), default="all")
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
