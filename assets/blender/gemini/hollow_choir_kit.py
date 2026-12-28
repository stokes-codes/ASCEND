"""Blender 4.x/5.x modular gothic kit & look-dev pass for Floor 4 - Hollow Choir (ART-04 / Wave 3B v2).

Distinct Floor 4 amphitheater & grand organ mood (shapes -> surfaces -> light -> air & glow)
matching Joshua's approved Floor 2 quality/brightness bar (#8160937993) and bespoke-floor
direction (#8160533875) while leaving ALL 36 Studio-tested COLLISION_PROXIES and
src/server/Art/LightingPresets.luau 100% untouched:
1. Surfaces: 10 packed 256x256 pure-Python PBR PNGs (<= 12 cap, zero downloads) — rotunda
   ashlar stone (#48454C mean, matte 0.78-0.98), dark plum-obsidian wall masonry, brushed
   cathedral pewter organ pipes, carved violet limestone, and forged dark iron.
2. Bespoke Floor 4 shapes (10/10 cap, zero floating/inside-out pieces):
   - NEW #10 choir_north_grand_organ: monumental 9-pipe octagonal pewter grand organ
     centerpiece with stepped windchest plinth, dimmed #8F62C8 uplight grate, wall-anchored
     iron clamps, flanking sconces & acoustic violet drapes.
   - Upgraded choir_pipe_group (octagonal pewter pipes + iron clamps + dimmed uplight slit),
     choir_rotunda_floor on disc/galleries/ramps (ramps match floor stone!), closed south
     gate up to Z=24, wall sconces, and double-tier RoofVisual cross ribs.
3. Brighter Floor 1 lighting saved inside .blend (1 shadowed SpotLight uplighting the grand
   organ from below + 4 unshadowed PointLights; world bg strength 1.9).
4. Air & soft glow: 8 lightweight mist/mote/ember emitter specs (<= 12) + guarded FOG_GLOW.

Usage (Blender 4.x/5.x headless):
    blender --background --factory-startup --python-exit-code 1 \\
        --python assets/blender/gemini/hollow_choir_kit.py -- \\
        --out-dir /tmp/ascend-test/hollow_choir_v2 --seed 2026 --render --export-fbx
Offline (plain Python): python3 assets/blender/gemini/hollow_choir_kit.py --print-layout-json
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import math
from pathlib import Path
import random
import struct
import sys
from typing import Any, Callable, Sequence
import zlib

try:
    import bpy  # type: ignore
    import bmesh  # type: ignore
    from mathutils import Euler, Matrix, Vector  # type: ignore

    HAS_BLENDER = True
except ImportError:
    bpy = bmesh = Euler = Matrix = Vector = None  # type: ignore
    HAS_BLENDER = False

ASSET_ID = "hollow_choir_v1"
DISPLAY_NAME = "Floor 4 - Hollow Choir Modular Gothic Kit v2 (Look-Dev & Grand Organ Pass)"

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
BUDGET = {
    "maxEnvironmentTriangles": 18000,
    "maxModularMeshParts": 10,
    "maxEstimatedSplitParts": 280,
    "maxShadowedLights": 1,
    "maxUnshadowedLights": 4,
    "maxRoomEmitters": 12,
    "maxTextures": 12,
}

# Every emissive color maintains >= 120 Euclidean RGB distance from tellGold (#F5C542).
PALETTE = {
    "center_floor": "#48454C",
    "gallery_basalt": "#26222F",
    "wall_recess": "#3A2A5C",
    "pipe_pewter": "#7A748A",
    "rail_bronze": "#9A7A42",
    "wall_basalt": "#2A2833",
    "iron_dark": "#24222C",
    "banner_plum": "#342246",
    "organ_uplight": "#8F62C8",   # RGB dist 195.4 from #F5C542
    "ember_glow": "#C85620",      # RGB dist 124.5 from #F5C542
    "tell_gold_ref": "#F5C542",   # Reference only — never used on environment geometry!
}

EMISSIVE_PALETTE_KEYS = ("organ_uplight", "ember_glow")

# 10 packed deterministic 256x256 PBR textures (5 albedo + 5 roughness <= 12 cap).
TEXTURE_SPECS: tuple[tuple[str, str, str], ...] = (
    ("choir_rotunda_floor_albedo", "rotunda_floor", "albedo"),
    ("choir_rotunda_floor_roughness", "rotunda_floor", "roughness"),
    ("choir_obsidian_wall_albedo", "obsidian_wall", "albedo"),
    ("choir_obsidian_wall_roughness", "obsidian_wall", "roughness"),
    ("organ_pewter_pipe_albedo", "pewter_pipe", "albedo"),
    ("organ_pewter_pipe_roughness", "pewter_pipe", "roughness"),
    ("choir_carved_stone_albedo", "carved_stone", "albedo"),
    ("choir_carved_stone_roughness", "carved_stone", "roughness"),
    ("choir_forged_iron_albedo", "forged_iron", "albedo"),
    ("choir_forged_iron_roughness", "forged_iron", "roughness"),
)

# Galleries at |X| = 24..42 (Z surface = 3), ramps from |X| = 12..24 flush to gallery edge at |X| = 24.
PROVISIONAL_MARKERS = {
    "playerSouthEntranceBlender": [0.0, -38.0, 0.0],
    "centerOpenFloorRadius": 8.0,
}

# UNTOUCHED authoritative server-owned CollisionProxies (all 36 shapes verified in Studio 0/36 escapes).
COLLISION_PROXIES: tuple[tuple[str, tuple[float, float, float], tuple[float, float, float], str], ...] = (
    ("Proxy_CenterFloor", (0.0, 0.0, -1.0), (84.0, 84.0, 2.0), "box"),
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

# Brighter Floor 1 lighting matching Joshua's Floor 2 pick (#8160338008) — saved inside .blend!
WORLD_BG_COLOR = "#171424"
WORLD_BG_STRENGTH = 1.9

PROPOSED_LIGHTING_PRESET = {
    "presetName": "HollowChoir",
    "ownerToApply": "ART-02 (src/server/Art/LightingPresets.luau)",
    "desktopTechnology": "Future",
    "mobileSafeTechnology": "ShadowMap",
    "GlobalShadowsDesktop": True,
    "GlobalShadowsMobile": False,
    "Ambient": [30, 28, 46],
    "OutdoorAmbient": [20, 20, 34],
    "Brightness": 1.0,
    "ClockTime": 23.9,
    "GeographicLatitude": 0,
    "EnvironmentDiffuseScale": 0.22,
    "EnvironmentSpecularScale": 0.16,
    "Atmosphere": {
        "Density": 0.26,
        "DensityMobileReduced": 0.17,
        "Offset": 0.08,
        "Color": [42, 34, 62],
        "Decay": [30, 22, 46],
        "Glare": 0.0,
        "Haze": 1.15,
    },
    "BloomEffect": {
        "Intensity": 0.20,
        "IntensityMobileReduced": 0.08,
        "Size": 16,
        "Threshold": 1.28,
    },
    "ColorCorrectionEffect": {
        "Contrast": 0.14,
        "Saturation": -0.06,
        "TintColor": [244, 236, 250],
    },
    "focalPoint": "Towering north grand organ pewter pipes uplit from below (#DF8A4E / #8E6AD0) above warm gallery sconces.",
    "excludedEffects": ["neon", "signs", "rain", "mirror_floors", "strong_sun_rays"],
}

PROPOSED_LIGHTS: tuple[dict[str, Any], ...] = (
    {
        "name": "GrandOrganUplightKey",
        "kind": "SpotLight",
        "shadows": True,
        "mobileShadows": False,
        "positionBlender": [0.0, 26.0, 2.5],
        "targetBlender": [0.0, 40.0, 15.5],
        "colorHex": "#DF8A4E",
        "robloxBrightness": 3.4,
        "robloxRange": 42.0,
        "angleDeg": 72.0,
        "blenderEnergy": 34000.0,
        "role": "Hero shadowed uplight sweeping upward across the grand organ pipes from below.",
    },
    {
        "name": "OrganVioletUnderwash",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, 35.5, 4.2],
        "colorHex": "#8E6AD0",
        "robloxBrightness": 1.5,
        "robloxRange": 34.0,
        "blenderEnergy": 11500.0,
        "role": "Muted cathedral violet bounce accenting the windchest base and flanking pipes.",
    },
    {
        "name": "CenterRotundaFill",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, -4.0, 18.5],
        "colorHex": "#9298BC",
        "robloxBrightness": 1.4,
        "robloxRange": 62.0,
        "blenderEnergy": 15500.0,
        "role": "Even readability fill keeping the sunken center floor and choir stones crisp.",
    },
    {
        "name": "WestGalleryGlow",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [-31.0, 0.0, 8.5],
        "colorHex": "#D4783A",
        "robloxBrightness": 1.35,
        "robloxRange": 32.0,
        "blenderEnergy": 7500.0,
        "role": "Warm gallery sconce wash highlighting WestGallery ramp access and Cantors.",
    },
    {
        "name": "EastGalleryGlow",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [31.0, 0.0, 8.5],
        "colorHex": "#D4783A",
        "robloxBrightness": 1.35,
        "robloxRange": 32.0,
        "blenderEnergy": 7500.0,
        "role": "Warm gallery sconce wash highlighting EastGallery ramp access and Cantors.",
    },
)

PROPOSED_EMITTERS: tuple[dict[str, Any], ...] = (
    {"name": "ChoirDust_Center", "kind": "ash_motes", "positionBlender": [0.0, 0.0, 11.0], "rateDesktop": 4.0, "rateMobile": 2.0, "colorHex": "#8A829C"},
    {"name": "ChoirMist_South", "kind": "low_mist", "positionBlender": [0.0, -24.0, 0.8], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#5A5274"},
    {"name": "ChoirMist_North", "kind": "low_mist", "positionBlender": [0.0, 26.0, 0.8], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#5A5274"},
    {"name": "OrganUplightMotes", "kind": "rising_motes", "positionBlender": [0.0, 38.5, 4.8], "rateDesktop": 4.0, "rateMobile": 2.0, "colorHex": "#8F62C8"},
    {"name": "OrganSconce_W", "kind": "rising_embers", "positionBlender": [-7.4, 39.8, 9.2], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "OrganSconce_E", "kind": "rising_embers", "positionBlender": [7.4, 39.8, 9.2], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "GallerySconce_W", "kind": "rising_embers", "positionBlender": [-39.0, 0.0, 9.2], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "GallerySconce_E", "kind": "rising_embers", "positionBlender": [39.0, 0.0, 9.2], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#C85620"},
)


@dataclass(frozen=True)
class ModuleDef:
    module_id: str
    category: str
    size_studs: tuple[float, float, float]
    planned_tris: int
    material_slots: int
    note: str


@dataclass(frozen=True)
class Placement:
    instance_name: str
    module_id: str
    location: tuple[float, float, float]
    rotation_z_deg: float
    collection: str


MODULAR_CATALOG: tuple[ModuleDef, ...] = (
    ModuleDef("choir_center_floor", "Room", (84.0, 84.0, 2.0), 476, 2, "Round matte #48454C ashlar disc w/ concentric stone & bronze rings."),
    ModuleDef("choir_gallery", "Room", (18.0, 40.0, 3.0), 104, 3, "Raised 7-sided chamfered gallery (+3) w/ obsidian walls, iron corbel trim & matching stone cap."),
    ModuleDef("choir_ramp", "Room", (12.0, 12.0, 3.0), 8, 1, "Smooth 12-stud-wide rising wedge ramp matching rotunda floor stone & cracks."),
    ModuleDef("choir_gallery_rail", "Room", (11.0, 0.5, 1.4), 96, 3, "Thin bronze & iron gallery rail (1.4 studs visual <= 1.5 cap)."),
    ModuleDef("choir_stone", "Cover", (3.2, 3.2, 2.2), 48, 3, "Squat choir stone (2.2 studs) w/ carved plinth & forged-iron reinforcement band."),
    ModuleDef("choir_wall_segment", "Room", (17.0, 2.4, 24.0), 144, 4, "Curved acoustic wall bay w/ recessed lancet, iron tie-bar & high wall sconce."),
    ModuleDef("choir_pipe_group", "LoreProp", (8.0, 2.0, 20.0), 328, 4, "5 octagonal tarnished-pewter organ pipes on windchest base w/ iron clamps & dimmed #8F62C8 uplight slit."),
    ModuleDef("choir_south_gate", "Room", (17.0, 2.52, 24.0), 144, 3, "Closed south entry arch up to Z=24 (clear 10x12 opening), iron jamb straps & keystone."),
    ModuleDef("choir_vault_rib", "RoofVisual", (40.0, 2.0, 4.0), 60, 2, "Double-tier molded overhead rib (Z=24..28) w/ overlapping boss, isolated in RoofVisual."),
    ModuleDef("choir_north_grand_organ", "LoreProp", (17.0, 2.4, 24.0), 828, 7, "NEW bespoke Floor 4 focal centerpiece: 9 octagonal pewter grand organ pipes, windchest plinth, dimmed #8F62C8 uplight grate, sconces & anchored drapes."),
)


def build_room_placements() -> list[Placement]:
    p: list[Placement] = [
        Placement("CenterFloor", "choir_center_floor", (0.0, 0.0, 0.0), 0.0, "VisualRoom"),
        Placement("WestGallery", "choir_gallery", (-33.0, 0.0, 0.0), 0.0, "VisualRoom"),
        Placement("EastGallery", "choir_gallery", (33.0, 0.0, 0.0), 180.0, "VisualRoom"),
        Placement("WestRamp_N", "choir_ramp", (-18.0, 12.0, 0.0), 180.0, "VisualRoom"),
        Placement("WestRamp_S", "choir_ramp", (-18.0, -12.0, 0.0), 180.0, "VisualRoom"),
        Placement("EastRamp_N", "choir_ramp", (18.0, 12.0, 0.0), 0.0, "VisualRoom"),
        Placement("EastRamp_S", "choir_ramp", (18.0, -12.0, 0.0), 0.0, "VisualRoom"),
        Placement("SouthGate", "choir_south_gate", (0.0, -40.5, 0.0), 0.0, "VisualRoom"),
        # Bespoke grand organ centerpiece replaces WallBay_04 at north focal apex (0, +41, 0).
        Placement("NorthGrandOrgan", "choir_north_grand_organ", (0.0, 41.0, 0.0), 0.0, "LoreProps"),
    ]
    for name, x, y in (("W_N", -29.5, 20.0), ("W_S", -29.5, -20.0), ("E_N", 29.5, 20.0), ("E_S", 29.5, -20.0)):
        p.append(Placement(f"GalleryRail_{name}", "choir_gallery_rail", (x, y, 3.0), 0.0, "VisualRoom"))
    for name, x, y in (("NW", -8.5, 9.5), ("NE", 8.5, 9.5), ("SW", -8.5, -9.5), ("SE", 8.5, -9.5)):
        p.append(Placement(f"ChoirStone_{name}", "choir_stone", (x, y, 0.0), 15.0, "VisualRoom"))
    for i in range(16):
        if i in (4, 12):  # 4 = NorthGrandOrgan, 12 = SouthGate
            continue
        a = i * 22.5
        x = round(41.0 * math.cos(math.radians(a)), 3)
        y = round(41.0 * math.sin(math.radians(a)), 3)
        p.append(Placement(f"WallBay_{i:02d}", "choir_wall_segment", (x, y, 0.0), (a - 90.0) % 360.0, "VisualRoom"))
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
        "estimatedSplitMeshPartCount": sum(mod[p.module_id].material_slots for p in placements),
        "estimatedTotalTriangles": sum(mod[p.module_id].planned_tris for p in placements),
        "textureCount": len(TEXTURE_SPECS),
        "shadowedLightCount": sum(1 for l in PROPOSED_LIGHTS if l["shadows"]),
        "unshadowedLightCount": sum(1 for l in PROPOSED_LIGHTS if not l["shadows"]),
        "emitterCount": len(PROPOSED_EMITTERS),
        "palette": PALETTE,
        "textures": [{"name": n, "family": f, "channel": c, "size": 256} for n, f, c in TEXTURE_SPECS],
        "blenderWorldBackground": {"colorHex": WORLD_BG_COLOR, "strength": WORLD_BG_STRENGTH},
        "proposedLightingPreset": PROPOSED_LIGHTING_PRESET,
        "proposedLights": [
            {**l, "positionRoblox": blender_to_roblox_pos(l["positionBlender"]),
             **({"targetRoblox": blender_to_roblox_pos(l["targetBlender"])} if "targetBlender" in l else {})}
            for l in PROPOSED_LIGHTS
        ],
        "proposedEmitters": [{**e, "positionRoblox": blender_to_roblox_pos(e["positionBlender"])} for e in PROPOSED_EMITTERS],
        "provisionalMarkers": PROVISIONAL_MARKERS,
        "collisionProxies": [
            {"name": n, "shape": s, "centerBlender": list(c), "sizeBlender": list(z),
             "centerRoblox": blender_to_roblox_pos(c), "sizeRoblox": [z[0], z[2], z[1]]}
            for n, c, z, s in COLLISION_PROXIES
        ],
        "modules": [
            {"moduleId": m.module_id, "category": m.category, "sizeStuds": list(m.size_studs),
             "plannedTriangles": m.planned_tris, "materialSlots": m.material_slots, "note": m.note}
            for m in MODULAR_CATALOG
        ],
        "placements": [
            {"instanceName": p.instance_name, "moduleId": p.module_id, "collection": p.collection,
             "locationBlender": list(p.location), "locationRoblox": blender_to_roblox_pos(p.location),
             "rotationZDeg": p.rotation_z_deg}
            for p in placements
        ],
    }


# --------------------------- Pure-Python PNG textures ---------------------------

def _hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _tile_noise(u: float, v: float, freq: int, seed: int) -> float:
    x, y = u * freq, v * freq
    x0, y0 = int(math.floor(x)) % freq, int(math.floor(y)) % freq
    x1, y1 = (x0 + 1) % freq, (y0 + 1) % freq
    tx, ty = x - math.floor(x), y - math.floor(y)
    sx, sy = tx * tx * (3.0 - 2.0 * tx), ty * ty * (3.0 - 2.0 * ty)
    c00, c10 = _hash2(x0, y0, seed), _hash2(x1, y0, seed)
    c01, c11 = _hash2(x0, y1, seed), _hash2(x1, y1, seed)
    return (c00 * (1.0 - sx) + c10 * sx) * (1.0 - sy) + (c01 * (1.0 - sx) + c11 * sx) * sy


def _fbm(u: float, v: float, base_freq: int, octaves: int, seed: int) -> float:
    total = norm = 0.0
    amp, freq = 0.5, base_freq
    for i in range(octaves):
        total += _tile_noise(u, v, freq, seed + i * 31) * amp
        norm += amp
        amp *= 0.5
        freq *= 2
    return total / max(norm, 1e-6)


def _clamp_u8(val: float) -> int:
    return max(0, min(255, int(round(val))))


def _encode_png_rgb(width: int, height: int, rows: Sequence[bytes]) -> bytes:
    def chunk(ctype: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    idat = zlib.compress(b"".join(b"\x00" + r for r in rows), level=6)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def _sample_rotunda_floor(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Choir amphitheater cut ashlar stone (#48454C mean, wide mortar, cracks, soot, matte)."""
    rows_n, cols_n = 5, 5
    gy = v * rows_n
    ri = int(math.floor(gy)) % rows_n
    gx = u * cols_n + (0.5 if (ri % 2 == 1) else 0.0)
    ci = int(math.floor(gx)) % cols_n
    fx, fy = gx - math.floor(gx), gy - math.floor(gy)
    edge_dist = min(fx, 1.0 - fx, fy, 1.0 - fy)
    n_macro = _fbm(u, v, 4, 3, seed + 601)
    n_micro = _fbm(u, v, 16, 2, seed + 619)
    slab_var = (_hash2(ci, ri, seed + 609) - 0.5) * 32.0
    mortar = edge_dist < 0.064 + 0.018 * (n_micro - 0.5)
    has_crack = _hash2(ci, ri, seed + 631) > 0.54
    crack = has_crack and (abs((fx + fy - 1.0) + 0.16 * (n_micro - 0.5)) < 0.022)
    soot = max(0.0, 1.0 - edge_dist / 0.18) * (0.48 + 0.52 * n_macro)
    bevel = 15.0 if (fx < 0.13 or fy < 0.13) else 0.0
    r = 96.0 + slab_var + bevel + (n_macro - 0.5) * 24.0 + (n_micro - 0.5) * 14.0 - soot * 24.0
    g = 93.0 + slab_var + bevel + (n_macro - 0.5) * 23.0 + (n_micro - 0.5) * 14.0 - soot * 24.0
    b = 101.0 + slab_var + bevel + (n_macro - 0.5) * 25.0 + (n_micro - 0.5) * 14.0 - soot * 22.0
    if mortar:
        return (_clamp_u8(18 + n_micro * 6), _clamp_u8(17 + n_micro * 6), _clamp_u8(23 + n_micro * 7)), 250
    if crack:
        return (_clamp_u8(24 + n_micro * 8), _clamp_u8(22 + n_micro * 8), _clamp_u8(30 + n_micro * 8)), 248
    rough = 204.0 + soot * 36.0 + (n_micro - 0.5) * 18.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(max(198.0, min(248.0, rough)))


def _sample_obsidian_wall(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    rows_n, cols_n = 8, 4
    gy = v * rows_n
    ri = int(math.floor(gy)) % rows_n
    gx = u * cols_n + (0.5 if (ri % 2 == 1) else 0.0)
    ci = int(math.floor(gx)) % cols_n
    fx, fy = gx - math.floor(gx), gy - math.floor(gy)
    n_macro = _fbm(u, v, 4, 3, seed + 641)
    n_streak = _fbm(u, v * 0.25, 8, 2, seed + 661)
    n_micro = _fbm(u, v, 24, 2, seed + 683)
    var = (_hash2(ci, ri, seed + 655) - 0.5) * 12.0
    if min(fx, 1.0 - fx, fy, 1.0 - fy) < 0.055:
        return (_clamp_u8(16 + n_micro * 6), _clamp_u8(14 + n_micro * 6), _clamp_u8(22 + n_micro * 8)), 246
    soot = max(0.0, n_streak - 0.42) * 1.4
    return (
        _clamp_u8(46 + var + (n_macro - 0.5) * 14 - soot * 14),
        _clamp_u8(41 + var + (n_macro - 0.5) * 13 - soot * 14),
        _clamp_u8(58 + var + (n_macro - 0.5) * 16 - soot * 10),
    ), _clamp_u8(216 + soot * 24 + (n_micro - 0.5) * 16)


def _sample_pewter_pipe(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Brushed vertical tarnished cathedral pewter for organ pipes."""
    brush = _tile_noise(u * 4.0, v * 0.5, 16, seed + 701)
    n_patina = _fbm(u, v, 6, 3, seed + 727)
    tarnish = max(0.0, 0.48 - n_patina) * 1.5
    return (
        _clamp_u8(126 + (brush - 0.5) * 20 - tarnish * 34),
        _clamp_u8(120 + (brush - 0.5) * 18 - tarnish * 32),
        _clamp_u8(140 + (brush - 0.5) * 22 - tarnish * 28),
    ), _clamp_u8(96 + tarnish * 64 + (brush - 0.5) * 22)


def _sample_carved_stone(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    n_macro = _fbm(u, v, 4, 3, seed + 751)
    n_micro = _fbm(u, v, 20, 2, seed + 769)
    joint = 1.0 if abs(((v * 3.0) % 1.0) - 0.5) > 0.46 else 0.0
    soot = max(0.0, 0.52 - n_macro) * 1.5
    return (
        _clamp_u8(108 + (n_macro - 0.5) * 26 + (n_micro - 0.5) * 12 - soot * 22 - joint * 26),
        _clamp_u8(98 + (n_macro - 0.5) * 24 + (n_micro - 0.5) * 12 - soot * 22 - joint * 24),
        _clamp_u8(122 + (n_macro - 0.5) * 28 + (n_micro - 0.5) * 14 - soot * 20 - joint * 26),
    ), _clamp_u8(198 + soot * 28 + joint * 36)


def _sample_forged_iron(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    n_h = _fbm(u, v, 8, 3, seed + 809)
    n_m = _fbm(u, v, 24, 2, seed + 827)
    rust = max(0.0, n_h - 0.70) * 2.1
    return (
        _clamp_u8(38 + (n_h - 0.5) * 16 + (n_m - 0.5) * 10 + rust * 28),
        _clamp_u8(36 + (n_h - 0.5) * 14 + (n_m - 0.5) * 9 + rust * 10),
        _clamp_u8(46 + (n_h - 0.5) * 16 + (n_m - 0.5) * 10 - rust * 4),
    ), _clamp_u8(108 + rust * 74 + (n_m - 0.5) * 22)


_SAMPLERS: dict[str, Callable[[float, float, int], tuple[tuple[int, int, int], int]]] = {
    "rotunda_floor": _sample_rotunda_floor,
    "obsidian_wall": _sample_obsidian_wall,
    "pewter_pipe": _sample_pewter_pipe,
    "carved_stone": _sample_carved_stone,
    "forged_iron": _sample_forged_iron,
}


def generate_procedural_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    for family, sampler in _SAMPLERS.items():
        a_rows: list[bytes] = []
        r_rows: list[bytes] = []
        for py in range(size):
            v = py / float(size)
            ab, rb = bytearray(size * 3), bytearray(size * 3)
            for px in range(size):
                (cr, cg, cb), rv = sampler(px / float(size), v, seed)
                off = px * 3
                ab[off], ab[off + 1], ab[off + 2] = cr, cg, cb
                rb[off] = rb[off + 1] = rb[off + 2] = rv
            a_rows.append(bytes(ab))
            r_rows.append(bytes(rb))
        base = next(n.rsplit("_", 1)[0] for n, f, c in TEXTURE_SPECS if f == family and c == "albedo")
        out[f"{base}_albedo"] = _encode_png_rgb(size, size, a_rows)
        out[f"{base}_roughness"] = _encode_png_rgb(size, size, r_rows)
    return out


# --------------------------- Blender-only builders ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float = 0.04, uv_scale: float = 1.0) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if not bsdf:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (uv_scale, uv_scale, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
    ia = bpy.data.images.load(str(albedo_path), check_existing=True)
    ia.colorspace_settings.name = "sRGB"
    ia.pack()
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = ia
    nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    ir = bpy.data.images.load(str(rough_path), check_existing=True)
    ir.colorspace_settings.name = "Non-Color"
    ir.pack()
    tr = nt.nodes.new("ShaderNodeTexImage")
    tr.image = ir
    nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    return mat


def _make_solid_mat(name: str, hex_code: str, roughness: float = 0.85, metallic: float = 0.0, emission_hex: str | None = None, emission_strength: float = 0.0) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba(hex_code)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if emission_hex and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = _hex_rgba(emission_hex)
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        elif emission_hex and "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = _hex_rgba(emission_hex)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def _add_box(bm: Any, center: Sequence[float], size: Sequence[float], rot: Sequence[float] = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
    m = Matrix.Translation(Vector(center)) @ Euler(rot, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    vset = set(ret["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for f in faces:
        f.material_index = mat_idx


def _add_oct_prism(bm: Any, center: Sequence[float], radius: float, length: float, mat_idx: int = 0, segments: int = 8) -> None:
    cx, cy, cz = center
    half = length * 0.5
    bot = [bm.verts.new((cx + radius * math.cos(2.0 * math.pi * i / segments), cy + radius * math.sin(2.0 * math.pi * i / segments), cz - half)) for i in range(segments)]
    top = [bm.verts.new((cx + radius * math.cos(2.0 * math.pi * i / segments), cy + radius * math.sin(2.0 * math.pi * i / segments), cz + half)) for i in range(segments)]
    nf = [bm.faces.new((bot[i], bot[(i + 1) % segments], top[(i + 1) % segments], top[i])) for i in range(segments)]
    nf.append(bm.faces.new(tuple(reversed(bot))))
    nf.append(bm.faces.new(tuple(top)))
    bmesh.ops.recalc_face_normals(bm, faces=nf)
    for f in nf:
        f.material_index = mat_idx


def _add_polygon_slab(bm: Any, pts_2d: Sequence[tuple[float, float]], z_bot: float, z_top: float, mat_idx: int = 0) -> None:
    bot = [bm.verts.new((px, py, z_bot)) for px, py in pts_2d]
    top = [bm.verts.new((px, py, z_top)) for px, py in pts_2d]
    n = len(pts_2d)
    all_v = bot + top
    centroid = Vector((sum(v.co.x for v in all_v) / len(all_v), sum(v.co.y for v in all_v) / len(all_v), sum(v.co.z for v in all_v) / len(all_v)))
    for fv in [tuple(reversed(bot)), tuple(top)] + [(bot[i], bot[(i + 1) % n], top[(i + 1) % n], top[i]) for i in range(n)]:
        f = bm.faces.new(fv)
        f.material_index = mat_idx
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - centroid) < 0.0:
            f.normal_flip()


def _add_wedge(bm: Any, size: Sequence[float], mat_idx: int = 0) -> None:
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

    # 1. Round sunken center floor disc (ashlar stone texture + subtle stepped bronze ring).
    bm = bmesh.new()
    res = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=48, radius1=42.0, radius2=42.0, depth=2.0)
    for v in res["verts"]:
        v.co.z -= 1.0
    for r in (12.0, 24.0, 33.0):
        ring = bmesh.ops.create_cone(bm, cap_ends=False, cap_tris=False, segments=48, radius1=r + 0.16, radius2=r + 0.16, depth=0.03)
        for v in ring["verts"]:
            v.co.z += 0.016
            for f in v.link_faces:
                f.material_index = 1
    out["choir_center_floor"] = _finalize("choir_center_floor", bm, [mats["floor"], mats["bronze"]])

    # 2. Exact convex 7-sided chamfered gallery slab (R <= 40.31 < 41.0; matching floor stone cap).
    bm = bmesh.new()
    gal_pts = [(9.0, -20.0), (9.0, 20.0), (-2.0, 20.0), (-6.0, 10.0), (-7.2, 0.0), (-6.0, -10.0), (-2.0, -20.0)]
    cap_pts = [(8.7, -19.7), (8.7, 19.7), (-1.9, 19.7), (-5.8, 9.9), (-6.9, 0.0), (-5.8, -9.9), (-1.9, -19.7)]
    _add_polygon_slab(bm, gal_pts, 0.0, 3.0, mat_idx=0)
    _add_polygon_slab(bm, cap_pts, 3.0, 3.025, mat_idx=1)
    # Forged-iron inner gallery lip trim along straight X = +8.85 (world |X|=24.15).
    for gy in (-12.0, 0.0, 12.0):
        _add_box(bm, (8.92, gy, 2.75), (0.18, 9.0, 0.42), mat_idx=2)
    out["choir_gallery"] = _finalize("choir_gallery", bm, [mats["wall"], mats["floor_gallery"], mats["iron"]])

    # 3. Smooth wedge ramp matching rotunda floor stone texture & cracks.
    bm = bmesh.new()
    _add_wedge(bm, (12.0, 12.0, 3.0), mat_idx=0)
    out["choir_ramp"] = _finalize("choir_ramp", bm, [mats["floor_ramp"]])

    # 4. Thin bronze & iron gallery rail (1.4 studs tall <= 1.5 cap).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.16), (11.0, 0.50, 0.32), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 1.32), (11.0, 0.22, 0.16), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 0.78), (11.0, 0.14, 0.12), mat_idx=0)
    for x in (-5.0, -2.5, 0.0, 2.5, 5.0):
        _add_box(bm, (x, 0.0, 0.70), (0.28, 0.28, 1.40), mat_idx=2)
    out["choir_gallery_rail"] = _finalize("choir_gallery_rail", bm, [mats["bronze"], mats["wall"], mats["iron"]])

    # 5. Squat choir stone (2.2 studs <= 2.5 max) w/ carved plinth & iron band.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.35), (3.2, 3.2, 0.70), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 1.40), (2.6, 2.6, 1.40), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 1.30), (2.74, 2.74, 0.20), mat_idx=2)
    _add_box(bm, (0.0, 0.0, 2.10), (3.0, 3.0, 0.20), mat_idx=0)
    out["choir_stone"] = _finalize("choir_stone", bm, [mats["stone"], mats["wall"], mats["iron"]])

    # 6. Acoustic wall bay w/ recessed lancet, iron tie-bar & high anchored wall sconce.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.6, 12.0), (17.0, 1.2, 24.0), mat_idx=0)
    _add_box(bm, (0.0, -0.08, 8.2), (6.4, 0.36, 13.6), mat_idx=1)
    _add_box(bm, (-7.8, -0.32, 12.0), (1.42, 1.42, 24.0), mat_idx=1)
    _add_box(bm, (7.8, -0.32, 12.0), (1.42, 1.42, 24.0), mat_idx=1)
    _add_box(bm, (0.0, -0.34, 15.6), (14.4, 0.16, 0.22), mat_idx=2)
    _add_box(bm, (-2.6, -0.34, 19.2), (5.8, 0.90, 1.15), (0.0, -0.44, 0.0), mat_idx=1)
    _add_box(bm, (2.6, -0.34, 19.2), (5.8, 0.90, 1.15), (0.0, 0.44, 0.0), mat_idx=1)
    _add_box(bm, (0.0, -0.22, 23.22), (17.0, 1.62, 1.56), mat_idx=1)
    # Anchored iron wall sconce bracket + warm ember core high at Z=8.8 (outside combat, zero gap).
    _add_box(bm, (0.0, -0.24, 8.6), (0.42, 0.56, 1.15), mat_idx=2)
    _add_box(bm, (0.0, -0.78, 8.7), (0.16, 0.68, 0.16), mat_idx=2)
    _add_box(bm, (0.0, -1.04, 8.80), (0.50, 0.50, 0.14), mat_idx=2)
    _add_box(bm, (0.0, -1.04, 9.02), (0.28, 0.28, 0.36), (0.0, 0.0, 0.78), mat_idx=3)
    out["choir_wall_segment"] = _finalize("choir_wall_segment", bm, [mats["wall"], mats["stone"], mats["iron"], mats["ember"]])

    # 7. Sealed octagonal pewter pipe cluster w/ iron clamps & dimmed #8F62C8 base uplight slit.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.5, 1.0), (8.0, 1.6, 2.0), mat_idx=1)
    _add_box(bm, (0.0, -0.34, 1.72), (6.6, 0.18, 0.26), mat_idx=3)  # Dimmed violet uplight slit
    for x, h in ((-3.0, 14.0), (-1.5, 19.0), (0.0, 12.0), (1.5, 20.0), (3.0, 16.0)):
        _add_oct_prism(bm, (x, 0.0, h * 0.5 + 1.0), 0.60, h - 2.0, mat_idx=0)
        _add_oct_prism(bm, (x, 0.0, h + 0.15), 0.70, 0.34, mat_idx=2)
    for cz in (6.5, 11.2):
        _add_box(bm, (0.0, 0.26, cz), (7.6, 1.24, 0.28), mat_idx=2)  # Iron clamp bar anchored into backing
    out["choir_pipe_group"] = _finalize("choir_pipe_group", bm, [mats["pewter"], mats["stone"], mats["iron"], mats["organ_glow"]])

    # 8. Closed south entry arch up to Z=24 (10x12 clear opening, staggered seams).
    bm = bmesh.new()
    _add_box(bm, (-7.75, -0.2, 12.0), (1.5, 1.4, 24.0), mat_idx=0)
    _add_box(bm, (7.75, -0.2, 12.0), (1.5, 1.4, 24.0), mat_idx=0)
    _add_box(bm, (0.0, -0.2, 20.0), (14.2, 1.42, 8.0), mat_idx=0)
    _add_box(bm, (-6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)
    _add_box(bm, (6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)
    for jx in (-6.0, 6.0):
        _add_box(bm, (jx, 1.24, 4.2), (2.14, 0.14, 0.34), mat_idx=2)
        _add_box(bm, (jx, 1.24, 9.8), (2.14, 0.14, 0.34), mat_idx=2)
    _add_box(bm, (0.0, 0.0, 14.0), (14.16, 2.52, 4.0), mat_idx=1)
    _add_box(bm, (0.0, 1.32, 14.0), (1.35, 0.24, 4.24), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 23.2), (17.16, 2.0, 1.6), mat_idx=1)
    out["choir_south_gate"] = _finalize("choir_south_gate", bm, [mats["wall"], mats["stone"], mats["iron"]])

    # 9. Double-tier molded RoofVisual cross rib (Z=24..28) w/ overlapping central boss.
    bm = bmesh.new()
    _add_box(bm, (-9.5, 0.0, 1.8), (21.0, 1.8, 1.4), (0.0, -0.14, 0.0), mat_idx=0)
    _add_box(bm, (9.5, 0.0, 1.8), (21.0, 1.8, 1.4), (0.0, 0.14, 0.0), mat_idx=0)
    _add_box(bm, (-9.5, 0.0, 1.05), (20.6, 0.88, 0.42), (0.0, -0.14, 0.0), mat_idx=1)
    _add_box(bm, (9.5, 0.0, 1.05), (20.6, 0.88, 0.42), (0.0, 0.14, 0.0), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 2.4), (3.0, 2.4, 1.6), mat_idx=1)
    out["choir_vault_rib"] = _finalize("choir_vault_rib", bm, [mats["wall"], mats["stone"]])

    # 10. NEW bespoke Floor 4 hero north grand organ centerpiece (replaces WallBay_04 at (0, +41, 0)).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.65, 12.0), (17.0, 1.3, 24.0), mat_idx=6)  # Solid obsidian backing
    # Stepped carved stone windchest plinth (Z=0..4.2) + dimmed #8F62C8 uplight grate.
    _add_box(bm, (0.0, -0.45, 1.1), (14.4, 2.3, 2.2), mat_idx=1)
    _add_box(bm, (0.0, -0.35, 3.2), (12.8, 2.0, 2.0), mat_idx=1)
    _add_box(bm, (0.0, -1.42, 3.92), (11.6, 0.18, 0.34), mat_idx=3)  # Dimmed violet uplight strip
    # Flanking stone pilasters w/ iron collars & high sconces anchored into wall.
    for px in (-7.6, 7.6):
        _add_box(bm, (px, -0.35, 12.0), (1.8, 1.5, 24.0), mat_idx=1)
        for cz in (6.5, 13.5, 19.5):
            _add_box(bm, (px, -1.14, cz), (1.96, 0.14, 0.34), mat_idx=2)
        _add_box(bm, (px * 0.96, -1.25, 8.6), (0.34, 0.56, 0.90), mat_idx=2)
        _add_box(bm, (px * 0.96, -1.56, 9.10), (0.48, 0.48, 0.16), mat_idx=2)
        _add_box(bm, (px * 0.96, -1.56, 9.34), (0.28, 0.28, 0.38), (0.0, 0.0, 0.78), mat_idx=4)
    # 9 towering octagonal pewter organ pipes ascending in a gothic V-crown (Z=4.0..22.8).
    for idx, (ox, top_z) in enumerate((
        (-5.2, 14.5), (-3.9, 17.5), (-2.6, 20.0), (-1.3, 21.6),
        (0.0, 22.8),
        (1.3, 21.6), (2.6, 20.0), (3.9, 17.5), (5.2, 14.5),
    )):
        rad = 0.56 if idx == 4 else (0.50 if abs(ox) <= 2.6 else 0.44)
        pipe_h = top_z - 4.0
        _add_oct_prism(bm, (ox, -0.25, 4.0 + pipe_h * 0.5), rad, pipe_h, mat_idx=0)
        _add_oct_prism(bm, (ox, -0.25, top_z + 0.16), rad + 0.10, 0.36, mat_idx=2)
    # Forged-iron clamp bars anchoring pipes straight into the Y=0.0 basalt backing.
    for cz in (8.2, 13.0):
        _add_box(bm, (0.0, 0.15, cz), (12.2, 1.38, 0.30), mat_idx=2)
    # Wall-bracketed muted-violet acoustic drapes framing outer pipes.
    for dx in (-6.15, 6.15):
        _add_box(bm, (dx, -0.02, 16.4), (0.95, 0.46, 0.22), mat_idx=2)
        _add_box(bm, (dx, -0.14, 12.25), (0.82, 0.10, 8.3), mat_idx=5)
        _add_box(bm, (dx, -0.14, 7.25), (0.48, 0.10, 1.9), mat_idx=5)
    _add_box(bm, (0.0, -0.24, 23.22), (17.0, 1.66, 1.56), mat_idx=1)
    out["choir_north_grand_organ"] = _finalize(
        "choir_north_grand_organ",
        bm,
        [mats["pewter"], mats["stone"], mats["iron"], mats["organ_glow"], mats["ember"], mats["banner"], mats["wall"]],
    )
    return out


def _safe_gltf(path: Path, objs: Sequence[Any]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    kw: dict[str, Any] = {"filepath": str(path), "export_format": "GLB", "use_selection": True, "export_yup": True, "export_apply": True}
    if "export_materials" in bpy.ops.export_scene.gltf.get_rna_type().properties:
        kw["export_materials"] = "EXPORT"
    bpy.ops.export_scene.gltf(**kw)


def _setup_subtle_compositor(scene: Any) -> None:
    try:
        scene.use_nodes = True
        nt = getattr(scene, "node_tree", None)
        if nt is None:
            return
        nodes, links = nt.nodes, nt.links
        rl = next((n for n in nodes if n.type == "R_LAYERS"), None)
        comp = next((n for n in nodes if n.type == "COMPOSITE"), None)
        if not rl or not comp:
            return
        glare = nodes.new("CompositorNodeGlare")
        for attr, val in (("glare_type", "FOG_GLOW"), ("quality", "MEDIUM"), ("threshold", 1.65), ("mix", -0.62), ("size", 6)):
            if hasattr(glare, attr):
                setattr(glare, attr, val)
        links.new(rl.outputs["Image"], glare.inputs["Image"])
        links.new(glare.outputs["Image"], comp.inputs["Image"])
    except Exception as exc:  # pragma: no cover
        print(f"NOTE: skipped optional compositor glare ({exc})")


def generate(out_dir: Path, seed: int = 2026, render: bool = False, export_fbx: bool = False) -> dict[str, Any]:
    if not HAS_BLENDER:
        raise RuntimeError("Run inside Blender 4.x/5.x: blender --background --python hollow_choir_kit.py -- ...")
    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32

    tex_dir = out_dir / "textures"
    tex_dir.mkdir(parents=True, exist_ok=True)
    tex_paths: dict[str, Path] = {}
    for name, data in generate_procedural_texture_pngs(size=256, seed=seed).items():
        p = tex_dir / f"{name}.png"
        p.write_bytes(data)
        tex_paths[name] = p

    mats = {
        "floor": _make_textured_mat("ChoirRotundaFloor", tex_paths["choir_rotunda_floor_albedo"], tex_paths["choir_rotunda_floor_roughness"], metallic=0.02, uv_scale=7.0),
        "floor_gallery": _make_textured_mat("ChoirGalleryFloor", tex_paths["choir_rotunda_floor_albedo"], tex_paths["choir_rotunda_floor_roughness"], metallic=0.02, uv_scale=2.6),
        "floor_ramp": _make_textured_mat("ChoirRampFloor", tex_paths["choir_rotunda_floor_albedo"], tex_paths["choir_rotunda_floor_roughness"], metallic=0.02, uv_scale=1.6),
        "wall": _make_textured_mat("ChoirObsidianWall", tex_paths["choir_obsidian_wall_albedo"], tex_paths["choir_obsidian_wall_roughness"], metallic=0.04, uv_scale=1.6),
        "pewter": _make_textured_mat("ChoirOrganPewter", tex_paths["organ_pewter_pipe_albedo"], tex_paths["organ_pewter_pipe_roughness"], metallic=0.78, uv_scale=1.5),
        "stone": _make_textured_mat("ChoirCarvedStone", tex_paths["choir_carved_stone_albedo"], tex_paths["choir_carved_stone_roughness"], metallic=0.04, uv_scale=1.6),
        "iron": _make_textured_mat("ChoirForgedIron", tex_paths["choir_forged_iron_albedo"], tex_paths["choir_forged_iron_roughness"], metallic=0.84, uv_scale=1.8),
        "bronze": _make_solid_mat("ChoirBronzeTrim", PALETTE["rail_bronze"], roughness=0.46, metallic=0.72),
        "banner": _make_solid_mat("ChoirBannerPlum", PALETTE["banner_plum"], roughness=0.94, metallic=0.0),
        "organ_glow": _make_solid_mat("ChoirOrganUplight", PALETTE["organ_uplight"], roughness=0.55, metallic=0.0, emission_hex=PALETTE["organ_uplight"], emission_strength=1.65),
        "ember": _make_solid_mat("ChoirEmberGlow", PALETTE["ember_glow"], roughness=0.45, metallic=0.0, emission_hex=PALETTE["ember_glow"], emission_strength=4.2),
    }

    cols = {}
    for n in ("VisualRoom", "RoofVisual", "LoreProps", "CollisionProxies", "Lighting"):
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

    unwrapped: set[str] = set()
    for obj in objs:
        if obj.data.name in unwrapped:
            continue
        unwrapped.add(obj.data.name)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.015)
        bpy.ops.object.mode_set(mode="OBJECT")

    cols["CollisionProxies"].hide_render = True
    for n, c, s, shape in COLLISION_PROXIES:
        bm = bmesh.new()
        if shape.startswith("wedge"):
            _add_wedge(bm, s)
            for v in bm.verts:
                v.co.z -= s[2] * 0.5
        else:
            _add_box(bm, (0.0, 0.0, 0.0), s)
        po = bpy.data.objects.new(n, _finalize(n, bm, []))
        po.location = Vector(c)
        if shape == "wedge_west_up":
            po.rotation_euler = (0.0, 0.0, math.pi)
        elif shape.startswith("box_rot_"):
            po.rotation_euler = (0.0, 0.0, math.radians(float(shape[8:])))
        po.hide_render = True
        po.hide_viewport = True
        cols["CollisionProxies"].objects.link(po)

    if tris > BUDGET["maxEnvironmentTriangles"]:
        raise ValueError(f"Hollow Choir triangle budget exceeded: {tris}")

    ex = out_dir / "exports"
    kit_dir = ex / "kit"
    kit_dir.mkdir(parents=True, exist_ok=True)

    # Save world background & all 5 lights inside .blend (GLB exports strictly mesh-only).
    world = bpy.data.worlds.new("HollowChoirWorld")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = _hex_rgba(WORLD_BG_COLOR)
        bg.inputs["Strength"].default_value = WORLD_BG_STRENGTH
    scene.world = world

    for lspec in PROPOSED_LIGHTS:
        ltype = "SPOT" if lspec["kind"] == "SpotLight" else "POINT"
        ld = bpy.data.lights.new(lspec["name"], type=ltype)
        ld.energy = float(lspec["blenderEnergy"])
        ld.color = _hex_rgba(lspec["colorHex"])[:3]
        ld.use_shadow = bool(lspec["shadows"])
        if ltype == "SPOT":
            ld.spot_size = math.radians(float(lspec["angleDeg"]))
            ld.spot_blend = 0.55
            ld.shadow_soft_size = 1.6
        else:
            ld.shadow_soft_size = 2.6
        lo = bpy.data.objects.new(lspec["name"], ld)
        lo.location = Vector(lspec["positionBlender"])
        if "targetBlender" in lspec:
            lo.rotation_euler = (Vector(lspec["targetBlender"]) - Vector(lspec["positionBlender"])).to_track_quat("-Z", "Y").to_euler()
        cols["Lighting"].objects.link(lo)

    blend_path = ex / f"{ASSET_ID}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    roof = list(cols["RoofVisual"].objects)
    room = [o for o in objs if o not in roof]
    _safe_gltf(ex / f"{ASSET_ID}.glb", room)
    _safe_gltf(ex / f"{ASSET_ID}_roof.glb", roof)

    kit_files: dict[str, str] = {}
    for mod in MODULAR_CATALOG:
        to = bpy.data.objects.new(mod.module_id, meshes[mod.module_id])
        scene.collection.objects.link(to)
        pg = kit_dir / f"{mod.module_id}.glb"
        _safe_gltf(pg, [to])
        kit_files[mod.module_id] = str(pg)
        if export_fbx:
            bpy.ops.object.select_all(action="DESELECT")
            to.select_set(True)
            bpy.context.view_layer.objects.active = to
            bpy.ops.export_scene.fbx(filepath=str(kit_dir / f"{mod.module_id}.fbx"), use_selection=True, axis_forward="-Z", axis_up="Y")
        bpy.data.objects.remove(to, do_unlink=True)

    renders: dict[str, str] = {}
    if render:
        rd = out_dir / "renders"
        rd.mkdir(parents=True, exist_ok=True)
        _setup_subtle_compositor(scene)
        cd = bpy.data.cameras.new("ChoirCamera")
        co = bpy.data.objects.new("ChoirCamera", cd)
        scene.collection.objects.link(co)
        scene.camera = co
        scene.render.resolution_x, scene.render.resolution_y = 1280, 720

        cd.type, cd.lens = "PERSP", 26.0
        co.location = (0.0, -37.0, 9.0)
        co.rotation_euler = (Vector((0.0, 38.0, 10.0)) - Vector((0.0, -37.0, 9.0))).to_track_quat("-Z", "Y").to_euler()
        p1 = rd / f"{ASSET_ID}_south_entry_perspective.png"
        scene.render.filepath = str(p1)
        bpy.ops.render.render(write_still=True)
        renders["southEntryPerspective"] = str(p1)

        co.location = (-6.0, 10.0, 5.5)
        co.rotation_euler = (Vector((0.0, 41.0, 13.0)) - Vector((-6.0, 10.0, 5.5))).to_track_quat("-Z", "Y").to_euler()
        p2 = rd / f"{ASSET_ID}_organ_uplight_focal.png"
        scene.render.filepath = str(p2)
        bpy.ops.render.render(write_still=True)
        renders["organUplightFocal"] = str(p2)

        for o in cols["RoofVisual"].objects:
            o.hide_render = True
        cd.type, cd.ortho_scale = "ORTHO", 94.0
        co.location, co.rotation_euler = (0.0, 0.0, 62.0), (0.0, 0.0, 0.0)
        p3 = rd / f"{ASSET_ID}_topdown_layout.png"
        scene.render.filepath = str(p3)
        bpy.ops.render.render(write_still=True)
        renders["topDownLayout"] = str(p3)

    manifest = layout_summary()
    manifest["status"] = "PROPOSED_GENERATED_ROOM"
    manifest["measuredTotalTriangles"] = tris
    manifest["files"] = {"blend": str(blend_path), "roomGlb": str(ex / f"{ASSET_ID}.glb"), "roofGlb": str(ex / f"{ASSET_ID}_roof.glb"), "textures": {k: str(v) for k, v in tex_paths.items()}, "kit": kit_files, "renders": renders}
    (out_dir / "PROPOSED_ROOM_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    ap = argparse.ArgumentParser(description="Generate Floor 4 Hollow Choir kit (v2 look-dev)")
    ap.add_argument("--out-dir", type=Path, default=Path(__file__).resolve().parent / ASSET_ID)
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--render", action="store_true")
    ap.add_argument("--export-fbx", action="store_true")
    ap.add_argument("--print-layout-json", action="store_true")
    return ap.parse_args(argv)


def main() -> None:
    a = parse_args(sys.argv[1:])
    if a.print_layout_json:
        print(json.dumps(layout_summary(), indent=2))
        return
    m = generate(a.out_dir, a.seed, a.render, a.export_fbx)
    print(f"Generated {m['assetId']}: {m['measuredTotalTriangles']} tris -> {a.out_dir}")


if __name__ == "__main__":
    main()
