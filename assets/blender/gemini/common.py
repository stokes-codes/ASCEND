"""Shared Blender 4.x (bpy + bmesh) procedural asset toolkit for ASCEND ART-03.

Conventions (aligned with assets/blender/IMPORT_MANIFEST.json and Claude's ART-03 handoff):
- 1 Blender unit = 1 Roblox stud
- Z up, facing -Y, feet resting at Z = 0.0
- Roblox coordinate conversion from Blender: (X, Z, -Y)
- Seven required rigid enemy meshes: Torso, Head, LeftArm, RightArm, LeftLeg, RightLeg, Chest
- Extra pieces list their parentLimb in PROPOSED_IMPORT_MANIFEST.json
- Emissive warning/core meshes stay untextured so runtime code can recolor them cleanly
- Visual-only meshes: no hitboxes, no baked VFX, no collision hulls

Pure math/spec helpers work in standard Python 3 without Blender so CI/static checks
can validate manifests, pivots, and Roblox weld offsets offline.
"""

from __future__ import annotations

from dataclasses import dataclass
import json
import math
from pathlib import Path
import random
from typing import Any, Iterable, Sequence

try:
    import bpy  # type: ignore
    import bmesh  # type: ignore
    from mathutils import Euler, Matrix, Vector  # type: ignore

    HAS_BLENDER = True
except ImportError:
    bpy = None  # type: ignore
    bmesh = None  # type: ignore
    Euler = None  # type: ignore
    Matrix = None  # type: ignore
    Vector = None  # type: ignore
    HAS_BLENDER = False


REQUIRED_ENEMY_PARTS: tuple[str, ...] = (
    "Torso",
    "Head",
    "LeftArm",
    "RightArm",
    "LeftLeg",
    "RightLeg",
    "Chest",
)

# HollowStalker v2.1 reference dimensions (from assets/blender/IMPORT_MANIFEST.json)
STALKER_REF = {
    "height": 5.925,
    "width": 3.76,
    "triangles": 3460,
    "budget": 3500,
    "pivotsBlender": {
        "Torso": [0.0, 0.0, 3.0],
        "Head": [0.0, -0.2, 4.5],
        "LeftArm": [-1.45, 0.0, 4.1],
        "RightArm": [1.45, 0.0, 4.1],
        "LeftLeg": [-0.43, 0.0, 2.0],
        "RightLeg": [0.43, 0.0, 2.0],
        "Chest": [0.0, -0.34, 3.48],
    },
}


@dataclass(frozen=True)
class PartSpec:
    name: str
    parent_limb: str
    pivot: tuple[float, float, float]
    pivot_note: str
    expected_min: tuple[float, float, float]
    expected_max: tuple[float, float, float]
    target_tris: int
    textured: bool = True
    emissive: bool = False
    glow_slot: str | None = None


def hex_to_linear_rgba(hex_code: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    """Convert #RRGGBB sRGB hex color to linear RGBA for Blender shader nodes."""
    cleaned = hex_code.lstrip("#")
    if len(cleaned) != 6:
        raise ValueError(f"Invalid hex color: {hex_code!r}")
    srgb = [int(cleaned[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]

    def to_lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (to_lin(srgb[0]), to_lin(srgb[1]), to_lin(srgb[2]), alpha)


def blender_to_roblox_vec(vec: Sequence[float]) -> list[float]:
    """Convert Blender (X, Y, Z up, -Y forward) vector to Roblox (X, Z, -Y)."""
    return [round(float(vec[0]), 4), round(float(vec[2]), 4), round(float(-vec[1]), 4)]


def compute_weld_offset_roblox(
    center_blender: Sequence[float],
    pivot_blender: Sequence[float],
) -> list[float]:
    """Compute mesh center minus joint pivot, expressed in Roblox (X, Y-up, Z) studs."""
    delta = (
        float(center_blender[0]) - float(pivot_blender[0]),
        float(center_blender[1]) - float(pivot_blender[1]),
        float(center_blender[2]) - float(pivot_blender[2]),
    )
    return blender_to_roblox_vec(delta)


def bbox_summary(
    mn: Sequence[float],
    mx: Sequence[float],
) -> dict[str, list[float]]:
    size = [round(float(mx[i]) - float(mn[i]), 4) for i in range(3)]
    center = [round((float(mn[i]) + float(mx[i])) * 0.5, 4) for i in range(3)]
    return {
        "size": size,
        "min": [round(float(v), 4) for v in mn],
        "max": [round(float(v), 4) for v in mx],
        "center": center,
    }


def require_blender() -> None:
    if not HAS_BLENDER:
        raise RuntimeError(
            "This operation requires Blender (bpy). Run via: "
            "blender --background --python <script.py> -- [args]"
        )


def reset_scene(seed: int = 2026) -> None:
    """Clear default Blender scene and set deterministic 1-unit = 1-stud metric setup."""
    require_blender()
    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = False


def get_or_create_collection(name: str) -> Any:
    require_blender()
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def make_pbr_material(
    name: str,
    base_hex: str,
    roughness: float = 0.78,
    metallic: float = 0.05,
    bump_strength: float = 0.14,
    noise_scale: float = 14.0,
    accent_hex: str | None = None,
) -> Any:
    """Create a procedural dark-fantasy PBR material compatible with Blender 4.x and Cycles baking."""
    require_blender()
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (520, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (220, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-680, 0)

    noise = nodes.new("ShaderNodeTexNoise")
    noise.location = (-440, 120)
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.62
    links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])

    mix_col = nodes.new("ShaderNodeMix")
    mix_col.data_type = "RGBA"
    mix_col.location = (-120, 180)
    base_col = hex_to_linear_rgba(base_hex)
    alt_col = hex_to_linear_rgba(accent_hex) if accent_hex else (
        base_col[0] * 0.72,
        base_col[1] * 0.72,
        base_col[2] * 0.72,
        1.0,
    )
    mix_col.inputs["A"].default_value = base_col
    mix_col.inputs["B"].default_value = alt_col
    links.new(noise.outputs["Fac"], mix_col.inputs["Factor"])
    links.new(mix_col.outputs["Result"], bsdf.inputs["Base Color"])

    rough_map = nodes.new("ShaderNodeMapRange")
    rough_map.location = (-120, -40)
    rough_map.inputs["From Min"].default_value = 0.2
    rough_map.inputs["From Max"].default_value = 0.8
    rough_map.inputs["To Min"].default_value = max(0.08, roughness - 0.12)
    rough_map.inputs["To Max"].default_value = min(0.98, roughness + 0.10)
    links.new(noise.outputs["Fac"], rough_map.inputs["Value"])
    links.new(rough_map.outputs["Result"], bsdf.inputs["Roughness"])

    bump = nodes.new("ShaderNodeBump")
    bump.location = (-120, -240)
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.04
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_emissive_material(name: str, hex_code: str, strength: float = 1.6) -> Any:
    """Create an untextured Neon-ready emissive material (recolorable in Roblox Studio)."""
    require_blender()
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (340, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (40, 0)
    rgba = hex_to_linear_rgba(hex_code)
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 0.35
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = rgba
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = strength
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_lofted_tube(
    bm: Any,
    rings: Sequence[tuple[tuple[float, float, float], float, float, float]],
    segments: int = 10,
    cap_bottom: bool = True,
    cap_top: bool = True,
    material_index: int = 0,
    flatten_front: float = 1.0,
) -> list[Any]:
    """Loft an elliptical cross-section along vertical/sculpted rings in bmesh.

    Each ring tuple is ((cx, cy, cz), rx, ry, yaw_rad).
    Returns created faces so callers can assign material indices cleanly.
    """
    require_blender()
    created_rings: list[list[Any]] = []
    for (cx, cy, cz), rx, ry, yaw in rings:
        cos_y = math.cos(yaw)
        sin_y = math.sin(yaw)
        ring_verts = []
        for s in range(segments):
            theta = (2.0 * math.pi * s) / segments
            lx = math.cos(theta) * rx
            ly = math.sin(theta) * ry
            if ly < 0:
                ly *= flatten_front
            wx = cx + lx * cos_y - ly * sin_y
            wy = cy + lx * sin_y + ly * cos_y
            ring_verts.append(bm.verts.new((wx, wy, cz)))
        created_rings.append(ring_verts)

    faces = []
    for r in range(len(created_rings) - 1):
        r0 = created_rings[r]
        r1 = created_rings[r + 1]
        for s in range(segments):
            sn = (s + 1) % segments
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = material_index
            faces.append(f)

    if cap_bottom and created_rings:
        f = bm.faces.new(list(reversed(created_rings[0])))
        f.material_index = material_index
        faces.append(f)
    if cap_top and created_rings:
        f = bm.faces.new(created_rings[-1])
        f.material_index = material_index
        faces.append(f)
    return faces


def add_box_prism(
    bm: Any,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    material_index: int = 0,
) -> list[Any]:
    """Add an oriented box primitive into an existing bmesh."""
    require_blender()
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(ret["verts"])
    faces = [f for f in bm.faces if all(v in verts for v in f.verts)]
    for f in faces:
        f.material_index = material_index
    return faces


def finalize_part_object(
    name: str,
    bm: Any,
    pivot: tuple[float, float, float],
    materials: Sequence[Any],
    collection: Any,
    smooth: bool = True,
    unwrap_uvs: bool = True,
    recalc_normals: bool = True,
) -> Any:
    """Finalize a bmesh into a clean Blender object with exact joint pivot and applied transforms."""
    require_blender()
    if recalc_normals:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    piv_vec = Vector(pivot)
    for v in bm.verts:
        v.co -= piv_vec

    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()

    for poly in mesh.polygons:
        poly.use_smooth = smooth

    obj = bpy.data.objects.new(name, mesh)
    obj.location = piv_vec
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    collection.objects.link(obj)

    for mat in materials:
        obj.data.materials.append(mat)

    if unwrap_uvs:
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
        bpy.ops.object.mode_set(mode="OBJECT")

    return obj


def measure_object(obj: Any) -> dict[str, Any]:
    """Measure evaluated triangle count, world bounding box, pivot, and Roblox weld offset."""
    require_blender()
    deps = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(deps)
    eval_mesh = eval_obj.to_mesh()
    eval_mesh.calc_loop_triangles()
    tri_count = len(eval_mesh.loop_triangles)

    world_mat = obj.matrix_world
    xs, ys, zs = [], [], []
    for v in eval_mesh.vertices:
        w = world_mat @ v.co
        xs.append(w.x)
        ys.append(w.y)
        zs.append(w.z)
    eval_obj.to_mesh_clear()

    mn = (min(xs), min(ys), min(zs))
    mx = (max(xs), max(ys), max(zs))
    bbox = bbox_summary(mn, mx)
    pivot = [round(float(obj.location.x), 4), round(float(obj.location.y), 4), round(float(obj.location.z), 4)]
    weld_offset_roblox = compute_weld_offset_roblox(bbox["center"], pivot)
    has_uv = len(obj.data.uv_layers) > 0
    return {
        "name": obj.name,
        "triangles": tri_count,
        "pivotBlender": pivot,
        "boundingBoxBlender": bbox,
        "weldOffsetRoblox": weld_offset_roblox,
        "hasUv": has_uv,
        "scale": [round(float(c), 4) for c in obj.scale],
        "rotationEuler": [round(float(c), 4) for c in obj.rotation_euler],
    }


def validate_enemy_rig(
    objects: Sequence[Any],
    specs: Sequence[PartSpec],
    triangle_budget: int = 3500,
) -> dict[str, Any]:
    """Validate required parts, applied transforms, UVs, feet Z=0 alignment, and triangle budget."""
    require_blender()
    by_name = {obj.name: obj for obj in objects}
    spec_by_name = {s.name: s for s in specs}

    missing = [req for req in REQUIRED_ENEMY_PARTS if req not in by_name]
    if missing:
        raise ValueError(f"Missing required enemy rigid parts: {missing}")

    measurements: dict[str, dict[str, Any]] = {}
    total_tris = 0
    lowest_z = math.inf
    highest_z = -math.inf

    for obj in objects:
        info = measure_object(obj)
        measurements[obj.name] = info
        total_tris += info["triangles"]
        lowest_z = min(lowest_z, info["boundingBoxBlender"]["min"][2])
        highest_z = max(highest_z, info["boundingBoxBlender"]["max"][2])

        if info["scale"] != [1.0, 1.0, 1.0]:
            raise ValueError(f"{obj.name} has unapplied scale: {info['scale']}")
        if info["rotationEuler"] != [0.0, 0.0, 0.0]:
            raise ValueError(f"{obj.name} has unapplied rotation: {info['rotationEuler']}")

        part_spec = spec_by_name.get(obj.name)
        if part_spec and part_spec.textured and not info["hasUv"]:
            raise ValueError(f"Textured part {obj.name} is missing UVs")

    if total_tris > triangle_budget:
        raise ValueError(f"Triangle budget exceeded: {total_tris} > {triangle_budget}")
    if lowest_z < -0.05 or lowest_z > 0.08:
        raise ValueError(f"Feet must rest at Z = 0.0 (got lowest Z = {lowest_z:.4f})")

    return {
        "totalTriangles": total_tris,
        "budget": triangle_budget,
        "feetLowestVertexZ": round(lowest_z, 4),
        "totalHeightStuds": round(highest_z - lowest_z, 4),
        "parts": measurements,
    }


def bake_pbr_atlas(
    objects: Sequence[Any],
    textures_dir: Path,
    asset_prefix: str,
    resolution: int = 1024,
) -> dict[str, str]:
    """Pack shared UVs across PBR limbs and bake Color, Normal (+Y OpenGL), Roughness, Metalness PNGs."""
    require_blender()
    textures_dir.mkdir(parents=True, exist_ok=True)
    if not objects:
        return {}

    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=0.015)
    bpy.ops.object.mode_set(mode="OBJECT")

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.render.bake.margin = 8
    scene.render.bake.use_clear = True

    outputs: dict[str, str] = {}
    bake_specs = [
        ("Color", "DIFFUSE", {"use_pass_direct": False, "use_pass_indirect": False, "use_pass_color": True}, "sRGB"),
        ("Normal", "NORMAL", {}, "Non-Color"),
        ("Roughness", "ROUGHNESS", {}, "Non-Color"),
    ]

    for suffix, bake_type, flags, colorspace in bake_specs:
        img = bpy.data.images.new(f"{asset_prefix}_{suffix}", width=resolution, height=resolution, alpha=False)
        img.colorspace_settings.name = colorspace
        temp_nodes = []
        for obj in objects:
            for slot in obj.material_slots:
                mat = slot.material
                if mat and mat.use_nodes:
                    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
                    node.image = img
                    mat.node_tree.nodes.active = node
                    temp_nodes.append((mat.node_tree.nodes, node))

        scene.render.bake.use_pass_direct = flags.get("use_pass_direct", False)
        scene.render.bake.use_pass_indirect = flags.get("use_pass_indirect", False)
        scene.render.bake.use_pass_color = flags.get("use_pass_color", True)
        if bake_type == "NORMAL":
            scene.render.bake.normal_space = "TANGENT"
            scene.render.bake.normal_r = "POS_X"
            scene.render.bake.normal_g = "POS_Y"
            scene.render.bake.normal_b = "POS_Z"

        bpy.ops.object.bake(type=bake_type)
        out_path = textures_dir / f"{asset_prefix}_{suffix}.png"
        img.filepath_raw = str(out_path)
        img.file_format = "PNG"
        img.save()
        outputs[f"{suffix}Map"] = str(out_path)

        for node_list, node in temp_nodes:
            node_list.remove(node)

    # Low constant metalness map (0.06 cloth/stone baseline) for Roblox SurfaceAppearance parity.
    metal_img = bpy.data.images.new(f"{asset_prefix}_Metalness", width=256, height=256, alpha=False)
    metal_img.colorspace_settings.name = "Non-Color"
    metal_img.pixels = [0.06, 0.06, 0.06, 1.0] * (256 * 256)
    metal_path = textures_dir / f"{asset_prefix}_Metalness.png"
    metal_img.filepath_raw = str(metal_path)
    metal_img.file_format = "PNG"
    metal_img.save()
    outputs["MetalnessMap"] = str(metal_path)
    return outputs


def export_assets(
    all_objects: Sequence[Any],
    chest_objects: Sequence[Any],
    exports_dir: Path,
    asset_prefix: str,
    export_fbx: bool = False,
) -> dict[str, str]:
    """Export .blend, combined .glb, separate Chest .glb, and optional .fbx."""
    require_blender()
    exports_dir.mkdir(parents=True, exist_ok=True)
    files: dict[str, str] = {}

    blend_path = exports_dir / f"{asset_prefix}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    files["blend"] = str(blend_path)

    def select_only(objs: Sequence[Any]) -> None:
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        if objs:
            bpy.context.view_layer.objects.active = objs[0]

    glb_path = exports_dir / f"{asset_prefix}.glb"
    select_only(all_objects)
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
    )
    files["glb"] = str(glb_path)

    if chest_objects:
        chest_glb = exports_dir / f"{asset_prefix}_Chest.glb"
        select_only(chest_objects)
        bpy.ops.export_scene.gltf(
            filepath=str(chest_glb),
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=True,
            export_normals=True,
            export_texcoords=True,
            export_materials="EXPORT",
        )
        files["chestGlb"] = str(chest_glb)

    if export_fbx:
        fbx_path = exports_dir / f"{asset_prefix}.fbx"
        select_only(all_objects)
        bpy.ops.export_scene.fbx(
            filepath=str(fbx_path),
            use_selection=True,
            axis_forward="-Z",
            axis_up="Y",
            apply_scale_options="FBX_SCALE_ALL",
        )
        files["fbx"] = str(fbx_path)

    return files


def render_turntable_and_scale(
    target_height: float,
    renders_dir: Path,
    asset_prefix: str,
    samples: int = 24,
) -> dict[str, str]:
    """Render front, side, back, three-quarter, and HollowStalker scale-comparison PNGs."""
    require_blender()
    renders_dir.mkdir(parents=True, exist_ok=True)
    scene = bpy.context.scene
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 1024
    scene.render.image_settings.file_format = "PNG"
    scene.cycles.samples = samples

    world = bpy.data.worlds.new("ASCENDPreviewWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = hex_to_linear_rgba("#1E1C26")
        bg.inputs["Strength"].default_value = 0.65
    scene.world = world

    rig_col = get_or_create_collection("PreviewRig")

    def add_light(name: str, loc: tuple[float, float, float], energy: float, color_hex: str) -> None:
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = 4.0
        ldata.color = hex_to_linear_rgba(color_hex)[:3]
        lobj = bpy.data.objects.new(name, ldata)
        lobj.location = loc
        direction = Vector((0.0, 0.0, target_height * 0.5)) - Vector(loc)
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        rig_col.objects.link(lobj)

    add_light("KeyLight", (4.5, -7.5, 8.5), 420.0, "#F5E9D6")
    add_light("RimLight", (-5.0, 6.5, 7.0), 260.0, "#966EDC")
    add_light("FillLight", (-5.5, -4.5, 3.0), 120.0, "#B8C4D8")

    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    rig_col.objects.link(cam_obj)
    scene.camera = cam_obj

    mid_z = target_height * 0.5
    dist = target_height * 1.85
    views = {
        "front": (0.0, -dist, mid_z + 0.3),
        "side": (dist, 0.0, mid_z + 0.3),
        "back": (0.0, dist, mid_z + 0.3),
        "three_quarter": (dist * 0.68, -dist * 0.74, mid_z + 1.1),
    }
    rendered: dict[str, str] = {}
    for label, loc in views.items():
        cam_obj.location = loc
        direction = Vector((0.0, 0.0, mid_z)) - Vector(loc)
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        out_path = renders_dir / f"{asset_prefix}_{label}.png"
        scene.render.filepath = str(out_path)
        bpy.ops.render.render(write_still=True)
        rendered[label] = str(out_path)

    # Side-by-side HollowStalker scale reference blockout (5.925 studs tall at X = -3.4).
    bm = bmesh.new()
    add_box_prism(bm, (-3.4, 0.0, 2.9625), (1.8, 0.9, 5.925))
    ref_mat = make_pbr_material("StalkerScaleRef", "#4A4654", roughness=0.9, metallic=0.0)
    ref_obj = finalize_part_object("StalkerScaleRef", bm, (-3.4, 0.0, 0.0), [ref_mat], rig_col, smooth=False, unwrap_uvs=False)

    cam_obj.location = (-1.6, -dist * 1.15, mid_z + 0.3)
    direction = Vector((-1.6, 0.0, mid_z)) - Vector(cam_obj.location)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scale_path = renders_dir / f"{asset_prefix}_scale_comparison.png"
    scene.render.filepath = str(scale_path)
    bpy.ops.render.render(write_still=True)
    rendered["scaleComparison"] = str(scale_path)

    bpy.data.objects.remove(ref_obj, do_unlink=True)
    return rendered


def write_proposed_manifest(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
