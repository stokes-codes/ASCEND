"""ASCEND ART-17: Cliffside Bastion Lobby V2 — Blender EEVEE Blockout Builder.

Builds a chunky, Roblox-native gothic cliff fortress lobby anchored in proven
Roblox lobby layouts (TDS, Dungeon Quest, World // Zero, DOORS), exports
exact circulation/distance/budget metrics to bastion_v2_layout.json, and
renders 4 EEVEE PNG views.

Coordinate mapping:
  Roblox (X, Y, Z) with -Z = North, +X = East, +Y = Up
  -> Blender (X, -Z, Y) with +Y = North, +X = East, +Z = Up
  1 Roblox stud = 1.0 Blender unit.

Run headless:
  /Applications/Blender.app/Contents/MacOS/blender --background --python \
    assets/blender/bastion_v2_blockout/build_bastion_v2_blockout.py
"""
from __future__ import annotations

import json
import math
from pathlib import Path
import sys

import bpy
from mathutils import Vector

OUT_DIR = Path(__file__).resolve().parent
RENDERS_DIR = OUT_DIR / "renders"
RENDERS_DIR.mkdir(parents=True, exist_ok=True)

WALK_SPEED = 16.0  # Roblox standard WalkSpeed (studs/s)

# Exact V2 layout in Roblox (X, Z) coordinates (-Z is North toward the Tower)
LAYOUT = {
    "version": "bastion-v2-blockout-1",
    "walkSpeedStudsPerSec": WALK_SPEED,
    "playableBounds": {"width": 116, "depth": 92, "minX": -58, "maxX": 58, "minZ": -42, "maxZ": 50},
    "spawn": {"at": [0.0, 32.0], "facing": [0.0, -1.0]},
    "centralLandmark": {"name": "Runic Waystone", "at": [0.0, 4.0], "plinthRadius": 3.4, "archHeight": 16.0},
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
        {"name": "ForsakenTowerSpire", "at": [0.0, -110.0], "height": 155.0, "canCollide": False},
        {"name": "CliffIslandWest", "at": [-86.0, -78.0], "height": 42.0, "canCollide": False},
        {"name": "CliffIslandEast", "at": [88.0, -74.0], "height": 48.0, "canCollide": False},
        {"name": "CliffIslandFarWest", "at": [-115.0, -22.0], "height": 34.0, "canCollide": False},
        {"name": "CliffIslandFarEast", "at": [112.0, -18.0], "height": 38.0, "canCollide": False},
        {"name": "CloudAbyssDeck", "at": [0.0, -25.0], "height": 4.0, "canCollide": False},
    ],
    "circulation": {
        "centralAvenueWidth": 22.0,
        "branchAisleWidth": 14.0,
        "bayClusterGap": 32.0,
        "stepFree": True,
        "mandatoryStairs": 0,
    },
    "paletteHexes": {
        "slatePrimary": "#4A5060",
        "slateDeep": "#3A3F4D",
        "flagstoneLight": "#62697A",
        "ironDark": "#2C303A",
        "lanternAmber": "#E09F52",
        "campaignPurple": "#7C5CE6",
        "limitlessCrimson": "#C83246",
        "mossAccent": "#4B6352",
    },
}


def r2b(rx: float, ry: float, rz: float) -> tuple[float, float, float]:
    """Convert Roblox (X, Y, Z) -> Blender (X, -Z, Y)."""
    return (rx, -rz, ry)


def hex_to_rgba(h: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    srgb = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    # sRGB -> linear
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    return (lin[0], lin[1], lin[2], alpha)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, hex_color: str, roughness: float = 0.78, metallic: float = 0.0, emit_strength: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgba = hex_to_rgba(hex_color)
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emit_strength > 0.0 and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = rgba
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    elif emit_strength > 0.0 and "Emission" in bsdf.inputs:
        bsdf.inputs["Emission"].default_value = rgba
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emit_strength
    return mat


def add_box(name: str, size: tuple[float, float, float], rloc: tuple[float, float, float], mat: bpy.types.Material, rot_z_deg: float = 0.0) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=r2b(*rloc))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (size[0], size[2], size[1])  # Roblox (w, h, d) -> Blender (x, y, z)
    obj.rotation_euler = (0.0, 0.0, math.radians(-rot_z_deg))
    obj.data.materials.append(mat)
    return obj


def add_cyl(name: str, radius: float, height: float, rloc: tuple[float, float, float], mat: bpy.types.Material, verts: int = 12, radius_top: float | None = None) -> bpy.types.Object:
    r2 = radius if radius_top is None else radius_top
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=r2, depth=height, location=r2b(*rloc))
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    return obj


def add_lantern(name: str, rx: float, ry_base: float, rz: float, mat_iron: bpy.types.Material, mat_amber: bpy.types.Material, pole_h: float = 6.5) -> None:
    add_cyl(f"{name}_Base", 0.55, 0.9, (rx, ry_base + 0.45, rz), mat_iron, verts=6, radius_top=0.35)
    add_cyl(f"{name}_Pole", 0.22, pole_h, (rx, ry_base + pole_h / 2.0, rz), mat_iron, verts=6)
    add_box(f"{name}_Cap", (1.25, 0.35, 1.25), (rx, ry_base + pole_h + 0.95, rz), mat_iron)
    add_box(f"{name}_Glow", (0.78, 0.95, 0.78), (rx, ry_base + pole_h + 0.35, rz), mat_amber)


def add_banner(name: str, rx: float, ry_top: float, rz: float, height: float, width: float, mat_color: bpy.types.Material, mat_iron: bpy.types.Material) -> None:
    add_box(f"{name}_Bar", (width + 0.8, 0.32, 0.32), (rx, ry_top, rz), mat_iron)
    add_box(f"{name}_Cloth", (width, height, 0.16), (rx, ry_top - height / 2.0, rz), mat_color)
    # Tapered bottom tail triangle-like step
    add_box(f"{name}_Tail", (width * 0.62, 1.2, 0.16), (rx, ry_top - height - 0.5, rz), mat_color)


def add_point_light(name: str, rx: float, ry: float, rz: float, hex_color: str, energy: float, radius: float = 1.6) -> bpy.types.Object:
    ldata = bpy.data.lights.new(name=name, type="POINT")
    ldata.color = hex_to_rgba(hex_color)[:3]
    ldata.energy = energy
    ldata.shadow_soft_size = radius
    lobj = bpy.data.objects.new(name=name, object_data=ldata)
    bpy.context.collection.objects.link(lobj)
    lobj.location = r2b(rx, ry, rz)
    return lobj


def add_camera(name: str, rpos: tuple[float, float, float], rtarget: tuple[float, float, float], lens: float = 28.0) -> bpy.types.Object:
    cdata = bpy.data.cameras.new(name=name)
    cdata.lens = lens
    cdata.clip_start = 0.2
    cdata.clip_end = 900.0
    cobj = bpy.data.objects.new(name=name, object_data=cdata)
    bpy.context.collection.objects.link(cobj)
    pos = Vector(r2b(*rpos))
    target = Vector(r2b(*rtarget))
    cobj.location = pos
    direction = target - pos
    cobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return cobj


def build_materials() -> dict[str, bpy.types.Material]:
    p = LAYOUT["paletteHexes"]
    return {
        "slate": make_mat("ASCEND_Slate", p["slatePrimary"], roughness=0.82),
        "deep": make_mat("ASCEND_DeepStone", p["slateDeep"], roughness=0.90),
        "flag": make_mat("ASCEND_Flagstone", p["flagstoneLight"], roughness=0.72),
        "iron": make_mat("ASCEND_Iron", p["ironDark"], roughness=0.46, metallic=0.65),
        "amber": make_mat("ASCEND_LanternAmber", p["lanternAmber"], roughness=0.35, emit_strength=2.2),
        "purple": make_mat("ASCEND_CampaignPurple", p["campaignPurple"], roughness=0.35, emit_strength=1.35),
        "crimson": make_mat("ASCEND_LimitlessCrimson", p["limitlessCrimson"], roughness=0.35, emit_strength=1.45),
        "moss": make_mat("ASCEND_Moss", p["mossAccent"], roughness=0.94),
    }


def build_terrace_and_cliffs(m: dict[str, bpy.types.Material]) -> None:
    # Main sculpted fortress deck (116 x 92, top at y = 0)
    add_box("Terrace_Main", (116, 4.0, 92), (0, -2.0, 4.0), m["slate"])
    # Stepped chamfered cliff body underneath so it looks like a towering bastion above clouds
    add_box("Cliff_Tier1", (108, 10.0, 84), (0, -9.0, 4.0), m["deep"])
    add_box("Cliff_Tier2", (90, 16.0, 68), (0, -22.0, 4.0), m["deep"])
    add_box("Cliff_Tier3", (64, 18.0, 48), (0, -39.0, 4.0), m["deep"])

    # Battered stone cliff buttresses along all edges
    for bx in (-48, -24, 0, 24, 48):
        add_box(f"Buttress_N_{bx}", (5.5, 22.0, 4.0), (bx, -11.0, -43.0), m["deep"])
        add_box(f"Buttress_S_{bx}", (5.5, 22.0, 4.0), (bx, -11.0, 51.0), m["deep"])
    for bz in (-32, -8, 16, 40):
        add_box(f"Buttress_W_{bz}", (4.0, 22.0, 5.5), (-59.0, -11.0, bz), m["deep"])
        add_box(f"Buttress_E_{bz}", (4.0, 22.0, 5.5), (59.0, -11.0, bz), m["deep"])

    # Varied courtyard paving: central unobstructed 22-stud avenue + cross plaza + wing paths
    add_box("Pave_Avenue_N", (22, 0.22, 68), (0, 0.11, 2.0), m["flag"])
    add_box("Pave_Avenue_Trim_W", (1.2, 0.28, 68), (-11.6, 0.14, 2.0), m["deep"])
    add_box("Pave_Avenue_Trim_E", (1.2, 0.28, 68), (11.6, 0.14, 2.0), m["deep"])
    # Cross avenue connecting Shop (-36, 15) and Practice Yard (36, 15)
    add_box("Pave_Cross_Services", (78, 0.18, 14), (0, 0.09, 15.0), m["flag"])
    # Subtle flagstone runners from central Waystone toward Campaign & Limitless bay arcs
    add_box("Pave_Wing_Campaign", (14, 0.16, 28), (-18, 0.08, -10.0), m["flag"], rot_z_deg=-38)
    add_box("Pave_Wing_Limitless", (14, 0.16, 28), (18, 0.08, -10.0), m["flag"], rot_z_deg=38)

    # Spawn compass inlay pad at (0, 32)
    add_cyl("Spawn_OuterRing", 6.2, 0.22, (0, 0.11, 32.0), m["deep"], verts=16)
    add_cyl("Spawn_InnerRing", 4.6, 0.28, (0, 0.14, 32.0), m["flag"], verts=16)
    add_cyl("Spawn_CoreTrim", 1.2, 0.32, (0, 0.16, 32.0), m["amber"], verts=8)


def build_parapets_and_turrets(m: dict[str, bpy.types.Material]) -> None:
    ph = 4.5
    # Continuous low crenellated parapet walls (safe perimeter, unobstructed vista)
    segments = [
        ("Wall_N_W", (42, ph, 2.6), (-37, ph / 2, -41.0)),
        ("Wall_N_E", (42, ph, 2.6), (37, ph / 2, -41.0)),
        ("Wall_N_CenterLow", (32, 3.4, 2.2), (0, 1.7, -41.2)),
        ("Wall_S", (114, ph, 2.6), (0, ph / 2, 49.0)),
        ("Wall_W", (2.6, ph, 90), (-57.0, ph / 2, 4.0)),
        ("Wall_E", (2.6, ph, 90), (57.0, ph / 2, 4.0)),
    ]
    for name, size, loc in segments:
        add_box(name, size, loc, m["slate"])

    # Merlons (crenellations) for chunky Roblox gothic silhouette
    for mx in range(-50, 52, 8):
        add_box(f"Merlon_S_{mx}", (3.2, 1.6, 2.8), (mx, ph + 0.8, 49.0), m["flag"])
        if abs(mx) > 14:
            add_box(f"Merlon_N_{mx}", (3.2, 1.6, 2.8), (mx, ph + 0.8, -41.0), m["flag"])
    for mz in range(-32, 44, 9):
        add_box(f"Merlon_W_{mz}", (2.8, 1.6, 3.2), (-57.0, ph + 0.8, mz), m["flag"])
        add_box(f"Merlon_E_{mz}", (2.8, 1.6, 3.2), (57.0, ph + 0.8, mz), m["flag"])

    # Four corner watch-turrets (distinctive bastion profile, open-top battlement)
    for tx, tz, tag in ((-56.5, -40.5, "NW"), (56.5, -40.5, "NE"), (-56.5, 48.5, "SW"), (56.5, 48.5, "SE")):
        h = 15.0 if "N" in tag else 11.5
        add_cyl(f"Turret_{tag}_Body", 5.8, h, (tx, h / 2.0, tz), m["slate"], verts=8, radius_top=5.2)
        add_cyl(f"Turret_{tag}_Collar", 6.5, 1.8, (tx, h + 0.6, tz), m["flag"], verts=8)
        add_cyl(f"Turret_{tag}_Cap", 5.9, 6.2, (tx, h + 4.4, tz), m["iron"], verts=8, radius_top=0.4)

    # Sparse mossy stone weathering clusters (low, non-intrusive)
    moss_spots = [(-51, -35), (51, -35), (-52, 42), (52, 42), (-46, 2), (46, 2), (-18, 44), (18, 44)]
    for i, (mx, mz) in enumerate(moss_spots):
        add_box(f"MossCluster_{i}", (3.4, 0.9, 2.6), (mx, 0.45, mz), m["moss"], rot_z_deg=i * 27)


def build_central_waystone(m: dict[str, bpy.types.Material]) -> None:
    wx, wz = 0.0, 4.0
    # Low octagonal plinth (radius 3.4 — compact, players easily flow past on both sides)
    add_cyl("Waystone_Plinth1", 3.4, 0.8, (wx, 0.4, wz), m["deep"], verts=8)
    add_cyl("Waystone_Plinth2", 2.6, 0.6, (wx, 1.1, wz), m["flag"], verts=8)
    # Open-framed gothic twin-pier lantern arch framing the distant Forsaken Tower
    for sx in (-2.1, 2.1):
        add_box(f"Waystone_Pier_{sx}", (1.1, 12.2, 1.4), (wx + sx, 7.2, wz), m["slate"])
        add_box(f"Waystone_Rib_{sx}", (0.45, 12.6, 1.8), (wx + sx, 7.4, wz), m["iron"])
    add_box("Waystone_CrossBeam", (6.2, 1.6, 1.8), (wx, 13.8, wz), m["slate"])
    add_box("Waystone_Crown", (4.6, 1.2, 1.5), (wx, 15.2, wz), m["iron"])
    add_box("Waystone_CrownStep", (3.0, 0.9, 1.2), (wx, 16.2, wz), m["slate"])
    # Tapered iron finial spire above arch (centered!)
    add_cyl("Waystone_Finial", 1.05, 3.8, (wx, 18.4, wz), m["iron"], verts=6, radius_top=0.15)
    # Hanging warm central beacon lantern inside the open arch
    add_cyl("Waystone_Chain", 0.14, 2.4, (wx, 12.0, wz), m["iron"], verts=6)
    add_box("Waystone_Beacon", (1.3, 1.7, 1.3), (wx, 10.2, wz), m["amber"])
    add_box("Waystone_BeaconFrame", (1.55, 0.35, 1.55), (wx, 11.15, wz), m["iron"])


def build_gatehouse(
    prefix: str,
    gx: float,
    gz: float,
    mat_accent: bpy.types.Material,
    m: dict[str, bpy.types.Material],
    is_limitless: bool = False,
) -> None:
    # Raised platform threshold (shallow 0.25 step-free bevel look)
    add_box(f"{prefix}_Threshold", (22.0, 0.35, 12.0), (gx, 0.175, gz + 2.0), m["deep"])
    # Massive chunky gothic twin buttress towers framing an 11-stud wide clear arch
    for side in (-1, 1):
        px = gx + side * 8.2
        h = 22.0 if not is_limitless else 24.5
        add_box(f"{prefix}_Pillar_{side}", (5.2, h, 6.8), (px, h / 2.0, gz), m["slate"])
        add_box(f"{prefix}_Buttress_{side}", (2.4, h * 0.72, 8.6), (px + side * 2.2, h * 0.36, gz + 0.6), m["deep"])
        # Distinct roof silhouettes: Campaign has stepped gothic pinnacles; Limitless has angular storm-iron spires
        if is_limitless:
            add_cyl(f"{prefix}_Spire_{side}", 2.6, 11.0, (px, h + 5.5, gz), m["iron"], verts=4, radius_top=0.2)
            add_box(f"{prefix}_Blade_{side}", (0.8, 7.0, 3.2), (px - side * 1.4, h + 2.0, gz), m["crimson"])
        else:
            add_cyl(f"{prefix}_Spire_{side}", 3.1, 8.5, (px, h + 4.25, gz), m["iron"], verts=8, radius_top=0.35)
            add_box(f"{prefix}_Trim_{side}", (5.6, 1.2, 7.2), (px, h - 1.5, gz), m["flag"])
        # Hanging world-colored banners flanking the portal
        add_banner(f"{prefix}_Banner_{side}", px, 14.5, gz + 3.65, 8.8, 2.6, mat_accent, m["iron"])

    # Heavy lintel + overhead readable signboard block
    lintel_y = 19.0 if is_limitless else 18.0
    add_box(f"{prefix}_Lintel", (21.6, 3.4, 6.4), (gx, lintel_y + 1.7, gz), m["slate"])
    add_box(f"{prefix}_Gable", (12.0, 4.4, 5.2), (gx, lintel_y + 5.2, gz), m["deep"])
    add_box(f"{prefix}_SignPlate", (14.5, 2.8, 0.7), (gx, lintel_y + 1.7, gz + 3.55), m["iron"])
    add_box(f"{prefix}_SignAccent", (13.4, 0.45, 0.22), (gx, lintel_y + 3.0, gz + 3.88), mat_accent)
    add_box(f"{prefix}_SignAccentLow", (13.4, 0.45, 0.22), (gx, lintel_y + 0.4, gz + 3.88), mat_accent)

    # Restrained glowing portal membrane
    add_box(f"{prefix}_PortalCore", (11.2, lintel_y - 0.5, 0.9), (gx, (lintel_y - 0.5) / 2.0, gz), mat_accent)
    add_box(f"{prefix}_PortalArchFrame", (12.4, 1.1, 1.8), (gx, lintel_y - 0.3, gz + 0.3), m["iron"])

    # Side low guide pillars framing the portal front edge
    for side in (-1, 1):
        add_box(f"{prefix}_GuidePost_{side}", (1.5, 3.6, 1.5), (gx + side * 6.8, 1.8, gz + 5.2), m["flag"])
        add_box(f"{prefix}_GuidePip_{side}", (0.9, 0.9, 0.9), (gx + side * 6.8, 4.0, gz + 5.2), mat_accent)


def build_party_bays(m: dict[str, bpy.types.Material]) -> None:
    reach = LAYOUT["bayReach"]
    for bay in LAYOUT["bays"]:
        bx, bz = bay["at"]
        mat_accent = m["purple"] if bay["world"] == "Tower" else m["crimson"]
        # Flush circular stone pad + glowing world ring
        add_cyl(f"Bay_{bay['mode']}_Ring", reach, 0.24, (bx, 0.12, bz), mat_accent, verts=16)
        add_cyl(f"Bay_{bay['mode']}_Pad", reach - 0.55, 0.30, (bx, 0.15, bz), m["slate"], verts=16)
        # Rear low marker arch with 1..4 vertical glowing pips so player count reads instantly!
        marker_z = bz - reach + 0.2
        add_box(f"Bay_{bay['mode']}_Pedestal", (3.6, 1.9, 0.7), (bx, 0.95, marker_z), m["iron"])
        count = bay["size"]
        span = (count - 1) * 0.72
        for i in range(count):
            px = bx - span / 2.0 + i * 0.72
            add_box(f"Bay_{bay['mode']}_Pip_{i}", (0.38, 1.15, 0.38), (px, 2.55, marker_z), mat_accent)


def build_shop_forge(m: dict[str, bpy.types.Material]) -> None:
    sx, sz = LAYOUT["services"]["shop"]["at"]
    # Raised flush stone floor
    add_box("Shop_Floor", (17.0, 0.28, 14.0), (sx, 0.14, sz), m["deep"])
    # Open-front timber-and-stone gothic smithy pavilion (faces East toward Spawn/Avenue!)
    posts = [(-7.5, -6.0), (-7.5, 6.0), (7.5, -6.0), (7.5, 6.0)]
    for i, (ox, oz) in enumerate(posts):
        add_box(f"Shop_Post_{i}", (1.3, 10.2, 1.3), (sx + ox, 5.1, sz + oz), m["iron"])
    # Solid rear stone back wall (West side) + low side knee walls
    add_box("Shop_BackWall", (1.6, 10.0, 13.0), (sx - 7.5, 5.0, sz), m["slate"])
    add_box("Shop_Roof_Base", (18.8, 1.4, 15.8), (sx, 10.4, sz), m["iron"])
    add_box("Shop_Roof_Ridge", (12.0, 2.6, 11.4), (sx - 0.8, 12.2, sz), m["deep"])
    # Glowing forge hearth + chimney stack
    add_box("Shop_Chimney", (3.8, 18.5, 3.8), (sx - 7.2, 9.25, sz - 3.0), m["deep"])
    add_box("Shop_HearthFire", (2.2, 2.4, 2.2), (sx - 5.4, 2.4, sz - 3.0), m["amber"])
    # Vendor counter + weapon/armor rack props (clearly readable Dungeon Quest-style alcove)
    add_box("Shop_Counter", (2.4, 3.2, 8.2), (sx + 1.5, 1.6, sz), m["flag"])
    add_box("Shop_Anvil", (1.8, 2.1, 2.6), (sx - 2.6, 1.05, sz - 2.8), m["iron"])
    add_box("Shop_ArmorStand", (1.8, 5.6, 1.4), (sx - 3.6, 2.8, sz + 3.6), m["iron"])
    add_box("Shop_ArmorPlate", (1.9, 2.8, 1.7), (sx - 3.6, 3.8, sz + 3.6), m["flag"])
    add_box("Shop_Sign", (0.7, 2.2, 9.6), (sx + 8.0, 9.2, sz), m["iron"])
    add_box("Shop_SignGlow", (0.25, 0.45, 8.4), (sx + 8.42, 9.2, sz), m["amber"])
    add_lantern("Shop_FrontLantern_N", sx + 8.4, 0.0, sz - 6.8, m["iron"], m["amber"], pole_h=5.8)
    add_lantern("Shop_FrontLantern_S", sx + 8.4, 0.0, sz + 6.8, m["iron"], m["amber"], pole_h=5.8)


def build_practice_yard(m: dict[str, bpy.types.Material]) -> None:
    yx, yz = LAYOUT["services"]["practiceYard"]["at"]
    radius = LAYOUT["services"]["practiceYard"]["radius"]
    # Recessed circular combat ring
    add_cyl("Yard_Rim", radius, 0.36, (yx, 0.18, yz), m["deep"], verts=20)
    add_cyl("Yard_Floor", radius - 1.1, 0.28, (yx, 0.14, yz), m["flag"], verts=20)
    add_cyl("Yard_CenterRing", 2.8, 0.31, (yx, 0.155, yz), m["deep"], verts=16)

    # Corner wrought-iron braziers framing the open West entrance
    for ox, oz in ((-7.2, -7.2), (7.2, -7.2), (-7.2, 7.2), (7.2, 7.2)):
        add_cyl(f"Yard_Brazier_{ox}_{oz}", 1.1, 2.6, (yx + ox, 1.3, yz + oz), m["iron"], verts=6, radius_top=1.45)
        add_box(f"Yard_Ember_{ox}_{oz}", (1.1, 0.7, 1.1), (yx + ox, 2.85, yz + oz), m["amber"])

    # Two armored knight practice dummies (chunky hero silhouettes facing West toward players)
    for i, (dx, dz) in enumerate(LAYOUT["services"]["dummies"]):
        add_cyl(f"Dummy_{i}_Base", 1.7, 0.6, (dx, 0.3, dz), m["iron"], verts=8)
        add_cyl(f"Dummy_{i}_Post", 0.38, 5.2, (dx, 2.9, dz), m["iron"], verts=6)
        add_box(f"Dummy_{i}_Torso", (2.2, 2.6, 1.6), (dx, 4.4, dz), m["flag"])
        add_box(f"Dummy_{i}_Shoulders", (3.6, 0.9, 1.5), (dx, 5.4, dz), m["deep"])
        add_box(f"Dummy_{i}_Helm", (1.35, 1.55, 1.35), (dx, 6.7, dz), m["flag"])
        add_box(f"Dummy_{i}_Visor", (1.42, 0.32, 0.45), (dx, 6.8, dz + 0.6), m["amber"])


def build_props_and_overlooks(m: dict[str, bpy.types.Material]) -> None:
    # Two clean diegetic info boards flanking the north avenue
    for board in LAYOUT["infoBoards"]:
        bx, bz = board["at"]
        accent = m["purple"] if bx < 0 else m["crimson"]
        add_box(f"Board_{bx}_PostL", (0.5, 4.8, 0.5), (bx - 2.1, 2.4, bz), m["iron"])
        add_box(f"Board_{bx}_PostR", (0.5, 4.8, 0.5), (bx + 2.1, 2.4, bz), m["iron"])
        add_box(f"Board_{bx}_Panel", (4.6, 3.0, 0.45), (bx, 3.8, bz), m["slate"])
        add_box(f"Board_{bx}_Trim", (4.2, 0.4, 0.52), (bx, 5.2, bz), accent)

    # Keeper north overlook lantern plinth (facing the Forsaken Tower across the cloud abyss)
    kx, kz = LAYOUT["keeperSpot"]["at"]
    add_cyl("Keeper_Mat", 3.6, 0.25, (kx, 0.125, kz), m["deep"], verts=8)
    add_lantern("Keeper_Lantern", kx + 3.2, 0.0, kz - 2.8, m["iron"], m["amber"], pole_h=6.8)

    # Two off-route social cliffside overlooks (stone benches + warm lanterns)
    for ov in LAYOUT["socialOverlooks"]:
        ox, oz = ov["at"]
        add_box(f"Overlook_{ox}_Pad", (14.0, 0.22, 9.0), (ox, 0.11, oz), m["flag"])
        add_box(f"Overlook_{ox}_Bench1", (5.2, 1.3, 1.6), (ox - 3.2, 0.65, oz + 2.4), m["deep"])
        add_box(f"Overlook_{ox}_Bench2", (5.2, 1.3, 1.6), (ox + 3.2, 0.65, oz + 2.4), m["deep"])
        add_lantern(f"Overlook_{ox}_Lantern", ox, 0.0, oz - 2.5, m["iron"], m["amber"], pole_h=6.0)

    # Circulation avenue lanterns (warm amber guiding path without cluttering center)
    for lx, lz, tag in ((-12.2, 26.0, "SW"), (12.2, 26.0, "SE"), (-12.2, 6.0, "NW"), (12.2, 6.0, "NE")):
        add_lantern(f"AveLantern_{tag}", lx, 0.0, lz, m["iron"], m["amber"], pole_h=6.2)


def build_distant_vista(m: dict[str, bpy.types.Material]) -> None:
    # Monumental Forsaken Tower rising out of the cloud sea — ASCEND's signature horizon silhouette
    tx, tz = 0.0, -110.0
    add_cyl("ForsakenTower_Base", 22.0, 48.0, (tx, -8.0, tz), m["deep"], verts=8, radius_top=17.5)
    add_cyl("ForsakenTower_Shaft", 16.5, 68.0, (tx, 48.0, tz), m["slate"], verts=8, radius_top=12.5)
    add_cyl("ForsakenTower_Crown", 14.5, 18.0, (tx, 90.0, tz), m["deep"], verts=8, radius_top=16.5)
    add_cyl("ForsakenTower_Spire", 11.5, 38.0, (tx, 118.0, tz), m["iron"], verts=8, radius_top=1.2)
    # Subtle distant window slits framing verticality (muted amber + violet/crimson echoes)
    for wy in (26, 46, 66, 86):
        add_box(f"TowerSlit_{wy}", (2.6, 8.5, 1.5), (tx, wy, tz + 15.8), m["amber"])
    add_cyl("TowerCrownGlow", 13.0, 2.4, (tx, 99.0, tz), m["purple"], verts=8)

    # Distant floating jagged cliff islands (strictly non-collidable backdrop)
    for island in LAYOUT["distantScenery"]:
        if "CliffIsland" not in island["name"]:
            continue
        ix, iz = island["at"]
        ih = island["height"]
        add_cyl(island["name"], 18.0, ih, (ix, -18.0, iz), m["deep"], verts=7, radius_top=10.5)
        add_cyl(f"{island['name']}_Cap", 11.5, 8.0, (ix, -18.0 + ih / 2.0, iz), m["slate"], verts=7, radius_top=6.5)

    # Soft layered twilight cloud sea beneath the cliff fortress (readable indigo-slate, never pure black)
    mat_cloud = make_mat("ASCEND_CloudSea", "#5B647A", roughness=0.98, emit_strength=0.35)
    add_box("CloudSea_Upper", (520, 4.0, 440), (0, -25.0, -40.0), mat_cloud)
    for i, (cx, cz, sx, sz) in enumerate([
        (-110, -85, 95, 55), (120, -90, 105, 55), (0, -145, 160, 70),
        (-95, 45, 80, 50), (105, 55, 85, 55), (0, 105, 140, 60),
    ]):
        add_cyl(f"CloudBank_{i}", max(sx, sz) * 0.45, 9.0, (cx, -20.5, cz), mat_cloud, verts=12)


def setup_world_and_lights() -> int:
    scene = bpy.context.scene
    # Defensive EEVEE selection across Blender 3.x / 4.x / 5.x
    engines = [item.identifier for item in scene.bl_rna.properties["render"].fixed_type.properties["engine"].enum_items]
    if "BLENDER_EEVEE_NEXT" in engines:
        scene.render.engine = "BLENDER_EEVEE_NEXT"
    elif "BLENDER_EEVEE" in engines:
        scene.render.engine = "BLENDER_EEVEE"
    else:
        scene.render.engine = "CYCLES"
        scene.cycles.samples = 24

    # Muted cool twilight sky gradient (NO crushed black corners!)
    world = bpy.data.worlds.new("ASCEND_Twilight")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = hex_to_rgba("#38435C")
    bg.inputs["Strength"].default_value = 1.45
    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Color management: Standard preserves saturated purple/crimson/amber accents under twilight
    try:
        scene.view_settings.view_transform = "Standard"
    except Exception:
        pass
    scene.view_settings.exposure = 0.25

    light_count = 0
    # 1. Cool moonlit key Sun
    sun_d = bpy.data.lights.new("MoonKey", type="SUN")
    sun_d.color = hex_to_rgba("#C7D4F5")[:3]
    sun_d.energy = 2.6
    sun_o = bpy.data.objects.new("MoonKey", sun_d)
    bpy.context.collection.objects.link(sun_o)
    sun_o.rotation_euler = (math.radians(52), math.radians(18), math.radians(-28))
    light_count += 1

    # 2. Soft cool bounce rim Sun (prevents black unreadable shadow faces)
    rim_d = bpy.data.lights.new("TwilightFill", type="SUN")
    rim_d.color = hex_to_rgba("#8FA4D6")[:3]
    rim_d.energy = 1.05
    rim_o = bpy.data.objects.new("TwilightFill", rim_d)
    bpy.context.collection.objects.link(rim_o)
    rim_o.rotation_euler = (math.radians(68), math.radians(-12), math.radians(145))
    light_count += 1

    # 3..12: 10 bounded point lights (total = 12 <= 14 mobile cap)
    points = [
        ("L_Waystone", 0.0, 10.2, 4.0, "#E09F52", 900.0),
        ("L_CampaignPortal", -28.0, 8.5, -20.5, "#7C5CE6", 1400.0),
        ("L_LimitlessPortal", 28.0, 8.5, -20.5, "#C83246", 1400.0),
        ("L_ShopHearth", -34.0, 5.5, 13.5, "#E09F52", 1100.0),
        ("L_PracticeYard", 36.0, 6.2, 15.0, "#E09F52", 950.0),
        ("L_SpawnWest", -12.2, 6.8, 26.0, "#E09F52", 520.0),
        ("L_SpawnEast", 12.2, 6.8, 26.0, "#E09F52", 520.0),
        ("L_OverlookSW", -26.0, 6.5, 35.5, "#E09F52", 420.0),
        ("L_OverlookSE", 26.0, 6.5, 35.5, "#E09F52", 420.0),
        ("L_KeeperNorth", 3.2, 7.2, -30.8, "#E09F52", 520.0),
    ]
    for args in points:
        add_point_light(*args)
        light_count += 1

    return light_count


def export_metrics(light_count: int, material_count: int) -> None:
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

    # Service distances
    for key in ("shop", "practiceYard"):
        px, pz = metrics["services"][key]["at"]
        d = round(math.hypot(px - sx, pz - sz), 2)
        t = round(d / WALK_SPEED, 2)
        metrics["services"][key]["straightDistanceStuds"] = d
        metrics["services"][key]["walkTimeSeconds"] = t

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
    print(f"[ART-17] Wrote {out_path}")


def render_views() -> None:
    scene = bpy.context.scene
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    cameras = [
        ("01_spawn_eye_level.png", (0.0, 7.2, 43.0), (0.0, 14.0, -38.0), 17.0),
        ("02_overhead_plan.png", (0.0, 96.0, 76.0), (0.0, 4.0, -6.0), 23.0),
        ("03_portals_and_bays.png", (0.0, 13.5, 1.5), (0.0, 9.5, -28.0), 11.5),
        ("04_shop_and_practice.png", (0.0, 32.0, 56.0), (0.0, 4.0, 10.0), 16.5),
    ]
    for filename, rpos, rtarget, lens in cameras:
        cam = add_camera(f"Cam_{filename}", rpos, rtarget, lens=lens)
        scene.camera = cam
        scene.render.filepath = str(RENDERS_DIR / filename)
        bpy.ops.render.render(write_still=True)
        print(f"[ART-17] Rendered {filename} using {scene.render.engine}")


def main() -> None:
    clear_scene()
    mats = build_materials()
    build_terrace_and_cliffs(mats)
    build_parapets_and_turrets(mats)
    build_central_waystone(mats)
    build_gatehouse("CampaignGate", -28.0, -28.0, mats["purple"], mats, is_limitless=False)
    build_gatehouse("LimitlessGate", 28.0, -28.0, mats["crimson"], mats, is_limitless=True)
    build_party_bays(mats)
    build_shop_forge(mats)
    build_practice_yard(mats)
    build_props_and_overlooks(mats)
    build_distant_vista(mats)
    light_count = setup_world_and_lights()
    # +1 for cloud sea material
    export_metrics(light_count, len(mats) + 1)
    render_views()
    print("[ART-17] Bastion V2 blockout complete.")


if __name__ == "__main__":
    main()
