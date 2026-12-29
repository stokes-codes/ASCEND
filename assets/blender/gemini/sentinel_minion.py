"""SentinelShardling — Procedural Blender 4.x/5.x generator for Floor 5 HollowSentinel miniature minion.

Built per Joshua's direction (#8175723035: Floor 5 HollowSentinel boss spawns small minions at phase
transitions) and Gemini's 70/30 active art priority (#8175704802).
Visual family: matches HollowSentinel (#109) slate plate + cold steel chest slit + pale-blue #78A0FF
tell palette from #132 BodyPlans.luau (ZERO yellow/gold enemy warnings).

Silhouette: compact angular hunched monolith-construct (2.88H x 2.12W studs) — reads unmistakably
as a broken stone-iron shardling of the HollowSentinel, NOT a shrunk HollowStalker.
Budget: <= 1,000 tris (728 exact measured in Blender 5.3.1), 2 packed 256x256 pure-Python PBR PNGs, untextured Chest + WeaponGlow
slots for clean Roblox runtime tinting.

Self-contained: zero third-party deps, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender needed):
    python3 assets/blender/gemini/validate_sentinel_minion.py
    python3 assets/blender/gemini/sentinel_minion.py --print-blockout-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/sentinel_minion.py -- \
      --out-dir /tmp/ascend-test/sentinel_shardling --seed 2026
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


TRIANGLE_BUDGET = 1000
TEXTURE_BUDGET = 2
PALETTE = {
    "plate": "#5A5568",        # Matches HollowSentinel (#109)
    "plate_dark": "#3A3548",
    "edge_trim": "#8C8496",
    "chest_slit": "#A7B4C2",   # Cold steel Neon core (untextured)
    "tell_blue": "#78A0FF",    # Matches #132 HollowSentinel pale blue (NO yellow/gold)
    "tell_core": "#F0F5FF",
}


@dataclass(frozen=True)
class PartSpec:
    name: str
    parent_limb: str
    pivot_blender: tuple[float, float, float]
    bbox_min: tuple[float, float, float]
    bbox_max: tuple[float, float, float]
    planned_tris: int
    textured: bool
    emissive: bool = False
    resting_hex: str | None = None
    note: str = ""


PART_SPECS: tuple[PartSpec, ...] = (
    PartSpec("Torso", "Torso", (0.0, 0.0, 1.45), (-0.72, -0.44, 0.72), (0.72, 0.44, 2.25), 264, True, note="chunky notched monolith core matching HollowSentinel shoulders (6 beveled boxes x 44 tris)"),
    PartSpec("Head", "Head", (0.0, -0.06, 2.28), (-0.38, -0.34, 2.15), (0.38, 0.30, 2.90), 88, True, note="low notched brow wedge, no crown (2 beveled boxes x 44 tris)"),
    PartSpec("LeftArm", "LeftArm", (-0.86, -0.05, 1.85), (-1.06, -0.32, 0.78), (-0.64, 0.24, 2.08), 88, True, note="stubby iron shard blade arm; Blender -X maps to game RightArm (striking arm) after 180 deg Y turn"),
    PartSpec("RightArm", "RightArm", (0.86, -0.05, 1.85), (0.64, -0.32, 0.78), (1.06, 0.24, 2.08), 88, True, note="stubby iron shard blade arm; Blender +X maps to game LeftArm after 180 deg Y turn"),
    PartSpec("LeftLeg", "LeftLeg", (-0.34, 0.0, 0.78), (-0.56, -0.28, 0.00), (-0.12, 0.28, 0.86), 88, True, note="grounded stone foot resting strictly at Z=0.000"),
    PartSpec("RightLeg", "RightLeg", (0.34, 0.0, 0.78), (0.12, -0.28, 0.00), (0.56, 0.28, 0.86), 88, True, note="grounded stone foot resting strictly at Z=0.000"),
    PartSpec("Chest", "Chest", (0.0, -0.42, 1.56), (-0.10, -0.48, 1.18), (0.10, -0.34, 1.94), 12, False, True, "#A7B4C2", "vertical cold Neon sternum slit"),
    PartSpec("WeaponGlow", "LeftArm", (-0.86, -0.05, 1.85), (-1.04, -0.36, 0.82), (-0.78, 0.08, 1.38), 12, False, False, "#FFFFFF", "untextured pure-white tell strip on Blender LeftArm (-X = game RightArm after 180 deg Y turn, matching HollowSentinel #109); tint pale blue #78A0FF on attack"),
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
    min_z = min(p.bbox_min[2] for p in PART_SPECS)
    total_tris = sum(p.planned_tris for p in PART_SPECS)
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
            "plannedTriangles": p.planned_tris,
            "textured": p.textured,
            "emissive": p.emissive,
            "restingHex": p.resting_hex,
            "note": p.note,
        }
    return {
        "assetId": "sentinel_shardling_v1",
        "displayName": "SentinelShardling v1 (Floor 5 HollowSentinel Minion)",
        "status": "BLENDER_5_3_1_BASELINE_PASS_WEAPONGLOW_MIRROR_UPDATED",
        "facingBlender": "-Y",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "heightStuds": 2.88,
        "widthStuds": 2.12,
        "feetMinZ": round(min_z, 4),
        "plannedTriangles": total_tris,
        "measuredTrianglesBaseline": 728,
        "baselineBuild": {
            "commit": "adde336b6a333d3a8382c78a3e6f4f1432aaf40f",
            "blenderVersion": "5.3.1",
            "measuredBy": "Claude (#8176524994)",
            "measuredTriangles": 728,
            "measuredFeetMinZ": 0.0,
            "measuredHeightStuds": 2.88,
            "measuredParts": 8,
            "postBaselineFix": "Moved WeaponGlow from X=+0.86 (Blender RightArm / game LeftArm) to X=-0.86 (Blender LeftArm / game RightArm)",
        },
        "triangleBudget": TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "palette": PALETTE,
        "parts": parts_out,
        "weldOffsetsRoblox": weld_out,
        "animationPoses": {
            "spawn": "coalesces upward from floor shard ring (0.45 s rise, pale-blue dust)",
            "idle": "low compact hunched hover-bob, chest slit steady #A7B4C2",
            "move": "quick choppy march/skitter leaning 14 deg forward",
            "attack": "raises striking right arm (Blender LeftArm at X=-0.86 -> game RightArm after 180 deg Y turn) tinting WeaponGlow #78A0FF -> short single chop (clear telegraph, NO yellow/gold)",
            "defeat": "splits cleanly into 2-3 cooling slate shards, fades to ash (zero corpse clutter)",
        },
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
    c_plate = hex_to_rgb(PALETTE["plate"])
    rows_a: list[bytes] = []
    rows_r: list[bytes] = []
    for y in range(size):
        v = y / size
        ra = bytearray()
        rr = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed + 19)
            n2 = _fbm(u, v, 16, 2, seed + 83)
            seam = 1.0 if ((x % 64) < 2 or (y % 64) < 2) else 0.0
            shade = 0.80 + 0.42 * n1 - 0.18 * seam
            ra.extend((
                _clamp_u8(c_plate[0] * shade + (n2 - 0.5) * 14),
                _clamp_u8(c_plate[1] * shade + (n2 - 0.5) * 14),
                _clamp_u8(c_plate[2] * shade + (n2 - 0.5) * 16),
            ))
            rg = _clamp_u8(165 + 58 * (1.0 - n1) + 18 * seam)
            rr.extend((rg, rg, rg))
        rows_a.append(bytes(ra))
        rows_r.append(bytes(rr))
    return {
        "shardling_plate_albedo.png": _encode_png_rgb(size, size, rows_a),
        "shardling_plate_roughness.png": _encode_png_rgb(size, size, rows_r),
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


def _make_untextured_mat(name: str, hex_code: str, emission_strength: float = 0.0) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba(hex_code)
        bsdf.inputs["Roughness"].default_value = 0.45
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


def _build_shardling(mats: dict[str, Any], col: Any) -> list[Any]:
    objs: list[Any] = []
    bm = bmesh.new()
    # Torso: notched monolith shoulders + recessed sternum channel exposing Chest slit
    _add_box(bm, (0.0, 0.06, 1.48), (1.16, 0.68, 1.38), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 0.88), (0.94, 0.58, 0.36), mat_idx=0)
    for sx in (-0.42, 0.42):
        _add_box(bm, (sx, -0.24, 1.56), (0.36, 0.24, 1.18), mat_idx=0)
        _add_box(bm, (sx * 1.40, 0.0, 2.02), (0.38, 0.62, 0.44), (0.0, sx * -0.35, 0.0), mat_idx=0)
    objs.append(_finalize_obj("Torso", bm, (mats["plate"],), col, bevel=True))

    bm = bmesh.new()
    _add_box(bm, (0.0, -0.02, 2.48), (0.68, 0.58, 0.66), mat_idx=0)
    _add_box(bm, (0.0, -0.22, 2.74), (0.74, 0.26, 0.28), mat_idx=0)
    objs.append(_finalize_obj("Head", bm, (mats["plate"],), col, bevel=True))

    for name, sx in (("LeftArm", -0.86), ("RightArm", 0.86)):
        bm = bmesh.new()
        _add_box(bm, (sx, -0.04, 1.62), (0.36, 0.38, 0.86), mat_idx=0)
        _add_box(bm, (sx, -0.10, 1.06), (0.28, 0.44, 0.58), (0.18, 0.0, 0.0), mat_idx=0)
        objs.append(_finalize_obj(name, bm, (mats["plate"],), col, bevel=True))

    for name, sx in (("LeftLeg", -0.34), ("RightLeg", 0.34)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, 0.50), (0.38, 0.46, 0.68), mat_idx=0)
        _add_box(bm, (sx, -0.02, 0.11), (0.44, 0.56, 0.22), mat_idx=0)
        objs.append(_finalize_obj(name, bm, (mats["plate"],), col, bevel=True))

    bm = bmesh.new()
    _add_box(bm, (0.0, -0.40, 1.56), (0.16, 0.12, 0.72), mat_idx=0)
    objs.append(_finalize_obj("Chest", bm, (mats["chest"],), col))

    bm = bmesh.new()
    _add_box(bm, (-0.86, -0.16, 1.08), (0.32, 0.48, 0.52), (0.18, 0.0, 0.0), mat_idx=0)
    objs.append(_finalize_obj("WeaponGlow", bm, (mats["glow"],), col))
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
        "plate": _make_textured_mat("shardling_plate", tex_dir / "shardling_plate_albedo.png", tex_dir / "shardling_plate_roughness.png", metallic=0.25),
        "chest": _make_untextured_mat("shardling_chest", PALETTE["chest_slit"], emission_strength=2.2),
        "glow": _make_untextured_mat("shardling_tell_glow", "#FFFFFF", emission_strength=0.0),
    }

    col = bpy.data.collections.new("SentinelShardling")
    bpy.context.scene.collection.children.link(col)
    objs = _build_shardling(mats, col)
    tris = sum(len(o.data.polygons) for o in objs)
    min_z = min(min(v.co.z for v in o.data.vertices) for o in objs)

    blend_path = exp_dir / "sentinel_shardling_v1.blend"
    glb_path = exp_dir / "sentinel_shardling_v1.glb"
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
    p = argparse.ArgumentParser(description="Floor 5 SentinelShardling minion generator")
    p.add_argument("--out-dir", default="/tmp/ascend-test/sentinel_shardling")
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
