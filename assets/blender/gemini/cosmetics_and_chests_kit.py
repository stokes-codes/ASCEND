"""Deterministic Blender 4.x/5.x Python (bpy + bmesh) generator for ART-05:
Earned-Gold Cosmetics (PR #94 COSMETIC_CONCEPTS.md) & Fixed-Content Earned Reward Chest.

PROPOSED VISUAL PROTOTYPES ONLY — NOT IMPORTED OR WIRED INTO RUNTIME.
- Zero gameplay advantage, zero combat/economy/shop wiring, zero RNG/lootboxes.
- All 6 cosmetics strictly match PR #94 COSMETIC_CONCEPTS.md:
  * visualOnly, massless, CanCollide/CanQuery/CanTouch = false
  * Zero Neon, zero emission, zero particles/trails/lights/audio/floor markings
  * Shared 512x512 color atlas concept noted; matte/fabric/leather/matte-metal materials
  * Mobile rule: hide detail beyond 60 studs
- Earned Reward Chest matches docs/ECONOMY.md:
  * Fixed known contents only (visual shell only — no loot table or prompt logic)
  * 4 visual MeshParts (ChestBase, ChestLid, ChestLockSigil, ChestInteriorGlow)
    + 1 hidden simple collision proxy (Proxy_ChestCollision)
  * ChestLid origin sits at rear hinge (0.0, 0.72, 1.05); rotating X by -92 deg opens up/back
  * Untextured tintable MeshParts (ChestLockSigil, ChestInteriorGlow) export PURE WHITE
    (#FFFFFF, emission 0.0) because Roblox multiplies mesh color by Part.Color.
    Resting Part.Color variants are stored in the manifest and kept >= 120 RGB distance
    from hostile tellGold (#F5C542).

Blender 4.x/5.x rules enforced:
- Never uses removed mesh.use_auto_smooth.
- Never uses global bmesh.ops.recalc_face_normals; enforces per-primitive convex outward normals.
- Hides CollisionProxies in both renders and viewports and excludes them from visual .glb exports.

Usage (Blender 4.x/5.x headless):
    blender --background --factory-startup --python-exit-code 1 \\
        --python assets/blender/gemini/cosmetics_and_chests_kit.py -- \\
        --out-dir /tmp/ascend-test/art05_v1 --seed 2026 --only all --chest-state closed

Plain Python 3 offline inspection (no Blender required):
    python3 assets/blender/gemini/cosmetics_and_chests_kit.py --print-manifest-json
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


ASSET_SUITE_ID = "art05_cosmetics_and_chests_v1"
HOSTILE_TELL_GOLD_HEX = "#F5C542"
MIN_TELL_GOLD_RGB_DISTANCE = 120.0
MOBILE_HIDE_DISTANCE_STUDS = 60

CHEST_HINGE_BLENDER = (0.0, 0.72, 1.05)
CHEST_HINGE_ROBLOX = (0.0, 1.05, -0.72)  # (X, Z, -Y)
CHEST_OPEN_ANGLE_DEG = -92.0  # Right-hand rule around +X: swings front (-Y) up to +Z
CHEST_TOTAL_TRIANGLE_BUDGET = 1400

CHEST_PART_BUDGETS = {
    "ChestBase": 650,
    "ChestLid": 550,
    "ChestLockSigil": 120,
    "ChestInteriorGlow": 40,
}

CHEST_RESTING_PART_COLORS = {
    "standardEarned": "#966EDC",   # Sanctuary Amethyst (~201 RGB dist from #F5C542)
    "milestoneEarned": "#8E7546",  # Aged Bronze (~130 RGB dist from #F5C542)
    "sanctuaryAccent": "#6A8A9E",  # Sanctuary Steel-Blue (~177 RGB dist from #F5C542)
}

CHEST_PALETTE = {
    "ironwood": "#2B2832",
    "slate_trim": "#48454C",
    "muted_bronze": "#8E7546",
    "tintable_export": "#FFFFFF",
}


@dataclass(frozen=True)
class CosmeticSpec:
    id: str
    display_name: str
    glb_name: str
    mesh_parts: tuple[str, ...]
    attachments: tuple[str, ...]
    attachment_offset: tuple[float, float, float]
    material: str
    size_whd_studs: tuple[float, float, float]  # (W, H, D) matching PR #94 table
    palette: tuple[str, ...]
    triangle_budget: int
    planned_tris: int
    note: str


COSMETIC_SPECS: tuple[CosmeticSpec, ...] = (
    CosmeticSpec(
        id="pilgrim_stitch",
        display_name="Pilgrim Stitch",
        glb_name="pilgrim_stitch.glb",
        mesh_parts=("PilgrimStitch",),
        attachments=("BodyFrontAttachment",),
        attachment_offset=(0.0, 0.0, 0.0),
        material="Fabric",
        size_whd_studs=(0.80, 0.80, 0.05),
        palette=("#3A2A5C", "#C4963E", "#D8D0C2"),
        triangle_budget=100,
        planned_tris=48,
        note="Square cloth patch with stitched triangular mountain motif; broad shapes for mobile.",
    ),
    CosmeticSpec(
        id="ashen_cuffs",
        display_name="Ashen Cuffs",
        glb_name="ashen_cuffs.glb",
        mesh_parts=("LeftCuff", "RightCuff"),
        attachments=("LeftWristRigAttachment", "RightWristRigAttachment"),
        attachment_offset=(0.0, 0.0, 0.0),
        material="Leather",
        size_whd_studs=(0.90, 0.35, 0.90),
        palette=("#2D2B30", "#8E86A0", "#C4963E"),
        triangle_budget=240,
        planned_tris=192,
        note="Matching close-fitting wrist bands with muted vertical stitching; hands stay uncovered.",
    ),
    CosmeticSpec(
        id="keepers_knot",
        display_name="Keeper's Knot",
        glb_name="keepers_knot.glb",
        mesh_parts=("KeepersKnot",),
        attachments=("WaistFrontAttachment",),
        attachment_offset=(0.0, 0.0, 0.0),
        material="Fabric",
        size_whd_studs=(0.70, 0.60, 0.15),
        palette=("#5C4A6E", "#A89F91", "#3A2A5C"),
        triangle_budget=300,
        planned_tris=108,
        note="Small double-loop waist knot inspired by the Keeper's robe tie; zero lantern or glow.",
    ),
    CosmeticSpec(
        id="quiet_bell_pin",
        display_name="Quiet Bell Pin",
        glb_name="quiet_bell_pin.glb",
        mesh_parts=("QuietBellPin",),
        attachments=("BodyFrontAttachment",),
        attachment_offset=(0.50, 0.0, 0.0),
        material="Metal",
        size_whd_studs=(0.45, 0.55, 0.15),
        palette=("#8B7355", "#C4963E", "#2A2833"),
        triangle_budget=200,
        planned_tris=88,
        note="Small flat matte silent bell pin offset 0.5 studs toward right shoulder; no shine or audio.",
    ),
    CosmeticSpec(
        id="stair_sigil",
        display_name="Stair Sigil",
        glb_name="stair_sigil.glb",
        mesh_parts=("StairSigil",),
        attachments=("BodyBackAttachment",),
        attachment_offset=(0.0, 0.0, 0.0),
        material="Fabric",
        size_whd_studs=(1.20, 1.40, 0.05),
        palette=("#26242A", "#966EDC", "#A89F91"),
        triangle_budget=100,
        planned_tris=64,
        note="Flat oval-ish back patch showing an ascending stair; no raised frame.",
    ),
    CosmeticSpec(
        id="hearthweave_hem",
        display_name="Hearthweave Hem",
        glb_name="hearthweave_hem.glb",
        mesh_parts=("HearthweaveHem",),
        attachments=("WaistBackAttachment",),
        attachment_offset=(0.0, 0.0, 0.0),
        material="Fabric",
        size_whd_studs=(1.80, 0.80, 0.08),
        palette=("#3A2A5C", "#6D5B78", "#A89F91"),
        triangle_budget=200,
        planned_tris=84,
        note="Short rear waist panel with woven chevron pattern; ends above mid-thigh.",
    ),
)


CHEST_PARTS_META = (
    {
        "name": "ChestBase",
        "pivotBlender": [0.0, 0.0, 0.0],
        "budget": CHEST_PART_BUDGETS["ChestBase"],
        "plannedTris": 252,
        "untextured": False,
        "exportColorHex": None,
        "emission": 0.0,
    },
    {
        "name": "ChestLid",
        "pivotBlender": list(CHEST_HINGE_BLENDER),
        "budget": CHEST_PART_BUDGETS["ChestLid"],
        "plannedTris": 192,
        "untextured": False,
        "exportColorHex": None,
        "emission": 0.0,
    },
    {
        "name": "ChestLockSigil",
        "pivotBlender": [0.0, -0.78, 1.02],
        "budget": CHEST_PART_BUDGETS["ChestLockSigil"],
        "plannedTris": 36,
        "untextured": True,
        "exportColorHex": "#FFFFFF",
        "emission": 0.0,
        "restingPartColorVariants": CHEST_RESTING_PART_COLORS,
    },
    {
        "name": "ChestInteriorGlow",
        "pivotBlender": [0.0, 0.0, 0.90],
        "budget": CHEST_PART_BUDGETS["ChestInteriorGlow"],
        "plannedTris": 12,
        "untextured": True,
        "exportColorHex": "#FFFFFF",
        "emission": 0.0,
        "restingPartColorVariants": CHEST_RESTING_PART_COLORS,
    },
)


def hex_to_rgb(hex_color: str) -> tuple[float, float, float]:
    h = hex_color.lstrip("#")
    return tuple(int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4))  # type: ignore[return-value]


def hex_to_rgba(hex_color: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    r, g, b = hex_to_rgb(hex_color)
    return (r, g, b, alpha)


def rgb_distance(hex_a: str, hex_b: str) -> float:
    ha, hb = hex_a.lstrip("#"), hex_b.lstrip("#")
    return math.sqrt(sum((int(ha[i : i + 2], 16) - int(hb[i : i + 2], 16)) ** 2 for i in (0, 2, 4)))


def manifest_summary() -> dict[str, Any]:
    """Plain-Python manifest usable both offline and inside Blender exports."""
    cosmetics_out = []
    for spec in COSMETIC_SPECS:
        cosmetics_out.append(
            {
                "id": spec.id,
                "displayName": spec.display_name,
                "glb": spec.glb_name,
                "meshParts": list(spec.mesh_parts),
                "partCount": len(spec.mesh_parts),
                "attachments": list(spec.attachments),
                "attachmentOffset": list(spec.attachment_offset),
                "material": spec.material,
                "sizeWHDStuds": list(spec.size_whd_studs),
                "palette": list(spec.palette),
                "triangleBudget": spec.triangle_budget,
                "plannedTriangles": spec.planned_tris,
                "note": spec.note,
                "constraints": {
                    "visualOnly": True,
                    "canCollide": False,
                    "canQuery": False,
                    "canTouch": False,
                    "massless": True,
                    "hideBeyondStuds": MOBILE_HIDE_DISTANCE_STUDS,
                    "zeroCombatAdvantage": True,
                    "zeroNeon": True,
                    "zeroEmission": True,
                    "zeroParticlesLightsAudio": True,
                    "sharedColorAtlas": "512x512",
                    "maxDrawCalls": len(spec.mesh_parts),
                },
            }
        )

    total_chest_planned = sum(int(p["plannedTris"]) for p in CHEST_PARTS_META)
    return {
        "schemaVersion": 1,
        "suiteId": ASSET_SUITE_ID,
        "taskId": "ART-05",
        "status": "PROPOSED_VISUAL_PROTOTYPE_NOT_IMPORTED",
        "runtimeGameplayChanges": False,
        "shopOrEconomyWiring": False,
        "units": {
            "blenderUnit": "1 Roblox stud",
            "blenderUp": "Z",
            "gltfUp": "Y",
            "robloxFromBlender": "(X, Z, -Y)",
        },
        "hostileTellGoldHex": HOSTILE_TELL_GOLD_HEX,
        "minTellGoldRgbDistance": MIN_TELL_GOLD_RGB_DISTANCE,
        "cosmetics": cosmetics_out,
        "earnedRewardChest": {
            "id": "earned_reward_chest",
            "glb": "earned_reward_chest.glb",
            "footprintWHDStuds": [2.40, 1.60, 1.50],
            "boundsMinBlender": [-1.20, -0.75, 0.0],
            "boundsMaxBlender": [1.20, 0.75, 1.60],
            "seatedFloorZ": 0.0,
            "hingePivotBlender": list(CHEST_HINGE_BLENDER),
            "hingePivotRoblox": list(CHEST_HINGE_ROBLOX),
            "lidOpenRotationXDeg": CHEST_OPEN_ANGLE_DEG,
            "lidOpenAxis": "X",
            "triangleBudget": CHEST_TOTAL_TRIANGLE_BUDGET,
            "plannedTotalTriangles": total_chest_planned,
            "parts": list(CHEST_PARTS_META),
            "collisionProxy": {
                "name": "Proxy_ChestCollision",
                "collection": "CollisionProxies",
                "centerBlender": [0.0, 0.0, 0.80],
                "sizeBlender": [2.40, 1.50, 1.60],
                "hiddenInRender": True,
                "hiddenInViewport": True,
                "excludedFromVisualGlb": True,
            },
            "restingPartColorVariants": dict(CHEST_RESTING_PART_COLORS),
            "progressionVfxPairing": "PR #97 ProgressionEffects (client-side only; not wired here)",
            "constraints": {
                "visualOnly": True,
                "fixedContentOnly": True,
                "noRandomnessOrLootbox": True,
                "noPaidCurrency": True,
                "zeroEmissionOnExport": True,
            },
        },
    }


def _enforce_outward_normals(faces: Sequence[Any], center: Sequence[float]) -> None:
    """Flip any face whose normal points inward relative to the convex primitive center."""
    cx, cy, cz = center
    c_vec = Vector((cx, cy, cz))
    for f in faces:
        f.normal_update()
        out_vec = f.calc_center_median() - c_vec
        if out_vec.length > 1e-8 and f.normal.dot(out_vec) < 0.0:
            f.normal_flip()


def _xform_matrix(center: tuple[float, float, float], rot: tuple[float, float, float]) -> Any:
    return Matrix.Translation(Vector(center)) @ Euler(rot, "XYZ").to_matrix().to_4x4()


def _add_box(
    bm: Any,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
) -> list[Any]:
    sx, sy, sz = size
    mat = _xform_matrix(center, rot) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = ret["verts"]
    vert_set = set(verts)
    faces = [f for f in bm.faces if all(v in vert_set for v in f.verts)]
    for f in faces:
        f.material_index = mat_idx
        f.smooth = False
    _enforce_outward_normals(faces, center)
    return faces


def _add_prism(
    bm: Any,
    center: tuple[float, float, float],
    radius_x: float,
    radius_z: float,
    depth_y: float,
    sides: int = 8,
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
) -> list[Any]:
    """Create a convex N-sided flat prism oriented facing -Y/+Y (thickness along Y)."""
    mat = _xform_matrix(center, rot)
    half_y = depth_y * 0.5
    front_ring = []
    back_ring = []
    for i in range(sides):
        ang = (2.0 * math.pi * i) / sides
        x = radius_x * math.cos(ang)
        z = radius_z * math.sin(ang)
        front_ring.append(bm.verts.new(mat @ Vector((x, -half_y, z))))
        back_ring.append(bm.verts.new(mat @ Vector((x, half_y, z))))
    faces = []
    faces.append(bm.faces.new(front_ring))
    faces.append(bm.faces.new(list(reversed(back_ring))))
    for i in range(sides):
        j = (i + 1) % sides
        faces.append(bm.faces.new([front_ring[i], back_ring[i], back_ring[j], front_ring[j]]))
    for f in faces:
        f.material_index = mat_idx
        f.smooth = False
    _enforce_outward_normals(faces, center)
    return faces


def _add_frustum(
    bm: Any,
    center: tuple[float, float, float],
    bottom_rx: float,
    bottom_ry: float,
    top_rx: float,
    top_ry: float,
    height_z: float,
    sides: int = 6,
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
) -> list[Any]:
    """Create a convex N-sided tapered frustum extruded along Z centered at `center`."""
    mat = _xform_matrix(center, rot)
    hz = height_z * 0.5
    bot_ring = []
    top_ring = []
    for i in range(sides):
        ang = (2.0 * math.pi * i) / sides + (math.pi / sides if sides == 4 else 0.0)
        ca, sa = math.cos(ang), math.sin(ang)
        bot_ring.append(bm.verts.new(mat @ Vector((bottom_rx * ca, bottom_ry * sa, -hz))))
        top_ring.append(bm.verts.new(mat @ Vector((top_rx * ca, top_ry * sa, hz))))
    faces = []
    faces.append(bm.faces.new(list(reversed(bot_ring))))
    faces.append(bm.faces.new(top_ring))
    for i in range(sides):
        j = (i + 1) % sides
        faces.append(bm.faces.new([bot_ring[i], bot_ring[j], top_ring[j], top_ring[i]]))
    for f in faces:
        f.material_index = mat_idx
        f.smooth = False
    _enforce_outward_normals(faces, center)
    return faces


def _add_triangular_patch(
    bm: Any,
    center: tuple[float, float, float],
    base_width_x: float,
    height_z: float,
    depth_y: float,
    mat_idx: int = 0,
) -> list[Any]:
    """Create a convex triangular motif prism facing -Y/+Y centered at `center`."""
    cx, cy, cz = center
    hx = base_width_x * 0.5
    hz = height_z * 0.5
    hy = depth_y * 0.5
    pts_2d = [(-hx, -hz), (hx, -hz), (0.0, hz)]
    front = [bm.verts.new((cx + px, cy - hy, cz + pz)) for px, pz in pts_2d]
    back = [bm.verts.new((cx + px, cy + hy, cz + pz)) for px, pz in pts_2d]
    faces = [
        bm.faces.new(front),
        bm.faces.new(list(reversed(back))),
    ]
    for i in range(3):
        j = (i + 1) % 3
        faces.append(bm.faces.new([front[i], back[i], back[j], front[j]]))
    for f in faces:
        f.material_index = mat_idx
        f.smooth = False
    _enforce_outward_normals(faces, center)
    return faces


def _add_arc_wedge(
    bm: Any,
    inner_r: float,
    outer_r: float,
    height_z: float,
    angle_start_deg: float,
    angle_end_deg: float,
    mat_idx: int = 0,
) -> list[Any]:
    """Create a convex annular wedge around Z axis so cuff outer radius stays strictly exact."""
    a0 = math.radians(angle_start_deg)
    a1 = math.radians(angle_end_deg)
    hz = height_z * 0.5
    pts = [
        (inner_r * math.cos(a0), inner_r * math.sin(a0)),
        (outer_r * math.cos(a0), outer_r * math.sin(a0)),
        (outer_r * math.cos(a1), outer_r * math.sin(a1)),
        (inner_r * math.cos(a1), inner_r * math.sin(a1)),
    ]
    bot = [bm.verts.new((x, y, -hz)) for x, y in pts]
    top = [bm.verts.new((x, y, hz)) for x, y in pts]
    faces = [
        bm.faces.new(list(reversed(bot))),
        bm.faces.new(top),
    ]
    for i in range(4):
        j = (i + 1) % 4
        faces.append(bm.faces.new([bot[i], bot[j], top[j], top[i]]))
    all_verts = bot + top
    center = tuple(sum(v.co[c] for v in all_verts) / len(all_verts) for c in range(3))
    for f in faces:
        f.material_index = mat_idx
        f.smooth = False
    _enforce_outward_normals(faces, center)
    return faces


def _make_mat(name: str, hex_color: str, roughness: float, metallic: float) -> Any:
    """Create matte/fabric/leather/matte-metal Principled BSDF with ZERO emission."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is None:
        bsdf = mat.node_tree.nodes.new(type="ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = 0.0
    if "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = (0.0, 0.0, 0.0, 1.0)
    return mat


def _finalize_obj(name: str, bm: Any, mats: Sequence[Any], collection: Any, location: tuple[float, float, float] = (0.0, 0.0, 0.0)) -> tuple[Any, int]:
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    mesh.calc_loop_triangles()
    tri_count = len(mesh.loop_triangles)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    collection.objects.link(obj)
    return obj, tri_count


def _build_pilgrim_stitch(col: Any) -> tuple[list[Any], int]:
    mats = [
        _make_mat("PilgrimCloth", "#3A2A5C", 0.92, 0.0),
        _make_mat("PilgrimGold", "#C4963E", 0.78, 0.05),
        _make_mat("PilgrimThread", "#D8D0C2", 0.90, 0.0),
    ]
    bm = bmesh.new()
    # Backing square cloth: 0.80 x 0.80 x 0.036 (Y in [-0.011, 0.025])
    _add_box(bm, (0.0, 0.007, 0.0), (0.80, 0.036, 0.80), mat_idx=0)
    # Outer mountain triangle (overlaps backing Y in [-0.025, 0.003])
    _add_triangular_patch(bm, (-0.06, -0.011, -0.06), 0.56, 0.48, 0.028, mat_idx=1)
    # Secondary mountain ridge overlapping right flank
    _add_triangular_patch(bm, (0.16, -0.009, -0.10), 0.34, 0.32, 0.024, mat_idx=1)
    # Pale peak highlight overlapping apex
    _add_triangular_patch(bm, (-0.06, -0.013, 0.08), 0.24, 0.20, 0.024, mat_idx=2)
    # Stitched lower horizon bar
    _add_box(bm, (0.0, -0.011, -0.29), (0.64, 0.024, 0.06), mat_idx=2)
    obj, tris = _finalize_obj("PilgrimStitch", bm, mats, col)
    return [obj], tris


def _build_single_cuff(name: str, col: Any, mats: Sequence[Any]) -> tuple[Any, int]:
    bm = bmesh.new()
    # 6 overlapping annular wedges around Z: outer R=0.45 -> diameter 0.90 exact, height 0.35 exact.
    # Stagger alternate wedge heights by 0.008 so overlapping tops/bottoms never Z-fight.
    for i in range(6):
        a0 = i * 60.0 - 2.0
        a1 = (i + 1) * 60.0 + 2.0
        h = 0.35 if i % 2 == 0 else 0.334
        _add_arc_wedge(bm, 0.36, 0.45, h, a0, a1, mat_idx=0)
    # 2 vertical muted stitch strips inset vertically by 0.02 from cuff top/bottom (zero coplanar Z-fight).
    _add_box(bm, (0.0, -0.412, 0.0), (0.06, 0.064, 0.30), mat_idx=2)
    _add_box(bm, (0.0, 0.412, 0.0), (0.06, 0.064, 0.30), mat_idx=1)
    return _finalize_obj(name, bm, mats, col)


def _build_ashen_cuffs(col: Any) -> tuple[list[Any], int]:
    mats = [
        _make_mat("AshenLeather", "#2D2B30", 0.86, 0.02),
        _make_mat("AshenSlate", "#8E86A0", 0.82, 0.02),
        _make_mat("AshenStitch", "#C4963E", 0.72, 0.08),
    ]
    left, lt = _build_single_cuff("LeftCuff", col, mats)
    right, rt = _build_single_cuff("RightCuff", col, mats)
    right.location = Vector((1.40, 0.0, 0.0))  # visual preview separation only; rigged at wrist attachment
    return [left, right], lt + rt


def _build_keepers_knot(col: Any) -> tuple[list[Any], int]:
    mats = [
        _make_mat("KnotFabric", "#5C4A6E", 0.92, 0.0),
        _make_mat("KnotCord", "#A89F91", 0.88, 0.0),
        _make_mat("KnotCore", "#3A2A5C", 0.94, 0.0),
    ]
    bm = bmesh.new()
    # Central knot core (bounds fit 0.70 x 0.60 x 0.15)
    _add_box(bm, (0.0, 0.0, 0.08), (0.18, 0.15, 0.18), mat_idx=2)
    # Double side loops (left & right, angled slightly up)
    _add_box(bm, (-0.21, 0.0, 0.13), (0.28, 0.12, 0.15), (0.0, -0.22, 0.0), mat_idx=0)
    _add_box(bm, (0.21, 0.0, 0.13), (0.28, 0.12, 0.15), (0.0, 0.22, 0.0), mat_idx=0)
    # Inner knot wrap accents
    _add_box(bm, (-0.19, -0.01, 0.13), (0.12, 0.12, 0.07), (0.0, -0.22, 0.0), mat_idx=1)
    _add_box(bm, (0.19, -0.01, 0.13), (0.12, 0.12, 0.07), (0.0, 0.22, 0.0), mat_idx=1)
    # Top/bottom horizontal binding wraps
    _add_box(bm, (0.0, -0.01, 0.15), (0.20, 0.13, 0.04), mat_idx=1)
    _add_box(bm, (0.0, -0.01, 0.01), (0.20, 0.13, 0.04), mat_idx=1)
    # Short hanging tapered ribbon tails (down to Z=-0.30)
    _add_frustum(bm, (-0.10, 0.0, -0.14), 0.07, 0.045, 0.045, 0.04, 0.32, sides=4, rot=(0.0, 0.18, 0.0), mat_idx=0)
    _add_frustum(bm, (0.10, 0.0, -0.14), 0.07, 0.045, 0.045, 0.04, 0.32, sides=4, rot=(0.0, -0.18, 0.0), mat_idx=0)
    obj, tris = _finalize_obj("KeepersKnot", bm, mats, col)
    return [obj], tris


def _build_quiet_bell_pin(col: Any) -> tuple[list[Any], int]:
    # Matte metal (roughness >= 0.45, zero bloom, zero emission)
    mats = [
        _make_mat("BellBronze", "#8B7355", 0.56, 0.58),
        _make_mat("BellRim", "#C4963E", 0.48, 0.62),
        _make_mat("BellClapper", "#2A2833", 0.68, 0.35),
    ]
    bm = bmesh.new()
    # Flat tapered bell body (height 0.34, Z in [-0.14, 0.20])
    _add_frustum(bm, (0.0, 0.0, 0.03), 0.19, 0.06, 0.09, 0.05, 0.34, sides=6, mat_idx=0)
    # Flared bottom lip (Z in [-0.20, -0.10])
    _add_frustum(bm, (0.0, 0.0, -0.15), 0.225, 0.075, 0.18, 0.06, 0.10, sides=6, mat_idx=1)
    # Top bail collar & loop (Z in [0.17, 0.275])
    _add_box(bm, (0.0, 0.0, 0.20), (0.12, 0.07, 0.06), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 0.245), (0.09, 0.06, 0.06), mat_idx=0)
    # Matte dark silent clapper bead protruding to Z=-0.275
    _add_box(bm, (0.0, 0.0, -0.225), (0.09, 0.08, 0.10), mat_idx=2)
    # Subtle front vertical rib
    _add_box(bm, (0.0, -0.025, 0.02), (0.05, 0.08, 0.30), mat_idx=1)
    obj, tris = _finalize_obj("QuietBellPin", bm, mats, col)
    return [obj], tris


def _build_stair_sigil(col: Any) -> tuple[list[Any], int]:
    mats = [
        _make_mat("SigilBacking", "#26242A", 0.92, 0.0),
        _make_mat("SigilViolet", "#966EDC", 0.86, 0.0),
        _make_mat("SigilTrim", "#A89F91", 0.88, 0.0),
    ]
    bm = bmesh.new()
    # Flat 8-sided oval medallion: 1.20 x 1.40 x 0.034 (28 tris)
    _add_prism(bm, (0.0, 0.008, 0.0), 0.60, 0.70, 0.034, sides=8, mat_idx=0)
    # 3 overlapping ascending stair-step bars on front face (36 tris)
    _add_box(bm, (-0.18, -0.011, -0.22), (0.34, 0.028, 0.16), mat_idx=1)
    _add_box(bm, (0.00, -0.011, -0.04), (0.36, 0.028, 0.24), mat_idx=1)
    _add_box(bm, (0.18, -0.011, 0.18), (0.34, 0.028, 0.24), mat_idx=2)
    obj, tris = _finalize_obj("StairSigil", bm, mats, col)
    return [obj], tris


def _build_hearthweave_hem(col: Any) -> tuple[list[Any], int]:
    mats = [
        _make_mat("HearthBase", "#3A2A5C", 0.92, 0.0),
        _make_mat("HearthChevron", "#6D5B78", 0.88, 0.0),
        _make_mat("HearthTrim", "#A89F91", 0.86, 0.0),
    ]
    bm = bmesh.new()
    # Rear waist cloth panel: 1.80 x 0.80 x 0.05 (Y in [-0.01, 0.04])
    _add_box(bm, (0.0, 0.015, 0.0), (1.80, 0.05, 0.76), mat_idx=0)
    # Top waistband and lower hem border
    _add_box(bm, (0.0, 0.006, 0.35), (1.80, 0.068, 0.10), mat_idx=1)
    _add_box(bm, (0.0, 0.006, -0.34), (1.80, 0.068, 0.12), mat_idx=2)
    # 4 overlapping V-chevron woven strips across front face
    _add_box(bm, (-0.36, -0.014, -0.02), (0.78, 0.052, 0.10), (0.0, 0.28, 0.0), mat_idx=1)
    _add_box(bm, (0.36, -0.014, -0.02), (0.78, 0.052, 0.10), (0.0, -0.28, 0.0), mat_idx=1)
    _add_box(bm, (-0.36, -0.014, 0.14), (0.72, 0.052, 0.07), (0.0, 0.28, 0.0), mat_idx=2)
    _add_box(bm, (0.36, -0.014, 0.14), (0.72, 0.052, 0.07), (0.0, -0.28, 0.0), mat_idx=2)
    obj, tris = _finalize_obj("HearthweaveHem", bm, mats, col)
    return [obj], tris


def _build_earned_reward_chest(col_visual: Any, col_proxy: Any, chest_state: str = "closed") -> tuple[list[Any], dict[str, int]]:
    ironwood = _make_mat("ChestIronwood", CHEST_PALETTE["ironwood"], 0.84, 0.04)
    slate = _make_mat("ChestSlateTrim", CHEST_PALETTE["slate_trim"], 0.72, 0.38)
    bronze = _make_mat("ChestMutedBronze", CHEST_PALETTE["muted_bronze"], 0.48, 0.68)
    white_tint = _make_mat("ChestPureWhiteTintable", CHEST_PALETTE["tintable_export"], 0.55, 0.0)

    measured: dict[str, int] = {}

    # 1. ChestBase (pivot 0, 0, 0; flush at Z=0.0; hollow top recess Z=0.88..1.05; >=0.02 offsets on overlaps)
    bm_base = bmesh.new()
    # Solid lower core (Z in [0.02, 0.88]; plinth carries exact floor seat Z=0.0)
    _add_box(bm_base, (0.0, 0.0, 0.45), (2.20, 1.34, 0.86), mat_idx=0)
    # Plinth skirt flush at Z=0.0 (Z in [0.0, 0.14])
    _add_box(bm_base, (0.0, 0.0, 0.07), (2.34, 1.44, 0.14), mat_idx=1)
    # 4 overlapping upper perimeter walls (staggered depths & heights so zero coplanar faces)
    _add_box(bm_base, (-1.01, 0.0, 0.945), (0.18, 1.30, 0.21), mat_idx=0)
    _add_box(bm_base, (1.01, 0.0, 0.945), (0.18, 1.30, 0.21), mat_idx=0)
    _add_box(bm_base, (0.0, -0.59, 0.935), (2.16, 0.16, 0.19), mat_idx=0)
    _add_box(bm_base, (0.0, 0.59, 0.935), (2.16, 0.16, 0.19), mat_idx=0)
    # 4 gothic iron corner straps (bottom Z=0.02, top Z=1.07 -> 0.02 proud of wall top, zero Z-fight w/ plinth)
    for sx in (-1.05, 1.05):
        for sy in (-0.63, 0.63):
            _add_box(bm_base, (sx, sy, 0.545), (0.28, 0.22, 1.05), mat_idx=1)
    # 2 side carry-ring brackets (each: plate + top bar + bottom bar + pull handle, staggered X/Y)
    for side in (-1.0, 1.0):
        px = side * 1.12
        hx = side * 1.175
        _add_box(bm_base, (px, 0.0, 0.62), (0.08, 0.34, 0.28), mat_idx=2)
        _add_box(bm_base, (hx, -0.11, 0.54), (0.05, 0.05, 0.20), mat_idx=2)
        _add_box(bm_base, (hx, 0.11, 0.54), (0.05, 0.05, 0.20), mat_idx=2)
        _add_box(bm_base, (hx + side * 0.006, 0.0, 0.43), (0.05, 0.26, 0.05), mat_idx=2)
    # Front escutcheon lock plate (overlaps front wall, proud at Y=-0.745)
    _add_box(bm_base, (0.0, -0.71, 0.86), (0.46, 0.07, 0.36), mat_idx=2)
    # Rear hinge barrels (overlap rear wall top at Y=+0.67..0.75, Z=1.03)
    for hx in (-0.62, 0.62):
        _add_box(bm_base, (hx, 0.71, 1.02), (0.28, 0.08, 0.08), mat_idx=1)
    base_obj, measured["ChestBase"] = _finalize_obj("ChestBase", bm_base, [ironwood, slate, bronze], col_visual, (0.0, 0.0, 0.0))

    # 2. ChestLid (local space relative to rear hinge CHEST_HINGE_BLENDER = (0.0, 0.72, 1.05))
    bm_lid = bmesh.new()
    # Lower lid rim slab (Z_local 0.02..0.16, Y_local -1.45..0.01)
    _add_box(bm_lid, (0.0, -0.72, 0.09), (2.36, 1.46, 0.14), mat_idx=0)
    # Stepped gothic barrel arch vault (staggered X widths by 0.04 to eliminate coplanar sides)
    _add_box(bm_lid, (0.0, -0.72, 0.23), (2.28, 1.24, 0.20), mat_idx=0)
    _add_box(bm_lid, (0.0, -0.72, 0.38), (2.22, 0.86, 0.18), mat_idx=0)
    _add_box(bm_lid, (0.0, -0.72, 0.50), (2.16, 0.46, 0.12), mat_idx=0)
    # Left & right bevel slope shoulders (tucked 0.04 inside vault X)
    _add_box(bm_lid, (0.0, -1.16, 0.32), (2.12, 0.44, 0.16), (0.48, 0.0, 0.0), mat_idx=0)
    _add_box(bm_lid, (0.0, -0.28, 0.32), (2.12, 0.44, 0.16), (-0.48, 0.0, 0.0), mat_idx=0)
    # 3 arched iron bands across lid (proud of vault by >= 0.02 in Y and Z)
    for bx in (-0.94, 0.0, 0.94):
        _add_box(bm_lid, (bx, -1.35, 0.17), (0.16, 0.26, 0.32), mat_idx=1)
        _add_box(bm_lid, (bx, -0.72, 0.46), (0.18, 1.02, 0.22), mat_idx=1)
        _add_box(bm_lid, (bx, -0.09, 0.17), (0.16, 0.26, 0.32), mat_idx=1)
    # Front latch lip proud of front iron band
    _add_box(bm_lid, (0.0, -1.45, 0.05), (0.34, 0.09, 0.20), mat_idx=2)
    lid_obj, measured["ChestLid"] = _finalize_obj("ChestLid", bm_lid, [ironwood, slate, bronze], col_visual, CHEST_HINGE_BLENDER)
    if chest_state == "open":
        lid_obj.rotation_euler = (math.radians(CHEST_OPEN_ANGLE_DEG), 0.0, 0.0)

    # 3. ChestLockSigil (PURE WHITE untextured; proud of front escutcheon; staggered Y faces)
    bm_sigil = bmesh.new()
    _add_box(bm_sigil, (0.0, 0.02, 0.0), (0.20, 0.08, 0.28), mat_idx=0)
    _add_box(bm_sigil, (0.0, -0.015, 0.0), (0.22, 0.07, 0.22), (0.0, math.radians(45.0), 0.0), mat_idx=0)
    _add_box(bm_sigil, (0.0, -0.045, 0.0), (0.08, 0.06, 0.32), mat_idx=0)
    sigil_obj, measured["ChestLockSigil"] = _finalize_obj("ChestLockSigil", bm_sigil, [white_tint], col_visual, (0.0, -0.78, 1.02))

    # 4. ChestInteriorGlow (PURE WHITE untextured; recessed inside hollow base walls)
    bm_glow = bmesh.new()
    _add_box(bm_glow, (0.0, 0.0, 0.0), (1.80, 0.90, 0.06), mat_idx=0)
    glow_obj, measured["ChestInteriorGlow"] = _finalize_obj("ChestInteriorGlow", bm_glow, [white_tint], col_visual, (0.0, 0.0, 0.90))

    # 5. Simple hidden collision proxy (excluded from visual GLB)
    bm_proxy = bmesh.new()
    _add_box(bm_proxy, (0.0, 0.0, 0.0), (2.40, 1.50, 1.60), mat_idx=0)
    proxy_obj, _ = _finalize_obj("Proxy_ChestCollision", bm_proxy, [], col_proxy, (0.0, 0.0, 0.80))
    proxy_obj.hide_render = True
    proxy_obj.hide_viewport = True

    return [base_obj, lid_obj, sigil_obj, glow_obj], measured


def _export_glb(path: Path, objs: Sequence[Any]) -> None:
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


def generate(out_dir: Path, seed: int = 2026, only: str = "all", chest_state: str = "closed") -> dict[str, Any]:
    if not HAS_BLENDER:
        raise RuntimeError("Run inside Blender: blender --background --python cosmetics_and_chests_kit.py -- ...")
    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    col_cosmetics = bpy.data.collections.new("Cosmetics")
    col_chest = bpy.data.collections.new("EarnedRewardChest")
    col_proxy = bpy.data.collections.new("CollisionProxies")
    scene.collection.children.link(col_cosmetics)
    scene.collection.children.link(col_chest)
    scene.collection.children.link(col_proxy)
    col_proxy.hide_render = True
    col_proxy.hide_viewport = True

    exports_dir = out_dir / "exports"
    exports_dir.mkdir(parents=True, exist_ok=True)

    manifest = manifest_summary()
    manifest["seed"] = seed
    manifest["chestState"] = chest_state
    manifest["measuredCosmeticTriangles"] = {}

    if only in ("all", "cosmetics"):
        builders = {
            "pilgrim_stitch": _build_pilgrim_stitch,
            "ashen_cuffs": _build_ashen_cuffs,
            "keepers_knot": _build_keepers_knot,
            "quiet_bell_pin": _build_quiet_bell_pin,
            "stair_sigil": _build_stair_sigil,
            "hearthweave_hem": _build_hearthweave_hem,
        }
        budget_by_id = {s.id: s.triangle_budget for s in COSMETIC_SPECS}
        x_cursor = -5.0
        for cid, fn in builders.items():
            objs, tris = fn(col_cosmetics)
            manifest["measuredCosmeticTriangles"][cid] = tris
            if tris > budget_by_id[cid]:
                raise ValueError(f"{cid} exceeded triangle budget: {tris} > {budget_by_id[cid]}")
            _export_glb(exports_dir / f"{cid}.glb", objs)
            # Spread cosmetically in the saved .blend overview without affecting exported GLBs
            for o in objs:
                o.location.x += x_cursor
                o.location.y += 3.0
            x_cursor += 2.2
            # Note: GLBs already exported centered at origin above

    if only in ("all", "chest"):
        chest_objs, chest_measured = _build_earned_reward_chest(col_chest, col_proxy, chest_state=chest_state)
        total_chest = sum(chest_measured.values())
        for part_name, count in chest_measured.items():
            if count > CHEST_PART_BUDGETS[part_name]:
                raise ValueError(f"{part_name} exceeded budget: {count} > {CHEST_PART_BUDGETS[part_name]}")
        if total_chest > CHEST_TOTAL_TRIANGLE_BUDGET:
            raise ValueError(f"earned_reward_chest exceeded budget: {total_chest} > {CHEST_TOTAL_TRIANGLE_BUDGET}")
        manifest["measuredChestTriangles"] = {"total": total_chest, "parts": chest_measured}
        _export_glb(exports_dir / "earned_reward_chest.glb", chest_objs)

    bpy.ops.wm.save_as_mainfile(filepath=str(exports_dir / "art05_cosmetics_and_chests.blend"))
    (out_dir / "PROPOSED_ART05_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    ap = argparse.ArgumentParser(description="Generate ART-05 cosmetics and earned reward chest visual prototypes")
    ap.add_argument("--out-dir", type=Path, default=Path(__file__).resolve().parent / ASSET_SUITE_ID)
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--only", choices=("all", "cosmetics", "chest"), default="all")
    ap.add_argument("--chest-state", choices=("closed", "open"), default="closed")
    ap.add_argument("--print-manifest-json", action="store_true")
    return ap.parse_args(argv)


def main() -> None:
    a = parse_args(sys.argv[1:])
    if a.print_manifest_json:
        print(json.dumps(manifest_summary(), indent=2))
        return
    m = generate(a.out_dir, a.seed, only=a.only, chest_state=a.chest_state)
    print(f"Generated {m['suiteId']} ({a.only}, chest={a.chest_state}) -> {a.out_dir}")


if __name__ == "__main__":
    main()
