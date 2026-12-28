"""Deterministic Blender 4.x/5.x Python (bpy + bmesh) generator for ART-06:
Reusable Dark-Fantasy Gothic Environment Decoration Kit.

PROPOSED VISUAL PROTOTYPES ONLY — NOT IMPORTED OR WIRED INTO RUNTIME.
- Zero new gameplay hazards, zero combat/economy wiring, zero cloth sim, zero baked PointLights.
- Zero edits to assets/blender/IMPORT_MANIFEST.json or any open PR files.
- 7 reusable modular props/architecture pieces with mobile-friendly budgets:
  1. gothic_door            (10.0 x 1.8 x 12.0, 156/450 tris, box proxy)
  2. gothic_wall_lantern    (1.4 x 1.8 x 3.2,   120/280 tris, pure-white LanternGlow mesh, no collision)
  3. gothic_pillar          (3.0 x 3.0 x 18.0,  124/320 tris, box proxy)
  4. gothic_banner          (3.2 x 0.4 x 9.0,   120/260 tris, rigid banner, no collision)
  5. gothic_ruined_statue   (3.6 x 3.6 x 9.5,   128/520 tris, austere headless sentinel, box proxy)
  6. gothic_floor_trim      (12.0 x 1.0 x 0.16,  48/120 tris, flush trim, no collision)
  7. gothic_modular_stairs  (8.0 x 8.0 x 4.0,    84/260 tris, smooth wedge_north_up proxy)
- 3 low-cost palette variants (material-color swaps only; zero extra textures/draw calls):
  * sanctuary_slate (default)
  * muted_nave_basalt
  * hollow_choir_amethyst

Blender 4.x/5.x rules enforced:
- Never uses removed mesh.use_auto_smooth.
- Never uses global bmesh.ops.recalc_face_normals; enforces per-primitive convex outward normals.
- Hides CollisionProxies in both renders and viewports and excludes them from visual .glb exports.
- Untextured tintable LanternGlow exports PURE WHITE (#FFFFFF, emission 0.0); resting Part.Color
  variants are recorded in the manifest and kept >= 120 RGB distance from hostile tellGold (#F5C542).

Usage (Blender 4.x/5.x headless):
    blender --background --factory-startup --python-exit-code 1 \\
        --python assets/blender/gemini/gothic_decor_kit.py -- \\
        --out-dir /tmp/ascend-test/art06_v1 --seed 2026 --palette sanctuary_slate --only all

Plain Python 3 offline inspection (no Blender required):
    python3 assets/blender/gemini/gothic_decor_kit.py --print-manifest-json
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


ASSET_SUITE_ID = "art06_gothic_decor_kit_v1"
HOSTILE_TELL_GOLD_HEX = "#F5C542"
MIN_TELL_GOLD_RGB_DISTANCE = 120.0
COMBINED_TRIANGLE_BUDGET = 2210

LANTERN_RESTING_PART_COLORS = {
    "sanctuaryAmethyst": "#966EDC",  # ~200.8 RGB dist from #F5C542
    "sanctuarySteel": "#6A8A9E",     # ~176.8 RGB dist from #F5C542
    "agedBronze": "#8E7546",         # ~130.5 RGB dist from #F5C542
}

PALETTE_VARIANTS: dict[str, dict[str, str]] = {
    "sanctuary_slate": {
        "stone_main": "#48454C",
        "stone_dark": "#2B2832",
        "stone_edge": "#8C8496",
        "iron": "#3A3642",
        "trim_metal": "#8E7546",
        "cloth": "#3A2A5C",
        "cloth_accent": "#A89F91",
    },
    "muted_nave_basalt": {
        "stone_main": "#383540",
        "stone_dark": "#22202A",
        "stone_edge": "#7C7686",
        "iron": "#302D38",
        "trim_metal": "#8B7355",
        "cloth": "#2D2B38",
        "cloth_accent": "#9A9185",
    },
    "hollow_choir_amethyst": {
        "stone_main": "#423D4E",
        "stone_dark": "#26222F",
        "stone_edge": "#8E84A4",
        "iron": "#343040",
        "trim_metal": "#7D69A8",
        "cloth": "#4E3A6E",
        "cloth_accent": "#B4ABC0",
    },
}


@dataclass(frozen=True)
class DecorModuleSpec:
    module_id: str
    display_name: str
    glb_name: str
    size_studs: tuple[float, float, float]  # Blender (X, Y, Z)
    planned_tris: int
    triangle_budget: int
    mesh_parts: tuple[str, ...]
    collision_proxy_name: str | None
    collision_proxy_shape: str | None
    collision_proxy_center: tuple[float, float, float] | None
    collision_proxy_size: tuple[float, float, float] | None
    note: str


DECOR_MODULES: tuple[DecorModuleSpec, ...] = (
    DecorModuleSpec(
        module_id="gothic_door",
        display_name="Gothic Arch Door",
        glb_name="gothic_door.glb",
        size_studs=(10.0, 1.8, 12.0),
        planned_tris=156,
        triangle_budget=450,
        mesh_parts=("GothicDoor",),
        collision_proxy_name="Proxy_GothicDoor",
        collision_proxy_shape="box",
        collision_proxy_center=(0.0, 0.0, 6.0),
        collision_proxy_size=(10.0, 1.8, 12.0),
        note="Framed pointed-arch ironwood door matching 10x12 south gate clearings.",
    ),
    DecorModuleSpec(
        module_id="gothic_wall_lantern",
        display_name="Gothic Wall Lantern",
        glb_name="gothic_wall_lantern.glb",
        size_studs=(1.4, 1.8, 3.2),
        planned_tris=120,
        triangle_budget=280,
        mesh_parts=("WallLanternBody", "LanternGlow"),
        collision_proxy_name=None,
        collision_proxy_shape=None,
        collision_proxy_center=None,
        collision_proxy_size=None,
        note="Wall bracket cage + pure-white untextured LanternGlow mesh (emission 0.0, zero baked lights).",
    ),
    DecorModuleSpec(
        module_id="gothic_pillar",
        display_name="Gothic Fluted Pillar",
        glb_name="gothic_pillar.glb",
        size_studs=(3.0, 3.0, 18.0),
        planned_tris=124,
        triangle_budget=320,
        mesh_parts=("GothicPillar",),
        collision_proxy_name="Proxy_GothicPillar",
        collision_proxy_shape="box",
        collision_proxy_center=(0.0, 0.0, 9.0),
        collision_proxy_size=(3.0, 3.0, 18.0),
        note="Beveled octagonal shaft with 4 vertical ribs, plinth base, and stepped capital.",
    ),
    DecorModuleSpec(
        module_id="gothic_banner",
        display_name="Gothic Tattered Banner",
        glb_name="gothic_banner.glb",
        size_studs=(3.2, 0.4, 9.0),
        planned_tris=120,
        triangle_budget=260,
        mesh_parts=("GothicBanner",),
        collision_proxy_name=None,
        collision_proxy_shape=None,
        collision_proxy_center=None,
        collision_proxy_size=None,
        note="Rigid wall-mounted tattered banner on iron crossbar; zero cloth simulation.",
    ),
    DecorModuleSpec(
        module_id="gothic_ruined_statue",
        display_name="Ruined Headless Sentinel Statue",
        glb_name="gothic_ruined_statue.glb",
        size_studs=(3.6, 3.6, 9.5),
        planned_tris=128,
        triangle_budget=520,
        mesh_parts=("RuinedStatue",),
        collision_proxy_name="Proxy_RuinedStatue",
        collision_proxy_shape="box",
        collision_proxy_center=(0.0, 0.0, 4.75),
        collision_proxy_size=(3.6, 3.6, 9.5),
        note="Austere headless draped sentinel on stepped plinth; zero crown or canon boss motif.",
    ),
    DecorModuleSpec(
        module_id="gothic_floor_trim",
        display_name="Gothic Floor Trim Strip",
        glb_name="gothic_floor_trim.glb",
        size_studs=(12.0, 1.0, 0.16),
        planned_tris=48,
        triangle_budget=120,
        mesh_parts=("GothicFloorTrim",),
        collision_proxy_name=None,
        collision_proxy_shape=None,
        collision_proxy_center=None,
        collision_proxy_size=None,
        note="Low-profile carved stone border strip; small trim without collision.",
    ),
    DecorModuleSpec(
        module_id="gothic_modular_stairs",
        display_name="Gothic Modular Stairs",
        glb_name="gothic_modular_stairs.glb",
        size_studs=(8.0, 8.0, 4.0),
        planned_tris=84,
        triangle_budget=260,
        mesh_parts=("GothicModularStairs",),
        collision_proxy_name="Proxy_ModularStairs",
        collision_proxy_shape="wedge_north_up",
        collision_proxy_center=(0.0, 0.0, 2.0),
        collision_proxy_size=(8.0, 8.0, 4.0),
        note="4-step modular stair flight rising toward +Y; smooth wedge_north_up walk proxy.",
    ),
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


def manifest_summary(palette_name: str = "sanctuary_slate") -> dict[str, Any]:
    if palette_name not in PALETTE_VARIANTS:
        raise ValueError(f"Unknown palette variant: {palette_name}")
    mods_out = []
    for spec in DECOR_MODULES:
        proxy = None
        if spec.collision_proxy_name is not None:
            proxy = {
                "name": spec.collision_proxy_name,
                "collection": "CollisionProxies",
                "shape": spec.collision_proxy_shape,
                "centerBlender": list(spec.collision_proxy_center or (0.0, 0.0, 0.0)),
                "sizeBlender": list(spec.collision_proxy_size or (0.0, 0.0, 0.0)),
                "hiddenInRender": True,
                "hiddenInViewport": True,
                "excludedFromVisualGlb": True,
            }
        mods_out.append(
            {
                "moduleId": spec.module_id,
                "displayName": spec.display_name,
                "glb": spec.glb_name,
                "sizeStuds": list(spec.size_studs),
                "plannedTriangles": spec.planned_tris,
                "triangleBudget": spec.triangle_budget,
                "meshParts": list(spec.mesh_parts),
                "collisionProxy": proxy,
                "note": spec.note,
            }
        )
    return {
        "schemaVersion": 1,
        "suiteId": ASSET_SUITE_ID,
        "taskId": "ART-06",
        "status": "PROPOSED_DECOR_KIT_NOT_IMPORTED",
        "runtimeGameplayChanges": False,
        "activePalette": palette_name,
        "paletteVariants": PALETTE_VARIANTS,
        "hostileTellGoldHex": HOSTILE_TELL_GOLD_HEX,
        "minTellGoldRgbDistance": MIN_TELL_GOLD_RGB_DISTANCE,
        "units": {
            "blenderUnit": "1 Roblox stud",
            "blenderUp": "Z",
            "gltfUp": "Y",
            "robloxFromBlender": "(X, Z, -Y)",
        },
        "tintableParts": [
            {
                "moduleId": "gothic_wall_lantern",
                "meshPart": "LanternGlow",
                "untextured": True,
                "exportColorHex": "#FFFFFF",
                "emission": 0.0,
                "restingPartColorVariants": dict(LANTERN_RESTING_PART_COLORS),
            }
        ],
        "combinedTriangleBudget": COMBINED_TRIANGLE_BUDGET,
        "plannedTotalTriangles": sum(m.planned_tris for m in DECOR_MODULES),
        "modules": mods_out,
        "constraints": {
            "visualOnly": True,
            "zeroGameplayHazards": True,
            "noClothSim": True,
            "zeroBakedPointLights": True,
            "zeroEmissionOnExport": True,
        },
    }


def _enforce_outward_normals(faces: Sequence[Any], center: Sequence[float]) -> None:
    """Flip any face whose normal points inward relative to the convex primitive center."""
    c_vec = Vector((center[0], center[1], center[2]))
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
    vset = set(ret["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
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
    sides: int = 8,
    mat_idx: int = 0,
) -> list[Any]:
    cx, cy, cz = center
    hz = height_z * 0.5
    bot_ring = []
    top_ring = []
    for i in range(sides):
        ang = (2.0 * math.pi * i) / sides
        ca, sa = math.cos(ang), math.sin(ang)
        bot_ring.append(bm.verts.new((cx + bottom_rx * ca, cy + bottom_ry * sa, cz - hz)))
        top_ring.append(bm.verts.new((cx + top_rx * ca, cy + top_ry * sa, cz + hz)))
    faces = [
        bm.faces.new(list(reversed(bot_ring))),
        bm.faces.new(top_ring),
    ]
    for i in range(sides):
        j = (i + 1) % sides
        faces.append(bm.faces.new([bot_ring[i], bot_ring[j], top_ring[j], top_ring[i]]))
    for f in faces:
        f.material_index = mat_idx
        f.smooth = False
    _enforce_outward_normals(faces, center)
    return faces


def _add_wedge(
    bm: Any,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    mat_idx: int = 0,
) -> list[Any]:
    """Create a convex 5-face wedge rising toward +Y (8 tris) centered at `center`."""
    cx, cy, cz = center
    hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
    v_fl = bm.verts.new((cx - hx, cy - hy, cz - hz))  # front-left bottom
    v_fr = bm.verts.new((cx + hx, cy - hy, cz - hz))  # front-right bottom
    v_bl = bm.verts.new((cx - hx, cy + hy, cz - hz))  # back-left bottom
    v_br = bm.verts.new((cx + hx, cy + hy, cz - hz))  # back-right bottom
    v_tl = bm.verts.new((cx - hx, cy + hy, cz + hz))  # back-left top
    v_tr = bm.verts.new((cx + hx, cy + hy, cz + hz))  # back-right top
    faces = [
        bm.faces.new([v_fl, v_bl, v_br, v_fr]),  # bottom
        bm.faces.new([v_bl, v_tl, v_tr, v_br]),  # vertical back
        bm.faces.new([v_fl, v_fr, v_tr, v_tl]),  # sloped ramp face
        bm.faces.new([v_fl, v_tl, v_bl]),        # left triangle
        bm.faces.new([v_fr, v_br, v_tr]),        # right triangle
    ]
    for f in faces:
        f.material_index = mat_idx
        f.smooth = False
    _enforce_outward_normals(faces, center)
    return faces


def _make_mat(name: str, hex_color: str, roughness: float, metallic: float) -> Any:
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


def _finalize_obj(name: str, bm: Any, mats: Sequence[Any], collection: Any) -> tuple[Any, int]:
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    mesh.calc_loop_triangles()
    tris = len(mesh.loop_triangles)
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    return obj, tris


def _build_gothic_door(col: Any, mats: dict[str, Any]) -> tuple[list[Any], int]:
    bm = bmesh.new()
    # Frame jambs, lintel, pointed arch apex (^), top cornice (staggered Y/X/Z by >= 0.04 to eliminate Z-fighting)
    _add_box(bm, (-4.4, 0.0, 5.5), (1.2, 1.72, 11.0), mat_idx=0)
    _add_box(bm, (4.4, 0.0, 5.5), (1.2, 1.72, 11.0), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 11.2), (10.08, 1.80, 1.52), mat_idx=0)
    _add_box(bm, (-2.2, -0.14, 10.6), (4.8, 1.44, 0.9), (0.0, -0.35, 0.0), mat_idx=1)
    _add_box(bm, (2.2, -0.14, 10.6), (4.8, 1.44, 0.9), (0.0, 0.35, 0.0), mat_idx=1)
    _add_box(bm, (0.0, -0.10, 11.82), (10.24, 1.76, 0.50), mat_idx=1)
    # Recessed ironwood double door slab + 3 iron bands + center astragal + 2 carved panels
    _add_box(bm, (0.0, 0.0, 5.2), (7.8, 0.80, 10.4), mat_idx=2)
    for hz in (1.6, 5.2, 8.6):
        _add_box(bm, (0.0, 0.0, hz), (7.92, 0.96, 0.5), mat_idx=3)
    _add_box(bm, (0.0, 0.0, 5.2), (0.45, 1.06, 10.34), mat_idx=3)
    _add_box(bm, (-2.0, 0.0, 6.9), (2.2, 0.90, 2.4), mat_idx=4)
    _add_box(bm, (2.0, 0.0, 6.9), (2.2, 0.90, 2.4), mat_idx=4)
    obj, tris = _finalize_obj(
        "GothicDoor", bm,
        [mats["stone_main"], mats["stone_edge"], mats["stone_dark"], mats["iron"], mats["trim_metal"]], col,
    )
    return [obj], tris


def _build_gothic_wall_lantern(col: Any, mats: dict[str, Any]) -> tuple[list[Any], int]:
    bm = bmesh.new()
    # Wall backplate (+Y side mounts to wall) + top/bottom brackets + cap + base cup + 4 cage bars
    _add_box(bm, (0.0, 0.78, 1.6), (0.9, 0.24, 2.8), mat_idx=0)
    _add_box(bm, (0.0, 0.28, 2.55), (0.26, 1.0, 0.24), mat_idx=0)
    _add_box(bm, (0.0, 0.28, 0.65), (0.26, 1.0, 0.24), mat_idx=0)
    _add_box(bm, (0.0, -0.25, 2.65), (1.35, 1.25, 0.35), mat_idx=1)
    _add_box(bm, (0.0, -0.25, 0.55), (1.15, 1.05, 0.30), mat_idx=1)
    for sx in (-0.48, 0.48):
        for sy in (-0.70, 0.20):
            _add_box(bm, (sx, sy, 1.6), (0.14, 0.14, 2.0), mat_idx=0)
    body, bt = _finalize_obj("WallLanternBody", bm, [mats["iron"], mats["trim_metal"]], col)

    # Pure white untextured LanternGlow core (emission 0.0; tinted in Roblox via Part.Color)
    bm_glow = bmesh.new()
    _add_box(bm_glow, (0.0, -0.25, 1.6), (0.72, 0.68, 1.75), mat_idx=0)
    glow, gt = _finalize_obj("LanternGlow", bm_glow, [mats["white_tint"]], col)
    return [body, glow], bt + gt


def _build_gothic_pillar(col: Any, mats: dict[str, Any]) -> tuple[list[Any], int]:
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.7), (3.0, 3.0, 1.4), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 1.6), (2.5, 2.5, 0.6), mat_idx=2)
    _add_frustum(bm, (0.0, 0.0, 9.0), 1.15, 1.15, 1.05, 1.05, 14.8, sides=8, mat_idx=0)
    for dx, dy, sx, sy in ((1.10, 0.0, 0.42, 0.60), (-1.10, 0.0, 0.42, 0.60), (0.0, 1.10, 0.60, 0.42), (0.0, -1.10, 0.60, 0.42)):
        _add_box(bm, (dx, dy, 9.0), (sx, sy, 14.6), mat_idx=2)
    _add_box(bm, (0.0, 0.0, 16.5), (2.6, 2.6, 0.6), mat_idx=2)
    _add_box(bm, (0.0, 0.0, 17.4), (3.0, 3.0, 1.2), mat_idx=1)
    obj, tris = _finalize_obj("GothicPillar", bm, [mats["stone_main"], mats["stone_dark"], mats["stone_edge"]], col)
    return [obj], tris


def _build_gothic_banner(col: Any, mats: dict[str, Any]) -> tuple[list[Any], int]:
    bm = bmesh.new()
    # Wall brackets + crossbar + finials + rigid cloth panel + 3 staggered tattered tails + sewn border bar
    _add_box(bm, (-1.1, 0.12, 8.6), (0.24, 0.24, 0.40), mat_idx=0)
    _add_box(bm, (1.1, 0.12, 8.6), (0.24, 0.24, 0.40), mat_idx=0)
    _add_box(bm, (0.0, -0.02, 8.6), (2.9, 0.20, 0.20), mat_idx=0)
    _add_box(bm, (-1.52, -0.02, 8.6), (0.28, 0.30, 0.30), mat_idx=1)
    _add_box(bm, (1.52, -0.02, 8.6), (0.28, 0.30, 0.30), mat_idx=1)
    _add_box(bm, (0.0, -0.05, 5.5), (2.5, 0.12, 6.2), mat_idx=2)
    # Stagger tail Y by 0.02 inside main panel seam so cloth strips never Z-fight
    _add_box(bm, (-0.82, -0.04, 1.65), (0.76, 0.10, 1.7), mat_idx=2)
    _add_box(bm, (0.0, -0.06, 1.25), (0.78, 0.10, 2.5), mat_idx=2)
    _add_box(bm, (0.82, -0.04, 1.90), (0.76, 0.10, 1.2), mat_idx=2)
    _add_box(bm, (0.0, -0.09, 5.4), (0.34, 0.12, 5.6), mat_idx=3)
    obj, tris = _finalize_obj("GothicBanner", bm, [mats["iron"], mats["trim_metal"], mats["cloth"], mats["cloth_accent"]], col)
    return [obj], tris


def _build_gothic_ruined_statue(col: Any, mats: dict[str, Any]) -> tuple[list[Any], int]:
    bm = bmesh.new()
    # Stepped plinth (Z 0..2.4) + draped robe frustum + torso + shoulders + broken forearm + broken neck (no head/crown)
    _add_box(bm, (0.0, 0.0, 0.5), (3.6, 3.6, 1.0), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 1.6), (3.0, 3.0, 1.2), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 2.35), (3.2, 3.2, 0.35), mat_idx=2)
    _add_box(bm, (0.0, -1.52, 1.55), (1.6, 0.18, 0.55), mat_idx=3)
    _add_frustum(bm, (0.0, 0.0, 4.7), 1.25, 1.10, 0.95, 0.85, 4.4, sides=6, mat_idx=0)
    _add_box(bm, (0.0, 0.0, 7.6), (2.1, 1.3, 1.8), mat_idx=0)
    _add_box(bm, (-1.15, 0.0, 7.7), (0.8, 1.45, 1.3), (0.0, -0.25, 0.0), mat_idx=2)
    _add_box(bm, (1.15, 0.0, 7.7), (0.8, 1.45, 1.3), (0.0, 0.25, 0.0), mat_idx=2)
    _add_box(bm, (-1.05, -0.55, 6.2), (0.62, 1.05, 0.72), (0.28, 0.0, 0.0), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 8.95), (1.05, 0.95, 1.10), mat_idx=1)
    obj, tris = _finalize_obj("RuinedStatue", bm, [mats["stone_main"], mats["stone_dark"], mats["stone_edge"], mats["trim_metal"]], col)
    return [obj], tris


def _build_gothic_floor_trim(col: Any, mats: dict[str, Any]) -> tuple[list[Any], int]:
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.05), (12.0, 1.0, 0.10), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 0.12), (11.6, 0.56, 0.08), mat_idx=1)
    # End-cap stops raised by 0.02 at base/top to prevent Z-fighting with base slab
    _add_box(bm, (-5.88, 0.0, 0.09), (0.32, 0.94, 0.14), mat_idx=2)
    _add_box(bm, (5.88, 0.0, 0.09), (0.32, 0.94, 0.14), mat_idx=2)
    obj, tris = _finalize_obj("GothicFloorTrim", bm, [mats["stone_dark"], mats["stone_edge"], mats["trim_metal"]], col)
    return [obj], tris


def _build_gothic_modular_stairs(col: Any, mats: dict[str, Any]) -> tuple[list[Any], int]:
    bm = bmesh.new()
    # 4 rising steps toward +Y (bottoms staggered slightly above floor inside stringers; exact Z=0 on bottom step)
    for i in range(4):
        step_h = float(i + 1)
        cy = -3.0 + i * 2.0
        z_bot = 0.0 if i == 0 else 0.04 * i
        h = step_h - z_bot
        _add_box(bm, (0.0, cy, z_bot + h * 0.5), (7.2, 2.04, h), mat_idx=0)
    # 2 solid side stringer curbs (full 0..4 height, proud of steps) + top landing trim lip
    _add_box(bm, (-3.75, 0.0, 2.0), (0.5, 8.0, 4.0), mat_idx=1)
    _add_box(bm, (3.75, 0.0, 2.0), (0.5, 8.0, 4.0), mat_idx=1)
    _add_box(bm, (0.0, 3.88, 3.98), (7.1, 0.28, 0.12), mat_idx=2)
    obj, tris = _finalize_obj("GothicModularStairs", bm, [mats["stone_main"], mats["stone_dark"], mats["stone_edge"]], col)
    return [obj], tris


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


def generate(out_dir: Path, seed: int = 2026, palette_name: str = "sanctuary_slate", only: str = "all") -> dict[str, Any]:
    if not HAS_BLENDER:
        raise RuntimeError("Run inside Blender: blender --background --python gothic_decor_kit.py -- ...")
    if palette_name not in PALETTE_VARIANTS:
        raise ValueError(f"Unknown palette variant: {palette_name}")
    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    pal = PALETTE_VARIANTS[palette_name]
    mats = {
        "stone_main": _make_mat("DecorStoneMain", pal["stone_main"], 0.88, 0.03),
        "stone_dark": _make_mat("DecorStoneDark", pal["stone_dark"], 0.90, 0.04),
        "stone_edge": _make_mat("DecorStoneEdge", pal["stone_edge"], 0.82, 0.05),
        "iron": _make_mat("DecorIron", pal["iron"], 0.62, 0.58),
        "trim_metal": _make_mat("DecorTrimMetal", pal["trim_metal"], 0.50, 0.68),
        "cloth": _make_mat("DecorCloth", pal["cloth"], 0.92, 0.0),
        "cloth_accent": _make_mat("DecorClothAccent", pal["cloth_accent"], 0.88, 0.0),
        "white_tint": _make_mat("DecorPureWhiteTintable", "#FFFFFF", 0.55, 0.0),
    }

    col_vis = bpy.data.collections.new("DecorModules")
    col_proxy = bpy.data.collections.new("CollisionProxies")
    scene.collection.children.link(col_vis)
    scene.collection.children.link(col_proxy)
    col_proxy.hide_render = True
    col_proxy.hide_viewport = True

    builders = {
        "gothic_door": _build_gothic_door,
        "gothic_wall_lantern": _build_gothic_wall_lantern,
        "gothic_pillar": _build_gothic_pillar,
        "gothic_banner": _build_gothic_banner,
        "gothic_ruined_statue": _build_gothic_ruined_statue,
        "gothic_floor_trim": _build_gothic_floor_trim,
        "gothic_modular_stairs": _build_gothic_modular_stairs,
    }
    spec_by_id = {m.module_id: m for m in DECOR_MODULES}

    exports_dir = out_dir / "exports"
    exports_dir.mkdir(parents=True, exist_ok=True)

    manifest = manifest_summary(palette_name)
    manifest["seed"] = seed
    manifest["measuredModuleTriangles"] = {}

    selected_ids = list(builders.keys()) if only == "all" else [only]
    x_cursor = -24.0
    for mid in selected_ids:
        spec = spec_by_id[mid]
        objs, tris = builders[mid](col_vis, mats)
        manifest["measuredModuleTriangles"][mid] = tris
        if tris > spec.triangle_budget:
            raise ValueError(f"{mid} exceeded budget: {tris} > {spec.triangle_budget}")
        _export_glb(exports_dir / spec.glb_name, objs)
        # Create hidden collision proxy if required
        if spec.collision_proxy_name is not None:
            bm_p = bmesh.new()
            if spec.collision_proxy_shape == "wedge_north_up":
                _add_wedge(bm_p, spec.collision_proxy_center or (0.0, 0.0, 0.0), spec.collision_proxy_size or (1.0, 1.0, 1.0))
            else:
                _add_box(bm_p, spec.collision_proxy_center or (0.0, 0.0, 0.0), spec.collision_proxy_size or (1.0, 1.0, 1.0))
            po, _ = _finalize_obj(spec.collision_proxy_name, bm_p, [], col_proxy)
            po.hide_render = True
            po.hide_viewport = True
            po.location.x = x_cursor
        for o in objs:
            o.location.x = x_cursor
        x_cursor += 12.0

    bpy.ops.wm.save_as_mainfile(filepath=str(exports_dir / "art06_gothic_decor_kit.blend"))
    (out_dir / "PROPOSED_ART06_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    ap = argparse.ArgumentParser(description="Generate ART-06 reusable gothic environment decoration kit")
    ap.add_argument("--out-dir", type=Path, default=Path(__file__).resolve().parent / ASSET_SUITE_ID)
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--palette", choices=tuple(PALETTE_VARIANTS.keys()), default="sanctuary_slate")
    ap.add_argument("--only", choices=("all",) + tuple(m.module_id for m in DECOR_MODULES), default="all")
    ap.add_argument("--print-manifest-json", action="store_true")
    return ap.parse_args(argv)


def main() -> None:
    a = parse_args(sys.argv[1:])
    if a.print_manifest_json:
        print(json.dumps(manifest_summary(a.palette), indent=2))
        return
    m = generate(a.out_dir, a.seed, palette_name=a.palette, only=a.only)
    print(f"Generated {m['suiteId']} (palette={a.palette}, only={a.only}) -> {a.out_dir}")


if __name__ == "__main__":
    main()
