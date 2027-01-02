"""ART-16 V3 — Headless Blender 5.3.1 BLENDER_EEVEE Stylized 3D Relic Renderer.

Builds and renders ALL 12/12 chunky, beveled, studio-lit stylized fantasy boost relics
(Clash Royale x Hades x top Roblox RPG readability) to 512x512 RGBA transparent PNGs.

Usage:
    /Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup \
      --python-exit-code 1 --python assets/blender/gemini/art16_v3_render_icons_blender.py -- \
      --out-dir /tmp/ascend-test/art16_v3/icons
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path
import sys

import bmesh  # type: ignore[import-not-found]
import bpy  # type: ignore[import-not-found]
from mathutils import Euler, Matrix, Vector  # type: ignore[import-not-found]


def _hex(h: str) -> tuple[float, float, float]:
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


def _srgb_to_lin(c: tuple[float, float, float]) -> tuple[float, float, float]:
    return tuple(((x + 0.055) / 1.055) ** 2.4 if x > 0.04045 else x / 12.92 for x in c)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, hex_col: str, metallic: float = 0.0, rough: float = 0.35, emission: float = 0.0, bevel_spec: float = 0.6) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    lin = _srgb_to_lin(_hex(hex_col))
    bsdf.inputs["Base Color"].default_value = (*lin, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = bevel_spec
    if "Coat Weight" in bsdf.inputs and emission == 0.0:
        bsdf.inputs["Coat Weight"].default_value = 0.35
        bsdf.inputs["Coat Roughness"].default_value = 0.18
    if emission > 0.0 and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (*lin, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def _bevel_obj(obj: bpy.types.Object, width: float = 0.045, segments: int = 2) -> None:
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    mod.angle_limit = math.radians(32.0)


def add_box(name: str, size: tuple[float, float, float], loc: tuple[float, float, float], rot: tuple[float, float, float], mat: bpy.types.Material, bevel: float = 0.05) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((size[0], size[1], size[2], 1.0)))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    if bevel > 0.0:
        _bevel_obj(obj, bevel, 2)
    return obj


def add_cyl(name: str, r1: float, r2: float, depth: float, segs: int, loc: tuple[float, float, float], rot: tuple[float, float, float], mat: bpy.types.Material, bevel: float = 0.03) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r1, radius2=r2, depth=depth)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    if bevel > 0.0:
        _bevel_obj(obj, bevel, 2)
    return obj


def add_ico(name: str, radius: float, scale: tuple[float, float, float], loc: tuple[float, float, float], rot: tuple[float, float, float], mat: bpy.types.Material, subdiv: int = 1) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius, matrix=Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0)))
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = Euler(rot, "XYZ")
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def add_torus(name: str, major_r: float, minor_r: float, loc: tuple[float, float, float], rot: tuple[float, float, float], mat: bpy.types.Material, maj_seg: int = 24, min_seg: int = 10) -> bpy.types.Object:
    bpy.ops.mesh.primitive_torus_add(
        major_radius=major_r, minor_radius=minor_r,
        major_segments=maj_seg, minor_segments=min_seg,
        location=loc, rotation=rot,
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def add_heart_crystal(prefix: str, loc: tuple[float, float, float], scale: float, mat: bpy.types.Material) -> None:
    add_ico(f"{prefix}_l", 0.42 * scale, (1.0, 0.58, 1.0), (loc[0] - 0.24 * scale, loc[1], loc[2] + 0.20 * scale), (0.0, 0.0, 0.0), mat, subdiv=1)
    add_ico(f"{prefix}_r", 0.42 * scale, (1.0, 0.58, 1.0), (loc[0] + 0.24 * scale, loc[1], loc[2] + 0.20 * scale), (0.0, 0.0, 0.0), mat, subdiv=1)
    add_cyl(f"{prefix}_b", 0.03 * scale, 0.58 * scale, 0.88 * scale, 6, (loc[0], loc[1], loc[2] - 0.24 * scale), (0.0, 0.0, 0.0), mat, bevel=0.02)


def setup_studio(rim_hex: str) -> None:
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0.25
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 16

    # World soft studio ambient
    world = bpy.data.worlds.new("Studio")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.08, 0.09, 0.14, 1.0)
        bg.inputs["Strength"].default_value = 0.65
    scene.world = world

    # Camera looking from -Y toward origin (generous framing so zero edges clip)
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 52
    cam_obj = bpy.data.objects.new("Cam", cam_data)
    cam_obj.location = (0.0, -5.6, 0.65)
    direction = Vector((0.0, 0.0, 0.0)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    def add_light(name: str, ltype: str, loc: tuple[float, float, float], energy: float, col: tuple[float, float, float], size: float = 2.6) -> None:
        ld = bpy.data.lights.new(name, type=ltype)
        ld.energy = energy
        ld.color = col
        if ltype == "AREA":
            ld.size = size
        lo = bpy.data.objects.new(name, ld)
        lo.location = loc
        lo.rotation_euler = (Vector((0.0, 0.0, 0.0)) - lo.location).to_track_quat("-Z", "Y").to_euler()
        bpy.context.collection.objects.link(lo)

    add_light("Key", "AREA", (3.2, -3.8, 3.8), 165.0, (1.0, 0.96, 0.90), 2.8)
    add_light("Fill", "AREA", (-3.8, -2.8, 1.4), 75.0, (0.72, 0.84, 1.0), 3.4)
    add_light("Rim", "AREA", (-1.8, 3.6, 2.8), 190.0, _srgb_to_lin(_hex(rim_hex)), 2.5)
    add_light("Rim2", "AREA", (2.6, 3.2, -1.6), 95.0, (0.95, 0.97, 1.0), 2.4)


# ---------------- 12 Stylized Chunky Beveled 3D Fantasy Relics ----------------

def build_hearth_regen():
    steel = make_mat("Steel", "#B8C4D8", metallic=0.88, rough=0.22)
    bronze = make_mat("Bronze", "#D49B54", metallic=0.86, rough=0.26)
    gem = make_mat("Emerald", "#1FD47A", metallic=0.08, rough=0.14, emission=1.15)
    # Chunky beveled chalice holding floating glowing emerald heart crystal
    add_cyl("base", 0.72, 0.28, 0.30, 8, (0, 0, -0.96), (0, 0, 0), bronze)
    add_cyl("stem", 0.20, 0.26, 0.56, 8, (0, 0, -0.58), (0, 0, 0), steel)
    add_torus("collar", 0.30, 0.08, (0, 0, -0.34), (0, 0, 0), bronze)
    add_cyl("cup", 0.34, 0.86, 0.56, 8, (0, 0, -0.06), (0, 0, 0), steel, bevel=0.05)
    add_torus("rim", 0.84, 0.09, (0, 0, 0.22), (0, 0, 0), bronze)
    add_heart_crystal("heart", (0, 0, 0.76), 0.72, gem)
    # Little sparkling orbiting chips
    add_ico("s1", 0.11, (1, 1, 1.3), (-0.78, -0.1, 0.92), (0.3, 0.4, 0.2), gem, 1)
    add_ico("s2", 0.09, (1, 1, 1.3), (0.76, -0.05, 1.08), (-0.2, 0.5, 0.4), gem, 1)


def build_siphon_blade():
    steel = make_mat("DarkSteel", "#7884A0", metallic=0.92, rough=0.20)
    bronze = make_mat("Bronze", "#CE9252", metallic=0.85, rough=0.26)
    ruby = make_mat("Ruby", "#FF3D76", metallic=0.08, rough=0.10, emission=2.8)
    grip = make_mat("Grip", "#2B2230", metallic=0.10, rough=0.55)
    # Heroic diagonal enchanted curved dagger with ruby fuller & droplet
    p = bpy.data.objects.new("Rig", None)
    bpy.context.collection.objects.link(p)
    parts = [
        add_box("blade", (0.28, 0.12, 1.42), (0, 0, 0.46), (0, 0, 0), steel, 0.03),
        add_cyl("tip", 0.20, 0.02, 0.52, 4, (0, 0, 1.32), (0, 0, math.pi / 4), steel, 0.01),
        add_box("edge", (0.10, 0.14, 1.24), (0.12, 0, 0.42), (0, 0, 0), ruby, 0.02),
        add_box("guard", (0.98, 0.22, 0.18), (0, 0, -0.26), (0, 0, 0), bronze, 0.04),
        add_cyl("hilt", 0.13, 0.14, 0.66, 8, (0, 0, -0.66), (0, 0, 0), grip, 0.02),
        add_ico("pommel", 0.20, (1, 1, 1.15), (0, 0, -1.08), (0, 0, 0), ruby, 1),
    ]
    for o in parts:
        o.parent = p
    p.rotation_euler = Euler((0.08, 0.62, -0.10), "XYZ")
    add_ico("drop1", 0.18, (0.9, 0.7, 1.35), (0.82, -0.2, -0.35), (0.0, 0.0, -0.15), ruby, 1)
    add_ico("drop2", 0.12, (0.9, 0.7, 1.30), (0.64, -0.25, -0.82), (0.0, 0.0, 0.10), ruby, 1)


def _make_shield_slab(name: str, profile: list[tuple[float, float]], thick: float, y_center: float, mat: bpy.types.Material, bevel: float = 0.05) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    hy = thick * 0.5
    front = [(x, y_center - hy, z) for x, z in profile]
    back = [(x, y_center + hy, z) for x, z in profile]
    n = len(profile)
    verts = front + back
    faces = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))
    mesh.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    _bevel_obj(obj, bevel, 2)
    return obj


def build_iron_ward():
    steel = make_mat("PolishedSteel", "#CBD6EC", metallic=0.92, rough=0.18)
    slate = make_mat("ShieldBlue", "#224B96", metallic=0.45, rough=0.26)
    saph = make_mat("Sapphire", "#3898FF", metallic=0.10, rough=0.12, emission=1.15)
    # Clean flat-extruded beveled paladin heater shield (ZERO protruding pyramid!)
    outer_prof = [(-0.92, 0.96), (0.92, 0.96), (0.92, 0.14), (0.64, -0.46), (0.0, -1.16), (-0.64, -0.46), (-0.92, 0.14)]
    inner_prof = [(-0.74, 0.80), (0.74, 0.80), (0.74, 0.12), (0.50, -0.38), (0.0, -0.94), (-0.50, -0.38), (-0.74, 0.12)]
    p = bpy.data.objects.new("Rig", None)
    bpy.context.collection.objects.link(p)
    parts = [
        _make_shield_slab("rim_plate", outer_prof, 0.24, 0.0, steel, 0.05),
        _make_shield_slab("blue_inlay", inner_prof, 0.28, -0.05, slate, 0.04),
        add_box("cross_v", (0.24, 0.20, 1.48), (0, -0.18, 0.02), (0, 0, 0), saph, 0.04),
        add_box("cross_h", (1.16, 0.20, 0.24), (0, -0.18, 0.28), (0, 0, 0), saph, 0.04),
        add_ico("boss", 0.24, (1.0, 0.55, 1.0), (0, -0.28, 0.28), (0, 0, 0), steel, 1),
        add_ico("gem_c", 0.14, (1.0, 0.55, 1.0), (0, -0.36, 0.28), (0, 0, 0), saph, 1),
    ]
    for o in parts:
        o.parent = p
    p.rotation_euler = Euler((0.06, -0.08, 0.26), "XYZ")


def build_riposte_crest():
    steel = make_mat("Steel", "#C8D6E8", metallic=0.92, rough=0.18)
    bronze = make_mat("Bronze", "#D09858", metallic=0.85, rough=0.25)
    cyan = make_mat("Cyan", "#4EE0FF", metallic=0.08, rough=0.10, emission=2.8)
    for sgn in (-1.0, 1.0):
        p = bpy.data.objects.new(f"Sw_{sgn}", None)
        bpy.context.collection.objects.link(p)
        parts = [
            add_box(f"b_{sgn}", (0.24, 0.12, 1.92), (0, 0, 0.34), (0, 0, 0), steel, 0.03),
            add_cyl(f"t_{sgn}", 0.18, 0.02, 0.42, 4, (0, 0, 1.46), (0, 0, math.pi / 4), steel, 0.01),
            add_box(f"g_{sgn}", (0.86, 0.22, 0.16), (0, 0, -0.62), (0, 0, 0), bronze, 0.04),
            add_cyl(f"h_{sgn}", 0.11, 0.12, 0.56, 8, (0, 0, -0.96), (0, 0, 0), steel, 0.02),
            add_ico(f"p_{sgn}", 0.16, (1, 1, 1), (0, 0, -1.28), (0, 0, 0), cyan, 1),
        ]
        for o in parts:
            o.parent = p
        p.rotation_euler = Euler((0.0, sgn * 0.72, 0.0), "XYZ")
    # Glowing parry clash diamond at center intersection
    add_ico("spark", 0.32, (1.0, 0.45, 1.25), (0, -0.22, 0.10), (0, 0, 0), cyan, 1)


def build_keen_steel():
    steel = make_mat("BrightSteel", "#DAE2F0", metallic=0.94, rough=0.16)
    iron = make_mat("Iron", "#4A5268", metallic=0.80, rough=0.32)
    fire = make_mat("Crimson", "#FF5232", metallic=0.05, rough=0.10, emission=2.9)
    p = bpy.data.objects.new("Rig", None)
    bpy.context.collection.objects.link(p)
    parts = [
        add_box("blade", (0.42, 0.14, 1.98), (0, 0, 0.42), (0, 0, 0), steel, 0.04),
        add_cyl("tip", 0.30, 0.02, 0.56, 4, (0, 0, 1.62), (0, 0, math.pi / 4), steel, 0.01),
        add_box("fuller", (0.14, 0.17, 1.56), (0, 0, 0.44), (0, 0, 0), fire, 0.02),
        add_box("guard", (1.28, 0.24, 0.22), (0, 0, -0.58), (0, 0, 0), iron, 0.05),
        add_box("wl", (0.46, 0.18, 0.26), (-0.64, 0, -0.44), (0, -0.55, 0), iron, 0.03),
        add_box("wr", (0.46, 0.18, 0.26), (0.64, 0, -0.44), (0, 0.55, 0), iron, 0.03),
        add_cyl("grip", 0.13, 0.14, 0.62, 8, (0, 0, -0.96), (0, 0, 0), iron, 0.02),
        add_ico("pommel", 0.22, (1, 1, 1), (0, 0, -1.36), (0, 0, 0), fire, 1),
    ]
    for o in parts:
        o.parent = p
    p.rotation_euler = Euler((0.06, 0.56, -0.14), "XYZ")


def build_crushing_blow():
    iron = make_mat("HeavyIron", "#5C6478", metallic=0.88, rough=0.28)
    bronze = make_mat("Bronze", "#CC8C4C", metallic=0.84, rough=0.28)
    ember = make_mat("Ember", "#FF6E2C", metallic=0.05, rough=0.10, emission=2.8)
    p = bpy.data.objects.new("Rig", None)
    bpy.context.collection.objects.link(p)
    parts = [
        add_box("head", (1.58, 0.94, 0.92), (0, 0, 0.62), (0, 0, 0), iron, 0.08),
        add_box("band_l", (0.20, 1.02, 0.98), (-0.52, 0, 0.62), (0, 0, 0), bronze, 0.03),
        add_box("band_r", (0.20, 1.02, 0.98), (0.52, 0, 0.62), (0, 0, 0), bronze, 0.03),
        add_box("glow_l", (0.14, 1.04, 0.72), (-0.28, 0, 0.62), (0, 0, 0), ember, 0.02),
        add_box("glow_r", (0.14, 1.04, 0.72), (0.28, 0, 0.62), (0, 0, 0), ember, 0.02),
        add_cyl("shaft", 0.14, 0.16, 2.05, 8, (0, 0, -0.58), (0, 0, 0), bronze, 0.02),
        add_ico("cap", 0.24, (1, 1, 0.9), (0, 0, -1.62), (0, 0, 0), iron, 1),
    ]
    for o in parts:
        o.parent = p
    p.rotation_euler = Euler((0.12, -0.56, 0.20), "XYZ")


def build_windstep():
    leather = make_mat("TealLeather", "#22687A", metallic=0.25, rough=0.34)
    steel = make_mat("Steel", "#CBD8EA", metallic=0.88, rough=0.20)
    wind = make_mat("Turquoise", "#26DCC4", metallic=0.05, rough=0.14, emission=1.2)
    # Clear side-profile winged knight boot facing right with sweeping turquoise feathers
    p = bpy.data.objects.new("Rig", None)
    bpy.context.collection.objects.link(p)
    parts = [
        add_box("shin", (0.58, 0.44, 1.18), (-0.22, 0, 0.26), (0, 0.08, 0), leather, 0.07),
        add_box("cuff", (0.72, 0.54, 0.26), (-0.28, 0, 0.80), (0, 0.08, 0), steel, 0.05),
        add_box("foot", (1.36, 0.46, 0.46), (0.18, 0, -0.34), (0, 0, 0), leather, 0.07),
        add_box("toe", (0.52, 0.48, 0.42), (0.78, 0, -0.34), (0, 0.24, 0), steel, 0.06),
        add_box("sole", (1.42, 0.50, 0.14), (0.24, 0, -0.56), (0, 0, 0), steel, 0.03),
    ]
    for i, (ox, oz, ol, ang) in enumerate(((-0.74, 0.62, 1.06, -0.52), (-0.82, 0.30, 0.88, -0.32), (-0.78, -0.02, 0.66, -0.14))):
        parts.append(add_box(f"wing_{i}", (ol, 0.12, 0.24), (ox, 0, oz), (0, ang, 0), wind, 0.04))
    for o in parts:
        o.parent = p
    p.rotation_euler = Euler((0.04, -0.04, -0.08), "XYZ")


def build_mana_spring():
    steel = make_mat("Silver", "#C8D0E4", metallic=0.92, rough=0.18)
    violet = make_mat("Violet", "#A84BFF", metallic=0.05, rough=0.08, emission=2.8)
    glass = make_mat("Glass", "#542E8C", metallic=0.35, rough=0.14)
    # Floating potion orb + beveled silver collar + orbiting crystal ring
    add_ico("orb", 0.78, (1, 1, 1), (0, 0, -0.05), (0, 0, 0), violet, 2)
    add_torus("band", 0.80, 0.08, (0, 0, -0.05), (0.22, -0.26, 0.0), steel)
    add_cyl("neck", 0.30, 0.36, 0.42, 10, (0, 0, 0.82), (0, 0, 0), glass, 0.03)
    add_torus("lip", 0.38, 0.09, (0, 0, 1.02), (0, 0, 0), steel)
    add_ico("stop", 0.26, (0.9, 0.9, 1.1), (0, 0, 1.24), (0, 0, 0), steel, 1)
    add_torus("orbit", 1.24, 0.055, (0, 0, -0.05), (0.48, 0.42, 0.0), violet)


def build_skill_haste():
    bronze = make_mat("Bronze", "#D29B58", metallic=0.86, rough=0.22)
    indigo = make_mat("Indigo", "#7A52FF", metallic=0.08, rough=0.10, emission=1.15)
    # Chunky beveled arcane crystal hourglass
    add_cyl("cap_t", 0.78, 0.82, 0.22, 8, (0, 0, 1.02), (0, 0, 0), bronze, 0.04)
    add_cyl("cap_b", 0.82, 0.78, 0.22, 8, (0, 0, -1.02), (0, 0, 0), bronze, 0.04)
    add_cyl("bulb_t", 0.08, 0.66, 0.94, 8, (0, 0, 0.47), (0, 0, 0), indigo, 0.04)
    add_cyl("bulb_b", 0.66, 0.08, 0.94, 8, (0, 0, -0.47), (0, 0, 0), indigo, 0.04)
    add_torus("mid", 0.24, 0.07, (0, 0, 0.0), (0, 0, 0), bronze)
    for ang in (0.6, math.pi - 0.6, math.pi + 0.6, -0.6):
        add_cyl(f"rod_{ang:.1f}", 0.075, 0.075, 2.02, 6, (math.cos(ang) * 0.68, math.sin(ang) * 0.68, 0.0), (0, 0, 0), bronze, 0.015)


def build_ember_surge():
    iron = make_mat("Iron", "#464B5E", metallic=0.85, rough=0.30)
    fire_o = make_mat("FlameOuter", "#FF5424", metallic=0.0, rough=0.10, emission=2.8)
    fire_i = make_mat("FlameInner", "#FF9A44", metallic=0.0, rough=0.10, emission=3.1)
    # Chunky iron brazier ring + layered stylized 3D flame tongues
    add_cyl("bowl", 0.56, 0.92, 0.48, 8, (0, 0, -0.78), (0, 0, 0), iron, 0.05)
    add_torus("rim", 0.90, 0.09, (0, 0, -0.54), (0, 0, 0), iron)
    add_cyl("f_main", 0.64, 0.04, 1.88, 6, (0, 0, 0.34), (0, 0.08, 0), fire_o, 0.05)
    add_cyl("f_l", 0.42, 0.03, 1.24, 6, (-0.42, 0, 0.04), (0, -0.22, 0), fire_o, 0.04)
    add_cyl("f_r", 0.42, 0.03, 1.32, 6, (0.42, 0, 0.08), (0, 0.24, 0), fire_o, 0.04)
    add_cyl("f_core", 0.36, 0.04, 1.12, 6, (0, -0.14, 0.02), (0, 0, 0), fire_i, 0.04)


def build_second_wind():
    pearl = make_mat("Pearl", "#E2F4EE", metallic=0.25, rough=0.22)
    mint = make_mat("Mint", "#22D484", metallic=0.06, rough=0.12, emission=1.15)
    add_heart_crystal("core", (0, -0.10, 0.05), 0.78, mint)
    for sgn in (-1.0, 1.0):
        for i, (oz, ol, ang) in enumerate(((0.56, 0.98, 0.42), (0.20, 0.84, 0.22), (-0.14, 0.64, 0.04))):
            add_box(f"w_{sgn}_{i}", (ol, 0.16, 0.24), (sgn * (0.76 + (2 - i) * 0.08), 0.08, oz), (0, sgn * (-ang), 0), pearl, 0.05)


def build_towers_eye():
    silver = make_mat("Silver", "#C6D2E6", metallic=0.90, rough=0.20)
    slate = make_mat("Slate", "#2D3B56", metallic=0.55, rough=0.32)
    ice = make_mat("Ice", "#78D6FF", metallic=0.05, rough=0.08, emission=2.8)
    # Stylized arcane eye medallion with glowing glacier-blue crystal iris
    add_torus("ring_o", 1.06, 0.11, (0, 0, 0.0), (math.pi * 0.5, 0, 0), silver)
    add_ico("lid_t", 1.08, (1.15, 0.42, 0.48), (0, 0.08, 0.48), (0, 0, 0), slate, 1)
    add_ico("lid_b", 1.08, (1.15, 0.42, 0.48), (0, 0.08, -0.48), (0, 0, 0), slate, 1)
    add_ico("iris", 0.56, (1.0, 0.55, 1.0), (0, -0.14, 0.0), (0, 0, 0), ice, 2)
    add_ico("pupil", 0.22, (0.55, 0.45, 1.45), (0, -0.38, 0.0), (0, 0, 0), slate, 1)
    for ang in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
        add_cyl(f"ray_{ang:.1f}", 0.18, 0.02, 0.42, 4, (math.cos(ang) * 1.32, 0, math.sin(ang) * 1.32), (0, ang - math.pi * 0.5, 0), silver, 0.01)


RELICS = [
    ("boon_passive_healing", "#34D89B", build_hearth_regen),
    ("boon_vampiric_edge", "#EC4878", build_siphon_blade),
    ("boon_iron_aegis", "#4E9BFF", build_iron_ward),
    ("boon_parry_fortress", "#56D6FF", build_riposte_crest),
    ("boon_blade_fury", "#FF5D3D", build_keen_steel),
    ("boon_heavy_cleave", "#FF7434", build_crushing_blow),
    ("boon_swift_step", "#3CE0C8", build_windstep),
    ("boon_arcane_flow", "#A65EFF", build_mana_spring),
    ("boon_skill_haste", "#8B74FF", build_skill_haste),
    ("boon_ember_surge", "#FF6B2E", build_ember_surge),
    ("boon_second_wind", "#3CE09B", build_second_wind),
    ("boon_keen_focus", "#8ED4FF", build_towers_eye),
]


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out-dir", required=True)
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    args = ap.parse_args(argv)
    out = Path(args.out_dir)
    out.mkdir(parents=True, exist_ok=True)
    for rid, rim_hex, builder in RELICS:
        clear_scene()
        setup_studio(rim_hex)
        builder()
        bpy.context.scene.render.filepath = str(out / f"{rid}.png")
        bpy.ops.render.render(write_still=True)
        print(f"RENDERED {rid}.png")
    print("ART16_V3_ALL_12_RENDERED")


if __name__ == "__main__":
    main()
