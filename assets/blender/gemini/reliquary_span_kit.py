"""Deterministic Blender 4.x Python (bpy + bmesh) modular gothic kit & room assembly
for Floor 3 — Reliquary Span (ART-04 / Wave 2B).

Visual & Gameplay Alignment (D02, PR #94 FLOORS_2_5_ENVIRONMENT.md, PR #92, Claude 8142026400, Astra C25):
- 72 x 72 stud cross of four broad 24-stud-wide stone bridges (>= 16-stud minimum so VaultWarden's
  10-stud slam circle fits cleanly) meeting at a continuous level 24 x 24 central dais.
- Orientation matches Astra C24/C25 raw glTF convention Roblox = (X, Z, -Y) with ZERO room yaw:
  North = Blender +Y (Roblox -Z), South = Blender -Y (Roblox +Z), East = +X, West = -X.
- Visual-only dark reliquary shaft (#14131A flat dark surface beneath the 4 corner voids) + heavy
  bridge undersides (#211A2D Basalt) — zero real pits, zero fall hazards.
- Sleek matte-gold visual bridge rails (1.4 studs <= 1.5 PR #94 cap) paired with 4.5-stud-high
  invisible solid CollisionProxies along all open bridge edges (per Claude's 8142026400 Floor 3
  CantorRetreat wall-ray requirement: >= 4 studs so Cantors at X = +/-22 cannot back off a bridge).
- Four low reliquary posts on central dais corners (2.2 studs <= 2.5 max) to break AshCantor bolts
  without hiding VaultWarden or ground tells.
- Perimeter recessed reliquary niches with empty stone biers (PR #92/PR #94 set dressing, NOT chests).
- Physically isolated RoofVisual vault ribs (Z = 24..28) exported separately as
  exports/reliquary_span_v1_roof.glb for PR #85 camera-fade & dash-cast exclusion.
- Completely self-contained (zero dependency on PR #102/#103/#105 or third-party packages).

Usage (Blender 4.x headless — low-memory geometry-first pass for 8 GB Mac):
    blender --background --factory-startup --python-exit-code 1 \
        --python assets/blender/gemini/reliquary_span_kit.py -- \
        --out-dir /tmp/ascend-test/reliquary_span_v1 --seed 2026

Optional separate render / FBX pass after geometry passes:
    blender --background --factory-startup --python-exit-code 1 \
        --python assets/blender/gemini/reliquary_span_kit.py -- \
        --out-dir /tmp/ascend-test/reliquary_span_v1 --seed 2026 --render --export-fbx

Plain Python 3 offline inspection (no Blender required):
    python3 assets/blender/gemini/reliquary_span_kit.py --print-layout-json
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


ASSET_ID = "reliquary_span_v1"
DISPLAY_NAME = "Floor 3 — Reliquary Span Modular Gothic Kit v1 (ART-04 Provisional)"

ROOM_BOUNDS = {
    "width": 72.0,
    "length": 72.0,
    "bridgeWidth": 24.0,            # Exceeds >= 16-stud minimum for Warden 10-stud slam circle
    "centralDaisSize": 24.0,        # 24 x 24 level central crossing
    "clearHeight": 24.0,
    "vaultPeakHeight": 28.0,
    "visualRailHeight": 1.4,        # Strictly <= 1.5 studs per PR #94
    "collisionEdgeWallHeight": 24.0, # Full wall height so normal 7-stud jumps cannot clear bridge rails (Claude 8148189659)
    "maxLowCoverHeight": 2.5,
    "southGateClearWidth": 10.0,
    "southGateClearHeight": 12.0,
    "fallHazards": False,
}

BUDGET = {
    "maxEnvironmentTriangles": 18000,
    "maxModularMeshParts": 12,
    "maxUnshadowedLights": 4,
    "maxRoomEmitters": 2,
}

# Exact PR #94 FLOORS_2_5_ENVIRONMENT.md Floor 3 palette (#48454C matte floor preserves tell contrast).
PALETTE = {
    "floor_slate": "#48454C",
    "floor_crack": "#37343C",
    "underside_basalt": "#211A2D",
    "shaft_dark": "#14131A",
    "niche_post_rock": "#5C4A6E",
    "rail_gold": "#C4963E",
    "arch_edge": "#777080",
}

# Provisional encounter markers under raw glTF Roblox = (X, Z, -Y):
# Entry (0, 0, +30), VaultWarden center (0, 0, 0), AshCantors at West/East bridge ends (+/-22, 0, 0).
PROVISIONAL_MARKERS = {
    "playerSouthEntranceBlender": [0.0, -30.0, 0.0],
    "northExitBlender": [0.0, 32.0, 0.0],
    "vaultWardenCenterSpawnBlender": [0.0, 0.0, 0.0],
    "ashCantorBridgeSpawnsBlender": [[-22.0, 0.0, 0.0], [22.0, 0.0, 0.0]],
}

# Authoritative server-owned CollisionProxies (walkable cross floor + 4.5-stud invisible edge walls
# for CantorRetreat containment + 4 low dais posts + 4 outer perimeter walls).
COLLISION_PROXIES: tuple[tuple[str, tuple[float, float, float], tuple[float, float, float]], ...] = (
    # Continuous walkable cross floor (North-South arm + East-West arm, zero pits).
    ("Proxy_Floor_NS", (0.0, 0.0, -1.0), (24.0, 72.0, 2.0)),
    ("Proxy_Floor_EW", (0.0, 0.0, -1.0), (72.0, 24.0, 2.0)),
    # 24-stud-high invisible bridge-edge containment walls (blocks normal ~7-stud jump + CantorRetreat; Claude 8148189659).
    ("Proxy_BridgeEdge_NorthWest", (-12.5, 24.0, 12.0), (1.0, 24.0, 24.0)),
    ("Proxy_BridgeEdge_NorthEast", (12.5, 24.0, 12.0), (1.0, 24.0, 24.0)),
    ("Proxy_BridgeEdge_SouthWest", (-12.5, -24.0, 12.0), (1.0, 24.0, 24.0)),
    ("Proxy_BridgeEdge_SouthEast", (12.5, -24.0, 12.0), (1.0, 24.0, 24.0)),
    ("Proxy_BridgeEdge_WestNorth", (-24.0, 12.5, 12.0), (24.0, 1.0, 24.0)),
    ("Proxy_BridgeEdge_WestSouth", (-24.0, -12.5, 12.0), (24.0, 1.0, 24.0)),
    ("Proxy_BridgeEdge_EastNorth", (24.0, 12.5, 12.0), (24.0, 1.0, 24.0)),
    ("Proxy_BridgeEdge_EastSouth", (24.0, -12.5, 12.0), (24.0, 1.0, 24.0)),
    # 4 low reliquary cover posts on central dais corners (2.2 studs tall <= 2.5 max).
    ("Proxy_ReliquaryPost_NW", (-10.2, 10.2, 1.1), (2.2, 2.2, 2.2)),
    ("Proxy_ReliquaryPost_NE", (10.2, 10.2, 1.1), (2.2, 2.2, 2.2)),
    ("Proxy_ReliquaryPost_SW", (-10.2, -10.2, 1.1), (2.2, 2.2, 2.2)),
    ("Proxy_ReliquaryPost_SE", (10.2, -10.2, 1.1), (2.2, 2.2, 2.2)),
    # 4 ReliquaryBier cover boxes (rotated 90/270 deg -> 2.0 x 4.6 x 2.2; Claude 8144736303).
    ("Proxy_ReliquaryBier_WestNorth", (-33.0, 7.5, 1.1), (2.0, 4.6, 2.2)),
    ("Proxy_ReliquaryBier_WestSouth", (-33.0, -7.5, 1.1), (2.0, 4.6, 2.2)),
    ("Proxy_ReliquaryBier_EastNorth", (33.0, 7.5, 1.1), (2.0, 4.6, 2.2)),
    ("Proxy_ReliquaryBier_EastSouth", (33.0, -7.5, 1.1), (2.0, 4.6, 2.2)),
    # Outer perimeter walls aligned flush with end arches (+/-33.8) and SouthGate (-33.6).
    ("Proxy_NorthWall", (0.0, 34.8, 12.0), (72.0, 2.0, 24.0)),   # inner Y = +33.8
    ("Proxy_SouthWall", (0.0, -34.6, 12.0), (72.0, 2.0, 24.0)),  # inner Y = -33.6
    ("Proxy_WestWall", (-34.8, 0.0, 12.0), (2.0, 72.0, 24.0)),   # inner X = -33.8
    ("Proxy_EastWall", (34.8, 0.0, 12.0), (2.0, 72.0, 24.0)),    # inner X = +33.8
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
        module_id="span_central_dais",
        category="Room",
        size_studs=(24.0, 24.0, 6.0),
        collidable_proxy=True,
        planned_tris=220,
        note="24x24 level matte #48454C central crossing slab with heavy #211A2D basalt underside pier and thin gold border.",
    ),
    ModuleDef(
        module_id="span_bridge_segment",
        category="Room",
        size_studs=(24.0, 24.0, 6.0),
        collidable_proxy=True,
        planned_tris=260,
        note="24-stud-wide gothic stone bridge arm with arched basalt underside ribs; repeated 4x (N/S/E/W).",
    ),
    ModuleDef(
        module_id="span_visual_shaft_plane",
        category="Room",
        size_studs=(72.0, 72.0, 0.5),
        collidable_proxy=False,
        planned_tris=24,
        note="Simple flat #14131A visual-only dark shaft floor at Z=-6.0; not a deep pit, zero fall hazards.",
    ),
    ModuleDef(
        module_id="span_bridge_rail",
        category="Room",
        size_studs=(0.5, 24.0, 1.4),
        collidable_proxy=True,
        planned_tris=120,
        note="Low matte #C4963E metal bridge rail (1.4 studs <= 1.5 visual cap); paired with 4.5-stud invisible CollisionProxies.",
    ),
    ModuleDef(
        module_id="span_reliquary_post",
        category="Cover",
        size_studs=(2.2, 2.2, 2.2),
        collidable_proxy=True,
        planned_tris=140,
        note="Low #5C4A6E corner reliquary post (2.2 studs <= 2.5 max) on central dais; breaks Cantor bolts without hiding Warden.",
    ),
    ModuleDef(
        module_id="span_end_arch_wall",
        category="Room",
        size_studs=(24.0, 2.4, 24.0),
        collidable_proxy=True,
        planned_tris=280,
        note="Pointed gothic bridge-end facade framing reliquary alcoves and north exit.",
    ),
    ModuleDef(
        module_id="span_outer_corner_wall",
        category="Room",
        size_studs=(24.0, 2.0, 24.0),
        collidable_proxy=True,
        planned_tris=140,
        note="Dark basalt outer shaft enclosure flanking the four corner voids.",
    ),
    ModuleDef(
        module_id="span_south_gate",
        category="Room",
        size_studs=(24.0, 2.52, 24.0),
        collidable_proxy=True,
        planned_tris=260,
        note="South entrance gothic gate with 10x12 stud clear opening looking straight north across the central dais.",
    ),
    ModuleDef(
        module_id="span_reliquary_niche_bier",
        category="LoreProp",
        size_studs=(4.8, 2.2, 2.2),
        collidable_proxy=False,
        planned_tris=160,
        note="PR #92/PR #94 recessed perimeter reliquary niche with empty stone bier (set dressing only, NOT a loot chest).",
    ),
    ModuleDef(
        module_id="span_cross_vault_rib",
        category="RoofVisual",
        size_studs=(24.0, 24.0, 4.0),
        collidable_proxy=False,
        planned_tris=200,
        note="Overhead gothic cross-vault rib (Z=24..28) isolated in RoofVisual and exported separately for PR #85 camera fade.",
    ),
)


def build_room_placements() -> list[Placement]:
    """Build deterministic placements for the 72 x 72 Reliquary Span cross arena."""
    placements: list[Placement] = [
        Placement("VisualReliquaryShaft", "span_visual_shaft_plane", (0.0, 0.0, -6.0), 0.0, "VisualRoom"),
        Placement("CentralDais", "span_central_dais", (0.0, 0.0, 0.0), 0.0, "VisualRoom"),
        # Four 24-stud-wide bridge arms extending to +/-36 in X and Y.
        Placement("NorthBridge", "span_bridge_segment", (0.0, 24.0, 0.0), 0.0, "VisualRoom"),
        Placement("SouthBridge", "span_bridge_segment", (0.0, -24.0, 0.0), 180.0, "VisualRoom"),
        Placement("EastBridge", "span_bridge_segment", (24.0, 0.0, 0.0), 90.0, "VisualRoom"),
        Placement("WestBridge", "span_bridge_segment", (-24.0, 0.0, 0.0), 270.0, "VisualRoom"),
        # South entry gate (10x12 clear opening at Blender Y = -34.8 -> Roblox Z = +34.8).
        Placement("SouthGate", "span_south_gate", (0.0, -34.8, 0.0), 0.0, "VisualRoom"),
        # Pointed gothic end walls at North, West, and East bridge termini.
        Placement("NorthEndArch", "span_end_arch_wall", (0.0, 34.8, 0.0), 0.0, "VisualRoom"),
        Placement("WestEndArch", "span_end_arch_wall", (-34.8, 0.0, 0.0), 90.0, "VisualRoom"),
        Placement("EastEndArch", "span_end_arch_wall", (34.8, 0.0, 0.0), 270.0, "VisualRoom"),
    ]

    # 8 sleek 1.4-stud visual matte-gold bridge rails bordering the 4 open bridge arms.
    rails = (
        ("Rail_NorthWest", (-11.75, 24.0, 0.0), 0.0),
        ("Rail_NorthEast", (11.75, 24.0, 0.0), 0.0),
        ("Rail_SouthWest", (-11.75, -24.0, 0.0), 0.0),
        ("Rail_SouthEast", (11.75, -24.0, 0.0), 0.0),
        ("Rail_WestNorth", (-24.0, 11.75, 0.0), 90.0),
        ("Rail_WestSouth", (-24.0, -11.75, 0.0), 90.0),
        ("Rail_EastNorth", (24.0, 11.75, 0.0), 90.0),
        ("Rail_EastSouth", (24.0, -11.75, 0.0), 90.0),
    )
    for rname, loc, rot in rails:
        placements.append(Placement(rname, "span_bridge_rail", loc, rot, "VisualRoom"))

    # 4 low reliquary cover posts at central dais corners (2.2 studs tall <= 2.5 max).
    for pname, x, y in (
        ("ReliquaryPost_NW", -10.2, 10.2),
        ("ReliquaryPost_NE", 10.2, 10.2),
        ("ReliquaryPost_SW", -10.2, -10.2),
        ("ReliquaryPost_SE", 10.2, -10.2),
    ):
        placements.append(Placement(pname, "span_reliquary_post", (x, y, 0.0), 0.0, "VisualRoom"))

    # 8 outer corner shaft walls enclosing the 72x72 chamber perimeter.
    corner_walls = (
        ("OuterWall_NW_N", (-24.0, 35.0, 0.0), 0.0),
        ("OuterWall_NE_N", (24.0, 35.0, 0.0), 0.0),
        ("OuterWall_SW_S", (-24.0, -35.0, 0.0), 0.0),
        ("OuterWall_SE_S", (24.0, -35.0, 0.0), 0.0),
        ("OuterWall_NW_W", (-35.0, 24.0, 0.0), 90.0),
        ("OuterWall_SW_W", (-35.0, -24.0, 0.0), 90.0),
        ("OuterWall_NE_E", (35.0, 24.0, 0.0), 90.0),
        ("OuterWall_SE_E", (35.0, -24.0, 0.0), 90.0),
    )
    for wname, loc, rot in corner_walls:
        placements.append(Placement(wname, "span_outer_corner_wall", loc, rot, "VisualRoom"))

    # 4 empty stone reliquary biers set into bridge-end perimeter niches (LoreProps, NOT loot chests).
    for bname, loc, rot in (
        ("ReliquaryBier_WestNorth", (-33.0, 7.5, 0.0), 90.0),
        ("ReliquaryBier_WestSouth", (-33.0, -7.5, 0.0), 90.0),
        ("ReliquaryBier_EastNorth", (33.0, 7.5, 0.0), 270.0),
        ("ReliquaryBier_EastSouth", (33.0, -7.5, 0.0), 270.0),
    ):
        placements.append(Placement(bname, "span_reliquary_niche_bier", loc, rot, "LoreProps"))

    # 5 overhead gothic cross-vault ribs isolated strictly in RoofVisual at Z = 24.0..28.0.
    for vname, loc in (
        ("VaultCross_Center", (0.0, 0.0, 24.0)),
        ("VaultCross_North", (0.0, 24.0, 24.0)),
        ("VaultCross_South", (0.0, -24.0, 24.0)),
        ("VaultCross_West", (-24.0, 0.0, 24.0)),
        ("VaultCross_East", (24.0, 0.0, 24.0)),
    ):
        placements.append(Placement(vname, "span_cross_vault_rib", loc, 0.0, "RoofVisual"))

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
        "units": "1 Blender unit = 1 Roblox stud (Z up; Roblox = (X, Z, -Y), North = +Y -> -Z)",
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
                "centerBlender": list(center),
                "sizeBlender": list(size),
                "centerRoblox": blender_to_roblox_pos(center),
                "sizeRoblox": [size[0], size[2], size[1]],
            }
            for name, center, size in COLLISION_PROXIES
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


def _add_box(
    bm: Any,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
) -> None:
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
    """Construct all 10 reusable Floor 3 modular gothic meshes with bottom/floor-level Z=0 origin."""
    meshes: dict[str, Any] = {}

    # 1. Central 24x24 crossing dais + heavy basalt pier descending into visual shaft.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -0.75), (24.0, 24.0, 1.5), mat_idx=0)
    _add_box(bm, (0.0, 0.0, -3.75), (18.0, 18.0, 4.5), mat_idx=1)
    # Subtle matte low-contrast inlaid border around central crossing (not tell-bright).
    for dx in (-11.6, 11.6):
        _add_box(bm, (dx, 0.0, 0.015), (0.28, 22.8, 0.03), mat_idx=2)
    for dy in (-11.6, 11.6):
        _add_box(bm, (0.0, dy, 0.015), (22.8, 0.28, 0.03), mat_idx=2)
    meshes["span_central_dais"] = _finalize_mesh("span_central_dais", bm, [mats["floor"], mats["basalt"], mats["gold"]])

    # 2. Broad 24x24 gothic bridge deck + heavy arched basalt underside girders.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -0.75), (24.0, 24.0, 1.5), mat_idx=0)
    for dx in (-10.2, 0.0, 10.2):
        _add_box(bm, (dx, 0.0, -3.0), (2.2, 24.0, 3.2), mat_idx=1)
    for dy in (-8.0, 8.0):
        _add_box(bm, (0.0, dy, -4.4), (22.0, 2.0, 2.6), mat_idx=1)
    # Subtle matte-gold side border inlays along bridge edges (avoiding center road-stripe look).
    for dx in (-10.6, 10.6):
        _add_box(bm, (dx, 0.0, 0.012), (0.24, 22.8, 0.024), mat_idx=2)
    meshes["span_bridge_segment"] = _finalize_mesh("span_bridge_segment", bm, [mats["floor"], mats["basalt"], mats["gold"]])

    # 3. Simple flat dark visual shaft surface (Z=-6.0; visual depth only, zero pit geometry).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -0.25), (72.0, 72.0, 0.5), mat_idx=0)
    meshes["span_visual_shaft_plane"] = _finalize_mesh("span_visual_shaft_plane", bm, [mats["shaft"]])

    # 4. Sleek matte-gold low bridge rail (1.4 studs high <= 1.5 PR #94 cap).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.16), (0.50, 24.0, 0.32), mat_idx=1)   # Basalt curb
    _add_box(bm, (0.0, 0.0, 1.32), (0.22, 24.0, 0.16), mat_idx=0)   # Top matte gold rail at Z=1.40
    _add_box(bm, (0.0, 0.0, 0.78), (0.14, 24.0, 0.12), mat_idx=0)   # Mid rail
    for y in (-10.5, -5.25, 0.0, 5.25, 10.5):
        _add_box(bm, (0.0, y, 0.70), (0.28, 0.28, 1.40), mat_idx=1)  # Baluster posts
    meshes["span_bridge_rail"] = _finalize_mesh("span_bridge_rail", bm, [mats["gold"], mats["basalt"]])

    # 5. Low dais corner reliquary post (2.2 studs tall <= 2.5 max; breaks Cantor bolts).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.25), (2.2, 2.2, 0.50), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 1.25), (1.6, 1.6, 1.50), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 2.10), (2.0, 2.0, 0.20), mat_idx=2)
    meshes["span_reliquary_post"] = _finalize_mesh("span_reliquary_post", bm, [mats["niche"], mats["basalt"], mats["gold"]])

    # 6. Bridge-end gothic arch wall (24 x 2.4 x 24).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.5, 12.0), (24.0, 1.4, 24.0), mat_idx=0)
    for dx in (-10.5, 10.5):
        _add_box(bm, (dx, -0.4, 11.0), (2.2, 1.2, 22.0), mat_idx=1)
    _add_box(bm, (-4.5, -0.4, 20.6), (9.8, 1.2, 1.4), (0.0, -0.36, 0.0), mat_idx=1)
    _add_box(bm, (4.5, -0.4, 20.6), (9.8, 1.2, 1.4), (0.0, 0.36, 0.0), mat_idx=1)
    _add_box(bm, (0.0, -0.4, 23.2), (24.0, 1.4, 1.6), mat_idx=2)
    meshes["span_end_arch_wall"] = _finalize_mesh("span_end_arch_wall", bm, [mats["basalt"], mats["niche"], mats["edge"]])

    # 7. Dark outer corner shaft enclosure wall (24 x 2.0 x 24).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 9.0), (24.0, 2.0, 30.0), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 23.4), (24.0, 2.2, 1.2), mat_idx=1)
    meshes["span_outer_corner_wall"] = _finalize_mesh("span_outer_corner_wall", bm, [mats["basalt"], mats["edge"]])

    # 8. Full 24-stud closed south bridge-end wall & gothic gate (24 x 2.52 x 24, clear 10 x 12 opening).
    # Flanks close empty space on both sides of the gate; staggered depths eliminate coplanar Z-fighting.
    bm = bmesh.new()
    _add_box(bm, (-9.5, -0.2, 12.0), (5.0, 1.60, 24.0), mat_idx=0)     # West flank X in [-12, -7]
    _add_box(bm, (9.5, -0.2, 12.0), (5.0, 1.60, 24.0), mat_idx=0)      # East flank X in [+7, +12]
    _add_box(bm, (0.0, -0.2, 20.0), (14.2, 1.52, 8.0), mat_idx=0)      # Upper spandrel Z in [16, 24]
    _add_box(bm, (-6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)     # Inner Y_world = -33.6
    _add_box(bm, (6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)      # Inner Y_world = -33.6
    _add_box(bm, (0.0, 0.0, 14.0), (14.16, 2.52, 4.0), mat_idx=1)      # Proud lintel (zero Z-fight)
    _add_box(bm, (0.0, 0.0, 23.2), (24.16, 2.0, 1.6), mat_idx=1)       # Continuous top cornice
    meshes["span_south_gate"] = _finalize_mesh("span_south_gate", bm, [mats["basalt"], mats["edge"]])

    # 9. Empty stone reliquary niche & bier (PR #92/PR #94 set dressing, strictly NOT a loot chest).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.35), (4.6, 2.0, 0.70), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 1.05), (4.2, 1.7, 0.70), mat_idx=1)
    _add_box(bm, (0.0, 0.65, 1.65), (4.6, 0.5, 1.10), mat_idx=0)
    meshes["span_reliquary_niche_bier"] = _finalize_mesh("span_reliquary_niche_bier", bm, [mats["niche"], mats["basalt"]])

    # 10. Overhead gothic cross-vault rib (Z = 0..4 relative to Z=24 placement -> Z = 24..28).
    # Central boss keystone overlaps cleanly into diagonal ribs (Z = 1.8..3.0, zero vertical gap).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 1.8), (24.0, 1.6, 1.4), (0.0, 0.0, math.radians(45.0)), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 1.8), (24.0, 1.6, 1.4), (0.0, 0.0, math.radians(-45.0)), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 2.4), (2.8, 2.8, 1.6), mat_idx=1)  # Central vault boss overlapping ribs
    meshes["span_cross_vault_rib"] = _finalize_mesh("span_cross_vault_rib", bm, [mats["basalt"], mats["edge"]])

    return meshes


def _safe_gltf_export(filepath: Path, objs: Sequence[Any]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    rna_props = bpy.ops.export_scene.gltf.get_rna_type().properties
    kwargs: dict[str, Any] = {
        "filepath": str(filepath),
        "export_format": "GLB",
        "use_selection": True,
        "export_yup": True,
        "export_apply": True,
    }
    if "export_materials" in rna_props:
        kwargs["export_materials"] = "EXPORT"
    bpy.ops.export_scene.gltf(**kwargs)


def generate(out_dir: Path, seed: int = 2026, render: bool = False, export_fbx: bool = False) -> dict[str, Any]:
    if not HAS_BLENDER:
        raise RuntimeError(
            "Run inside Blender 4.x: blender --background --factory-startup --python-exit-code 1 "
            "--python assets/blender/gemini/reliquary_span_kit.py -- [args]"
        )

    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24

    mats = {
        "floor": _make_mat("SpanFloorSlate", PALETTE["floor_slate"], roughness=0.92, metallic=0.02),
        "basalt": _make_mat("SpanUndersideBasalt", PALETTE["underside_basalt"], roughness=0.88, metallic=0.04),
        "shaft": _make_mat("SpanShaftDark", PALETTE["shaft_dark"], roughness=0.96, metallic=0.0),
        "niche": _make_mat("SpanNicheRock", PALETTE["niche_post_rock"], roughness=0.84, metallic=0.05),
        "gold": _make_mat("SpanRailGold", PALETTE["rail_gold"], roughness=0.46, metallic=0.72),
        "edge": _make_mat("SpanArchEdge", PALETTE["arch_edge"], roughness=0.82, metallic=0.06),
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

    # Separate simple greybox CollisionProxies (floor cross, 4.5-stud edge walls, posts, outer walls).
    # Hidden in renders and viewports so Proxy_Floor_NS/EW never Z-fight or darken bridge floors!
    cols["CollisionProxies"].hide_render = True
    for pname, center, size in COLLISION_PROXIES:
        bm = bmesh.new()
        _add_box(bm, center, size)
        pmesh = _finalize_mesh(pname, bm, [])
        pobj = bpy.data.objects.new(pname, pmesh)
        pobj.hide_render = True
        pobj.hide_viewport = True
        cols["CollisionProxies"].objects.link(pobj)

    if total_tris > BUDGET["maxEnvironmentTriangles"]:
        raise ValueError(f"Reliquary Span triangle budget exceeded: {total_tris} > {BUDGET['maxEnvironmentTriangles']}")

    exports_dir = out_dir / "exports"
    kit_dir = exports_dir / "kit"
    exports_dir.mkdir(parents=True, exist_ok=True)
    kit_dir.mkdir(parents=True, exist_ok=True)

    blend_path = exports_dir / f"{ASSET_ID}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    # Export VisualRoom + LoreProps to roomGlb, and RoofVisual strictly to roofGlb.
    roof_names = {r.name for r in cols["RoofVisual"].objects}
    room_only_objects = [o for o in visual_objects if o.name not in roof_names]
    roof_objects = list(cols["RoofVisual"].objects)

    room_glb = exports_dir / f"{ASSET_ID}.glb"
    _safe_gltf_export(room_glb, room_only_objects)

    roof_glb = exports_dir / f"{ASSET_ID}_roof.glb"
    _safe_gltf_export(roof_glb, roof_objects)

    kit_files: dict[str, str] = {}
    for mod in MODULAR_CATALOG:
        temp_obj = bpy.data.objects.new(mod.module_id, meshes[mod.module_id])
        scene.collection.objects.link(temp_obj)
        piece_glb = kit_dir / f"{mod.module_id}.glb"
        _safe_gltf_export(piece_glb, [temp_obj])
        kit_files[mod.module_id] = str(piece_glb)
        if export_fbx:
            bpy.ops.object.select_all(action="DESELECT")
            temp_obj.select_set(True)
            bpy.context.view_layer.objects.active = temp_obj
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
        world = bpy.data.worlds.new("ReliquarySpanWorld")
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = _hex_rgba("#2C2638")
            bg.inputs["Strength"].default_value = 0.78
        scene.world = world

        for lname, loc, energy, col_hex in (
            ("WardenCenterRim", (0.0, 0.0, 18.0), 2200.0, "#EFE4D4"),
            ("CantorWestMarker", (-24.0, 0.0, 16.0), 1200.0, "#B49CE0"),
            ("CantorEastMarker", (24.0, 0.0, 16.0), 1200.0, "#B49CE0"),
        ):
            ld = bpy.data.lights.new(lname, type="AREA")
            ld.energy = energy
            ld.size = 10.0
            ld.color = _hex_rgba(col_hex)[:3]
            lo = bpy.data.objects.new(lname, ld)
            lo.location = loc
            scene.collection.objects.link(lo)

        cam_data = bpy.data.cameras.new("SpanCamera")
        cam_obj = bpy.data.objects.new("SpanCamera", cam_data)
        scene.collection.objects.link(cam_obj)
        scene.camera = cam_obj
        scene.render.resolution_x = 1280
        scene.render.resolution_y = 720

        # 1. Perspective from south entrance (-Y) looking north (+Y / Roblox -Z) across central dais.
        cam_data.type = "PERSP"
        cam_data.lens = 28.0
        cam_obj.location = (0.0, -31.0, 8.5)
        cam_obj.rotation_euler = (Vector((0.0, 8.0, 2.5)) - Vector((0.0, -31.0, 8.5))).to_track_quat("-Z", "Y").to_euler()
        persp_path = renders_dir / f"{ASSET_ID}_south_entry_perspective.png"
        scene.render.filepath = str(persp_path)
        bpy.ops.render.render(write_still=True)
        renders["southEntryPerspective"] = str(persp_path)

        # 2. Top-down orthographic layout render (hide RoofVisual).
        for obj in cols["RoofVisual"].objects:
            obj.hide_render = True
        cam_data.type = "ORTHO"
        cam_data.ortho_scale = 82.0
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
    parser = argparse.ArgumentParser(description="Generate Floor 3 Reliquary Span modular gothic kit in Blender 4.x.")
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
