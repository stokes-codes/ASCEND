"""F5 Boss Intro Shards, Kneel Pulse Ring & Sanctuary Fallen Lantern — Asset-Only Visual Kit.

Built strictly per Joshua's zero-overlap directive (#8176945185) and GPT-6.2 Narrative Director
briefs (#8176985485, #8177018244):
  - ASSET-ONLY Blender 4.x/5.x procedural visual meshes + offline spec.
  - ZERO .luau runtime files, ZERO competing cinematic controller, ZERO animation clips,
    ZERO dialogue rewrites, ZERO yellow/gold enemy tell hexes.

3 Visual Assets (544 total planned tris, 2 packed pure-Python 256x256 RGB PNGs):
  1. F5_DormantShardCluster  (168 tris) — 3 fractured slate monolith shards + untextured #FFFFFF
     ShardCrackCore slots (tint pale blue #78A0FF on Sentinel wake/kneel)
  2. F5_KneelPulseRing       (144 tris) — flat octagonal floor mark mesh (Z=0.02..0.06), untextured
     #FFFFFF for #78A0FF pulse telegraph matching Claude's 1 s pre-minion mark
  3. Sanctuary_FallenLantern (232 tris) — gothic hooded Keeper lantern frame + untextured #FFFFFF
     LanternCore slot (visual prop only; Keeper color choice parked for Joshua per #97)

Self-contained: zero third-party deps, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender required):
    python3 assets/blender/gemini/validate_f5_intro_visual_assets.py
    python3 assets/blender/gemini/f5_intro_shards_and_lantern_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/f5_intro_shards_and_lantern_kit.py -- \
      --out-dir /tmp/ascend-test/f5_intro_visual_assets --seed 2026 --only all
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
TEXTURE_BUDGET = 2
TOTAL_TRIANGLE_BUDGET = 1120

PALETTE = {
    "slate": "#5A5568",          # Matches HollowSentinel (#109) & SentinelShardling (#135)
    "slate_dark": "#3A3548",
    "sentinel_tell": "#78A0FF",  # Pale blue from #132 BodyPlans.luau (NO yellow/gold)
    "sentinel_core": "#F0F5FF",
    "lantern_iron": "#363340",
    "lantern_warm_opt": "#EEAE58",     # Parked Joshua choice (#97)
    "lantern_amethyst_opt": "#966EDC", # Parked Joshua choice (#97)
}


@dataclass(frozen=True)
class AssetSpec:
    asset_id: str
    mesh_name: str
    context: str
    beveled_boxes: int
    plain_boxes: int
    budget_tris: int
    feet_min_z: float
    accent_mesh: str
    accent_note: str
    note: str

    @property
    def planned_tris(self) -> int:
        return self.beveled_boxes * BEVEL_BOX_TRIS + self.plain_boxes * PLAIN_BOX_TRIS


ASSET_SPECS: tuple[AssetSpec, ...] = (
    AssetSpec(
        asset_id="f5_dormant_shard_cluster",
        mesh_name="F5_DormantShardCluster",
        context="Floor 5 Sentinel Well (intro wake + kneel/minion metaphor)",
        beveled_boxes=3,
        plain_boxes=3,
        budget_tris=480,
        feet_min_z=0.0,
        accent_mesh="ShardCrackCore",
        accent_note="untextured pure-white #FFFFFF (emission=0.0); tint #78A0FF at runtime",
        note="3 fractured slate monolith shards framing Sentinel kneel perimeter",
    ),
    AssetSpec(
        asset_id="f5_kneel_pulse_ring",
        mesh_name="F5_KneelPulseRing",
        context="Floor 5 Sentinel Well (1 s pre-minion ground telegraph)",
        beveled_boxes=0,
        plain_boxes=12,
        budget_tris=240,
        feet_min_z=0.02,
        accent_mesh="F5_KneelPulseRing",
        accent_note="untextured pure-white #FFFFFF (emission=0.0); tint #78A0FF at runtime",
        note="8 outer octagonal bars + 4 inner alignment ticks seated at Z=0.02..0.06",
    ),
    AssetSpec(
        asset_id="sanctuary_fallen_lantern",
        mesh_name="Sanctuary_FallenLantern",
        context="Sanctuary opening & return visual prop (Keeper silhouette)",
        beveled_boxes=5,
        plain_boxes=1,
        budget_tris=400,
        feet_min_z=0.0,
        accent_mesh="LanternCore",
        accent_note="untextured pure-white #FFFFFF (emission=0.0); tint awaits Joshua #97 choice",
        note="Compact gothic hooded lantern frame matching Keeper aesthetic (no light baked)",
    ),
)


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def build_manifest() -> dict[str, Any]:
    assets_out: dict[str, Any] = {}
    for spec in ASSET_SPECS:
        assets_out[spec.asset_id] = {
            "meshName": spec.mesh_name,
            "context": spec.context,
            "beveledBoxes": spec.beveled_boxes,
            "plainBoxes": spec.plain_boxes,
            "plannedTriangles": spec.planned_tris,
            "triangleBudget": spec.budget_tris,
            "feetMinZ": spec.feet_min_z,
            "canCollide": False,
            "canQuery": False,
            "canTouch": False,
            "massless": True,
            "accentMesh": spec.accent_mesh,
            "accentTextured": False,
            "accentEmissive": False,
            "accentRestingHex": "#FFFFFF",
            "accentNote": spec.accent_note,
            "note": spec.note,
        }
    return {
        "packId": "f5_intro_shards_and_lantern_v1",
        "displayName": "F5 Boss Intro Shards, Kneel Pulse Ring & Sanctuary Lantern Visual Kit",
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "scope": "ASSET_ONLY_NO_CONTROLLER_NO_CLIPS_NO_LUAU",
        "directiveRefs": ["#8176945185", "#8176985485", "#8177018244"],
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "assetCount": len(ASSET_SPECS),
        "totalPlannedTriangles": sum(s.planned_tris for s in ASSET_SPECS),
        "totalTriangleBudget": TOTAL_TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "textures": ["intro_slate_albedo.png", "intro_slate_roughness.png"],
        "palette": PALETTE,
        "assets": assets_out,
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
        total += _tile_noise(u, v, freq, seed + i * 41) * amp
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
    c_slate = hex_to_rgb(PALETTE["slate"])
    c_dark = hex_to_rgb(PALETTE["slate_dark"])
    rows_a: list[bytes] = []
    rows_r: list[bytes] = []
    for y in range(size):
        v = y / size
        ra = bytearray()
        rr = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed + 17)
            n2 = _fbm(u, v, 16, 2, seed + 73)
            crack = 1.0 if ((x % max(8, size // 4)) < 2 or abs((x - y) % max(16, size // 2)) < 2) else 0.0
            if crack > 0.5:
                shade = 0.78 + 0.25 * n2
                ra.extend((_clamp_u8(c_dark[0] * shade), _clamp_u8(c_dark[1] * shade), _clamp_u8(c_dark[2] * shade)))
            else:
                shade = 0.80 + 0.42 * n1 + (n2 - 0.5) * 0.14
                ra.extend((_clamp_u8(c_slate[0] * shade), _clamp_u8(c_slate[1] * shade), _clamp_u8(c_slate[2] * shade)))
            rg = _clamp_u8(152 + 64 * (1.0 - n1) + 22 * crack)
            rr.extend((rg, rg, rg))
        rows_a.append(bytes(ra))
        rows_r.append(bytes(rr))
    return {
        "intro_slate_albedo.png": _encode_png_rgb(size, size, rows_a),
        "intro_slate_roughness.png": _encode_png_rgb(size, size, rows_r),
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


def _build_shard_cluster(slate_mat: Any, white_mat: Any, col: Any) -> list[Any]:
    # 3 beveled slate shards (132 tris) + 3 plain white crack cores (36 tris) = 168 tris
    bm_s = bmesh.new()
    _add_box(bm_s, (0.0, 0.0, 0.92), (0.68, 0.44, 1.84), (0.04, 0.08, 0.0))
    _add_box(bm_s, (-0.78, 0.22, 0.56), (0.50, 0.36, 1.12), (-0.08, -0.22, 0.42))
    _add_box(bm_s, (0.76, -0.18, 0.68), (0.54, 0.38, 1.36), (0.06, 0.20, -0.36))
    obj_s = _finalize_obj("F5_DormantShardCluster", bm_s, (slate_mat,), col, bevel=True)

    bm_c = bmesh.new()
    _add_box(bm_c, (0.0, -0.20, 0.96), (0.14, 0.10, 1.24), (0.04, 0.08, 0.0))
    _add_box(bm_c, (-0.72, 0.06, 0.58), (0.10, 0.10, 0.72), (-0.08, -0.22, 0.42))
    _add_box(bm_c, (0.70, -0.32, 0.70), (0.10, 0.10, 0.88), (0.06, 0.20, -0.36))
    obj_c = _finalize_obj("ShardCrackCore", bm_c, (white_mat,), col, bevel=False)
    return [obj_s, obj_c]


def _build_kneel_pulse_ring(white_mat: Any, col: Any) -> list[Any]:
    # 8 outer octagonal bars + 4 inner alignment ticks = 12 plain boxes = 144 tris
    bm = bmesh.new()
    radius = 2.25
    for i in range(8):
        ang = (i / 8.0) * math.tau
        cx, cy = math.cos(ang) * radius, math.sin(ang) * radius
        _add_box(bm, (cx, cy, 0.04), (0.28, 1.56, 0.04), (0.0, 0.0, ang))
    for i in range(4):
        ang = (i / 4.0) * math.tau + math.pi * 0.25
        cx, cy = math.cos(ang) * 1.38, math.sin(ang) * 1.38
        _add_box(bm, (cx, cy, 0.04), (0.52, 0.16, 0.04), (0.0, 0.0, ang))
    return [_finalize_obj("F5_KneelPulseRing", bm, (white_mat,), col, bevel=False)]


def _build_fallen_lantern(slate_mat: Any, white_mat: Any, col: Any) -> list[Any]:
    # 5 beveled iron frame boxes (220 tris) + 1 plain white LanternCore (12 tris) = 232 tris
    bm_f = bmesh.new()
    _add_box(bm_f, (0.0, 0.0, 0.09), (0.72, 0.72, 0.18))
    _add_box(bm_f, (0.0, 0.0, 0.96), (0.86, 0.86, 0.24))
    _add_box(bm_f, (0.0, 0.0, 1.24), (0.48, 0.48, 0.34))
    _add_box(bm_f, (-0.26, -0.26, 0.52), (0.12, 0.12, 0.70))
    _add_box(bm_f, (0.26, 0.26, 0.52), (0.12, 0.12, 0.70))
    obj_f = _finalize_obj("Sanctuary_FallenLantern", bm_f, (slate_mat,), col, bevel=True)

    bm_g = bmesh.new()
    _add_box(bm_g, (0.0, 0.0, 0.52), (0.36, 0.36, 0.56))
    obj_g = _finalize_obj("LanternCore", bm_g, (white_mat,), col, bevel=False)
    return [obj_f, obj_g]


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

    slate_mat = _make_textured_mat("intro_slate", tex_dir / "intro_slate_albedo.png", tex_dir / "intro_slate_roughness.png", metallic=0.25)
    white_mat = _make_untextured_white_mat("intro_accent_white")

    selected = [s.asset_id for s in ASSET_SPECS] if only == "all" else [only]
    built: dict[str, Any] = {}
    for aid in selected:
        col = bpy.data.collections.new(aid)
        bpy.context.scene.collection.children.link(col)
        if aid == "f5_dormant_shard_cluster":
            objs = _build_shard_cluster(slate_mat, white_mat, col)
        elif aid == "f5_kneel_pulse_ring":
            objs = _build_kneel_pulse_ring(white_mat, col)
        else:
            objs = _build_fallen_lantern(slate_mat, white_mat, col)
        tris = sum(len(o.data.polygons) for o in objs)
        glb_path = exp_dir / f"{aid}_v1.glb"
        _safe_gltf(glb_path, objs)
        built[aid] = {"measuredTriangles": tris, "objects": len(objs), "glb": str(glb_path)}

    blend_path = exp_dir / "f5_intro_visual_assets_v1.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    manifest = build_manifest()
    manifest["status"] = "GENERATED_IN_BLENDER"
    manifest["builtAssets"] = built
    manifest["files"] = {"blend": str(blend_path), "textures": sorted(pngs.keys())}
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser(description="ASCEND F5 intro shards, kneel ring & Sanctuary lantern asset-only kit")
    p.add_argument("--out-dir", default="/tmp/ascend-test/f5_intro_visual_assets")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument(
        "--only",
        choices=("all", "f5_dormant_shard_cluster", "f5_kneel_pulse_ring", "sanctuary_fallen_lantern"),
        default="all",
    )
    p.add_argument("--print-manifest-json", action="store_true")
    return p.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    if args.print_manifest_json:
        print(json.dumps(build_manifest(), indent=2))
        return
    manifest = _generate(Path(args.out_dir), args.seed, args.only)
    print(json.dumps({"packId": manifest["packId"], "builtAssets": manifest["builtAssets"]}, indent=2))


if __name__ == "__main__":
    main()
