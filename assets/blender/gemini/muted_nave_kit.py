"""Deterministic Blender 4.x Python (bpy + bmesh) modular gothic kit & room assembly
for Floor 2 — Muted Nave (ART-03 / P1 Room #1).

Aligned with:
- docs/MILESTONE_1_FLOOR_VARIATIONS.md (Floor 2 Muted Nave: 96 x 52 studs, broken pews,
  east collapsed column, 2-stud north dais, no pits, no damaging hazards)
- PR #94 FLOORS_2_5_ENVIRONMENT.md (52x96 bounds, >= 16-stud center aisle, <= 2.5-stud cover,
  >= 24-stud overhead clearance, <= 18,000 tris, <= 12 modular MeshParts, matte #48454C floor)
- PR #92 ENVIRONMENTAL_CLUES_AND_PROPS.md (empty dais lectern, split song-board, cracked choir
  stones, thin dull-gold aisle inlay, zero major boss references)
- PR #101 Original Astra C24 Muted Nave room assumptions (52 wide x 96 long, clear center + east cover)

Usage (Blender 4.x headless):
    blender --background --python assets/blender/gemini/muted_nave_kit.py -- \\
        --out-dir assets/blender/gemini/muted_nave_v1 \\
        --seed 2026 --render --export-fbx

Plain Python 3 inspection (no Blender required):
    python3 assets/blender/gemini/muted_nave_kit.py --print-layout-json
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
    bpy = None  # type: ignore
    bmesh = None  # type: ignore
    Euler = None  # type: ignore
    Matrix = None  # type: ignore
    Vector = None  # type: ignore
    HAS_BLENDER = False

ASSET_ID = "muted_nave_v1"
DISPLAY_NAME = "Floor 2 — Muted Nave Modular Gothic Kit v1 (ART-03 Proposed)"

# Approved provisional room dimensions (1 Blender unit = 1 Roblox stud, Z up).
# Room orientation aligned with Astra C24 (#101) under raw glTF transform Roblox = (X, Z, -Y):
# - North dais sits at Blender +Y = +38 -> Roblox Z = -38 (North = -Z in Roblox)
# - South entrance sits at Blender -Y = -36 (gate at -46.8) -> Roblox Z = +36 / +46.8 (South = +Z)
# - East collapsed column sits at Blender (+16, +13, 0) -> Roblox (+16, 0, -13)
# Zero 180-degree room yaw required; room coordinates reconcile independently of enemy yaw.
ROOM_BOUNDS = {
    "width": 52.0,
    "length": 96.0,
    "clearHeight": 24.0,
    "vaultPeakHeight": 28.0,
    "centerAisleClearWidth": 20.0,  # Exceeds >= 16-stud minimum (X in [-10, +10])
    "maxLowCoverHeight": 2.5,
    "daisRise": 2.0,
    "southGateClearWidth": 10.0,
    "southGateClearHeight": 12.0,
}

BUDGET = {
    "maxEnvironmentTriangles": 18000,
    "maxModularMeshParts": 12,
    "maxUnshadowedLights": 3,
    "maxRoomEmitters": 2,
}

# Matte palette matching PR #94 FLOORS_2_5_ENVIRONMENT.md (#48454C combat floor preserves 5.84:1 tell contrast).
PALETTE = {
    "floor_slate": "#48454C",
    "floor_crack": "#37343C",
    "wall_basalt": "#2A2833",
    "arch_edge": "#777080",
    "pew_violet": "#3A2A5C",
    "column_stone": "#645D6E",
    "aisle_gold": "#C4963E",
    "lectern_stone": "#524B5E",
}

# Provisional spawn/entrance markers reconciled with Astra C24 PR #101 (tests/c24/Nave.luau)
# under Roblox = (X, Z, -Y): Entry (0,0,36), A1 (-6,0,14), A2 (6,0,14), B1 (-8,2,-35), B2 (6,2,-35).
PROVISIONAL_MARKERS = {
    "playerSouthEntranceBlender": [0.0, -36.0, 0.0],
    "northExitBlender": [0.0, 43.0, 2.0],
    "waveAStalkerSpawnsBlender": [[-6.0, -14.0, 0.0], [6.0, -14.0, 0.0]],
    "waveBStalkerSpawnBlender": [-8.0, 35.0, 2.0],
    "waveBAshCantorDaisSpawnBlender": [6.0, 35.0, 2.0],
}

# Authoritative server-owned collision proxy volumes aligned with #101 solids + perimeter walls.
# Tuple format: (name, centerBlender, sizeBlender, shape) where shape is "box" or "wedge_north_up".
COLLISION_PROXIES: tuple[tuple[str, tuple[float, float, float], tuple[float, float, float], str], ...] = (
    ("Proxy_Floor", (0.0, 0.0, -1.0), (52.0, 96.0, 2.0), "box"),
    ("Proxy_WestPew", (-16.0, 0.0, 1.0), (12.0, 4.0, 2.0), "box"),
    ("Proxy_WestPew_2", (-16.0, -18.0, 1.0), (12.0, 4.0, 2.0), "box"),
    ("Proxy_WestPew_3", (-16.0, 13.0, 1.0), (12.0, 4.0, 2.0), "box"),
    ("Proxy_EastPew", (16.0, 0.0, 1.0), (12.0, 4.0, 2.0), "box"),
    ("Proxy_EastPew_2", (16.0, -18.0, 1.0), (12.0, 4.0, 2.0), "box"),
    ("Proxy_EastCollapsedColumn", (16.0, 13.0, 2.0), (8.0, 10.0, 4.0), "box"),
    ("Proxy_DaisLectern", (0.0, 31.0, 3.05), (2.0, 1.8, 2.1), "box"),
    ("Proxy_DaisRamp", (0.0, 24.0, 1.0), (24.0, 8.0, 2.0), "wedge_north_up"),
    ("Proxy_NorthDais", (0.0, 38.0, 1.0), (52.0, 20.0, 2.0), "box"),
    # Inner wall faces aligned flush (or <= 0.3 stud inside) visible piers/pilasters/gate (Claude 8144736303).
    ("Proxy_WestWall", (-24.2, 0.0, 12.0), (2.0, 96.0, 24.0), "box"),   # inner X = -23.2
    ("Proxy_EastWall", (24.2, 0.0, 12.0), (2.0, 96.0, 24.0), "box"),    # inner X = +23.2
    ("Proxy_NorthWall", (0.0, 46.9, 12.0), (50.4, 2.0, 24.0), "box"),   # inner Y = +45.9
    ("Proxy_SouthWall", (0.0, -46.6, 12.0), (50.4, 2.0, 24.0), "box"),  # inner Y = -45.6
)


@dataclass(frozen=True)
class ModuleDef:
    module_id: str
    category: str  # "Room" | "Cover" | "RoofVisual" | "LoreProp"
    size_studs: tuple[float, float, float]
    collidable_proxy: bool
    planned_tris: int
    note: str


@dataclass(frozen=True)
class Placement:
    instance_name: str
    module_id: str
    location: tuple[float, float, float]
    rotation_z_deg: float
    collection: str  # "VisualRoom" | "RoofVisual" | "LoreProps"


MODULAR_CATALOG: tuple[ModuleDef, ...] = (
    ModuleDef(
        module_id="nave_floor_slab",
        category="Room",
        size_studs=(52.0, 96.0, 2.0),
        collidable_proxy=True,
        planned_tris=180,
        note="Matte #48454C Slate floor with low-contrast flagstone reliefs & continuous worn #C4963E aisle border; solid, zero pits.",
    ),
    ModuleDef(
        module_id="nave_arch_bay",
        category="Room",
        size_studs=(2.4, 12.0, 24.0),
        collidable_proxy=True,
        planned_tris=240,
        note="Tall narrow pointed gothic wall bay with cracked choir-stone backing; repeated 8x per long wall.",
    ),
    ModuleDef(
        module_id="nave_buttress_column",
        category="Room",
        size_studs=(2.4, 2.4, 24.0),
        collidable_proxy=True,
        planned_tris=120,
        note="Ribbed perimeter stone pier separating nave arch bays.",
    ),
    ModuleDef(
        module_id="nave_vault_rib",
        category="RoofVisual",
        size_studs=(52.0, 2.0, 4.0),
        collidable_proxy=False,
        planned_tris=180,
        note="Overhead gothic rib vault (Z = 24..28) in separate RoofVisual group for PR #85-style camera fade.",
    ),
    ModuleDef(
        module_id="nave_broken_pew",
        category="Cover",
        size_studs=(12.0, 4.0, 2.0),
        collidable_proxy=True,
        planned_tris=160,
        note="Waist-high broken stone pew (2.0 studs <= 2.5 max) matching #101 12x4x2 pew footprint; keeps 20-stud center aisle clear.",
    ),
    ModuleDef(
        module_id="nave_collapsed_column",
        category="Cover",
        size_studs=(8.0, 10.0, 2.4),
        collidable_proxy=True,
        planned_tris=220,
        note="East-aisle fallen column cluster (2.4 studs <= 2.5 visual height cap) aligned with #101 (16, 0, -13) 8x10 cover footprint.",
    ),
    ModuleDef(
        module_id="nave_dais_platform",
        category="Room",
        size_studs=(52.0, 28.0, 2.0),
        collidable_proxy=True,
        planned_tris=200,
        note="North Cantor dais (52x20x2 at Z=-38 Roblox) + walkable 24x8 south ramp at Z=-24 climbing toward -Z; no cliff, no fall damage.",
    ),
    ModuleDef(
        module_id="nave_south_gate",
        category="Room",
        size_studs=(52.0, 2.52, 24.0),
        collidable_proxy=True,
        planned_tris=260,
        note="South entrance arch frame with 10x12 stud clear opening facing north down the central aisle.",
    ),
    ModuleDef(
        module_id="nave_empty_lectern",
        category="LoreProp",
        size_studs=(2.2, 1.8, 2.3),
        collidable_proxy=False,
        planned_tris=140,
        note="PR #92 storytelling prop: empty stone choir lectern + fallen split song-board beside dais steps.",
    ),
    ModuleDef(
        module_id="nave_north_wall",
        category="Room",
        size_studs=(52.0, 2.4, 24.0),
        collidable_proxy=True,
        planned_tris=320,
        note="Closed gothic north choir apse wall behind the dais with three tall recessed blind lancet arches.",
    ),
)


def build_room_placements() -> list[Placement]:
    """Build deterministic placements for the 52 x 96 Muted Nave room aligned with #101."""
    placements: list[Placement] = [
        Placement("NaveFloor", "nave_floor_slab", (0.0, 0.0, 0.0), 0.0, "VisualRoom"),
        Placement("NorthDais", "nave_dais_platform", (0.0, 38.0, 0.0), 0.0, "VisualRoom"),
        Placement("NorthApseWall", "nave_north_wall", (0.0, 47.0, 0.0), 0.0, "VisualRoom"),
        Placement("SouthGate", "nave_south_gate", (0.0, -46.8, 0.0), 0.0, "VisualRoom"),
        Placement("EastCollapsedColumn", "nave_collapsed_column", (16.0, 13.0, 0.0), 0.0, "VisualRoom"),
        Placement("DaisLectern", "nave_empty_lectern", (0.0, 31.0, 2.0), 180.0, "LoreProps"),
    ]

    # 8 pointed arch bays along West (X = -24.8) and East (X = +24.8) walls spanning Y = -48..+48.
    for idx in range(8):
        y_center = -42.0 + idx * 12.0
        placements.append(Placement(f"WestArchBay_{idx + 1}", "nave_arch_bay", (-24.8, y_center, 0.0), 0.0, "VisualRoom"))
        placements.append(Placement(f"EastArchBay_{idx + 1}", "nave_arch_bay", (24.8, y_center, 0.0), 180.0, "VisualRoom"))

    # 9 buttress piers separating the bays along both long walls + 7 overhead vault ribs (Z = 24).
    for idx in range(9):
        y_pier = -48.0 + idx * 12.0
        placements.append(Placement(f"WestPier_{idx + 1}", "nave_buttress_column", (-24.4, y_pier, 0.0), 0.0, "VisualRoom"))
        placements.append(Placement(f"EastPier_{idx + 1}", "nave_buttress_column", (24.4, y_pier, 0.0), 0.0, "VisualRoom"))
        if 1 <= idx <= 7:
            placements.append(Placement(f"VaultRib_{idx}", "nave_vault_rib", (0.0, y_pier, 24.0), 0.0, "RoofVisual"))

    # Primary cover pews at X = +/-16, Y = 0 (exact #101 coordinates; inner edge |X| = 10 -> 20-stud clear aisle).
    # Secondary flanking pews at Y = -18 (both sides) and West Y = +13 (East Y = +13 holds EastCollapsedColumn).
    west_pew_ys = (0.0, -18.0, 13.0)
    east_pew_ys = (0.0, -18.0)
    for i, y in enumerate(west_pew_ys, start=1):
        placements.append(Placement(f"WestPew_{i}", "nave_broken_pew", (-16.0, y, 0.0), 0.0, "VisualRoom"))
    for i, y in enumerate(east_pew_ys, start=1):
        placements.append(Placement(f"EastPew_{i}", "nave_broken_pew", (16.0, y, 0.0), 180.0, "VisualRoom"))

    return placements


def blender_to_roblox_pos(pos: Sequence[float]) -> list[float]:
    return [round(float(pos[0]), 4), round(float(pos[2]), 4), round(float(-pos[1]), 4)]


def layout_summary() -> dict[str, Any]:
    """Return deterministic planned room layout & budget summary (runs without Blender)."""
    mod_by_id = {m.module_id: m for m in MODULAR_CATALOG}
    placements = build_room_placements()
    estimated_total_tris = sum(mod_by_id[p.module_id].planned_tris for p in placements)
    return {
        "assetId": ASSET_ID,
        "displayName": DISPLAY_NAME,
        "status": "PROPOSED_ROOM_LAYOUT",
        "units": "1 Blender unit = 1 Roblox stud (Z up; Roblox = (X, Z, -Y))",
        "roomBounds": ROOM_BOUNDS,
        "budget": BUDGET,
        "uniqueModularMeshCount": len(MODULAR_CATALOG),
        "placedInstanceCount": len(placements),
        "estimatedTotalTriangles": estimated_total_tris,
        "palette": PALETTE,
        "provisionalMarkers": PROVISIONAL_MARKERS,
        "collisionProxies": [
            {
                "name": name,
                "shape": shape,
                "centerBlender": list(center),
                "sizeBlender": list(size),
                "centerRoblox": blender_to_roblox_pos(center),
                "sizeRoblox": [size[0], size[2], size[1]],
            }
            for name, center, size, shape in COLLISION_PROXIES
        ],
        "modules": [
            {
                "moduleId": m.module_id,
                "category": m.category,
                "sizeStuds": list(m.size_studs),
                "collidableProxy": m.collidable_proxy,
                "plannedTriangles": m.planned_tris,
                "note": m.note,
            }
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


def _hex_rgba(hex_code: str) -> tuple[float, float, float, float]:
    h = hex_code.lstrip("#")
    srgb = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]

    def lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (lin(srgb[0]), lin(srgb[1]), lin(srgb[2]), 1.0)


def _make_mat(name: str, hex_code: str, roughness: float = 0.85, metallic: float = 0.05) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba(hex_code)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def _add_box(bm: Any, center: tuple[float, float, float], size: tuple[float, float, float], rot: tuple[float, float, float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
    m = (
        Matrix.Translation(Vector(center))
        @ Euler(rot, "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    vset = set(ret["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


def _add_wedge_north_up(
    bm: Any,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    mat_idx: int = 0,
) -> None:
    """Create a smooth walkable wedge rising from Z = z0 at south (-Y) to Z = z1 at north (+Y / Roblox -Z)."""
    cx, cy, cz = center
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    z0, z1 = cz - hz, cz + hz
    y0, y1 = cy - hy, cy + hy
    v0 = bm.verts.new((cx - hx, y0, z0))
    v1 = bm.verts.new((cx + hx, y0, z0))
    v2 = bm.verts.new((cx + hx, y1, z0))
    v3 = bm.verts.new((cx - hx, y1, z0))
    v4 = bm.verts.new((cx + hx, y1, z1))
    v5 = bm.verts.new((cx - hx, y1, z1))
    faces = (
        (v0, v3, v2, v1),  # bottom
        (v0, v1, v4, v5),  # walkable north-rising slope
        (v2, v3, v5, v4),  # north back vertical face (flush against dais)
        (v0, v5, v3),      # west side triangle
        (v1, v2, v4),      # east side triangle
    )
    for fv in faces:
        f = bm.faces.new(fv)
        f.material_index = mat_idx


def _finalize_mesh(name: str, bm: Any, mats: Sequence[Any]) -> Any:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = False
    for mat in mats:
        mesh.materials.append(mat)
    return mesh


def _build_modular_meshes(mats: dict[str, Any]) -> dict[str, Any]:
    """Construct all 9 reusable modular gothic meshes with bottom-center Z=0 origin."""
    meshes: dict[str, Any] = {}

    # 1. Floor slab with subtle flagstone reliefs and a continuous worn matte-gold gothic aisle border
    #    (replaces center road-marking dashes per Claude 8142364873).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -1.0), (52.0, 96.0, 2.0), mat_idx=0)
    # Continuous thin matte-gold runner borders framing the 20-stud central aisle (X = +/-9.6, Y = -40..+20).
    for bx in (-9.6, 9.6):
        _add_box(bm, (bx, -10.0, 0.012), (0.24, 60.0, 0.024), mat_idx=2)
    # Subtle transverse threshold bars at south entry & ramp base.
    _add_box(bm, (0.0, -40.0, 0.012), (19.44, 0.24, 0.024), mat_idx=2)
    _add_box(bm, (0.0, 20.0, 0.012), (19.44, 0.24, 0.024), mat_idx=2)
    # Low-contrast worn flagstone plates (subtle value shift, never tell-bright).
    for x, y in ((-12.0, -6.0), (11.0, 14.0), (-8.0, 22.0), (9.0, -16.0), (-4.0, -28.0), (5.0, 6.0)):
        _add_box(bm, (x, y, 0.008), (4.8, 3.6, 0.016), (0.0, 0.0, 0.12), mat_idx=1)
    meshes["nave_floor_slab"] = _finalize_mesh("nave_floor_slab", bm, [mats["floor"], mats["crack"], mats["gold"]])

    # 2. Pointed gothic wall arch bay (2.4 x 12.0 x 24.0).
    bm = bmesh.new()
    _add_box(bm, (-0.5, 0.0, 12.0), (1.4, 12.0, 24.0), mat_idx=0)  # Solid outer basalt backing
    _add_box(bm, (0.4, -4.8, 10.5), (1.2, 1.8, 21.0), mat_idx=1)   # Left reveal jamb
    _add_box(bm, (0.4, 4.8, 10.5), (1.2, 1.8, 21.0), mat_idx=1)    # Right reveal jamb
    # Pointed arch voussoirs meeting at apex Z=22.4.
    _add_box(bm, (0.45, -2.4, 20.6), (1.3, 5.4, 1.3), (0.48, 0.0, 0.0), mat_idx=1)
    _add_box(bm, (0.45, 2.4, 20.6), (1.3, 5.4, 1.3), (-0.48, 0.0, 0.0), mat_idx=1)
    _add_box(bm, (0.5, 0.0, 23.2), (1.5, 12.0, 1.6), mat_idx=1)    # Top cornice
    meshes["nave_arch_bay"] = _finalize_mesh("nave_arch_bay", bm, [mats["wall"], mats["edge"]])

    # 3. Ribbed buttress column (2.4 x 2.4 x 24.0).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 1.0), (2.4, 2.4, 2.0), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 12.0), (1.7, 1.7, 20.0), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 23.0), (2.3, 2.3, 2.0), mat_idx=1)
    meshes["nave_buttress_column"] = _finalize_mesh("nave_buttress_column", bm, [mats["wall"], mats["edge"]])

    # 4. Overhead pointed gothic vault rib spanning 52 studs (Z = 0..4 relative to placement at Z=24).
    bm = bmesh.new()
    _add_box(bm, (-13.0, 0.0, 1.8), (27.5, 1.8, 1.5), (0.0, -0.14, 0.0), mat_idx=0)
    _add_box(bm, (13.0, 0.0, 1.8), (27.5, 1.8, 1.5), (0.0, 0.14, 0.0), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 3.6), (3.2, 2.2, 1.4), mat_idx=1)  # Boss keystone
    meshes["nave_vault_rib"] = _finalize_mesh("nave_vault_rib", bm, [mats["wall"], mats["edge"]])

    # 5. Broken waist-high stone pew (12.0 x 4.0 x 2.0 — matches #101 pew footprint, <= 2.5 max!).
    bm = bmesh.new()
    _add_box(bm, (-4.4, 0.0, 0.60), (1.2, 3.2, 1.2), mat_idx=1)
    _add_box(bm, (4.4, 0.0, 0.60), (1.2, 3.2, 1.2), mat_idx=1)
    _add_box(bm, (0.0, -0.2, 1.05), (11.6, 3.0, 0.45), mat_idx=0)
    # Broken back slab split asymmetrically so it reads as damaged choir seating.
    _add_box(bm, (-2.6, 1.15, 1.50), (5.4, 0.65, 1.0), mat_idx=0)
    _add_box(bm, (3.0, 1.15, 1.42), (4.2, 0.65, 0.84), (0.0, 0.06, 0.0), mat_idx=0)
    meshes["nave_broken_pew"] = _finalize_mesh("nave_broken_pew", bm, [mats["pew"], mats["edge"]])

    # 6. Collapsed east-aisle column cluster (8.0 x 10.0 x 2.4 — matches #101 (16, 0, -13) footprint, <= 2.5 visual height!).
    bm = bmesh.new()
    _add_box(bm, (-0.8, -2.0, 1.18), (3.4, 5.4, 2.36), (0.0, 0.05, 0.08), mat_idx=0)
    _add_box(bm, (1.2, 2.4, 1.08), (3.2, 4.8, 2.16), (0.04, -0.05, -0.10), mat_idx=0)
    _add_box(bm, (-2.0, 1.8, 0.70), (2.4, 3.4, 1.40), (0.0, 0.0, 0.28), mat_idx=1)
    _add_box(bm, (2.2, -2.4, 0.65), (2.2, 3.2, 1.30), (0.0, 0.0, -0.22), mat_idx=1)
    meshes["nave_collapsed_column"] = _finalize_mesh("nave_collapsed_column", bm, [mats["column"], mats["edge"]])

    # 7. North Cantor dais platform (52 x 20 x 2.0 centered at placement Y=+38 -> Y in [28, 48]
    #    plus smooth walkable 24 x 8 wedge ramp centered at Y=+24 -> local Y in [-18, -10] rising toward +Y / Roblox -Z).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 1.0), (52.0, 20.0, 2.0), mat_idx=0)
    _add_wedge_north_up(bm, (0.0, -14.0, 1.0), (24.0, 8.0, 2.0), mat_idx=1)
    _add_box(bm, (0.0, -9.85, 2.01), (51.6, 0.30, 0.04), mat_idx=2)  # Thin matte dais rim inlay
    meshes["nave_dais_platform"] = _finalize_mesh("nave_dais_platform", bm, [mats["floor"], mats["edge"], mats["gold"]])

    # 8. Full-width closed south wall & gothic entrance gate (52 x 2.52 x 24, clear 10 x 12 opening).
    # Flanks close empty space on both sides of the gate; staggered depths eliminate coplanar Z-fighting.
    bm = bmesh.new()
    _add_box(bm, (-16.5, -0.2, 12.0), (19.0, 1.60, 24.0), mat_idx=0)   # West flank X in [-26, -7]
    _add_box(bm, (16.5, -0.2, 12.0), (19.0, 1.60, 24.0), mat_idx=0)    # East flank X in [+7, +26]
    _add_box(bm, (0.0, -0.2, 20.0), (14.2, 1.52, 8.0), mat_idx=0)      # Upper spandrel Z in [16, 24]
    _add_box(bm, (-6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)     # Inner Y_world = -45.6
    _add_box(bm, (6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)      # Inner Y_world = -45.6
    _add_box(bm, (0.0, 0.0, 14.0), (14.16, 2.52, 4.0), mat_idx=1)      # Proud lintel (zero Z-fight)
    _add_box(bm, (0.0, 0.0, 23.2), (52.16, 2.0, 1.6), mat_idx=1)       # Continuous top cornice
    meshes["nave_south_gate"] = _finalize_mesh("nave_south_gate", bm, [mats["wall"], mats["edge"]])

    # 9. Empty dais lectern + fallen split song-board leaning solidly against plinth (0 floating gap).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.25), (1.8, 1.5, 0.50), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 1.22), (0.85, 0.75, 1.54), mat_idx=0)
    _add_box(bm, (0.0, 0.04, 1.98), (1.5, 1.0, 0.18), (0.28, 0.0, 0.0), mat_idx=1)
    # Fallen split song-board leaning firmly against the east side of the lectern plinth.
    _add_box(bm, (1.02, 0.12, 0.44), (0.14, 1.25, 0.96), (0.0, -0.42, 0.15), mat_idx=1)
    meshes["nave_empty_lectern"] = _finalize_mesh("nave_empty_lectern", bm, [mats["lectern"], mats["edge"]])

    # 10. Closed gothic north choir apse wall behind dais (52 x 2.4 x 24, 3 recessed tall blind lancet arches).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.6, 12.0), (52.0, 1.2, 24.0), mat_idx=0)  # Solid outer basalt enclosure
    # Four heavy vertical buttress pilasters framing 3 tall choir lancet recesses.
    for px in (-22.0, -8.0, 8.0, 22.0):
        _add_box(bm, (px, -0.35, 12.0), (2.4, 1.4, 24.0), mat_idx=1)
    # Pointed gothic arch heads pointing UP (^) over the 3 blind lancet bays.
    # Around +Y, z' = -x*sin(ry): negative ry on left (-X) and positive ry on right (+X) raises the apex!
    for cx, span in ((-15.0, 11.0), (0.0, 13.0), (15.0, 11.0)):
        half = span * 0.25
        _add_box(bm, (cx - half, -0.4, 19.6), (span * 0.56, 1.2, 1.3), (0.0, -0.42, 0.0), mat_idx=1)
        _add_box(bm, (cx + half, -0.4, 19.6), (span * 0.56, 1.2, 1.3), (0.0, 0.42, 0.0), mat_idx=1)
    _add_box(bm, (0.0, -0.4, 23.2), (52.0, 1.6, 1.6), mat_idx=1)  # Continuous top cornice
    _add_box(bm, (0.0, -0.45, 2.2), (50.0, 0.5, 0.4), mat_idx=2)  # Subtle matte gold dais-back trim
    meshes["nave_north_wall"] = _finalize_mesh("nave_north_wall", bm, [mats["wall"], mats["edge"], mats["gold"]])

    return meshes


def generate(out_dir: Path, seed: int = 2026, render: bool = False, export_fbx: bool = False) -> dict[str, Any]:
    if not HAS_BLENDER:
        raise RuntimeError("Run inside Blender 4.x: blender --background --python muted_nave_kit.py -- [args]")

    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24

    mats = {
        "floor": _make_mat("NaveFloorSlate", PALETTE["floor_slate"], roughness=0.92, metallic=0.02),
        "crack": _make_mat("NaveFloorCrack", PALETTE["floor_crack"], roughness=0.95, metallic=0.02),
        "wall": _make_mat("NaveWallBasalt", PALETTE["wall_basalt"], roughness=0.88, metallic=0.04),
        "edge": _make_mat("NaveArchEdge", PALETTE["arch_edge"], roughness=0.82, metallic=0.06),
        "pew": _make_mat("NavePewStone", PALETTE["pew_violet"], roughness=0.86, metallic=0.04),
        "column": _make_mat("NaveColumnStone", PALETTE["column_stone"], roughness=0.84, metallic=0.04),
        "gold": _make_mat("NaveAisleGold", PALETTE["aisle_gold"], roughness=0.48, metallic=0.72),
        "lectern": _make_mat("NaveLecternStone", PALETTE["lectern_stone"], roughness=0.84, metallic=0.05),
    }

    cols = {}
    for col_name in ("VisualRoom", "RoofVisual", "LoreProps", "CollisionProxies"):
        c = bpy.data.collections.new(col_name)
        scene.collection.children.link(c)
        cols[col_name] = c

    meshes = _build_modular_meshes(mats)
    placements = build_room_placements()
    visual_objects: list[Any] = []
    total_tris = 0

    for p in placements:
        mesh = meshes[p.module_id]
        obj = bpy.data.objects.new(p.instance_name, mesh)
        obj.location = Vector(p.location)
        obj.rotation_euler = (0.0, 0.0, math.radians(p.rotation_z_deg))
        obj.scale = (1.0, 1.0, 1.0)
        cols[p.collection].objects.link(obj)
        visual_objects.append(obj)

        mesh.calc_loop_triangles()
        total_tris += len(mesh.loop_triangles)

    # Smart UV unwrap each shared modular mesh once.
    unwrapped: set[str] = set()
    for obj in visual_objects:
        if obj.data.name in unwrapped:
            continue
        unwrapped.add(obj.data.name)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
        bpy.ops.object.mode_set(mode="OBJECT")

    # Separate simple greybox collision proxy volumes (all #101 solids + perimeter walls).
    # Hidden in renders and viewport so Proxy_Floor never Z-fights / turns the visual floor black!
    cols["CollisionProxies"].hide_render = True
    for pname, center, size, shape in COLLISION_PROXIES:
        bm = bmesh.new()
        if shape == "wedge_north_up":
            _add_wedge_north_up(bm, center, size)
        else:
            _add_box(bm, center, size)
        pmesh = _finalize_mesh(pname, bm, [])
        pobj = bpy.data.objects.new(pname, pmesh)
        pobj.hide_render = True
        pobj.hide_viewport = True
        cols["CollisionProxies"].objects.link(pobj)

    if total_tris > BUDGET["maxEnvironmentTriangles"]:
        raise ValueError(f"Muted Nave triangle budget exceeded: {total_tris} > {BUDGET['maxEnvironmentTriangles']}")

    exports_dir = out_dir / "exports"
    kit_dir = exports_dir / "kit"
    exports_dir.mkdir(parents=True, exist_ok=True)
    kit_dir.mkdir(parents=True, exist_ok=True)

    blend_path = exports_dir / f"{ASSET_ID}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    # Export assembled visual room GLB strictly excluding CollisionProxies AND RoofVisual
    # so ART-02 camera-fade & CombatController dash-cast exclusion keep roof vaults isolated.
    room_only_objects = [o for o in visual_objects if o.name not in {r.name for r in cols["RoofVisual"].objects}]
    roof_objects = list(cols["RoofVisual"].objects)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in room_only_objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = room_only_objects[0]
    room_glb = exports_dir / f"{ASSET_ID}.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(room_glb),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )

    # Export RoofVisual vault ribs into their own isolated GLB for PR #85 camera-fade wiring.
    bpy.ops.object.select_all(action="DESELECT")
    for obj in roof_objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = roof_objects[0]
    roof_glb = exports_dir / f"{ASSET_ID}_roof.glb"
    bpy.ops.export_scene.gltf(
        filepath=str(roof_glb),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )

    # Export each individual modular kit piece at origin for clean Roblox reuse.
    kit_files: dict[str, str] = {}
    for mod in MODULAR_CATALOG:
        temp_obj = bpy.data.objects.new(mod.module_id, meshes[mod.module_id])
        scene.collection.objects.link(temp_obj)
        bpy.ops.object.select_all(action="DESELECT")
        temp_obj.select_set(True)
        bpy.context.view_layer.objects.active = temp_obj
        piece_glb = kit_dir / f"{mod.module_id}.glb"
        bpy.ops.export_scene.gltf(
            filepath=str(piece_glb),
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=True,
            export_materials="EXPORT",
        )
        kit_files[mod.module_id] = str(piece_glb)
        if export_fbx:
            bpy.ops.export_scene.fbx(
                filepath=str(kit_dir / f"{mod.module_id}.fbx"),
                use_selection=True,
                axis_forward="-Z",
                axis_up="Y",
            )
        bpy.data.objects.remove(temp_obj, do_unlink=True)

    renders: dict[str, str] = {}
    if render:
        renders_dir = out_dir / "renders"
        renders_dir.mkdir(parents=True, exist_ok=True)
        world = bpy.data.worlds.new("MutedNavePreviewWorld")
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = _hex_rgba("#302A40")
            bg.inputs["Strength"].default_value = 0.85
        scene.world = world

        # Dais highlight (+Y north) + cool nave fill (matching PR #94 lighting mood).
        for lname, loc, energy, col_hex in (
            ("NaveFill", (0.0, -10.0, 21.0), 1800.0, "#A99CD0"),
            ("DaisKey", (0.0, 36.0, 18.0), 2200.0, "#EFE4D4"),
        ):
            ld = bpy.data.lights.new(lname, type="AREA")
            ld.energy = energy
            ld.size = 12.0
            ld.color = _hex_rgba(col_hex)[:3]
            lo = bpy.data.objects.new(lname, ld)
            lo.location = loc
            scene.collection.objects.link(lo)

        cam_data = bpy.data.cameras.new("NaveCamera")
        cam_obj = bpy.data.objects.new("NaveCamera", cam_data)
        scene.collection.objects.link(cam_obj)
        scene.camera = cam_obj
        scene.render.resolution_x = 1280
        scene.render.resolution_y = 720

        # 1. Perspective from south entrance (-Y) looking north (+Y / Roblox -Z) toward Cantor dais.
        cam_data.type = "PERSP"
        cam_data.lens = 28.0
        cam_obj.location = (0.0, -38.0, 8.5)
        cam_obj.rotation_euler = (Vector((0.0, 34.0, 3.0)) - Vector((0.0, -38.0, 8.5))).to_track_quat("-Z", "Y").to_euler()
        persp_path = renders_dir / f"{ASSET_ID}_south_entry_perspective.png"
        scene.render.filepath = str(persp_path)
        bpy.ops.render.render(write_still=True)
        renders["southEntryPerspective"] = str(persp_path)

        # 2. Top-down orthographic layout render (temporarily hide RoofVisual vaults).
        for obj in cols["RoofVisual"].objects:
            obj.hide_render = True
        cam_data.type = "ORTHO"
        cam_data.ortho_scale = 104.0
        cam_obj.location = (0.0, 0.0, 60.0)
        cam_obj.rotation_euler = (0.0, 0.0, 0.0)
        top_path = renders_dir / f"{ASSET_ID}_topdown_layout.png"
        scene.render.filepath = str(top_path)
        bpy.ops.render.render(write_still=True)
        renders["topDownLayout"] = str(top_path)

    manifest = layout_summary()
    manifest["status"] = "PROPOSED_GENERATED_ROOM"
    manifest["measuredTotalTriangles"] = total_tris
    manifest["files"] = {
        "blend": str(blend_path),
        "roomGlb": str(room_glb),
        "roofGlb": str(roof_glb),
        "kit": kit_files,
        "renders": renders,
    }
    (out_dir / "PROPOSED_ROOM_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Generate Floor 2 Muted Nave modular gothic kit in Blender 4.x.")
    parser.add_argument("--out-dir", type=Path, default=Path(__file__).resolve().parent / ASSET_ID)
    parser.add_argument("--seed", type=int, default=2026)
    parser.add_argument("--render", action="store_true")
    parser.add_argument("--export-fbx", action="store_true")
    parser.add_argument("--print-layout-json", action="store_true")
    return parser.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    if args.print_layout_json:
        print(json.dumps(layout_summary(), indent=2))
        return
    manifest = generate(args.out_dir, seed=args.seed, render=args.render, export_fbx=args.export_fbx)
    print(f"Generated {manifest['assetId']}: {manifest['measuredTotalTriangles']} tris -> {args.out_dir}")


if __name__ == "__main__":
    main()
