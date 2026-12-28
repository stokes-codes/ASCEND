"""Blender 4.x/5.x modular gothic kit & room assembly for Floor 5 - Sentinel Well (ART-04 / Wave 3C).

Aligned with PR #94 FLOORS_2_5_ENVIRONMENT.md (Floor 5), Claude/Astra lessons:
- 90 x 90 stud square well, one clean #48454C floor plate with a low-contrast circular focal disc (r = 18).
- Four thick pillars at (+/-22, +/-22), 6x6: rush lanes stay >= 18 studs (pillar-to-wall 20, pillar-to-pillar 38).
- Dry, walkable perimeter channel (visual groove only, flush floor, zero depth, zero fall hazard).
- High charcoal walls with monumental recessed arches and a thin matte gold well-rim; quiet, spare.
- NO checkpoint shrine / monument / merchant. Temporary encounter room only (not a canon boss arena).
- 28-stud ceiling; RoofVisual (Z = 28..32) exported separately. CollisionProxies hidden in renders.
- Raw glTF Roblox = (X, Z, -Y), zero room yaw; South entry at Blender -Y -> Roblox +Z.
- Decorative floor motifs are low-contrast and NOT glyph-like (Phase-2 glyphs are runtime VFX, not baked).

    blender --background --factory-startup --python-exit-code 1 --python assets/blender/gemini/sentinel_well_kit.py -- \
        --out-dir /tmp/ascend-test/sentinel_well_v1 --seed 2026
Offline: python3 assets/blender/gemini/sentinel_well_kit.py --print-layout-json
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

ASSET_ID = "sentinel_well_v1"
DISPLAY_NAME = "Floor 5 - Sentinel Well Modular Gothic Kit v1 (ART-04 Provisional)"

ROOM_BOUNDS = {
    "width": 90.0,
    "length": 90.0,
    "pillarSize": 6.0,
    "pillarCenterOffset": 22.0,
    "minRushLane": 18.0,
    "focalDiscRadius": 18.0,
    "clearHeight": 28.0,
    "perimeterChannelWidth": 3.0,
    "southGateClearWidth": 10.0,
    "southGateClearHeight": 12.0,
    "fallHazards": False,
    "checkpointShrine": False,
}
BUDGET = {"maxEnvironmentTriangles": 20000, "maxModularMeshParts": 12}

PALETTE = {
    "floor": "#48454C",
    "floor_inlay": "#3F3C44",
    "wall": "#2A2833",
    "arch": "#3B3944",
    "pillar": "#8C8496",
    "rim_gold": "#C4963E",
}

PROVISIONAL_MARKERS = {
    "playerSouthEntranceBlender": [0.0, -40.0, 0.0],
    "bossFocalCenterBlender": [0.0, 8.0, 0.0],
}

PILLARS = (("NW", -22.0, 22.0), ("NE", 22.0, 22.0), ("SW", -22.0, -22.0), ("SE", 22.0, -22.0))

COLLISION_PROXIES: tuple[tuple[str, tuple[float, float, float], tuple[float, float, float]], ...] = (
    ("Proxy_Floor", (0.0, 0.0, -1.0), (90.0, 90.0, 2.0)),
    # Perimeter walls aligned flush with visible bay/gate inner faces at +/-44.0 (88 x 88 interior; 19-stud rush lanes).
    ("Proxy_NorthWall", (0.0, 45.0, 14.0), (92.0, 2.0, 28.0)),   # inner Y = +44.0
    ("Proxy_SouthWall", (0.0, -45.0, 14.0), (92.0, 2.0, 28.0)),  # inner Y = -44.0
    ("Proxy_WestWall", (-45.0, 0.0, 14.0), (2.0, 92.0, 28.0)),   # inner X = -44.0
    ("Proxy_EastWall", (45.0, 0.0, 14.0), (2.0, 92.0, 28.0)),    # inner X = +44.0
    # Corner pier proxies reaching inward to +/-41.0 (Claude 8144736303).
    ("Proxy_Corner_NW", (-44.0, 44.0, 14.0), (6.0, 6.0, 28.0)),
    ("Proxy_Corner_NE", (44.0, 44.0, 14.0), (6.0, 6.0, 28.0)),
    ("Proxy_Corner_SW", (-44.0, -44.0, 14.0), (6.0, 6.0, 28.0)),
    ("Proxy_Corner_SE", (44.0, -44.0, 14.0), (6.0, 6.0, 28.0)),
) + tuple((f"Proxy_Pillar_{n}", (x, y, 12.0), (6.0, 6.0, 24.0)) for n, x, y in PILLARS)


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
    ModuleDef("well_floor", "Room", (90.0, 90.0, 2.0), 200, "One clean matte #48454C plate, circular focal disc ring, flush dry perimeter channel groove inlay."),
    ModuleDef("well_pillar", "Cover", (6.0, 6.0, 24.0), 260, "Thick #8C8496 gothic pillar with bevelled base/cap, reads as cover without hiding the boss."),
    ModuleDef("well_wall_bay", "Room", (30.0, 2.4, 28.0), 330, "High charcoal wall bay with a monumental recessed pointed arch and thin gold well-rim."),
    ModuleDef("well_wall_corner", "Room", (6.0, 6.0, 28.0), 80, "Corner pier closing the square."),
    ModuleDef("well_south_gate", "Room", (30.0, 2.4, 28.0), 320, "Full-bay south entry wall closing X in [-15, 15] around clear 10x12 opening."),
    ModuleDef("well_vault_rib", "RoofVisual", (90.0, 2.0, 4.0), 120, "Plain cross rib at Z = 28..32, separate RoofVisual."),
)


def build_room_placements() -> list[Placement]:
    p: list[Placement] = [
        Placement("WellFloor", "well_floor", (0.0, 0.0, 0.0), 0.0, "VisualRoom"),
        Placement("SouthGate", "well_south_gate", (0.0, -44.8, 0.0), 0.0, "VisualRoom"),
    ]
    for n, x, y in PILLARS:
        p.append(Placement(f"Pillar_{n}", "well_pillar", (x, y, 0.0), 0.0, "VisualRoom"))
    # North wall: 3 bays (local +Y outward -> 0 deg faces arch/rim -Y inward).
    # South wall: 2 bays flanking the gate (180 deg faces arch/rim +Y inward).
    # West wall: 3 bays (90 deg maps local +Y -> -X outward, faces +X inward).
    # East wall: 3 bays (270 deg maps local +Y -> +X outward, faces -X inward).
    for i, x in enumerate((-30.0, 0.0, 30.0), start=1):
        p.append(Placement(f"NorthBay_{i}", "well_wall_bay", (x, 44.8, 0.0), 0.0, "VisualRoom"))
        p.append(Placement(f"WestBay_{i}", "well_wall_bay", (-44.8, x, 0.0), 90.0, "VisualRoom"))
        p.append(Placement(f"EastBay_{i}", "well_wall_bay", (44.8, x, 0.0), 270.0, "VisualRoom"))
    for i, x in enumerate((-30.0, 30.0), start=1):
        p.append(Placement(f"SouthBay_{i}", "well_wall_bay", (x, -44.8, 0.0), 180.0, "VisualRoom"))
    for n, x, y in (("NW", -44.0, 44.0), ("NE", 44.0, 44.0), ("SW", -44.0, -44.0), ("SE", 44.0, -44.0)):
        p.append(Placement(f"Corner_{n}", "well_wall_corner", (x, y, 0.0), 0.0, "VisualRoom"))
    p.append(Placement("VaultRib_1", "well_vault_rib", (0.0, 0.0, 28.0), 0.0, "RoofVisual"))
    p.append(Placement("VaultRib_2", "well_vault_rib", (0.0, 0.0, 28.0), 90.0, "RoofVisual"))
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
            {"name": n, "shape": "box", "centerBlender": list(c), "sizeBlender": list(s),
             "centerRoblox": blender_to_roblox_pos(c), "sizeRoblox": [s[0], s[2], s[1]]}
            for n, c, s in COLLISION_PROXIES
        ],
        "modules": [
            {"moduleId": m.module_id, "category": m.category, "sizeStuds": list(m.size_studs),
             "plannedTriangles": m.planned_tris, "note": m.note}
            for m in MODULAR_CATALOG
        ],
        "placements": [
            {"instanceName": p.instance_name, "moduleId": p.module_id, "collection": p.collection,
             "locationBlender": list(p.location), "locationRoblox": blender_to_roblox_pos(p.location),
             "rotationZDeg": p.rotation_z_deg}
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


def _enforce_outward_normals(faces: Sequence[Any], center: Sequence[float]) -> None:
    c = Vector(center)
    for f in faces:
        f.normal_update()
        out = f.calc_center_median() - c
        if out.length > 1e-8 and f.normal.dot(out) < 0.0:
            f.normal_flip()


def _add_box(bm: Any, center: Sequence[float], size: Sequence[float], rot: Sequence[float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
    m = Matrix.Translation(Vector(center)) @ Euler(rot, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    vset = set(ret["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    for f in faces:
        f.material_index = mat_idx
    _enforce_outward_normals(faces, center)


def _finalize(name: str, bm: Any, mats: Sequence[Any]) -> Any:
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
    _add_box(bm, (0, 0, -1.0), (90, 90, 2.0), mat_idx=0)
    ring = bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=48, radius1=18.1, radius2=18.1, depth=0.03)
    for v in ring["verts"]:
        v.co.z += 0.016
    # Flush dry perimeter channel: thin low-contrast inlay strip frames (no depth).
    for x, y, sx, sy in ((0, 41.5, 84, 0.3), (0, -41.5, 84, 0.3), (41.5, 0, 0.3, 84), (-41.5, 0, 0.3, 84)):
        _add_box(bm, (x, y, 0.01), (sx, sy, 0.02), mat_idx=1)
    out["well_floor"] = _finalize("well_floor", bm, [mats["floor"], mats["inlay"]])

    bm = bmesh.new()
    _add_box(bm, (0, 0, 0.6), (6.0, 6.0, 1.2), mat_idx=1)
    _add_box(bm, (0, 0, 12.0), (4.8, 4.8, 21.6), mat_idx=0)
    _add_box(bm, (0, 0, 23.4), (6.0, 6.0, 1.2), mat_idx=1)
    for sx, sy in ((2.5, 0), (-2.5, 0), (0, 2.5), (0, -2.5)):
        _add_box(bm, (sx, sy, 12.0), (0.5 if sx else 3.2, 0.5 if sy else 3.2, 20.0), mat_idx=1)
    out["well_pillar"] = _finalize("well_pillar", bm, [mats["pillar"], mats["wall"]])

    bm = bmesh.new()
    _add_box(bm, (0, 0.6, 14), (30, 1.2, 28), mat_idx=0)
    _add_box(bm, (0, -0.1, 9.5), (9.0, 0.5, 19), mat_idx=1)
    # Joined pointed gothic arch bars crossing at apex + proud central keystone (zero floating gap).
    _add_box(bm, (-2.25, -0.24, 20.3), (6.0, 0.50, 1.2), (0, -0.52, 0), mat_idx=1)
    _add_box(bm, (2.25, -0.28, 20.3), (6.0, 0.50, 1.2), (0, 0.52, 0), mat_idx=1)
    _add_box(bm, (0.0, -0.32, 21.7), (1.4, 0.64, 1.4), mat_idx=1)
    _add_box(bm, (0, -0.2, 27.2), (30, 1.6, 1.6), mat_idx=1)
    _add_box(bm, (0, -0.3, 1.2), (30, 0.6, 0.24), mat_idx=2)  # thin matte gold well-rim
    out["well_wall_bay"] = _finalize("well_wall_bay", bm, [mats["wall"], mats["arch"], mats["gold"]])

    bm = bmesh.new()
    _add_box(bm, (0, 0, 14), (6, 6, 28), mat_idx=0)
    _add_box(bm, (0, 0, 27.2), (6.6, 6.6, 1.6), mat_idx=1)
    out["well_wall_corner"] = _finalize("well_wall_corner", bm, [mats["wall"], mats["arch"]])

    bm = bmesh.new()
    # Full 30-stud bay wall closing X in [-15, -7] and [+7, +15]; staggered depths eliminate Z-fighting.
    _add_box(bm, (-11.0, -0.6, 14.0), (8.0, 1.20, 28.0), mat_idx=0)
    _add_box(bm, (11.0, -0.6, 14.0), (8.0, 1.20, 28.0), mat_idx=0)
    _add_box(bm, (0.0, -0.6, 22.0), (14.2, 1.12, 12.0), mat_idx=0)
    # Gate jambs & proud lintel (clear 10x12 opening; inner face Y_world = -44.2).
    _add_box(bm, (-6.0, -0.3, 7.96), (2.0, 1.80, 15.92), mat_idx=0)
    _add_box(bm, (6.0, -0.3, 7.96), (2.0, 1.80, 15.92), mat_idx=0)
    _add_box(bm, (0.0, -0.3, 14.0), (14.16, 1.92, 4.0), mat_idx=1)
    # Continuous top cornice aligned with SouthBay_1/2 (proud depth 1.68).
    _add_box(bm, (0.0, 0.2, 27.2), (30.16, 1.68, 1.6), mat_idx=1)
    out["well_south_gate"] = _finalize("well_south_gate", bm, [mats["wall"], mats["arch"]])

    bm = bmesh.new()
    _add_box(bm, (0, 0, 2.0), (90, 2.0, 4.0), mat_idx=0)
    out["well_vault_rib"] = _finalize("well_vault_rib", bm, [mats["wall"]])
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


def generate(out_dir: Path, seed: int = 2026) -> dict[str, Any]:
    if not HAS_BLENDER:
        raise RuntimeError("Run inside Blender: blender --background --python sentinel_well_kit.py -- ...")
    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    mats = {
        "floor": _make_mat("WellFloor", PALETTE["floor"], 0.92, 0.02),
        "inlay": _make_mat("WellInlay", PALETTE["floor_inlay"], 0.95, 0.02),
        "wall": _make_mat("WellWall", PALETTE["wall"], 0.88, 0.04),
        "arch": _make_mat("WellArch", PALETTE["arch"], 0.84, 0.05),
        "pillar": _make_mat("WellPillar", PALETTE["pillar"], 0.84, 0.05),
        "gold": _make_mat("WellRimGold", PALETTE["rim_gold"], 0.46, 0.72),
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
    for n, c, s in COLLISION_PROXIES:
        bm = bmesh.new()
        _add_box(bm, (0, 0, 0), s)
        po = bpy.data.objects.new(n, _finalize(n, bm, []))
        po.location = Vector(c)
        po.hide_render = True
        po.hide_viewport = True
        cols["CollisionProxies"].objects.link(po)
    if tris > BUDGET["maxEnvironmentTriangles"]:
        raise ValueError(f"Sentinel Well triangle budget exceeded: {tris}")
    ex = out_dir / "exports"
    ex.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(ex / f"{ASSET_ID}.blend"))
    roof = list(cols["RoofVisual"].objects)
    _gltf(ex / f"{ASSET_ID}.glb", [o for o in objs if o not in roof])
    _gltf(ex / f"{ASSET_ID}_roof.glb", roof)
    manifest = layout_summary()
    manifest["status"] = "PROPOSED_GENERATED_ROOM"
    manifest["measuredTotalTriangles"] = tris
    (out_dir / "PROPOSED_ROOM_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    ap = argparse.ArgumentParser(description="Generate Floor 5 Sentinel Well kit")
    ap.add_argument("--out-dir", type=Path, default=Path(__file__).resolve().parent / ASSET_ID)
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--print-layout-json", action="store_true")
    return ap.parse_args(argv)


def main() -> None:
    a = parse_args(sys.argv[1:])
    if a.print_layout_json:
        print(json.dumps(layout_summary(), indent=2))
        return
    m = generate(a.out_dir, a.seed)
    print(f"Generated {m['assetId']}: {m['measuredTotalTriangles']} tris -> {a.out_dir}")


if __name__ == "__main__":
    main()
