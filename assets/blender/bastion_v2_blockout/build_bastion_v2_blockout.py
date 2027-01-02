"""ASCEND ART-17 V2.1: Cliffside Bastion Lobby V2 — High-Craft Gothic Visuals & Modular GLB Exports.

Preserves the approved compact 116x92 stud layout (4.14s gates, 2.49s services,
8 disjoint party bays matching src/shared/Bastion.luau, step-free access) while
substantively elevating visual craft per GPT-6.2's direct review (Issue #7 #8301697977):

  1. Layered gothic fortress facades, stepped buttresses, recessed pointed wall
     arches, machicolations, varied turrets/rooflines, and sculpted rocky cliff crags.
  2. True bmesh carved stone pointed gothic arches, triple archivolts, carved keystones,
     matte woven cloth banners, and procedural swirling purple/crimson portal vortices.
  3. Monumental distant Forsaken Tower rising out of lower misty cloud banks and
     vanishing into upper storm-cloud layers (strictly non-collidable).
  4. Varied warm flagstone, gothic slate, weathered oak timber, forged iron,
     mottled moss-on-rock, and warm amber lantern contrast (zero uniform blue-gray,
     zero excessive neon, zero banned yellow-gold hexes).
  5. Medieval Forge & Merchant pavilion (gabled slate roof, timber trusses, stone
     chimney, glowing hearth, anvil, 2 weapon racks with 6 sculpted swords, 2 armor
     display stands, barrels/crates, hanging iron sword sign).
  6. Keeper's Ascent Waystone central landmark (r=3.4 octagonal plinth, 4 curved
     gothic ribs forming a pointed reliquary arch over suspended glowing Keeper's
     Lantern + angled iron rune halo + moss-touched ward stones).
  7. Exports 5 modular visual-overlay .glb pieces (canCollide=false) under exports/.

Primary references: Dungeon Quest, World // Zero, Tower Defense Simulator, Swordburst 3.
Original ASCEND identity — no copied maps, assets, or UI.

Coordinate mapping:
  Roblox (X, Y, Z) with -Z = North, +X = East, +Y = Up
  -> Blender (X, -Z, Y) with +Y = North, +X = East, +Z = Up
  1 Roblox stud = 1.0 Blender unit.
"""
from __future__ import annotations

import json
import math
from pathlib import Path
import random

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

OUT_DIR = Path(__file__).resolve().parent
RENDERS_DIR = OUT_DIR / "renders"
EXPORTS_DIR = OUT_DIR / "exports"
RENDERS_DIR.mkdir(parents=True, exist_ok=True)
EXPORTS_DIR.mkdir(parents=True, exist_ok=True)

WALK_SPEED = 16.0  # Roblox standard WalkSpeed (studs/s)

# Preserved exact 8/10 layout from V2 blockout (matches src/shared/Bastion.luau contracts)
LAYOUT = {
    "version": "bastion-v2.1-gothic-modular",
    "walkSpeedStudsPerSec": WALK_SPEED,
    "playableBounds": {"width": 116, "depth": 92, "minX": -58, "maxX": 58, "minZ": -42, "maxZ": 50},
    "spawn": {"at": [0.0, 32.0], "facing": [0.0, -1.0]},
    "centralLandmark": {"name": "Keeper's Ascent Waystone", "at": [0.0, 4.0], "plinthRadius": 3.4, "archHeight": 16.8},
    "gates": [
        {
            "world": "Tower",
            "label": "CAMPAIGN",
            "sublabel": "TOWER CLIMB",
            "at": [-28.0, -28.0],
            "front": 5.4,
            "archClearHeight": 18.0,
            "accentHex": "#7C5CE6",
        },
        {
            "world": "Limitless",
            "label": "LIMITLESS",
            "sublabel": "ENDLESS WAVES",
            "at": [28.0, -28.0],
            "front": 8.7,
            "archClearHeight": 19.0,
            "accentHex": "#C83246",
        },
    ],
    "bayReach": 3.5,
    "bays": [
        {"mode": "Solo", "world": "Tower", "size": 1, "at": [-40.0, -11.0]},
        {"mode": "Duo", "world": "Tower", "size": 2, "at": [-32.0, -14.0]},
        {"mode": "Trio", "world": "Tower", "size": 3, "at": [-24.0, -14.0]},
        {"mode": "Squad", "world": "Tower", "size": 4, "at": [-16.0, -11.0]},
        {"mode": "Limitless", "world": "Limitless", "size": 1, "at": [16.0, -11.0]},
        {"mode": "LimitlessDuo", "world": "Limitless", "size": 2, "at": [24.0, -14.0]},
        {"mode": "LimitlessTrio", "world": "Limitless", "size": 3, "at": [32.0, -14.0]},
        {"mode": "LimitlessSquad", "world": "Limitless", "size": 4, "at": [40.0, -11.0]},
    ],
    "services": {
        "shop": {"label": "SHOP & FORGE", "at": [-36.0, 15.0], "radius": 8.5, "entranceWidth": 16.0},
        "practiceYard": {"label": "PRACTICE YARD", "at": [36.0, 15.0], "radius": 10.5, "entranceWidth": 16.0},
        "dummies": [[32.0, 15.0], [40.0, 15.0]],
    },
    "infoBoards": [
        {"label": "Campaign Board", "at": [-14.0, 2.0]},
        {"label": "Limitless Board", "at": [14.0, 2.0]},
    ],
    "keeperSpot": {"label": "Keeper Overlook", "at": [0.0, -28.0]},
    "socialOverlooks": [
        {"label": "SW Cliff Overlook", "at": [-26.0, 38.0]},
        {"label": "SE Cliff Overlook", "at": [26.0, 38.0]},
    ],
    "distantScenery": [
        {"name": "ForsakenTowerCitadel", "at": [0.0, -118.0], "height": 290.0, "canCollide": False},
        {"name": "CliffIslandWest", "at": [-88.0, -82.0], "height": 56.0, "canCollide": False},
        {"name": "CliffIslandEast", "at": [90.0, -78.0], "height": 62.0, "canCollide": False},
        {"name": "CliffIslandFarWest", "at": [-118.0, -20.0], "height": 42.0, "canCollide": False},
        {"name": "CliffIslandFarEast", "at": [116.0, -16.0], "height": 48.0, "canCollide": False},
        {"name": "CloudAbyssLower", "at": [0.0, -24.0], "height": 10.0, "canCollide": False},
        {"name": "CloudCanopyUpper", "at": [0.0, -118.0], "height": 48.0, "canCollide": False},
    ],
    "circulation": {
        "centralAvenueWidth": 22.0,
        "branchAisleWidth": 14.0,
        "bayClusterGap": 32.0,
        "stepFree": True,
        "mandatoryStairs": 0,
    },
    "paletteHexes": {
        "flagstoneWarm": "#5C5852",
        "gothicSlate": "#3F434E",
        "cliffRock": "#2A2E37",
        "timberOak": "#4E3728",
        "ironForged": "#262A32",
        "lanternAmber": "#E09F52",
        "campaignPurple": "#7C5CE6",
        "limitlessCrimson": "#C83246",
        "clothPurple": "#4A2C82",
        "clothCrimson": "#841D2F",
        "mossAccent": "#425D48",
    },
}

MODULE_LISTS: dict[str, list[bpy.types.Object]] = {}
ACTIVE_MODULE: str | None = None
MODULE_ORIGINS: dict[str, tuple[float, float, float]] = {}


def set_module(name: str | None, rorigin: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> None:
    global ACTIVE_MODULE
    ACTIVE_MODULE = name
    if name is not None:
        MODULE_LISTS.setdefault(name, [])
        MODULE_ORIGINS[name] = rorigin


def track(obj: bpy.types.Object) -> bpy.types.Object:
    if ACTIVE_MODULE is not None:
        MODULE_LISTS[ACTIVE_MODULE].append(obj)
    return obj


def r2b(rx: float, ry: float, rz: float) -> tuple[float, float, float]:
    return (rx, -rz, ry)


def hex_to_rgba(h: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    srgb = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    return (lin[0], lin[1], lin[2], alpha)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_emission(bsdf: bpy.types.Node, rgba: tuple[float, float, float, float], strength: float) -> None:
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = strength
    elif "Emission" in bsdf.inputs:
        bsdf.inputs["Emission"].default_value = rgba
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = strength


def new_mesh_obj(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, rloc: tuple[float, float, float] = (0, 0, 0), rot_z_deg: float = 0.0, smooth: bool = False) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = r2b(*rloc)
    if rot_z_deg:
        obj.rotation_euler = (0.0, 0.0, math.radians(-rot_z_deg))
    obj.data.materials.append(mat)
    return track(obj)


def add_box(name: str, size: tuple[float, float, float], rloc: tuple[float, float, float], mat: bpy.types.Material, rot_x_deg: float = 0.0, rot_y_deg: float = 0.0, rot_z_deg: float = 0.0, bevel: float = 0.0) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(size[0], size[2], size[1]), verts=bm.verts)
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    obj = new_mesh_obj(name, bm, mat, rloc, rot_z_deg=0.0)
    obj.rotation_euler = Euler((math.radians(rot_x_deg), math.radians(rot_y_deg), math.radians(-rot_z_deg)), "XYZ")
    return obj


def add_cyl(name: str, radius: float, height: float, rloc: tuple[float, float, float], mat: bpy.types.Material, verts: int = 8, radius_top: float | None = None, rot_x_deg: float = 0.0, rot_y_deg: float = 0.0, rot_z_deg: float = 0.0, smooth: bool = False) -> bpy.types.Object:
    r2 = radius if radius_top is None else radius_top
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=radius, radius2=r2, depth=height)
    obj = new_mesh_obj(name, bm, mat, rloc, smooth=smooth)
    obj.rotation_euler = Euler((math.radians(rot_x_deg), math.radians(rot_y_deg), math.radians(-rot_z_deg)), "XYZ")
    return obj


def add_torus(name: str, major_r: float, minor_r: float, rloc: tuple[float, float, float], mat: bpy.types.Material, segs: int = 20, ring_segs: int = 8, rot_x_deg: float = 0.0, rot_y_deg: float = 0.0, rot_z_deg: float = 0.0) -> bpy.types.Object:
    bm = bmesh.new()
    ring_verts = []
    for i in range(segs):
        a = 2.0 * math.pi * i / segs
        ca, sa = math.cos(a), math.sin(a)
        sub = []
        for j in range(ring_segs):
            b = 2.0 * math.pi * j / ring_segs
            r = major_r + minor_r * math.cos(b)
            sub.append(bm.verts.new((r * ca, r * sa, minor_r * math.sin(b))))
        ring_verts.append(sub)
    for i in range(segs):
        ni = (i + 1) % segs
        for j in range(ring_segs):
            nj = (j + 1) % ring_segs
            bm.faces.new((ring_verts[i][j], ring_verts[ni][j], ring_verts[ni][nj], ring_verts[i][nj]))
    obj = new_mesh_obj(name, bm, mat, rloc, smooth=True)
    obj.rotation_euler = Euler((math.radians(rot_x_deg), math.radians(rot_y_deg), math.radians(-rot_z_deg)), "XYZ")
    return obj


def add_pointed_arch_frame(name: str, span: float, spring_y: float, apex_rise: float, rib_w: float, depth: float, rloc: tuple[float, float, float], mat_stone: bpy.types.Material, mat_trim: bpy.types.Material | None = None, segs_per_side: int = 7, rot_z_deg: float = 0.0) -> tuple[bpy.types.Object, list[tuple[float, float]]]:
    """Build a true extruded gothic pointed ogive arch (two meeting circular-like arcs) in Roblox local coords."""
    half = span / 2.0
    # Compute smooth pointed arc samples along left (x: -half -> 0) and right (x: 0 -> +half)
    left_pts: list[tuple[float, float]] = []
    right_pts: list[tuple[float, float]] = []
    for i in range(segs_per_side + 1):
        t = i / segs_per_side
        # Steep gothic curve meeting cleanly at apex (0, spring_y + apex_rise)
        x = -half * (1.0 - t) ** 1.18
        y = spring_y + apex_rise * math.sin(t * math.pi / 2.0) ** 0.78
        left_pts.append((x, y))
    for i in range(1, segs_per_side + 1):
        t = 1.0 - i / segs_per_side
        x = half * (1.0 - t) ** 1.18
        y = spring_y + apex_rise * math.sin(t * math.pi / 2.0) ** 0.78
        right_pts.append((x, y))
    inner = left_pts + right_pts

    bm = bmesh.new()
    hy = depth / 2.0
    rings = []
    for idx, (ix, iy) in enumerate(inner):
        # Outward normal in XZ->XY plane (facing away from (0, spring_y*0.6))
        if idx == 0:
            dx, dy = inner[1][0] - ix, inner[1][1] - iy
        elif idx == len(inner) - 1:
            dx, dy = ix - inner[-2][0], iy - inner[-2][1]
        else:
            dx, dy = inner[idx + 1][0] - inner[idx - 1][0], inner[idx + 1][1] - inner[idx - 1][1]
        ln = max(1e-5, math.hypot(dx, dy))
        nx, ny = -dy / ln, dx / ln
        # Ensure normal points outward from arch center
        if nx * ix + ny * (iy - spring_y * 0.5) < 0:
            nx, ny = -nx, -ny
        ox, oy = ix + nx * rib_w, iy + ny * rib_w
        # Blender (X, Y=depth, Z=height)
        v0 = bm.verts.new((ix, -hy, iy))
        v1 = bm.verts.new((ox, -hy, oy))
        v2 = bm.verts.new((ox, hy, oy))
        v3 = bm.verts.new((ix, hy, iy))
        rings.append((v0, v1, v2, v3))

    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(4):
            nk = (k + 1) % 4
            bm.faces.new((a[k], a[nk], b[nk], b[k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])

    obj = new_mesh_obj(name, bm, mat_stone, rloc, rot_z_deg=rot_z_deg)
    # Carved trapezoidal keystone at apex
    if mat_trim is not None:
        rad = math.radians(-rot_z_deg)
        add_box(f"{name}_Keystone", (rib_w * 1.15, rib_w * 1.45, depth + 0.55),
                (rloc[0], rloc[1] + spring_y + apex_rise + rib_w * 0.45, rloc[2]),
                mat_trim, rot_z_deg=rot_z_deg, bevel=0.08)
        _ = rad
    return obj, inner


def add_pointed_portal_membrane(name: str, inner_pts: list[tuple[float, float]], base_y: float, depth: float, rloc: tuple[float, float, float], mat: bpy.types.Material) -> bpy.types.Object:
    """Create a filled gothic pointed-arch membrane with centered radial UVs for swirling portal shaders."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    # Build polygon loop from bottom-left -> arch curve -> bottom-right
    poly_2d = [(inner_pts[0][0], base_y)] + inner_pts + [(inner_pts[-1][0], base_y)]
    half_w = max(1e-4, max(abs(p[0]) for p in poly_2d))
    max_h = max(p[1] for p in poly_2d)
    mid_y = (base_y + max_h) * 0.5
    half_h = max(1e-4, (max_h - base_y) * 0.5)

    # Center vertex for clean radial fan triangulation
    vc = bm.verts.new((0.0, 0.0, mid_y))
    ring_f = [bm.verts.new((px, depth * 0.5, py)) for px, py in poly_2d]
    ring_b = [bm.verts.new((px, -depth * 0.5, py)) for px, py in poly_2d]

    def assign_uv(face: bmesh.types.BMFace) -> None:
        for loop in face.loops:
            co = loop.vert.co
            u = 0.5 + 0.5 * (co.x / half_w)
            v = 0.5 + 0.5 * ((co.z - mid_y) / half_h)
            loop[uv_layer].uv = (u, v)

    for i in range(len(poly_2d)):
        ni = (i + 1) % len(poly_2d)
        assign_uv(bm.faces.new((vc, ring_f[i], ring_f[ni])))
        assign_uv(bm.faces.new((vc, ring_b[ni], ring_b[i])))
    return new_mesh_obj(name, bm, mat, rloc, smooth=False)


def add_sculpted_rock(name: str, rx: float, ry: float, rz: float, sx: float, sy: float, sz: float, seed: int, mat: bpy.types.Material, taper_bottom: bool = True) -> bpy.types.Object:
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    for v in bm.verts:
        nx, ny, nz = v.co.x, v.co.y, v.co.z
        jitter = rng.uniform(0.78, 1.18)
        taper = 1.0
        if taper_bottom and nz < 0.0:
            taper = max(0.32, 1.0 + nz * 0.65)
        # Flatten top slightly when rock is the cliff base supporting the fortress
        top_z = nz * sz
        if taper_bottom and nz > 0.45:
            top_z = (0.45 + (nz - 0.45) * 0.25) * sz
        v.co = Vector((nx * sx * taper * jitter, ny * sy * taper * jitter, top_z * rng.uniform(0.92, 1.08)))
    return new_mesh_obj(name, bm, mat, (rx, ry, rz), smooth=False)


def add_lantern(name: str, rx: float, ry_base: float, rz: float, mat_iron: bpy.types.Material, mat_amber: bpy.types.Material, pole_h: float = 6.2) -> None:
    add_cyl(f"{name}_Base", 0.62, 0.9, (rx, ry_base + 0.45, rz), mat_iron, verts=6, radius_top=0.36)
    add_cyl(f"{name}_Pole", 0.20, pole_h, (rx, ry_base + pole_h / 2.0, rz), mat_iron, verts=6)
    add_cyl(f"{name}_Collar", 0.48, 0.28, (rx, ry_base + pole_h - 0.1, rz), mat_iron, verts=6)
    add_box(f"{name}_CageT", (1.28, 0.24, 1.28), (rx, ry_base + pole_h + 1.05, rz), mat_iron)
    add_cyl(f"{name}_Roof", 1.0, 0.72, (rx, ry_base + pole_h + 1.5, rz), mat_iron, verts=4, radius_top=0.1, rot_z_deg=45)
    add_box(f"{name}_Glow", (0.72, 0.92, 0.72), (rx, ry_base + pole_h + 0.48, rz), mat_amber)


def add_banner(name: str, rx: float, ry_top: float, rz: float, height: float, width: float, mat_cloth: bpy.types.Material, mat_iron: bpy.types.Material, rot_z_deg: float = 0.0) -> None:
    add_box(f"{name}_Rod", (width + 1.0, 0.26, 0.26), (rx, ry_top, rz), mat_iron, rot_z_deg=rot_z_deg)
    add_box(f"{name}_Cloth", (width, height, 0.14), (rx, ry_top - height / 2.0, rz), mat_cloth, rot_z_deg=rot_z_deg)
    # Swallowtail gothic bottom tips
    rad = math.radians(-rot_z_deg)
    for s in (-1, 1):
        ox = s * width * 0.26
        add_box(f"{name}_Tip_{s}", (width * 0.36, 1.45, 0.14),
                (rx + ox * math.cos(rad), ry_top - height - 0.6, rz - ox * math.sin(rad)),
                mat_cloth, rot_z_deg=rot_z_deg)


def add_sword_prop(name: str, rx: float, ry: float, rz: float, mat_iron: bpy.types.Material, mat_timber: bpy.types.Material, mat_metal_bright: bpy.types.Material, tilt_deg: float = 0.0) -> None:
    add_box(f"{name}_Blade", (0.28, 3.2, 0.10), (rx, ry + 1.6, rz), mat_metal_bright, rot_x_deg=tilt_deg)
    add_box(f"{name}_Guard", (0.95, 0.18, 0.22), (rx, ry, rz), mat_iron, rot_x_deg=tilt_deg)
    add_box(f"{name}_Grip", (0.18, 0.78, 0.16), (rx, ry - 0.45, rz), mat_timber, rot_x_deg=tilt_deg)
    add_cyl(f"{name}_Pommel", 0.16, 0.24, (rx, ry - 0.9, rz), mat_iron, verts=6)


def add_camera(name: str, rpos: tuple[float, float, float], rtarget: tuple[float, float, float], lens: float = 20.0) -> bpy.types.Object:
    cdata = bpy.data.cameras.new(name=name)
    cdata.lens = lens
    cdata.clip_start = 0.2
    cdata.clip_end = 1200.0
    cobj = bpy.data.objects.new(name=name, object_data=cdata)
    bpy.context.collection.objects.link(cobj)
    pos = Vector(r2b(*rpos))
    target = Vector(r2b(*rtarget))
    cobj.location = pos
    cobj.rotation_euler = (target - pos).to_track_quat("-Z", "Y").to_euler()
    return cobj


def add_point_light(name: str, rx: float, ry: float, rz: float, hex_color: str, energy: float, radius: float = 1.8) -> None:
    ldata = bpy.data.lights.new(name=name, type="POINT")
    ldata.color = hex_to_rgba(hex_color)[:3]
    ldata.energy = energy
    ldata.shadow_soft_size = radius
    lobj = bpy.data.objects.new(name=name, object_data=ldata)
    bpy.context.collection.objects.link(lobj)
    lobj.location = r2b(rx, ry, rz)


def build_materials() -> dict[str, bpy.types.Material]:
    p = LAYOUT["paletteHexes"]
    mats: dict[str, bpy.types.Material] = {}

    # 1. Warm weathered dark ashlar flagstone (readable routes against charcoal shadows)
    m = bpy.data.materials.new("ASCEND_FlagstoneWarm")
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    brick = nt.nodes.new("ShaderNodeTexBrick")
    brick.inputs["Color1"].default_value = hex_to_rgba("#4E4A45")
    brick.inputs["Color2"].default_value = hex_to_rgba("#3B393A")
    brick.inputs["Mortar"].default_value = hex_to_rgba("#1D1F25")
    brick.inputs["Scale"].default_value = 0.42
    brick.inputs["Mortar Size"].default_value = 0.032
    brick.inputs["Brick Width"].default_value = 0.85
    brick.inputs["Row Height"].default_value = 0.52
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 0.18
    noise.inputs["Detail"].default_value = 5.0
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["Factor"].default_value = 0.22
    mix.inputs["B"].default_value = hex_to_rgba("#324436")
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.34
    nt.links.new(tc.outputs["Object"], brick.inputs["Vector"])
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(brick.outputs["Color"], mix.inputs["A"])
    nt.links.new(noise.outputs["Fac"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    nt.links.new(brick.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 0.80
    mats["flag"] = m

    # 2. Darker charcoal-slate Gothic stone
    m = bpy.data.materials.new("ASCEND_GothicSlate")
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    brick = nt.nodes.new("ShaderNodeTexBrick")
    brick.inputs["Color1"].default_value = hex_to_rgba("#343844")
    brick.inputs["Color2"].default_value = hex_to_rgba("#242832")
    brick.inputs["Mortar"].default_value = hex_to_rgba("#161820")
    brick.inputs["Scale"].default_value = 0.36
    brick.inputs["Mortar Size"].default_value = 0.028
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.36
    nt.links.new(tc.outputs["Object"], brick.inputs["Vector"])
    nt.links.new(brick.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(brick.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 0.82
    mats["slate"] = m

    # 3. Dark volcanic cliff rock + upward-facing moss blend
    m = bpy.data.materials.new("ASCEND_CliffRock")
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.52
    ramp.color_ramp.elements[0].color = hex_to_rgba(p["cliffRock"])
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = hex_to_rgba(p["mossAccent"])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 0.14
    noise.inputs["Detail"].default_value = 6.0
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.48
    nt.links.new(geom.outputs["Normal"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 0.90
    mats["cliff"] = m

    # 4. Weathered oak timber
    m = bpy.data.materials.new("ASCEND_WeatheredTimber")
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.inputs["Scale"].default_value = 1.6
    wave.inputs["Distortion"].default_value = 4.0
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = hex_to_rgba("#38261B")
    ramp.color_ramp.elements[1].color = hex_to_rgba("#634632")
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.25
    nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])
    nt.links.new(wave.outputs["Color"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(wave.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 0.74
    mats["timber"] = m

    # 5. Forged dark iron
    m = bpy.data.materials.new("ASCEND_ForgedIron")
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(p["ironForged"])
    bsdf.inputs["Metallic"].default_value = 0.78
    bsdf.inputs["Roughness"].default_value = 0.36
    mats["iron"] = m

    # 6. Warm lantern amber (restrained firelight)
    m = bpy.data.materials.new("ASCEND_LanternAmber")
    bsdf = m.node_tree.nodes["Principled BSDF"]
    rgba = hex_to_rgba(p["lanternAmber"])
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = 0.28
    set_emission(bsdf, rgba, 2.5)
    mats["amber"] = m

    # 7 & 8. Dimensional dark-core swirling portal shaders (NO fingerprint concentric rings!)
    def make_vortex(name: str, c_core: str, c_mid: str, c_rim: str, emit: float) -> bpy.types.Material:
        vm = bpy.data.materials.new(name)
        nt = vm.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mapping = nt.nodes.new("ShaderNodeMapping")
        mapping.inputs["Location"].default_value = (-0.5, -0.5, 0.0)
        # Radial distance from portal center so the abyssal core stays DARK!
        vec_len = nt.nodes.new("ShaderNodeVectorMath")
        vec_len.operation = "LENGTH"
        # Turbulent wispy energy modulated outward toward the stone arch rim
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = 3.6
        noise.inputs["Detail"].default_value = 6.0
        noise.inputs["Roughness"].default_value = 0.62
        noise.inputs["Distortion"].default_value = 2.4
        mul_n = nt.nodes.new("ShaderNodeMath")
        mul_n.operation = "MULTIPLY"
        mul_n.inputs[1].default_value = 0.42
        add_r = nt.nodes.new("ShaderNodeMath")
        add_r.operation = "ADD"
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.24
        ramp.color_ramp.elements[0].color = hex_to_rgba(c_core)
        mid = ramp.color_ramp.elements.new(0.56)
        mid.color = hex_to_rgba(c_mid)
        ramp.color_ramp.elements[-1].position = 0.82
        ramp.color_ramp.elements[-1].color = hex_to_rgba(c_rim)
        nt.links.new(tc.outputs["UV"], mapping.inputs["Vector"])
        nt.links.new(mapping.outputs["Vector"], vec_len.inputs[0])
        nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])
        nt.links.new(noise.outputs["Fac"], mul_n.inputs[0])
        nt.links.new(vec_len.outputs["Value"], add_r.inputs[0])
        nt.links.new(mul_n.outputs["Value"], add_r.inputs[1])
        nt.links.new(add_r.outputs["Value"], ramp.inputs["Fac"])
        nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
        if "Emission Color" in bsdf.inputs:
            nt.links.new(ramp.outputs["Color"], bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emit
        bsdf.inputs["Roughness"].default_value = 0.20
        return vm

    mats["vortex_purple"] = make_vortex("ASCEND_CampaignVortex", "#090414", "#5A34C8", "#A585F2", 1.55)
    mats["vortex_crimson"] = make_vortex("ASCEND_LimitlessVortex", "#140205", "#9F1A2E", "#DF5866", 1.65)

    # 9 & 10. Matte woven banners (ZERO glowing cloth!)
    for key, name, hx in (("cloth_purple", "ASCEND_ClothPurple", p["clothPurple"]), ("cloth_crimson", "ASCEND_ClothCrimson", p["clothCrimson"])):
        cm = bpy.data.materials.new(name)
        bsdf = cm.node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = hex_to_rgba(hx)
        bsdf.inputs["Roughness"].default_value = 0.90
        mats[key] = cm

    return mats


def build_terrace_and_cliffs(m: dict[str, bpy.types.Material]) -> None:
    set_module(None)
    # Main sculpted fortress deck (116x92, top at y=0)
    add_box("Terrace_Main", (116, 4.0, 92), (0, -2.0, 4.0), m["slate"], bevel=0.35)
    add_box("Terrace_Coping_N", (118.5, 1.4, 3.8), (0, -0.7, -41.6), m["flag"], bevel=0.25)
    add_box("Terrace_Coping_S", (118.5, 1.4, 3.8), (0, -0.7, 49.6), m["flag"], bevel=0.25)
    add_box("Terrace_Coping_W", (3.8, 1.4, 94.5), (-57.6, -0.7, 4.0), m["flag"], bevel=0.25)
    add_box("Terrace_Coping_E", (3.8, 1.4, 94.5), (57.6, -0.7, 4.0), m["flag"], bevel=0.25)

    # Sculpted jagged cliff mass underneath (replaces stacked boxes!)
    add_sculpted_rock("Cliff_Core", 0, -22, 4, 56, 44, 30, 11, m["cliff"])
    rock_spots = [
        (-42, -16, -26, 20, 18, 24, 12), (42, -16, -26, 22, 18, 24, 13),
        (-44, -18, 34, 20, 18, 22, 14), (44, -18, 34, 20, 18, 22, 15),
        (-16, -20, -34, 24, 16, 26, 16), (18, -20, -34, 24, 16, 26, 17),
        (0, -30, 12, 34, 28, 34, 18), (-50, -14, 4, 16, 24, 22, 19), (50, -14, 4, 16, 24, 22, 20),
    ]
    for i, (rx, ry, rz, sx, sy, sz, seed) in enumerate(rock_spots):
        add_sculpted_rock(f"Cliff_Crag_{i}", rx, ry, rz, sx, sy, sz, seed, m["cliff"])

    # Battered Gothic masonry buttresses rising up the cliff sides
    for bx in (-46, -24, 0, 24, 46):
        add_box(f"Buttress_N_{bx}", (4.8, 24.0, 4.6), (bx, -12.0, -43.2), m["slate"], rot_x_deg=-8, bevel=0.2)
        add_box(f"Buttress_S_{bx}", (4.8, 24.0, 4.6), (bx, -12.0, 51.2), m["slate"], rot_x_deg=8, bevel=0.2)
    for bz in (-30, -8, 16, 38):
        add_box(f"Buttress_W_{bz}", (4.6, 24.0, 4.8), (-59.2, -12.0, bz), m["slate"], rot_y_deg=8, bevel=0.2)
        add_box(f"Buttress_E_{bz}", (4.6, 24.0, 4.8), (59.2, -12.0, bz), m["slate"], rot_y_deg=-8, bevel=0.2)

    # Varied warm flagstone courtyard paving (breaks uniform flat floor!)
    add_box("Pave_Avenue_N", (22.0, 0.22, 70.0), (0, 0.11, 2.0), m["flag"], bevel=0.06)
    # Recessed gothic slate runner trims flanking avenue
    add_box("Pave_Trim_W", (1.4, 0.28, 70.0), (-11.7, 0.14, 2.0), m["slate"])
    add_box("Pave_Trim_E", (1.4, 0.28, 70.0), (11.7, 0.14, 2.0), m["slate"])
    # Subtle stepped cross-stone pavers between Spawn and Waystone
    for pz in (24, 18, 12, -4, -10, -16):
        add_box(f"AvenueSlab_{pz}", (14.5, 0.26, 2.6), (0, 0.13, float(pz)), m["slate"], bevel=0.05)
    # Cross avenue connecting Forge (-36, 15) and Practice Yard (36, 15)
    add_box("Pave_Cross", (78.0, 0.19, 14.0), (0, 0.095, 15.0), m["flag"], bevel=0.05)
    # Wing runners toward Campaign & Limitless bay arcs
    add_box("Pave_Wing_C", (13.0, 0.17, 28.0), (-18.0, 0.085, -10.0), m["flag"], rot_z_deg=-38)
    add_box("Pave_Wing_L", (13.0, 0.17, 28.0), (18.0, 0.085, -10.0), m["flag"], rot_z_deg=38)

    # Compass mosaic Spawn Plaza at (0, 32)
    add_cyl("Spawn_Outer", 6.8, 0.24, (0, 0.12, 32.0), m["slate"], verts=16)
    add_cyl("Spawn_Inner", 5.2, 0.28, (0, 0.14, 32.0), m["flag"], verts=16)
    add_torus("Spawn_IronRing", 4.1, 0.20, (0, 0.28, 32.0), m["iron"], segs=24, ring_segs=6)
    add_cyl("Spawn_Core", 1.35, 0.34, (0, 0.17, 32.0), m["amber"], verts=8)


def build_parapet_bay(prefix: str, rloc: tuple[float, float, float], rot_z_deg: float, m: dict[str, bpy.types.Material], cloth_mat: bpy.types.Material | None = None) -> None:
    """Reusable 16-stud carved gothic parapet module with recessed arch, pilasters & machicolations."""
    rx, ry, rz = rloc
    rad = math.radians(-rot_z_deg)

    def offset(lx: float, ly: float, lz: float) -> tuple[float, float, float]:
        return (rx + lx * math.cos(rad) + lz * math.sin(rad), ry + ly, rz - lx * math.sin(rad) + lz * math.cos(rad))

    add_box(f"{prefix}_Base", (16.0, 4.5, 2.4), offset(0, 2.25, 0), m["slate"], rot_z_deg=rot_z_deg, bevel=0.1)
    add_box(f"{prefix}_Coping", (16.4, 0.55, 2.9), offset(0, 4.65, 0), m["flag"], rot_z_deg=rot_z_deg, bevel=0.08)
    # Recessed gothic pilaster piers & merlons
    for lx in (-7.2, 0.0, 7.2):
        add_box(f"{prefix}_Pier_{lx}", (1.8, 6.2, 3.2), offset(lx, 3.1, 0), m["slate"], rot_z_deg=rot_z_deg, bevel=0.1)
        add_box(f"{prefix}_Cap_{lx}", (2.2, 0.7, 3.6), offset(lx, 6.35, 0), m["flag"], rot_z_deg=rot_z_deg, bevel=0.08)
    for lx in (-3.6, 3.6):
        add_box(f"{prefix}_Merlon_{lx}", (2.6, 1.5, 2.6), offset(lx, 5.5, 0), m["slate"], rot_z_deg=rot_z_deg, bevel=0.08)
    # Machicolation corbels along outer overhang
    for lx in (-5.4, -1.8, 1.8, 5.4):
        add_box(f"{prefix}_Corbel_{lx}", (1.0, 1.6, 1.1), offset(lx, -0.4, -1.35), m["cliff"], rot_z_deg=rot_z_deg)
    # Recessed ornamental inner arch rib + optional matte banner
    add_pointed_arch_frame(f"{prefix}_Arch", 5.2, 0.5, 2.6, 0.55, 0.85, offset(-3.6, 0.0, 1.0), m["flag"], rot_z_deg=rot_z_deg, segs_per_side=4)
    add_pointed_arch_frame(f"{prefix}_Arch2", 5.2, 0.5, 2.6, 0.55, 0.85, offset(3.6, 0.0, 1.0), m["flag"], rot_z_deg=rot_z_deg, segs_per_side=4)
    if cloth_mat is not None:
        add_banner(f"{prefix}_Banner", *offset(0.0, 4.2, 1.9), 3.6, 1.6, cloth_mat, m["iron"], rot_z_deg=rot_z_deg)


def build_parapets_and_turrets(m: dict[str, bpy.types.Material]) -> None:
    # Build one clean hero exportable parapet module centered at (-57, 0, 16)
    set_module("gothic_parapet_bay_v2", (-57.0, 0.0, 16.0))
    build_parapet_bay("ParapetHero_W16", (-57.0, 0.0, 16.0), -90.0, m, cloth_mat=m["cloth_purple"])
    set_module(None)

    # Rest of perimeter uses matching modular bays
    for i, mz in enumerate((-26, -10, 4, 34)):
        build_parapet_bay(f"Parapet_W_{i}", (-57.0, 0.0, float(mz)), -90.0, m, cloth_mat=(m["cloth_purple"] if i == 1 else None))
    for i, mz in enumerate((-26, -10, 4, 16, 34)):
        build_parapet_bay(f"Parapet_E_{i}", (57.0, 0.0, float(mz)), 90.0, m, cloth_mat=(m["cloth_crimson"] if i in (1, 2) else None))
    for i, mx in enumerate((-42, -26, 26, 42)):
        build_parapet_bay(f"Parapet_S_{i}", (float(mx), 0.0, 49.0), 180.0, m)
    # South center parapet with lower scenic overlook feel
    build_parapet_bay("Parapet_S_C1", (-8.0, 0.0, 49.0), 180.0, m)
    build_parapet_bay("Parapet_S_C2", (8.0, 0.0, 49.0), 180.0, m)
    # North flanking parapets + low scenic center parapet facing Forsaken Tower
    build_parapet_bay("Parapet_N_W", (-46.0, 0.0, -41.0), 0.0, m)
    build_parapet_bay("Parapet_N_E", (46.0, 0.0, -41.0), 0.0, m)
    add_box("Parapet_N_CenterLow", (34.0, 3.3, 2.2), (0, 1.65, -41.2), m["slate"], bevel=0.1)
    add_box("Parapet_N_CenterCap", (34.8, 0.5, 2.6), (0, 3.5, -41.2), m["flag"], bevel=0.08)

    # Corner Watch-Bastions with varied rooflines (tall gothic belfries NW/NE, stout crenellated SW/SE)
    for tx, tz, tag in ((-56.5, -40.5, "NW"), (56.5, -40.5, "NE"), (-56.5, 48.5, "SW"), (56.5, 48.5, "SE")):
        is_n = "N" in tag
        h = 18.0 if is_n else 12.5
        add_cyl(f"Bastion_{tag}_Body", 6.2, h, (tx, h / 2.0, tz), m["slate"], verts=8, radius_top=5.6)
        add_cyl(f"Bastion_{tag}_Band", 6.6, 1.4, (tx, h * 0.55, tz), m["flag"], verts=8)
        add_cyl(f"Bastion_{tag}_Crown", 7.1, 2.2, (tx, h + 0.5, tz), m["flag"], verts=8)
        if is_n:
            add_cyl(f"Bastion_{tag}_Roof", 6.5, 10.5, (tx, h + 6.8, tz), m["iron"], verts=8, radius_top=0.35)
            cloth = m["cloth_purple"] if tx < 0 else m["cloth_crimson"]
            add_banner(f"Bastion_{tag}_Banner", tx + (5.2 if tx < 0 else -5.2), 14.0, tz + 3.8, 7.2, 2.2, cloth, m["iron"])
        else:
            add_cyl(f"Bastion_{tag}_Roof", 6.0, 5.2, (tx, h + 4.1, tz), m["iron"], verts=8, radius_top=1.2)


def build_keeper_waystone(m: dict[str, bpy.types.Material]) -> None:
    """The Keeper's Ascent Waystone: compact r=3.4 octagonal reliquary arch framing the Forsaken Tower."""
    wx, wz = 0.0, 4.0
    set_module("keeper_waystone_v2", (wx, 0.0, wz))
    # Stepped carved octagonal plinth (radius 3.4 — leaves plenty of 20-player flank room)
    add_cyl("Waystone_Plinth1", 3.4, 0.72, (wx, 0.36, wz), m["slate"], verts=8)
    add_cyl("Waystone_Plinth2", 2.75, 0.62, (wx, 1.02, wz), m["flag"], verts=8)
    add_cyl("Waystone_Plinth3", 2.0, 0.5, (wx, 1.56, wz), m["iron"], verts=8)

    # 4 curved gothic stone piers arching into a pointed reliquary canopy
    add_pointed_arch_frame("Waystone_Arch_NS", 4.6, 1.6, 11.4, 0.78, 0.85, (wx, 0.0, wz), m["slate"], m["flag"], segs_per_side=7, rot_z_deg=0.0)
    add_pointed_arch_frame("Waystone_Arch_EW", 4.6, 1.6, 11.4, 0.78, 0.85, (wx, 0.0, wz), m["slate"], m["flag"], segs_per_side=7, rot_z_deg=90.0)

    # Upper spire finial & wrought-iron crown
    add_cyl("Waystone_CapBase", 1.8, 1.4, (wx, 14.3, wz), m["flag"], verts=8, radius_top=1.2)
    add_cyl("Waystone_Spire", 1.05, 4.4, (wx, 17.2, wz), m["iron"], verts=8, radius_top=0.14)

    # Suspended ornate Keeper's Lantern + angled rune halo ring
    add_cyl("Waystone_Chain", 0.14, 3.0, (wx, 11.8, wz), m["iron"], verts=6)
    add_box("Waystone_LanternCap", (1.65, 0.32, 1.65), (wx, 10.25, wz), m["iron"], bevel=0.05)
    add_box("Waystone_LanternCore", (1.05, 1.55, 1.05), (wx, 9.3, wz), m["amber"])
    add_box("Waystone_LanternBase", (1.55, 0.28, 1.55), (wx, 8.42, wz), m["iron"], bevel=0.05)
    add_torus("Waystone_RuneHalo", 2.05, 0.13, (wx, 9.3, wz), m["iron"], segs=20, ring_segs=6, rot_x_deg=24, rot_y_deg=18)

    # Small moss-touched carved ward stones around plinth edge
    for i, ang in enumerate((38, 142, 218, 322)):
        rad = math.radians(ang)
        add_box(f"Waystone_Ward_{i}", (0.75, 1.65, 0.75), (wx + math.cos(rad) * 2.95, 0.85, wz + math.sin(rad) * 2.95), m["cliff"], rot_z_deg=ang, bevel=0.08)
    set_module(None)


def build_gatehouse(
    module_name: str,
    prefix: str,
    gx: float,
    gz: float,
    mat_vortex: bpy.types.Material,
    mat_cloth: bpy.types.Material,
    m: dict[str, bpy.types.Material],
    is_limitless: bool = False,
) -> None:
    """True carved gothic pointed-arch gatehouse with nested archivolts, keystone & swirling vortex."""
    set_module(module_name, (gx, 0.0, gz))
    # Stepped beveled threshold (flush step-free edge)
    add_box(f"{prefix}_Threshold", (23.0, 0.36, 13.0), (gx, 0.18, gz + 1.8), m["flag"], bevel=0.14)

    # Flanking octagonal gothic buttress towers
    h = 24.0 if is_limitless else 21.5
    for side in (-1, 1):
        tx = gx + side * 8.6
        add_cyl(f"{prefix}_Tower_{side}", 4.1, h, (tx, h / 2.0, gz), m["slate"], verts=8, radius_top=3.7)
        add_cyl(f"{prefix}_TowerPlinth_{side}", 4.8, 2.8, (tx, 1.4, gz), m["flag"], verts=8)
        add_cyl(f"{prefix}_TowerBand_{side}", 4.4, 1.2, (tx, h * 0.56, gz), m["flag"], verts=8)
        add_cyl(f"{prefix}_TowerCrown_{side}", 4.7, 2.0, (tx, h + 0.6, gz), m["flag"], verts=8)
        # Forward flying buttress spur framing the portal
        add_box(f"{prefix}_Buttress_{side}", (2.2, h * 0.55, 4.6), (tx + side * 1.4, h * 0.275, gz + 3.4), m["cliff"], rot_x_deg=12, bevel=0.12)
        if is_limitless:
            # Angular storm-iron twin horns + dark spire
            add_cyl(f"{prefix}_Spire_{side}", 3.4, 12.0, (tx, h + 7.2, gz), m["iron"], verts=4, radius_top=0.18, rot_z_deg=45)
            add_box(f"{prefix}_Horn_{side}", (0.85, 7.6, 2.2), (tx - side * 2.2, h + 2.6, gz + 1.2), m["iron"], rot_y_deg=side * 22, bevel=0.06)
        else:
            # Classical steep gothic pinnacle + slender spirelet
            add_cyl(f"{prefix}_Spire_{side}", 3.8, 9.8, (tx, h + 6.2, gz), m["iron"], verts=8, radius_top=0.25)
            add_cyl(f"{prefix}_Pin_{side}", 0.9, 4.2, (tx - side * 2.2, h + 3.2, gz + 2.6), m["flag"], verts=6, radius_top=0.12)
        # Matte woven heraldic banners (NO glowing neon cloth!)
        add_banner(f"{prefix}_Banner_{side}", tx, 15.2, gz + 4.35, 9.6, 2.5, mat_cloth, m["iron"])

    # Triple-stepped carved stone POINTED GOTHIC ARCH (replaces flat rectangle!)
    spring_y = 8.6 if not is_limitless else 9.0
    apex_rise = 8.8 if not is_limitless else 9.8
    _, inner_pts = add_pointed_arch_frame(f"{prefix}_ArchInner", 10.6, spring_y, apex_rise, 1.35, 4.8, (gx, 0.0, gz), m["flag"], m["flag"], segs_per_side=8)
    add_pointed_arch_frame(f"{prefix}_ArchMid", 12.8, spring_y, apex_rise + 1.2, 1.55, 5.8, (gx, 0.0, gz), m["slate"], m["iron"], segs_per_side=8)
    add_pointed_arch_frame(f"{prefix}_ArchOuter", 14.8, spring_y, apex_rise + 2.3, 1.1, 6.4, (gx, 0.0, gz), m["iron"], None, segs_per_side=8)

    # Solid spandrel backing lintel behind upper arch crown (intact for Campaign, FRACTURED for Limitless!)
    if is_limitless:
        add_box(f"{prefix}_CrownL", (6.6, 3.8, 5.2), (gx - 4.4, spring_y + apex_rise + 1.6, gz - 0.6), m["slate"], rot_z_deg=6, bevel=0.14)
        add_box(f"{prefix}_CrownR", (5.8, 3.2, 5.0), (gx + 4.8, spring_y + apex_rise + 0.8, gz - 0.6), m["cliff"], rot_z_deg=-9, bevel=0.14)
        # Floating fractured keystone shard + restrained crimson rift crack above gap
        add_box(f"{prefix}_FracturedShard", (2.8, 3.8, 2.8), (gx + 0.9, spring_y + apex_rise + 4.4, gz + 0.3), m["iron"], rot_x_deg=14, rot_y_deg=-18, rot_z_deg=22, bevel=0.1)
        add_box(f"{prefix}_RiftFissure", (0.42, 4.6, 0.42), (gx + 0.9, spring_y + apex_rise + 2.2, gz + 0.5), mat_vortex, rot_y_deg=-14)
    else:
        add_box(f"{prefix}_CrownWall", (14.5, 4.2, 5.4), (gx, spring_y + apex_rise + 1.8, gz - 0.6), m["slate"], bevel=0.15)
        add_box(f"{prefix}_Gable", (8.2, 4.8, 5.2), (gx, spring_y + apex_rise + 5.2, gz - 0.6), m["iron"], rot_y_deg=0.0, bevel=0.15)
        add_cyl(f"{prefix}_CenterFinial", 1.1, 6.2, (gx, spring_y + apex_rise + 9.2, gz - 0.6), m["iron"], verts=6, radius_top=0.14)

    # Carved dark stone nameplate plaque (diegetic sign anchor)
    sign_y = spring_y + apex_rise + 2.4
    add_box(f"{prefix}_SignPlate", (12.8, 2.5, 0.75), (gx, sign_y, gz + 2.75), m["iron"], bevel=0.08)
    add_box(f"{prefix}_SignRimT", (13.2, 0.28, 0.9), (gx, sign_y + 1.28, gz + 2.75), m["flag"])
    add_box(f"{prefix}_SignRimB", (13.2, 0.28, 0.9), (gx, sign_y - 1.28, gz + 2.75), m["flag"])

    # Swirling procedural vortex portal core shaped exactly to the pointed gothic arch!
    add_pointed_portal_membrane(f"{prefix}_VortexCore", inner_pts, 0.35, 0.65, (gx, 0.0, gz), mat_vortex)

    # Subtle framing side stone lanterns / rune bollards
    for side in (-1, 1):
        add_cyl(f"{prefix}_Bollard_{side}", 0.95, 3.4, (gx + side * 6.4, 1.7, gz + 5.6), m["flag"], verts=6, radius_top=0.72)
        add_box(f"{prefix}_BollardLight_{side}", (0.72, 0.85, 0.72), (gx + side * 6.4, 3.85, gz + 5.6), m["amber"])
    set_module(None)


def build_party_bays(m: dict[str, bpy.types.Material]) -> None:
    reach = LAYOUT["bayReach"]
    for bay in LAYOUT["bays"]:
        bx, bz = bay["at"]
        is_c = bay["world"] == "Tower"
        mat_glow = m["vortex_purple"] if is_c else m["vortex_crimson"]
        mat_cloth = m["cloth_purple"] if is_c else m["cloth_crimson"]
        # Carved octagonal stone ring with recessed world-colored inlay
        add_cyl(f"Bay_{bay['mode']}_Rim", reach + 0.25, 0.26, (bx, 0.13, bz), m["flag"], verts=16)
        add_cyl(f"Bay_{bay['mode']}_Glow", reach - 0.15, 0.30, (bx, 0.15, bz), mat_glow, verts=16)
        add_cyl(f"Bay_{bay['mode']}_Pad", reach - 0.68, 0.35, (bx, 0.175, bz), m["slate"], verts=16)
        # Carved stone runic bollard holding 1..4 caged crystal pips
        mz = bz - reach + 0.1
        add_box(f"Bay_{bay['mode']}_Pedestal", (3.8, 1.85, 0.85), (bx, 0.925, mz), m["iron"], bevel=0.06)
        add_box(f"Bay_{bay['mode']}_Trim", (4.0, 0.28, 1.0), (bx, 1.92, mz), m["flag"])
        count = bay["size"]
        span = (count - 1) * 0.76
        for i in range(count):
            px = bx - span / 2.0 + i * 0.76
            add_cyl(f"Bay_{bay['mode']}_Pip_{i}", 0.24, 1.15, (px, 2.6, mz), mat_glow, verts=6, radius_top=0.10)
            add_box(f"Bay_{bay['mode']}_Flag_{i}", (0.36, 0.12, 0.36), (px, 2.05, mz), mat_cloth)


def build_medieval_forge(m: dict[str, bpy.types.Material]) -> None:
    """Recognizable Dungeon Quest / World // Zero medieval Forge & Merchant pavilion."""
    sx, sz = LAYOUT["services"]["shop"]["at"]
    set_module("medieval_forge_v2", (sx, 0.0, sz))

    # Stone foundation plinth
    add_box("Forge_Plinth", (17.5, 0.35, 14.5), (sx, 0.175, sz), m["flag"], bevel=0.12)
    # Stone rear back wall + low knee walls with arched opening feel
    add_box("Forge_BackWall", (1.6, 9.6, 13.4), (sx - 7.6, 4.8, sz), m["slate"], bevel=0.1)
    add_box("Forge_SideWall_N", (12.0, 2.6, 1.1), (sx - 1.5, 1.3, sz - 6.3), m["slate"], bevel=0.08)
    # Exposed dark-oak timber posts & diagonal knee braces (unmistakably medieval!)
    for i, (ox, oz) in enumerate(((-7.4, -6.2), (-7.4, 6.2), (0.0, -6.2), (0.0, 6.2), (7.4, -6.2), (7.4, 6.2))):
        add_box(f"Forge_Post_{i}", (1.05, 9.6, 1.05), (sx + ox, 4.8, sz + oz), m["timber"], bevel=0.05)
    for oz in (-6.2, 6.2):
        add_box(f"Forge_Beam_{oz}", (16.4, 0.9, 0.95), (sx, 9.4, sz + oz), m["timber"])
        add_box(f"Forge_Brace_{oz}", (3.4, 0.65, 0.65), (sx + 5.8, 8.2, sz + oz), m["timber"], rot_y_deg=-40)

    # Steep pitched gabled slate roof (classic medieval A-frame: slopes UP toward center ridge!)
    add_box("Forge_Roof_N", (19.6, 0.9, 10.2), (sx, 11.4, sz - 4.1), m["slate"], rot_x_deg=-31, bevel=0.1)
    add_box("Forge_Roof_S", (19.6, 0.9, 10.2), (sx, 11.4, sz + 4.1), m["slate"], rot_x_deg=31, bevel=0.1)
    add_box("Forge_Ridge", (20.2, 1.15, 1.15), (sx, 13.9, sz), m["timber"], bevel=0.06)
    add_box("Forge_Gable_E", (0.8, 3.8, 8.6), (sx + 7.5, 11.2, sz), m["timber"])

    # Stone hearth chimney rising past the roof + glowing ember bed
    add_box("Forge_Chimney", (3.8, 20.0, 4.0), (sx - 7.4, 10.0, sz - 3.0), m["slate"], bevel=0.12)
    add_box("Forge_ChimneyCap", (4.5, 1.0, 4.7), (sx - 7.4, 20.2, sz - 3.0), m["flag"], bevel=0.08)
    add_box("Forge_HearthArch", (3.2, 3.8, 4.2), (sx - 5.4, 1.9, sz - 3.0), m["cliff"], bevel=0.08)
    add_box("Forge_HearthFire", (2.2, 2.0, 2.4), (sx - 4.8, 1.6, sz - 3.0), m["amber"])

    # Anvil on oak stump
    add_cyl("Forge_Stump", 1.15, 1.65, (sx - 1.2, 0.825, sz - 3.0), m["timber"], verts=10)
    add_box("Forge_AnvilBase", (1.2, 0.5, 1.6), (sx - 1.2, 1.9, sz - 3.0), m["iron"])
    add_box("Forge_AnvilTop", (1.5, 0.65, 2.8), (sx - 1.2, 2.45, sz - 3.0), m["iron"], bevel=0.06)

    # TWO angled timber weapon racks holding 6 sculpted broadswords!
    for r_idx, (rx, rz, rot) in enumerate(((sx + 3.2, sz - 4.6, 0.0), (sx - 2.6, sz + 4.8, 90.0))):
        add_box(f"Forge_RackBase_{r_idx}", (4.4, 0.45, 1.1), (rx, 0.5, rz), m["timber"], rot_z_deg=rot)
        add_box(f"Forge_RackBar_{r_idx}", (4.4, 0.4, 0.4), (rx, 3.1, rz), m["timber"], rot_z_deg=rot)
        for s_i in range(3):
            off = (s_i - 1) * 1.25
            rad = math.radians(-rot)
            add_sword_prop(f"Forge_Sword_{r_idx}_{s_i}", rx + off * math.cos(rad), 1.45, rz - off * math.sin(rad), m["iron"], m["timber"], m["flag"], tilt_deg=12)

    # TWO armored cuirass display stands (recognizable medieval armorer!)
    for a_idx, (ax, az) in enumerate(((sx - 4.8, sz + 2.4), (sx + 4.6, sz + 4.2))):
        add_cyl(f"Forge_ArmStandBase_{a_idx}", 1.1, 0.4, (ax, 0.5, az), m["timber"], verts=8)
        add_cyl(f"Forge_ArmPost_{a_idx}", 0.22, 4.8, (ax, 2.9, az), m["timber"], verts=6)
        add_box(f"Forge_Cuirass_{a_idx}", (1.7, 2.2, 1.2), (ax, 3.8, az), m["flag"], bevel=0.14)
        add_box(f"Forge_Pauldrons_{a_idx}", (2.6, 0.65, 1.1), (ax, 4.75, az), m["iron"], bevel=0.08)
        add_box(f"Forge_Helm_{a_idx}", (1.05, 1.25, 1.05), (ax, 5.75, az), m["flag"], bevel=0.12)

    # Merchant counter + supply barrels & crates
    add_box("Forge_Counter", (2.1, 3.1, 6.2), (sx + 3.6, 1.55, sz + 0.2), m["timber"], bevel=0.06)
    add_box("Forge_CounterTop", (2.5, 0.36, 6.6), (sx + 3.6, 3.25, sz + 0.2), m["flag"], bevel=0.05)
    add_cyl("Forge_Barrel_1", 0.85, 2.2, (sx + 6.4, 1.4, sz - 4.8), m["timber"], verts=10)
    add_cyl("Forge_Barrel_2", 0.85, 2.2, (sx + 6.4, 1.4, sz - 3.0), m["timber"], verts=10)
    add_box("Forge_Crate", (1.9, 1.7, 1.9), (sx + 6.4, 1.15, sz + 4.4), m["timber"], rot_z_deg=18, bevel=0.05)

    # Hanging wrought-iron merchant sign & warm front lanterns
    add_box("Forge_SignArm", (2.8, 0.32, 0.32), (sx + 9.0, 8.6, sz), m["iron"])
    add_box("Forge_SignPlate", (0.5, 2.2, 4.8), (sx + 9.4, 7.2, sz), m["timber"], bevel=0.06)
    add_box("Forge_SignEmber", (0.58, 0.4, 3.6), (sx + 9.4, 7.2, sz), m["amber"])
    add_lantern("Forge_Lantern_N", sx + 8.6, 0.0, sz - 6.8, m["iron"], m["amber"], pole_h=5.8)
    add_lantern("Forge_Lantern_S", sx + 8.6, 0.0, sz + 6.8, m["iron"], m["amber"], pole_h=5.8)
    set_module(None)


def build_practice_yard(m: dict[str, bpy.types.Material]) -> None:
    yx, yz = LAYOUT["services"]["practiceYard"]["at"]
    radius = LAYOUT["services"]["practiceYard"]["radius"]
    add_cyl("Yard_Curb", radius, 0.42, (yx, 0.21, yz), m["slate"], verts=20)
    add_cyl("Yard_Floor", radius - 1.1, 0.30, (yx, 0.15, yz), m["flag"], verts=20)
    add_cyl("Yard_Inner", 3.1, 0.33, (yx, 0.165, yz), m["slate"], verts=16)

    for ox, oz in ((-7.2, -7.2), (7.2, -7.2), (-7.2, 7.2), (7.2, 7.2)):
        add_cyl(f"Yard_Brazier_{ox}_{oz}", 1.1, 2.7, (yx + ox, 1.35, yz + oz), m["iron"], verts=6, radius_top=1.45)
        add_cyl(f"Yard_Flame_{ox}_{oz}", 0.72, 1.2, (yx + ox, 3.15, yz + oz), m["amber"], verts=6, radius_top=0.12)

    # Small wooden sparring blade rack on the far East rim
    add_box("Yard_Rack", (1.2, 2.6, 4.2), (yx + 7.8, 1.3, yz), m["timber"], bevel=0.06)
    for i, oz in enumerate((-1.2, 0.0, 1.2)):
        add_sword_prop(f"Yard_Sword_{i}", yx + 7.8, 1.5, yz + oz, m["iron"], m["timber"], m["flag"], tilt_deg=8)

    # Two chunky armored knight practice dummies
    for i, (dx, dz) in enumerate(LAYOUT["services"]["dummies"]):
        add_cyl(f"Dummy_{i}_Base", 1.75, 0.55, (dx, 0.275, dz), m["iron"], verts=8)
        add_cyl(f"Dummy_{i}_Post", 0.38, 5.2, (dx, 2.85, dz), m["timber"], verts=6)
        add_box(f"Dummy_{i}_Cuirass", (2.2, 2.6, 1.65), (dx, 4.4, dz), m["flag"], bevel=0.16)
        add_box(f"Dummy_{i}_Pauldrons", (3.6, 0.9, 1.55), (dx, 5.45, dz), m["iron"], bevel=0.10)
        add_box(f"Dummy_{i}_Helm", (1.35, 1.55, 1.35), (dx, 6.75, dz), m["flag"], bevel=0.14)
        add_box(f"Dummy_{i}_Crest", (0.28, 0.85, 1.3), (dx, 7.65, dz), m["cloth_crimson"])
        add_box(f"Dummy_{i}_Visor", (1.42, 0.32, 0.45), (dx, 6.85, dz + 0.62), m["amber"])
        add_box(f"Dummy_{i}_Shield", (0.35, 2.4, 1.8), (dx - 1.55, 4.3, dz + 0.35), m["timber"], bevel=0.06)


def build_props_and_overlooks(m: dict[str, bpy.types.Material]) -> None:
    # Diegetic info boards flanking north avenue
    for board in LAYOUT["infoBoards"]:
        bx, bz = board["at"]
        cloth = m["cloth_purple"] if bx < 0 else m["cloth_crimson"]
        add_box(f"Board_{bx}_PostL", (0.55, 4.8, 0.55), (bx - 2.1, 2.4, bz), m["timber"])
        add_box(f"Board_{bx}_PostR", (0.55, 4.8, 0.55), (bx + 2.1, 2.4, bz), m["timber"])
        add_box(f"Board_{bx}_Roof", (5.4, 0.75, 1.6), (bx, 5.15, bz), m["slate"], bevel=0.06)
        add_box(f"Board_{bx}_Panel", (4.5, 3.0, 0.45), (bx, 3.5, bz), m["iron"])
        add_box(f"Board_{bx}_Trim", (4.1, 0.42, 0.52), (bx, 4.65, bz), cloth)

    # Keeper north overlook lantern plinth
    kx, kz = LAYOUT["keeperSpot"]["at"]
    add_cyl("Keeper_Pad", 3.8, 0.28, (kx, 0.14, kz), m["flag"], verts=8)
    add_lantern("Keeper_Lantern", kx + 3.4, 0.0, kz - 2.8, m["iron"], m["amber"], pole_h=6.8)

    # Off-route cliffside social overlooks with oak benches & warm lanterns
    for ov in LAYOUT["socialOverlooks"]:
        ox, oz = ov["at"]
        add_box(f"Overlook_{ox}_Pad", (14.5, 0.24, 9.2), (ox, 0.12, oz), m["flag"], bevel=0.08)
        add_box(f"Overlook_{ox}_Bench1", (5.2, 1.25, 1.5), (ox - 3.2, 0.625, oz + 2.4), m["timber"], bevel=0.05)
        add_box(f"Overlook_{ox}_Bench2", (5.2, 1.25, 1.5), (ox + 3.2, 0.625, oz + 2.4), m["timber"], bevel=0.05)
        add_lantern(f"Overlook_{ox}_Lantern", ox, 0.0, oz - 2.5, m["iron"], m["amber"], pole_h=6.0)

    # Circulation avenue lanterns guiding Spawn -> Waystone -> Portals
    for lx, lz, tag in ((-12.2, 26.0, "SW"), (12.2, 26.0, "SE"), (-12.2, 7.0, "NW"), (12.2, 7.0, "NE")):
        add_lantern(f"AveLantern_{tag}", lx, 0.0, lz, m["iron"], m["amber"], pole_h=6.2)


def build_monumental_tower_and_clouds(m: dict[str, bpy.types.Material]) -> None:
    """Monumental Forsaken Tower rising from cloud abyss and vanishing into upper storm clouds."""
    tx, tz = 0.0, -118.0
    # Colossal flared base & shaft (4x grander mass than V2 blockout!)
    add_cyl("ForsakenTower_Plinth", 44.0, 72.0, (tx, -24.0, tz), m["cliff"], verts=8, radius_top=35.0)
    add_cyl("ForsakenTower_Tier1", 34.0, 88.0, (tx, 50.0, tz), m["slate"], verts=8, radius_top=28.0)
    add_cyl("ForsakenTower_Tier2", 29.0, 96.0, (tx, 132.0, tz), m["slate"], verts=8, radius_top=24.0)
    add_cyl("ForsakenTower_Crown", 26.0, 110.0, (tx, 210.0, tz), m["cliff"], verts=8, radius_top=21.0)
    # 8 colossal external gothic flying buttresses emphasizing mythic scale
    for i in range(8):
        ang = math.radians(i * 45.0 + 22.5)
        bx = tx + math.cos(ang) * 32.0
        bz = tz + math.sin(ang) * 32.0
        add_box(f"Tower_Buttress_{i}", (7.0, 165.0, 12.0), (bx, 68.0, bz), m["cliff"], rot_z_deg=i * 45.0 + 22.5)
    # Tiered gothic crown rings + spire vanishing into upper cloud canopy
    for ry, rad in ((88.0, 35.5), (146.0, 30.5), (195.0, 27.5)):
        add_cyl(f"Tower_Ring_{ry}", rad, 8.0, (tx, ry, tz), m["iron"], verts=8)
    # Tiny warm window slits for huge perceived scale
    for wy in (24, 48, 72, 108, 136, 164):
        for ox in (-7.0, 7.0):
            add_box(f"TowerSlit_{wy}_{ox}", (1.8, 7.5, 1.5), (tx + ox, wy, tz + 28.0), m["amber"])
    add_box("TowerSlit_Center_90", (2.6, 14.0, 1.5), (tx, 90.0, tz + 30.5), m["amber"])

    # Distant rugged cliff islands (non-collidable vista)
    for island in LAYOUT["distantScenery"]:
        if "CliffIsland" not in island["name"]:
            continue
        ix, iz = island["at"]
        ih = island["height"]
        add_sculpted_rock(island["name"], ix, -22.0, iz, 24.0, 20.0, ih * 0.72, abs(int(ix)) + 7, m["cliff"])

    # Fast opaque atmospheric mist deck & layered horizon veil (avoids EEVEE transparent-plane stall)
    mc = bpy.data.materials.new("ASCEND_CloudAtmosphere")
    nt_c = mc.node_tree
    bsdf_c = nt_c.nodes["Principled BSDF"]
    tc_c = nt_c.nodes.new("ShaderNodeTexCoord")
    noise_c = nt_c.nodes.new("ShaderNodeTexNoise")
    noise_c.inputs["Scale"].default_value = 0.015
    noise_c.inputs["Detail"].default_value = 4.0
    ramp_c = nt_c.nodes.new("ShaderNodeValToRGB")
    ramp_c.color_ramp.elements[0].position = 0.25
    ramp_c.color_ramp.elements[0].color = hex_to_rgba("#121622")
    ramp_c.color_ramp.elements[1].position = 0.78
    ramp_c.color_ramp.elements[1].color = hex_to_rgba("#2B334B")
    nt_c.links.new(tc_c.outputs["Object"], noise_c.inputs["Vector"])
    nt_c.links.new(noise_c.outputs["Fac"], ramp_c.inputs["Fac"])
    nt_c.links.new(ramp_c.outputs["Color"], bsdf_c.inputs["Base Color"])
    if "Emission Color" in bsdf_c.inputs:
        nt_c.links.new(ramp_c.outputs["Color"], bsdf_c.inputs["Emission Color"])
        bsdf_c.inputs["Emission Strength"].default_value = 0.35
    bsdf_c.inputs["Roughness"].default_value = 1.0
    add_box("MistAbyss_Deck", (720.0, 1.0, 620.0), (0, -28.0, -60.0), mc)
    # Soft recessed horizon veil ribbon wrapping the far Forsaken Tower base
    add_box("MistAbyss_Horizon", (520.0, 1.0, 220.0), (0, -19.0, -140.0), mc)


def setup_world_and_lights() -> int:
    scene = bpy.context.scene
    engines = [item.identifier for item in scene.bl_rna.properties["render"].fixed_type.properties["engine"].enum_items]
    scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else ("BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else "CYCLES")

    # Ominous dark-gothic night/twilight sky gradient (charcoal zenith -> deep misty horizon)
    world = bpy.data.worlds.new("ASCEND_DarkGothic_V22")
    scene.world = world
    nt = world.node_tree
    nt.nodes.clear()
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = hex_to_rgba("#2B3248")
    mid = ramp.color_ramp.elements.new(0.24)
    mid.color = hex_to_rgba("#1A1F31")
    ramp.color_ramp.elements[-1].position = 0.68
    ramp.color_ramp.elements[-1].color = hex_to_rgba("#0C0F1A")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 0.85
    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(tc.outputs["Generated"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    try:
        scene.view_settings.view_transform = "Standard"
    except Exception:
        pass
    scene.view_settings.exposure = 0.25

    lights = 0
    # 1. Restrained cool moonlit directional key (keeps silhouettes ominous yet readable)
    sun_d = bpy.data.lights.new("MoonKey", type="SUN")
    sun_d.color = hex_to_rgba("#9AAAD4")[:3]
    sun_d.energy = 1.65
    sun_o = bpy.data.objects.new("MoonKey", sun_d)
    bpy.context.collection.objects.link(sun_o)
    sun_o.rotation_euler = (math.radians(52), math.radians(20), math.radians(-28))
    lights += 1

    # 2. Subtle cool-charcoal bounce fill so avatar faces & routes stay legible
    rim_d = bpy.data.lights.new("SlateBounce", type="SUN")
    rim_d.color = hex_to_rgba("#8A95B8")[:3]
    rim_d.energy = 0.45
    rim_o = bpy.data.objects.new("SlateBounce", rim_d)
    bpy.context.collection.objects.link(rim_o)
    rim_o.rotation_euler = (math.radians(68), math.radians(-10), math.radians(150))
    lights += 1

    # 3..12: Selective warm amber lantern/forge pools + restrained portal accents (12 <= 14 cap)
    for args in (
        ("L_Waystone", 0.0, 9.3, 4.0, "#E09F52", 1850.0),
        ("L_CampaignPortal", -28.0, 8.8, -20.5, "#6D4AE0", 1350.0),
        ("L_LimitlessPortal", 28.0, 8.8, -20.5, "#B82236", 1450.0),
        ("L_ForgeHearth", -34.5, 4.5, 13.0, "#E09F52", 2200.0),
        ("L_PracticeYard", 36.0, 6.2, 15.0, "#E09F52", 1500.0),
        ("L_SpawnWest", -12.2, 6.8, 26.0, "#E09F52", 950.0),
        ("L_SpawnEast", 12.2, 6.8, 26.0, "#E09F52", 950.0),
        ("L_OverlookSW", -26.0, 6.5, 35.5, "#E09F52", 720.0),
        ("L_OverlookSE", 26.0, 6.5, 35.5, "#E09F52", 720.0),
        ("L_KeeperNorth", 3.4, 7.2, -30.8, "#E09F52", 780.0),
    ):
        add_point_light(*args)
        lights += 1
    return lights


def export_modular_glbs() -> list[dict]:
    """Export 5 isolated modular visual-overlay .glb assemblies centered at origin (canCollide=false)."""
    exports_meta: list[dict] = []
    caps = {
        "campaign_gatehouse_v2": 8000,
        "limitless_gatehouse_v2": 8000,
        "keeper_waystone_v2": 5000,
        "medieval_forge_v2": 6000,
        "gothic_parapet_bay_v2": 3000,
    }
    for name in ("campaign_gatehouse_v2", "limitless_gatehouse_v2", "keeper_waystone_v2", "medieval_forge_v2", "gothic_parapet_bay_v2"):
        objs = MODULE_LISTS.get(name, [])
        if not objs:
            raise RuntimeError(f"No objects tracked for modular export: {name}")
        origin_b = Vector(r2b(*MODULE_ORIGINS[name]))
        saved_locs = [o.location.copy() for o in objs]

        bpy.ops.object.select_all(action="DESELECT")
        tris = 0
        for o in objs:
            o.location = o.location - origin_b
            o.select_set(True)
            tris += sum(max(0, len(p.vertices) - 2) for p in o.data.polygons)
        bpy.context.view_layer.objects.active = objs[0]

        out_glb = EXPORTS_DIR / f"{name}.glb"
        bpy.ops.export_scene.gltf(
            filepath=str(out_glb),
            export_format="GLB",
            use_selection=True,
            export_apply=True,
        )
        # Restore world placement cleanly
        for o, loc in zip(objs, saved_locs):
            o.location = loc

        exports_meta.append({
            "id": name,
            "file": f"assets/blender/bastion_v2_blockout/exports/{name}.glb",
            "triangles": tris,
            "budget": caps[name],
            "canCollide": False,
        })
        print(f"[ART-17 V2.1] Exported {out_glb.name}: {tris} tris (budget {caps[name]})")
    return exports_meta


def export_metrics(light_count: int, material_count: int, modular_exports: list[dict]) -> None:
    sx, sz = LAYOUT["spawn"]["at"]
    metrics = dict(LAYOUT)
    gate_times = []
    for g in metrics["gates"]:
        gx, gz = g["at"]
        d = round(math.hypot(gx - sx, gz - sz), 2)
        t = round(d / WALK_SPEED, 2)
        g["straightDistanceStuds"] = d
        g["walkTimeSeconds"] = t
        gate_times.append(t)

    for key in ("shop", "practiceYard"):
        px, pz = metrics["services"][key]["at"]
        d = round(math.hypot(px - sx, pz - sz), 2)
        t = round(d / WALK_SPEED, 2)
        metrics["services"][key]["straightDistanceStuds"] = d
        metrics["services"][key]["walkTimeSeconds"] = t

    metrics["modularExports"] = modular_exports
    metrics["budgets"] = {
        "activeLights": light_count,
        "maxLights": 14,
        "sharedMaterials": material_count,
        "maxSharedMaterials": 10,
        "parapetHeight": 4.5,
        "maxGateWalkSeconds": max(gate_times),
        "maxServiceWalkSeconds": max(
            metrics["services"]["shop"]["walkTimeSeconds"],
            metrics["services"]["practiceYard"]["walkTimeSeconds"],
        ),
    }

    out_path = OUT_DIR / "bastion_v2_layout.json"
    out_path.write_text(json.dumps(metrics, indent=2) + "\n")
    print(f"[ART-17 V2.1] Wrote {out_path}")


def render_views() -> None:
    scene = bpy.context.scene
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    cameras = [
        ("01_spawn_eye_level.png", (0.0, 7.6, 43.5), (0.0, 22.0, -48.0), 16.5),
        ("02_overhead_plan.png", (0.0, 98.0, 78.0), (0.0, 6.0, -8.0), 22.5),
        ("03_portals_and_bays.png", (0.0, 14.0, 2.0), (0.0, 11.5, -28.0), 11.8),
        ("04_shop_and_practice.png", (0.0, 22.0, 50.0), (0.0, 5.5, 13.0), 13.0),
    ]
    for filename, rpos, rtarget, lens in cameras:
        cam = add_camera(f"Cam_{filename}", rpos, rtarget, lens=lens)
        scene.camera = cam
        scene.render.filepath = str(RENDERS_DIR / filename)
        bpy.ops.render.render(write_still=True)
        print(f"[ART-17 V2.1] Rendered {filename} using {scene.render.engine}")


def main() -> None:
    clear_scene()
    mats = build_materials()
    build_terrace_and_cliffs(mats)
    build_parapets_and_turrets(mats)
    build_keeper_waystone(mats)
    build_gatehouse("campaign_gatehouse_v2", "CampaignGate", -28.0, -28.0, mats["vortex_purple"], mats["cloth_purple"], mats, is_limitless=False)
    build_gatehouse("limitless_gatehouse_v2", "LimitlessGate", 28.0, -28.0, mats["vortex_crimson"], mats["cloth_crimson"], mats, is_limitless=True)
    build_party_bays(mats)
    build_medieval_forge(mats)
    build_practice_yard(mats)
    build_props_and_overlooks(mats)
    build_monumental_tower_and_clouds(mats)
    light_count = setup_world_and_lights()
    render_views()
    modular_exports = export_modular_glbs()
    # 10 shared PBR structural/prop materials (cloud atmosphere excluded as sky/backdrop)
    export_metrics(light_count, len(mats), modular_exports)
    print("[ART-17 V2.1] Gothic revision + modular GLB export complete.")


if __name__ == "__main__":
    main()
