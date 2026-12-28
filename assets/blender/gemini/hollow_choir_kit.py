"""Blender 4.x/5.x modular gothic kit & room assembly for Floor 4 - Hollow Choir (ART-04 / Wave 3B).

Aligned with PR #94 FLOORS_2_5_ENVIRONMENT.md (Floor 4), PR #92 clues (sealed stone pipes), and Claude/Astra lessons:
- ~84-stud circular choir well; walkable sunken center (Z = 0) + two raised side galleries (+3 studs) at
  East/West connected by 12-stud-wide ramps to the center. Zero pits, zero unapproved hazards.
- Four squat choir stones (<= 2.4 studs) staggered as cover; center stays open for Warden slam / dodges.
- Tall SEALED organ-like pipe groups on the curved perimeter wall (visual only, in VisualRoom).
- Thin matte #C4963E gallery rails (<= 1.4 studs visual) + 4.5-stud invisible CollisionProxies on gallery
  open edges (Cantor retreat containment, Claude 8142026400 pattern). Ramps are true wedges (no vertical step).
- RoofVisual (Z = 24..28) exported separately. CollisionProxies hidden in renders/viewport.
- Raw glTF Roblox = (X, Z, -Y), zero room yaw; South entry at Blender -Y -> Roblox +Z.
- Visual meshes are never baked with collision; self-contained (no other PR dependencies).

Low-memory Blender usage:
    blender --background --factory-startup --python-exit-code 1 --python assets/blender/gemini/hollow_choir_kit.py -- \
        --out-dir /tmp/ascend-test/hollow_choir_v1 --seed 2026
Offline (plain Python): python3 assets/blender/gemini/hollow_choir_kit.py --print-layout-json
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import math
from pathlib import Path
import random
import sys
from typing import Any, Sequence

try:
    import bpy  # type: ignore
    import bmesh  # type: ignore
    from mathutils import Euler, Matrix, Vector  # type: ignore

    HAS_BLENDER = True
except ImportError:
    bpy = bmesh = Euler = Matrix = Vector = None  # type: ignore
    HAS_BLENDER = False

ASSET_ID = "hollow_choir_v1"
DISPLAY_NAME = "Floor 4 - Hollow Choir Modular Gothic Kit v1 (ART-04 Provisional)"

ROOM_BOUNDS = {
    "diameter": 84.0,
    "radius": 42.0,
    "galleryRise": 3.0,
    "rampWidth": 12.0,
    "rampRun": 12.0,
    "clearHeight": 24.0,
    "visualRailHeight": 1.4,
    "collisionEdgeWallHeight": 4.5,
    "maxLowCoverHeight": 2.5,
    "choirStoneHeight": 2.2,
    "southGateClearWidth": 10.0,
    "southGateClearHeight": 12.0,
    "fallHazards": False,
}
BUDGET = {"maxEnvironmentTriangles": 18000, "maxModularMeshParts": 10}

PALETTE = {
    "center_floor": "#48454C",
    "gallery_basalt": "#26222F",
    "wall_recess": "#3A2A5C",
    "pipe_rock": "#6D6478",
    "rail_gold": "#C4963E",
    "wall_basalt": "#2A2833",
    "arch_edge": "#777080",
}

# Galleries at |X| = 24..42 (Z surface = 3), ramps from |X| = 12..24 flush to gallery edge at |X| = 24.
PROVISIONAL_MARKERS = {
    "playerSouthEntranceBlender": [0.0, -38.0, 0.0],
    "centerOpenFloorRadius": 8.0,
}

# (name, center, size, shape)
# Inner gallery edges at |X| = 24 remain OPEN (no edge wall) so bolts pass and Body.hasFloor handles Cantor containment.
COLLISION_PROXIES: tuple[tuple[str, tuple[float, float, float], tuple[float, float, float], str], ...] = (
    ("Proxy_CenterFloor", (0.0, 0.0, -1.0), (84.0, 84.0, 2.0), "box"),
    # Invisible gallery floor proxies cover the full chamfered slab (up to |X|=40.2) and Cantor step-backs (+/-38).
    ("Proxy_WestGallery", (-33.0, 0.0, 1.5), (18.0, 40.0, 3.0), "box"),
    ("Proxy_EastGallery", (33.0, 0.0, 1.5), (18.0, 40.0, 3.0), "box"),
    ("Proxy_WestRamp_N", (-18.0, 12.0, 1.5), (12.0, 12.0, 3.0), "wedge_west_up"),
    ("Proxy_WestRamp_S", (-18.0, -12.0, 1.5), (12.0, 12.0, 3.0), "wedge_west_up"),
    ("Proxy_EastRamp_N", (18.0, 12.0, 1.5), (12.0, 12.0, 3.0), "wedge_east_up"),
    ("Proxy_EastRamp_S", (18.0, -12.0, 1.5), (12.0, 12.0, 3.0), "wedge_east_up"),
    ("Proxy_WestGalleryEdge_N", (-29.5, 20.5, 5.25), (11.0, 1.0, 4.5), "box"),
    ("Proxy_WestGalleryEdge_S", (-29.5, -20.5, 5.25), (11.0, 1.0, 4.5), "box"),
    ("Proxy_EastGalleryEdge_N", (29.5, 20.5, 5.25), (11.0, 1.0, 4.5), "box"),
    ("Proxy_EastGalleryEdge_S", (29.5, -20.5, 5.25), (11.0, 1.0, 4.5), "box"),
    ("Proxy_ChoirStone_NW", (-8.5, 9.5, 1.1), (3.2, 3.2, 2.2), "box"),
    ("Proxy_ChoirStone_NE", (8.5, 9.5, 1.1), (3.2, 3.2, 2.2), "box"),
    ("Proxy_ChoirStone_SW", (-8.5, -9.5, 1.1), (3.2, 3.2, 2.2), "box"),
    ("Proxy_ChoirStone_SE", (8.5, -9.5, 1.1), (3.2, 3.2, 2.2), "box"),
) + tuple(
    (
        f"Proxy_WallRing_{i:02d}",
        (round(41.0 * math.cos(math.radians(i * 22.5)), 3), round(41.0 * math.sin(math.radians(i * 22.5)), 3), 12.0),
        (2.0, 18.0, 24.0),
        f"box_rot_{i * 22.5:.1f}",
    )
    for i in range(16)
) + tuple(
    (
        f"Proxy_PipeGroup_{i:02d}",
        (round(38.9 * math.cos(math.radians(i * 22.5)), 3), round(38.9 * math.sin(math.radians(i * 22.5)), 3), 10.0),
        (2.0, 8.0, 20.0),
        f"box_rot_{i * 22.5:.1f}",
    )
    for i in (1, 3, 6, 9, 14)
)


@dataclass(frozen=True)
class ModuleDef:
    module_id: str
    category: str
    size_studs: tuple[float, float, float]
    planned_tris: int
    note: str


@dataclass(frozen=True)
class Placement:
    instance_name: str
    module_id: str
    location: tuple[float, float, float]
    rotation_z_deg: float
    collection: str


MODULAR_CATALOG: tuple[ModuleDef, ...] = (
    ModuleDef("choir_center_floor", "Room", (84.0, 84.0, 2.0), 160, "Round matte #48454C sunken center floor disc with low-contrast flagstone rings."),
    ModuleDef("choir_gallery", "Room", (18.0, 40.0, 3.0), 220, "Raised #26222F basalt gallery (+3) with #48454C walking surface; East/West."),
    ModuleDef("choir_ramp", "Room", (12.0, 12.0, 3.0), 60, "Smooth 12-stud-wide rising wedge ramp (no vertical step)."),
    ModuleDef("choir_gallery_rail", "Room", (18.0, 0.5, 1.4), 110, "Thin matte-gold gallery rail, 1.4 studs visual."),
    ModuleDef("choir_stone", "Cover", (3.2, 3.2, 2.2), 120, "Squat choir stone, 2.2 studs, bevelled."),
    ModuleDef("choir_wall_segment", "Room", (17.0, 2.4, 24.0), 190, "Curved perimeter wall bay (straight facet) with recessed #3A2A5C niche."),
    ModuleDef("choir_pipe_group", "LoreProp", (8.0, 2.0, 20.0), 260, "Sealed organ-like stone pipe cluster (asymmetric heights), never functional."),
    ModuleDef("choir_south_gate", "Room", (14.0, 2.4, 16.0), 260, "South entry arch, clear 10x12 opening."),
    ModuleDef("choir_vault_rib", "RoofVisual", (40.0, 2.0, 4.0), 150, "Overhead rib (Z = 24..28), separate RoofVisual."),
)


def build_room_placements() -> list[Placement]:
    p: list[Placement] = [
        Placement("CenterFloor", "choir_center_floor", (0.0, 0.0, 0.0), 0.0, "VisualRoom"),
        Placement("WestGallery", "choir_gallery", (-33.0, 0.0, 0.0), 0.0, "VisualRoom"),
        Placement("EastGallery", "choir_gallery", (33.0, 0.0, 0.0), 180.0, "VisualRoom"),
        # _add_wedge rises toward +X: West ramps rotate 180 deg (-X up to |X|=24), East ramps keep 0 deg (+X up to |X|=24).
        Placement("WestRamp_N", "choir_ramp", (-18.0, 12.0, 0.0), 180.0, "VisualRoom"),
        Placement("WestRamp_S", "choir_ramp", (-18.0, -12.0, 0.0), 180.0, "VisualRoom"),
        Placement("EastRamp_N", "choir_ramp", (18.0, 12.0, 0.0), 0.0, "VisualRoom"),
        Placement("EastRamp_S", "choir_ramp", (18.0, -12.0, 0.0), 0.0, "VisualRoom"),
        Placement("SouthGate", "choir_south_gate", (0.0, -40.5, 0.0), 0.0, "VisualRoom"),
    ]
    for name, x, y in (("W_N", -29.5, 20.0), ("W_S", -29.5, -20.0), ("E_N", 29.5, 20.0), ("E_S", 29.5, -20.0)):
        p.append(Placement(f"GalleryRail_{name}", "choir_gallery_rail", (x, y, 3.0), 0.0, "VisualRoom"))
    for name, x, y in (("NW", -8.5, 9.5), ("NE", 8.5, 9.5), ("SW", -8.5, -9.5), ("SE", 8.5, -9.5)):
        p.append(Placement(f"ChoirStone_{name}", "choir_stone", (x, y, 0.0), 15.0, "VisualRoom"))
    # Perimeter: 16 wall bays on a 41-stud ring; skip south gate bay (angle 270 -> index 12).
    # Local +Y is outward backing, local -Y is inward niche/pipes -> rot_z = (a - 90) % 360.
    for i in range(16):
        if i == 12:
            continue
        a = i * 22.5
        x = round(41.0 * math.cos(math.radians(a)), 3)
        y = round(41.0 * math.sin(math.radians(a)), 3)
        p.append(Placement(f"WallBay_{i:02d}", "choir_wall_segment", (x, y, 0.0), (a - 90.0) % 360.0, "VisualRoom"))
    # Asymmetric sealed pipe groups on selected bays (inside the wall, facing inward).
    for i in (1, 3, 6, 9, 14):
        a = i * 22.5
        x = round(38.6 * math.cos(math.radians(a)), 3)
        y = round(38.6 * math.sin(math.radians(a)), 3)
        p.append(Placement(f"PipeGroup_{i:02d}", "choir_pipe_group", (x, y, 0.0), (a - 90.0) % 360.0, "LoreProps"))
    for i, (x, y) in enumerate(((0.0, 0.0), (-24.0, 0.0), (24.0, 0.0), (0.0, 24.0), (0.0, -24.0)), start=1):
        p.append(Placement(f"VaultRib_{i}", "choir_vault_rib", (x, y, 24.0), 90.0 if i % 2 else 0.0, "RoofVisual"))
    return p


def blender_to_roblox_pos(pos: Sequence[float]) -> list[float]:
    return [round(float(pos[0]), 4), round(float(pos[2]), 4), round(float(-pos[1]), 4)]


def layout_summary() -> dict[str, Any]:
    mod = {m.module_id: m for m in MODULAR_CATALOG}
    placements = build_room_placements()
    return {
        "assetId": ASSET_ID,
        "displayName": DISPLAY_NAME,
        "status": "PROPOSED_ROOM_LAYOUT",
        "units": "1 Blender unit = 1 Roblox stud (Z up; Roblox = (X, Z, -Y))",
        "roomBounds": ROOM_BOUNDS,
        "budget": BUDGET,
        "uniqueModularMeshCount": len(MODULAR_CATALOG),
        "placedInstanceCount": len(placements),
        "estimatedTotalTriangles": sum(mod[p.module_id].planned_tris for p in placements),
        "palette": PALETTE,
        "provisionalMarkers": PROVISIONAL_MARKERS,
        "collisionProxies": [
            {
                "name": n,
                "shape": s,
                "centerBlender": list(c),
                "sizeBlender": list(z),
                "centerRoblox": blender_to_roblox_pos(c),
                "sizeRoblox": [z[0], z[2], z[1]],
            }
            for n, c, z, s in COLLISION_PROXIES
        ],
        "modules": [
            {"moduleId": m.module_id, "category": m.category, "sizeStuds": list(m.size_studs), "plannedTriangles": m.planned_tris, "note": m.note}
            for m in MODULAR_CATALOG
        ],
        "placements": [
            {
                "instanceName": p.instance_name,
                "moduleId": p.module_id,
                "collection": p.collection,
                "locationBlender": list(p.location),
                "locationRoblox": blender_to_roblox_pos(p.location),
                "rotationZDeg": p.rotation_z_deg,
            }
            for p in placements
        ],
    }


# --------------------------- Blender-only builders ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _make_mat(name: str, hex_code: str, roughness: float = 0.85, metallic: float = 0.05) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba(hex_code)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def _add_box(bm: Any, center: Sequence[float], size: Sequence[float], rot: Sequence[float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
    m = Matrix.Translation(Vector(center)) @ Euler(rot, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    vset = set(ret["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


def _add_polygon_slab(bm: Any, pts_2d: Sequence[tuple[float, float]], z_bot: float, z_top: float, mat_idx: int = 0) -> None:
    """Create a convex extruded polygon slab with exact vertex-centroid outward normals."""
    bot = [bm.verts.new((px, py, z_bot)) for px, py in pts_2d]
    top = [bm.verts.new((px, py, z_top)) for px, py in pts_2d]
    n = len(pts_2d)
    all_v = bot + top
    centroid = Vector((
        sum(v.co.x for v in all_v) / len(all_v),
        sum(v.co.y for v in all_v) / len(all_v),
        sum(v.co.z for v in all_v) / len(all_v),
    ))
    face_defs = [tuple(reversed(bot)), tuple(top)]
    for i in range(n):
        j = (i + 1) % n
        face_defs.append((bot[i], bot[j], top[j], top[i]))
    for fv in face_defs:
        f = bm.faces.new(fv)
        f.material_index = mat_idx
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - centroid) < 0.0:
            f.normal_flip()


def _add_wedge(bm: Any, size: Sequence[float], mat_idx: int = 0) -> None:
    """Wedge rising toward +X: Z=0 at x=-sx/2 to Z=sz at x=+sx/2, centered in XY, bottom at Z=0."""
    hx, hy, sz = size[0] * 0.5, size[1] * 0.5, size[2]
    v0 = bm.verts.new((-hx, -hy, 0.0)); v1 = bm.verts.new((hx, -hy, 0.0))
    v2 = bm.verts.new((hx, hy, 0.0)); v3 = bm.verts.new((-hx, hy, 0.0))
    v4 = bm.verts.new((hx, -hy, sz)); v5 = bm.verts.new((hx, hy, sz))
    centroid = Vector((hx / 3.0, 0.0, sz / 3.0))
    for fv in ((v0, v3, v2, v1), (v1, v2, v5, v4), (v0, v4, v5, v3), (v0, v1, v4), (v3, v5, v2)):
        f = bm.faces.new(fv)
        f.material_index = mat_idx
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - centroid) < 0.0:
            f.normal_flip()


def _finalize(name: str, bm: Any, mats: Sequence[Any], recalc: bool = True) -> Any:
    if recalc:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = False
    for m in mats:
        mesh.materials.append(m)
    return mesh


def _build_meshes(mats: dict[str, Any]) -> dict[str, Any]:
    out: dict[str, Any] = {}
    bm = bmesh.new()
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=48, radius1=42.0, radius2=42.0, depth=2.0)
    for v in res["verts"]:
        v.co.z -= 1.0
    for r in (12.0, 24.0, 33.0):
        ring = bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=48, radius1=r + 0.14, radius2=r + 0.14, depth=0.03)
        for v in ring["verts"]:
            v.co.z += 0.016
    out["choir_center_floor"] = _finalize("choir_center_floor", bm, [mats["floor"], mats["crack"]])

    # Convex 7-sided chamfered gallery slab: straight inner edge at local x=+9.0 (world |X|=24.0),
    # outer curve stays strictly inside R <= 40.31 < 41.0 perimeter wall (Claude 8145525139).
    bm = bmesh.new()
    gal_pts = [(9.0, -20.0), (9.0, 20.0), (-2.0, 20.0), (-6.0, 10.0), (-7.2, 0.0), (-6.0, -10.0), (-2.0, -20.0)]
    cap_pts = [(8.7, -19.7), (8.7, 19.7), (-1.9, 19.7), (-5.8, 9.9), (-6.9, 0.0), (-5.8, -9.9), (-1.9, -19.7)]
    _add_polygon_slab(bm, gal_pts, 0.0, 3.0, mat_idx=0)
    _add_polygon_slab(bm, cap_pts, 3.0, 3.02, mat_idx=1)
    out["choir_gallery"] = _finalize("choir_gallery", bm, [mats["gallery"], mats["floor"]], recalc=False)

    bm = bmesh.new()
    _add_wedge(bm, (12, 12, 3.0), mat_idx=0)
    out["choir_ramp"] = _finalize("choir_ramp", bm, [mats["floor"]], recalc=False)

    bm = bmesh.new()
    _add_box(bm, (0, 0, 0.16), (11.0, 0.5, 0.32), mat_idx=1)
    _add_box(bm, (0, 0, 1.32), (11.0, 0.22, 0.16), mat_idx=0)
    _add_box(bm, (0, 0, 0.78), (11.0, 0.14, 0.12), mat_idx=0)
    for x in (-5.0, -2.5, 0.0, 2.5, 5.0):
        _add_box(bm, (x, 0, 0.7), (0.28, 0.28, 1.4), mat_idx=1)
    out["choir_gallery_rail"] = _finalize("choir_gallery_rail", bm, [mats["gold"], mats["wall"]])

    bm = bmesh.new()
    _add_box(bm, (0, 0, 0.35), (3.2, 3.2, 0.7), mat_idx=1)
    _add_box(bm, (0, 0, 1.4), (2.6, 2.6, 1.4), mat_idx=0)
    _add_box(bm, (0, 0, 2.1), (3.0, 3.0, 0.2), mat_idx=0)
    out["choir_stone"] = _finalize("choir_stone", bm, [mats["pipe"], mats["wall"]])

    bm = bmesh.new()
    _add_box(bm, (0, 0.6, 12), (17, 1.2, 24), mat_idx=0)
    _add_box(bm, (0, -0.1, 7.5), (6.0, 0.4, 13), mat_idx=1)
    _add_box(bm, (-7.8, -0.3, 12), (1.4, 1.4, 24), mat_idx=2)
    _add_box(bm, (7.8, -0.3, 12), (1.4, 1.4, 24), mat_idx=2)
    _add_box(bm, (0, -0.2, 23.2), (17, 1.6, 1.6), mat_idx=2)
    out["choir_wall_segment"] = _finalize("choir_wall_segment", bm, [mats["wall"], mats["niche"], mats["edge"]])

    bm = bmesh.new()
    for i, (x, h) in enumerate(((-3.0, 14.0), (-1.5, 19.0), (0.0, 12.0), (1.5, 20.0), (3.0, 16.0))):
        _add_box(bm, (x, 0, h * 0.5), (1.2, 1.2, h), mat_idx=0)
        _add_box(bm, (x, 0, h + 0.15), (1.4, 1.4, 0.3), mat_idx=1)
    _add_box(bm, (0, 0.5, 1.0), (8.0, 1.6, 2.0), mat_idx=1)
    out["choir_pipe_group"] = _finalize("choir_pipe_group", bm, [mats["pipe"], mats["wall"]])

    bm = bmesh.new()
    _add_box(bm, (-6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)
    _add_box(bm, (6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 14.0), (14.16, 2.52, 4.0), mat_idx=1)
    out["choir_south_gate"] = _finalize("choir_south_gate", bm, [mats["wall"], mats["edge"]])

    bm = bmesh.new()
    _add_box(bm, (-9.5, 0, 1.8), (21, 1.8, 1.4), (0, -0.14, 0), mat_idx=0)
    _add_box(bm, (9.5, 0, 1.8), (21, 1.8, 1.4), (0, 0.14, 0), mat_idx=0)
    _add_box(bm, (0, 0, 2.4), (3.0, 2.4, 1.6), mat_idx=1)
    out["choir_vault_rib"] = _finalize("choir_vault_rib", bm, [mats["wall"], mats["edge"]])
    return out


def _gltf(path: Path, objs: Sequence[Any]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    kw: dict[str, Any] = {"filepath": str(path), "export_format": "GLB", "use_selection": True, "export_yup": True, "export_apply": True}
    if "export_materials" in bpy.ops.export_scene.gltf.get_rna_type().properties:
        kw["export_materials"] = "EXPORT"
    bpy.ops.export_scene.gltf(**kw)


def generate(out_dir: Path, seed: int = 2026, render: bool = False) -> dict[str, Any]:
    if not HAS_BLENDER:
        raise RuntimeError("Run inside Blender: blender --background --python hollow_choir_kit.py -- ...")
    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    mats = {
        "floor": _make_mat("ChoirFloor", PALETTE["center_floor"], 0.92, 0.02),
        "crack": _make_mat("ChoirFloorRing", "#37343C", 0.95, 0.02),
        "gallery": _make_mat("ChoirGallery", PALETTE["gallery_basalt"], 0.9, 0.03),
        "wall": _make_mat("ChoirWall", PALETTE["wall_basalt"], 0.88, 0.04),
        "niche": _make_mat("ChoirNiche", PALETTE["wall_recess"], 0.86, 0.04),
        "pipe": _make_mat("ChoirPipe", PALETTE["pipe_rock"], 0.84, 0.05),
        "gold": _make_mat("ChoirRailGold", PALETTE["rail_gold"], 0.46, 0.72),
        "edge": _make_mat("ChoirEdge", PALETTE["arch_edge"], 0.82, 0.06),
    }
    cols = {}
    for n in ("VisualRoom", "RoofVisual", "LoreProps", "CollisionProxies"):
        c = bpy.data.collections.new(n)
        scene.collection.children.link(c)
        cols[n] = c
    meshes = _build_meshes(mats)
    objs: list[Any] = []
    tris = 0
    for p in build_room_placements():
        mesh = meshes[p.module_id]
        o = bpy.data.objects.new(p.instance_name, mesh)
        o.location = Vector(p.location)
        o.rotation_euler = (0.0, 0.0, math.radians(p.rotation_z_deg))
        cols[p.collection].objects.link(o)
        objs.append(o)
        mesh.calc_loop_triangles()
        tris += len(mesh.loop_triangles)
    cols["CollisionProxies"].hide_render = True
    for n, c, s, shape in COLLISION_PROXIES:
        bm = bmesh.new()
        if shape.startswith("wedge"):
            _add_wedge(bm, s)
            for v in bm.verts:
                v.co.z -= s[2] * 0.5
        else:
            _add_box(bm, (0, 0, 0), s)
        po = bpy.data.objects.new(n, _finalize(n, bm, [], recalc=False))
        po.location = Vector(c)
        if shape == "wedge_west_up":
            po.rotation_euler = (0, 0, math.pi)
        elif shape.startswith("box_rot_"):
            po.rotation_euler = (0, 0, math.radians(float(shape[8:])))
        po.hide_render = True
        po.hide_viewport = True
        cols["CollisionProxies"].objects.link(po)
    if tris > BUDGET["maxEnvironmentTriangles"]:
        raise ValueError(f"Hollow Choir triangle budget exceeded: {tris}")
    ex = out_dir / "exports"
    (ex / "kit").mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(ex / f"{ASSET_ID}.blend"))
    roof = list(cols["RoofVisual"].objects)
    room = [o for o in objs if o not in roof]
    _gltf(ex / f"{ASSET_ID}.glb", room)
    _gltf(ex / f"{ASSET_ID}_roof.glb", roof)
    manifest = layout_summary()
    manifest["status"] = "PROPOSED_GENERATED_ROOM"
    manifest["measuredTotalTriangles"] = tris
    (out_dir / "PROPOSED_ROOM_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    ap = argparse.ArgumentParser(description="Generate Floor 4 Hollow Choir kit")
    ap.add_argument("--out-dir", type=Path, default=Path(__file__).resolve().parent / ASSET_ID)
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--render", action="store_true")
    ap.add_argument("--print-layout-json", action="store_true")
    return ap.parse_args(argv)


def main() -> None:
    a = parse_args(sys.argv[1:])
    if a.print_layout_json:
        print(json.dumps(layout_summary(), indent=2))
        return
    m = generate(a.out_dir, a.seed, a.render)
    print(f"Generated {m['assetId']}: {m['measuredTotalTriangles']} tris -> {a.out_dir}")


if __name__ == "__main__":
    main()
