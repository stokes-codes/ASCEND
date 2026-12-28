"""Blender 4.x/5.x modular gothic kit & look-dev pass for Floor 5 - Sentinel Well (ART-04 / Wave 3C v2).

Most special Milestone-1 encounter arena (temporary HollowSentinel fight — NOT a canon boss arena).
Applies Joshua's approved Floor 2 quality/brightness bar (#8160937993) and bespoke-floor art direction
(#8160533875) while keeping ALL 13 Studio-tested COLLISION_PROXIES and src/server/Art/LightingPresets.luau
100% untouched:
1. Surfaces: 10 packed 256x256 pure-Python PBR PNGs (<= 12 cap, zero downloads) — sanctum slate floor
   (#48454C mean, matte 0.78-0.98), soot-streaked obsidian basalt walls, pale silver-ash fluted granite
   pillars, heavy blackened forged iron, and burnished bronze well-rim trims.
2. 5 NEW Bespoke Floor 5 Modules (11/12 cap, zero floating parts, strict outward centroid normals):
   - #7 well_central_oculus_seal: flush sealed monumental well rim (r=18), 8 radial iron grate bars,
     solid iron hub & dimmed recessed #B8491C ember seam (NOT glyph-like, zero depth, walkable).
   - #8 well_north_sentinel_apse: towering 28-stud spire-arch echoing HollowSentinel's mitred helm w/
     iron lancet grille, dimmed vertical #B8491C hearth slits & wall-bolted crimson banners.
   - #9 well_hanging_crown_brazier: 4 suspended octagonal fire-crowns (RoofVisual Z=28 -> 18.5).
   - #10 well_wall_spire_sconce: 8 twin-prong spire wall torches mounted high on outer bays.
   - #11 well_perimeter_rubble_chains: 8 grounded rubble pairs + wall-anchored iron chains.
3. Brighter Floor 1 lighting saved inside .blend (1 shadowed SpotLight dramatic central well shaft +
   4 unshadowed PointLights; world bg strength 1.9).
4. Air & soft glow: 8 lightweight ash/ember emitter specs (<= 12) + guarded FOG_GLOW compositor.

    blender --background --factory-startup --python-exit-code 1 --python assets/blender/gemini/sentinel_well_kit.py -- \\
        --out-dir /tmp/ascend-test/sentinel_well_v2 --seed 2026 --render --export-fbx
Offline: python3 assets/blender/gemini/sentinel_well_kit.py --print-layout-json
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

ASSET_ID = "sentinel_well_v1"
DISPLAY_NAME = "Floor 5 - Sentinel Well Modular Gothic Kit v2 (HollowSentinel Hero Arena)"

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
BUDGET = {
    "maxEnvironmentTriangles": 20000,
    "maxModularMeshParts": 12,
    "maxEstimatedSplitParts": 280,
    "maxShadowedLights": 1,
    "maxUnshadowedLights": 4,
    "maxRoomEmitters": 12,
    "maxTextures": 12,
}

# Every emissive color maintains >= 120 Euclidean RGB distance from tellGold (#F5C542).
PALETTE = {
    "floor": "#48454C",
    "floor_inlay": "#3F3C44",
    "wall": "#24212D",
    "arch": "#3B3746",
    "pillar": "#867E92",
    "iron_dark": "#23222B",
    "bronze_trim": "#A6823E",
    "banner_crimson": "#421E2C",
    "well_ember": "#B8491C",      # RGB dist 140.4 from #F5C542
    "crown_fire": "#C85620",      # RGB dist 124.5 from #F5C542
    "tell_gold_ref": "#F5C542",   # Reference only — never used on environment geometry!
}

EMISSIVE_PALETTE_KEYS = ("well_ember", "crown_fire")

# 10 packed deterministic 256x256 PBR textures (5 albedo + 5 roughness <= 12 cap).
TEXTURE_SPECS: tuple[tuple[str, str, str], ...] = (
    ("well_sanctum_slate_albedo", "sanctum_slate", "albedo"),
    ("well_sanctum_slate_roughness", "sanctum_slate", "roughness"),
    ("sentinel_basalt_wall_albedo", "basalt_wall", "albedo"),
    ("sentinel_basalt_wall_roughness", "basalt_wall", "roughness"),
    ("sentinel_pillar_granite_albedo", "pillar_granite", "albedo"),
    ("sentinel_pillar_granite_roughness", "pillar_granite", "roughness"),
    ("sentinel_forged_iron_albedo", "forged_iron", "albedo"),
    ("sentinel_forged_iron_roughness", "forged_iron", "roughness"),
    ("sentinel_burnished_bronze_albedo", "burnished_bronze", "albedo"),
    ("sentinel_burnished_bronze_roughness", "burnished_bronze", "roughness"),
)

PROVISIONAL_MARKERS = {
    "playerSouthEntranceBlender": [0.0, -40.0, 0.0],
    "bossFocalCenterBlender": [0.0, 8.0, 0.0],
}

PILLARS = (("NW", -22.0, 22.0), ("NE", 22.0, 22.0), ("SW", -22.0, -22.0), ("SE", 22.0, -22.0))

# UNTOUCHED authoritative server-owned CollisionProxies (all 13 verified in Studio 0/36 escapes & 18-stud rush).
COLLISION_PROXIES: tuple[tuple[str, tuple[float, float, float], tuple[float, float, float]], ...] = (
    ("Proxy_Floor", (0.0, 0.0, -1.0), (90.0, 90.0, 2.0)),
    ("Proxy_NorthWall", (0.0, 45.0, 14.0), (92.0, 2.0, 28.0)),
    ("Proxy_SouthWall", (0.0, -45.0, 14.0), (92.0, 2.0, 28.0)),
    ("Proxy_WestWall", (-45.0, 0.0, 14.0), (2.0, 92.0, 28.0)),
    ("Proxy_EastWall", (45.0, 0.0, 14.0), (2.0, 92.0, 28.0)),
    ("Proxy_Corner_NW", (-44.0, 44.0, 14.0), (6.0, 6.0, 28.0)),
    ("Proxy_Corner_NE", (44.0, 44.0, 14.0), (6.0, 6.0, 28.0)),
    ("Proxy_Corner_SW", (-44.0, -44.0, 14.0), (6.0, 6.0, 28.0)),
    ("Proxy_Corner_SE", (44.0, -44.0, 14.0), (6.0, 6.0, 28.0)),
) + tuple((f"Proxy_Pillar_{n}", (x, y, 12.0), (6.0, 6.0, 24.0)) for n, x, y in PILLARS)

# Brighter Floor 1 lighting matching Joshua's Floor 2 pick (#8160338008) — saved inside .blend!
WORLD_BG_COLOR = "#161420"
WORLD_BG_STRENGTH = 1.9

PROPOSED_LIGHTING_PRESET = {
    "presetName": "SentinelWell",
    "ownerToApply": "ART-02 (src/server/Art/LightingPresets.luau)",
    "desktopTechnology": "Future",
    "mobileSafeTechnology": "ShadowMap",
    "GlobalShadowsDesktop": True,
    "GlobalShadowsMobile": False,
    "Ambient": [28, 28, 42],
    "OutdoorAmbient": [18, 20, 32],
    "Brightness": 1.05,
    "ClockTime": 0.1,
    "GeographicLatitude": 0,
    "EnvironmentDiffuseScale": 0.22,
    "EnvironmentSpecularScale": 0.18,
    "Atmosphere": {
        "Density": 0.25,
        "DensityMobileReduced": 0.15,
        "Offset": 0.08,
        "Color": [38, 34, 52],
        "Decay": [28, 22, 38],
        "Glare": 0.0,
        "Haze": 1.15,
    },
    "BloomEffect": {
        "Intensity": 0.22,
        "IntensityMobileReduced": 0.08,
        "Size": 16,
        "Threshold": 1.26,
    },
    "ColorCorrectionEffect": {
        "Contrast": 0.15,
        "Saturation": -0.05,
        "TintColor": [248, 238, 238],
    },
    "focalPoint": "Sealed monumental central well rim (r=18) lit by dramatic overhead shaft beneath 4 iron fire-crowns & north spire apse.",
    "excludedEffects": ["neon", "signs", "rain", "mirror_floors", "strong_sun_rays"],
}

PROPOSED_LIGHTS: tuple[dict[str, Any], ...] = (
    {
        "name": "CentralWellOculusKey",
        "kind": "SpotLight",
        "shadows": True,
        "mobileShadows": False,
        "positionBlender": [0.0, -8.0, 26.5],
        "targetBlender": [0.0, 4.0, 0.0],
        "colorHex": "#E6A05C",
        "robloxBrightness": 3.8,
        "robloxRange": 54.0,
        "angleDeg": 76.0,
        "blenderEnergy": 42000.0,
        "role": "Hero shadowed shaft descending straight onto the central sealed well and HollowSentinel.",
    },
    {
        "name": "ColdPerimeterFill_South",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, -28.0, 19.0],
        "colorHex": "#7686B4",
        "robloxBrightness": 1.35,
        "robloxRange": 58.0,
        "blenderEnergy": 13500.0,
        "role": "Cold slate readability fill across the south entrance and outer rush lanes.",
    },
    {
        "name": "ColdPerimeterFill_North",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, 32.0, 19.0],
        "colorHex": "#7686B4",
        "robloxBrightness": 1.30,
        "robloxRange": 56.0,
        "blenderEnergy": 12500.0,
        "role": "Cool stone fill separating silver-ash pillars from dark basalt rear bays.",
    },
    {
        "name": "WellDepthEmberBounce",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, 0.0, 4.2],
        "colorHex": "#C85E28",
        "robloxBrightness": 1.45,
        "robloxRange": 32.0,
        "blenderEnergy": 9500.0,
        "role": "Subtle warm furnace bounce rising from the sealed central well grate.",
    },
    {
        "name": "NorthApseSconceGlow",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, 39.5, 11.0],
        "colorHex": "#D07036",
        "robloxBrightness": 1.85,
        "robloxRange": 34.0,
        "blenderEnergy": 9500.0,
        "role": "Warm spire-arch rim framing HollowSentinel's north silhouette.",
    },
)

PROPOSED_EMITTERS: tuple[dict[str, Any], ...] = (
    {"name": "WellHeatMotes_Center", "kind": "rising_embers", "positionBlender": [0.0, 0.0, 1.2], "rateDesktop": 5.0, "rateMobile": 2.0, "colorHex": "#B8491C"},
    {"name": "WellAsh_Arena", "kind": "ash_motes", "positionBlender": [0.0, 0.0, 14.0], "rateDesktop": 4.0, "rateMobile": 2.0, "colorHex": "#8C8498"},
    {"name": "CrownFire_NW", "kind": "rising_embers", "positionBlender": [-14.0, 14.0, 19.6], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "CrownFire_NE", "kind": "rising_embers", "positionBlender": [14.0, 14.0, 19.6], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "CrownFire_SW", "kind": "rising_embers", "positionBlender": [-14.0, -14.0, 19.6], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "CrownFire_SE", "kind": "rising_embers", "positionBlender": [14.0, -14.0, 19.6], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "ApseSpireGlow_W", "kind": "rising_embers", "positionBlender": [-10.0, 42.5, 11.2], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#B8491C"},
    {"name": "ApseSpireGlow_E", "kind": "rising_embers", "positionBlender": [10.0, 42.5, 11.2], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#B8491C"},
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
    ModuleDef("well_floor", "Room", (90.0, 90.0, 2.0), 60, 2, "Clean matte #48454C sanctum slate court plate w/ flush iron perimeter border."),
    ModuleDef("well_pillar", "Cover", (6.0, 6.0, 24.0), 132, 4, "Fluted silver-ash granite 6x6x24 pillar w/ gothic ribs, forged-iron armor straps & spire capital."),
    ModuleDef("well_wall_bay", "Room", (30.0, 2.4, 28.0), 96, 4, "High basalt wall bay w/ monumental joined pointed arch, iron tie-bars & burnished bronze well-rim."),
    ModuleDef("well_wall_corner", "Room", (6.0, 6.0, 28.0), 36, 3, "Stepped corner pier w/ iron collars & weathered stone cornice."),
    ModuleDef("well_south_gate", "Room", (30.0, 2.4, 28.0), 144, 3, "Full 30-stud south entry wall (10x12 clear opening) w/ iron jamb bands & keystone."),
    ModuleDef("well_vault_rib", "RoofVisual", (90.0, 2.0, 4.0), 36, 3, "Double-tier molded cross rib at Z=28..32 w/ bronze lower chord, separate RoofVisual."),
    ModuleDef("well_central_oculus_seal", "Room", (36.4, 36.4, 0.04), 948, 4, "NEW bespoke Floor 5 centerpiece: flush r=18 sealed bronze/iron well rim, 8 radial grate bars, solid hub & dimmed #B8491C seam (non-glyph-like)."),
    ModuleDef("well_north_sentinel_apse", "Room", (30.0, 2.6, 28.0), 540, 6, "NEW bespoke Floor 5 spire-arch apse echoing HollowSentinel's helm w/ lancet iron grille, dimmed vertical #B8491C slits & wall-bolted crimson banners."),
    ModuleDef("well_hanging_crown_brazier", "RoofVisual", (3.6, 3.6, 9.5), 360, 2, "NEW bespoke Floor 5 hanging octagonal fire-crown w/ ceiling mount, junction hub & 6 overlapping iron chain links (Z=28 -> 18.5)."),
    ModuleDef("well_wall_spire_sconce", "LightingProp", (1.6, 0.9, 3.8), 84, 2, "NEW bespoke Floor 5 twin-prong spire wall torch mounted high (Z=9.5) on outer bays."),
    ModuleDef("well_perimeter_rubble_chains", "WallDressing", (1.4, 6.0, 14.0), 144, 2, "NEW bespoke Floor 5 perimeter-only grounded rubble pairs + wall-anchored overlapping iron chains."),
)


def build_room_placements() -> list[Placement]:
    p: list[Placement] = [
        Placement("WellFloor", "well_floor", (0.0, 0.0, 0.0), 0.0, "VisualRoom"),
        Placement("CentralOculusSeal", "well_central_oculus_seal", (0.0, 0.0, 0.0), 0.0, "VisualRoom"),
        Placement("SouthGate", "well_south_gate", (0.0, -44.8, 0.0), 0.0, "VisualRoom"),
        # Bespoke north spire-arch apse replaces generic NorthBay_2 at (0, 44.8, 0).
        Placement("NorthSentinelApse", "well_north_sentinel_apse", (0.0, 44.8, 0.0), 0.0, "VisualRoom"),
    ]
    for n, x, y in PILLARS:
        p.append(Placement(f"Pillar_{n}", "well_pillar", (x, y, 0.0), 0.0, "VisualRoom"))
    for i, x in enumerate((-30.0, 0.0, 30.0), start=1):
        if i != 2:
            p.append(Placement(f"NorthBay_{i}", "well_wall_bay", (x, 44.8, 0.0), 0.0, "VisualRoom"))
        p.append(Placement(f"WestBay_{i}", "well_wall_bay", (-44.8, x, 0.0), 90.0, "VisualRoom"))
        p.append(Placement(f"EastBay_{i}", "well_wall_bay", (44.8, x, 0.0), 270.0, "VisualRoom"))
    for i, x in enumerate((-30.0, 30.0), start=1):
        p.append(Placement(f"SouthBay_{i}", "well_wall_bay", (x, -44.8, 0.0), 180.0, "VisualRoom"))
    for n, x, y in (("NW", -44.0, 44.0), ("NE", 44.0, 44.0), ("SW", -44.0, -44.0), ("SE", 44.0, -44.0)):
        p.append(Placement(f"Corner_{n}", "well_wall_corner", (x, y, 0.0), 0.0, "VisualRoom"))

    # 8 twin-prong spire wall torches high on outer bays (local +X points inward into arena).
    for name, loc, rot in (
        ("SpireSconce_N1", (-30.0, 43.8, 9.5), -90.0),
        ("SpireSconce_N2", (30.0, 43.8, 9.5), -90.0),
        ("SpireSconce_S1", (-30.0, -43.8, 9.5), 90.0),
        ("SpireSconce_S2", (30.0, -43.8, 9.5), 90.0),
        ("SpireSconce_W1", (-43.8, -30.0, 9.5), 0.0),
        ("SpireSconce_W2", (-43.8, 30.0, 9.5), 0.0),
        ("SpireSconce_E1", (43.8, -30.0, 9.5), 180.0),
        ("SpireSconce_E2", (43.8, 30.0, 9.5), 180.0),
    ):
        p.append(Placement(name, "well_wall_spire_sconce", loc, rot, "VisualRoom"))

    # 8 perimeter-only grounded rubble + wall-anchored chain clusters (well clear of 19-stud rush lanes).
    for name, loc, rot in (
        ("WallTrim_N1", (-18.0, 43.6, 0.0), -90.0),
        ("WallTrim_N2", (18.0, 43.6, 0.0), -90.0),
        ("WallTrim_S1", (-18.0, -43.6, 0.0), 90.0),
        ("WallTrim_S2", (18.0, -43.6, 0.0), 90.0),
        ("WallTrim_W1", (-43.6, -15.0, 0.0), 0.0),
        ("WallTrim_W2", (-43.6, 15.0, 0.0), 0.0),
        ("WallTrim_E1", (43.6, -15.0, 0.0), 180.0),
        ("WallTrim_E2", (43.6, 15.0, 0.0), 180.0),
    ):
        p.append(Placement(name, "well_perimeter_rubble_chains", loc, rot, "VisualRoom"))

    # RoofVisual ceiling ribs + 4 hanging iron fire-crowns suspended from Z=28 down to Z=18.5.
    p.append(Placement("VaultRib_1", "well_vault_rib", (0.0, 0.0, 28.0), 0.0, "RoofVisual"))
    p.append(Placement("VaultRib_2", "well_vault_rib", (0.0, 0.0, 28.0), 90.0, "RoofVisual"))
    for n, x, y in (("NW", -14.0, 14.0), ("NE", 14.0, 14.0), ("SW", -14.0, -14.0), ("SE", 14.0, -14.0)):
        p.append(Placement(f"CrownBrazier_{n}", "well_hanging_crown_brazier", (x, y, 28.0), 0.0, "RoofVisual"))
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
            {"name": n, "shape": "box", "centerBlender": list(c), "sizeBlender": list(s),
             "centerRoblox": blender_to_roblox_pos(c), "sizeRoblox": [s[0], s[2], s[1]]}
            for n, c, s in COLLISION_PROXIES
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


def _sample_sanctum_slate(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Monumental 4x4 court slabs (#48454C mean, dark mortar, cracks, bevels, matte 0.78-0.98)."""
    rows_n, cols_n = 4, 4
    gy = v * rows_n
    ri = int(math.floor(gy)) % rows_n
    gx = u * cols_n + (0.5 if (ri % 2 == 1) else 0.0)
    ci = int(math.floor(gx)) % cols_n
    fx, fy = gx - math.floor(gx), gy - math.floor(gy)
    edge_dist = min(fx, 1.0 - fx, fy, 1.0 - fy)
    n_macro = _fbm(u, v, 4, 3, seed + 901)
    n_micro = _fbm(u, v, 16, 2, seed + 919)
    slab_var = (_hash2(ci, ri, seed + 909) - 0.5) * 32.0
    mortar = edge_dist < 0.064 + 0.018 * (n_micro - 0.5)
    has_crack = _hash2(ci, ri, seed + 937) > 0.52
    crack = has_crack and (abs((fx - fy) + 0.16 * (n_micro - 0.5)) < 0.022)
    soot = max(0.0, 1.0 - edge_dist / 0.18) * (0.48 + 0.52 * n_macro)
    bevel = 15.0 if (fx < 0.13 or fy < 0.13) else 0.0
    r = 95.0 + slab_var + bevel + (n_macro - 0.5) * 24.0 + (n_micro - 0.5) * 14.0 - soot * 24.0
    g = 92.0 + slab_var + bevel + (n_macro - 0.5) * 23.0 + (n_micro - 0.5) * 14.0 - soot * 24.0
    b = 99.0 + slab_var + bevel + (n_macro - 0.5) * 25.0 + (n_micro - 0.5) * 14.0 - soot * 22.0
    if mortar:
        return (_clamp_u8(17 + n_micro * 6), _clamp_u8(16 + n_micro * 6), _clamp_u8(21 + n_micro * 7)), 250
    if crack:
        return (_clamp_u8(23 + n_micro * 8), _clamp_u8(21 + n_micro * 8), _clamp_u8(28 + n_micro * 8)), 248
    rough = 204.0 + soot * 36.0 + (n_micro - 0.5) * 18.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(max(198.0, min(248.0, rough)))


def _sample_basalt_wall(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    rows_n, cols_n = 8, 4
    gy = v * rows_n
    ri = int(math.floor(gy)) % rows_n
    gx = u * cols_n + (0.5 if (ri % 2 == 1) else 0.0)
    ci = int(math.floor(gx)) % cols_n
    fx, fy = gx - math.floor(gx), gy - math.floor(gy)
    n_macro = _fbm(u, v, 4, 3, seed + 941)
    n_streak = _fbm(u, v * 0.25, 8, 2, seed + 961)
    n_micro = _fbm(u, v, 24, 2, seed + 983)
    var = (_hash2(ci, ri, seed + 955) - 0.5) * 12.0
    if min(fx, 1.0 - fx, fy, 1.0 - fy) < 0.056:
        return (_clamp_u8(15 + n_micro * 6), _clamp_u8(14 + n_micro * 6), _clamp_u8(20 + n_micro * 8)), 246
    soot = max(0.0, n_streak - 0.42) * 1.4
    return (
        _clamp_u8(40 + var + (n_macro - 0.5) * 14 - soot * 13),
        _clamp_u8(37 + var + (n_macro - 0.5) * 13 - soot * 13),
        _clamp_u8(50 + var + (n_macro - 0.5) * 16 - soot * 10),
    ), _clamp_u8(216 + soot * 24 + (n_micro - 0.5) * 16)


def _sample_pillar_granite(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    flute = math.sin(u * math.pi * 10.0) * 0.5 + 0.5
    n_macro = _fbm(u, v, 4, 3, seed + 1001)
    n_micro = _fbm(u, v, 20, 2, seed + 1021)
    joint = 1.0 if abs(((v * 3.0) % 1.0) - 0.5) > 0.46 else 0.0
    soot = max(0.0, 0.52 - n_macro) * 1.4
    return (
        _clamp_u8(138 + (flute - 0.5) * 18 + (n_macro - 0.5) * 26 + (n_micro - 0.5) * 12 - soot * 24 - joint * 30),
        _clamp_u8(130 + (flute - 0.5) * 16 + (n_macro - 0.5) * 24 + (n_micro - 0.5) * 12 - soot * 22 - joint * 28),
        _clamp_u8(150 + (flute - 0.5) * 20 + (n_macro - 0.5) * 28 + (n_micro - 0.5) * 14 - soot * 20 - joint * 30),
    ), _clamp_u8(194 + (1.0 - flute) * 20 + soot * 28 + joint * 36)


def _sample_forged_iron(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    n_h = _fbm(u, v, 8, 3, seed + 1049)
    n_m = _fbm(u, v, 24, 2, seed + 1069)
    rust = max(0.0, n_h - 0.72) * 2.2
    return (
        _clamp_u8(36 + (n_h - 0.5) * 15 + (n_m - 0.5) * 9 + rust * 30),
        _clamp_u8(35 + (n_h - 0.5) * 14 + (n_m - 0.5) * 9 + rust * 12),
        _clamp_u8(44 + (n_h - 0.5) * 16 + (n_m - 0.5) * 10 - rust * 4),
    ), _clamp_u8(104 + rust * 74 + (n_m - 0.5) * 22)


def _sample_burnished_bronze(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    n_p = _fbm(u, v, 6, 3, seed + 1101)
    n_m = _fbm(u, v, 24, 2, seed + 1121)
    grime = max(0.0, 0.46 - n_p) * 1.8
    return (
        _clamp_u8(166 + (n_p - 0.5) * 24 + (n_m - 0.5) * 12 - grime * 56),
        _clamp_u8(130 + (n_p - 0.5) * 22 + (n_m - 0.5) * 10 - grime * 48),
        _clamp_u8(62 + (n_p - 0.5) * 16 + (n_m - 0.5) * 10 - grime * 24),
    ), _clamp_u8(112 + grime * 70 + (n_m - 0.5) * 22)


_SAMPLERS: dict[str, Callable[[float, float, int], tuple[tuple[int, int, int], int]]] = {
    "sanctum_slate": _sample_sanctum_slate,
    "basalt_wall": _sample_basalt_wall,
    "pillar_granite": _sample_pillar_granite,
    "forged_iron": _sample_forged_iron,
    "burnished_bronze": _sample_burnished_bronze,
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

    # 1. Clean 90x90 sanctum slate floor + flush dry iron perimeter channel.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -1.0), (90.0, 90.0, 2.0), mat_idx=0)
    for x, y, sx, sy in ((0.0, 41.5, 83.4, 0.34), (0.0, -41.5, 83.4, 0.34), (41.5, 0.0, 0.34, 83.4), (-41.5, 0.0, 0.34, 83.4)):
        _add_box(bm, (x, y, 0.012), (sx, sy, 0.024), mat_idx=1)
    out["well_floor"] = _finalize("well_floor", bm, [mats["floor"], mats["iron"]])

    # 2. Fluted silver-ash granite 6x6x24 pillar w/ gothic ribs, iron armor collar straps & spire capital.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.65), (6.0, 6.0, 1.30), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 12.0), (4.76, 4.76, 21.8), mat_idx=0)
    for sx, sy in ((2.5, 0.0), (-2.5, 0.0), (0.0, 2.5), (0.0, -2.5)):
        _add_box(bm, (sx, sy, 12.0), (0.52 if sx else 3.1, 0.52 if sy else 3.1, 21.8), mat_idx=1)
    for cz in (5.5, 12.0, 18.5):
        _add_box(bm, (0.0, 0.0, cz), (5.36, 5.36, 0.42), mat_idx=2)
    _add_box(bm, (0.0, 0.0, 22.7), (5.6, 5.6, 1.0), mat_idx=3)
    _add_box(bm, (0.0, 0.0, 23.5), (6.1, 6.1, 1.0), mat_idx=1)
    out["well_pillar"] = _finalize("well_pillar", bm, [mats["pillar"], mats["wall"], mats["iron"], mats["bronze"]])

    # 3. Monumental basalt wall bay w/ joined pointed arch, iron tie-bars & bronze well-rim.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.6, 14.0), (30.0, 1.2, 28.0), mat_idx=0)
    _add_box(bm, (0.0, -0.1, 9.5), (9.0, 0.5, 19.0), mat_idx=1)
    _add_box(bm, (-2.25, -0.24, 20.3), (6.0, 0.50, 1.2), (0.0, -0.52, 0.0), mat_idx=1)
    _add_box(bm, (2.25, -0.28, 20.3), (6.0, 0.50, 1.2), (0.0, 0.52, 0.0), mat_idx=1)
    _add_box(bm, (0.0, -0.32, 21.7), (1.4, 0.64, 1.4), mat_idx=1)
    _add_box(bm, (0.0, -0.22, 14.6), (9.2, 0.16, 0.24), mat_idx=2)
    _add_box(bm, (0.0, -0.2, 27.2), (30.0, 1.6, 1.6), mat_idx=1)
    _add_box(bm, (0.0, -0.3, 1.2), (30.0, 0.6, 0.26), mat_idx=3)
    out["well_wall_bay"] = _finalize("well_wall_bay", bm, [mats["wall"], mats["pillar"], mats["iron"], mats["bronze"]])

    # 4. Stepped corner pier w/ iron collars & cornice.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 14.0), (6.0, 6.0, 28.0), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 14.0), (6.24, 6.24, 0.44), mat_idx=2)
    _add_box(bm, (0.0, 0.0, 27.2), (6.6, 6.6, 1.6), mat_idx=1)
    out["well_wall_corner"] = _finalize("well_wall_corner", bm, [mats["wall"], mats["pillar"], mats["iron"]])

    # 5. Full 30-stud south entry wall (10x12 clear opening, staggered seams).
    bm = bmesh.new()
    _add_box(bm, (-11.0, -0.6, 14.0), (8.0, 1.20, 28.0), mat_idx=0)
    _add_box(bm, (11.0, -0.6, 14.0), (8.0, 1.20, 28.0), mat_idx=0)
    _add_box(bm, (0.0, -0.6, 22.0), (14.2, 1.12, 12.0), mat_idx=0)
    _add_box(bm, (-6.0, -0.3, 7.96), (2.0, 1.80, 15.92), mat_idx=0)
    _add_box(bm, (6.0, -0.3, 7.96), (2.0, 1.80, 15.92), mat_idx=0)
    for jx in (-6.0, 6.0):
        _add_box(bm, (jx, 0.64, 4.4), (2.14, 0.14, 0.36), mat_idx=2)
        _add_box(bm, (jx, 0.64, 10.0), (2.14, 0.14, 0.36), mat_idx=2)
    _add_box(bm, (0.0, -0.3, 14.0), (14.16, 1.92, 4.0), mat_idx=1)
    _add_box(bm, (0.0, 0.72, 14.0), (1.45, 0.24, 4.24), mat_idx=1)
    _add_box(bm, (0.0, 0.2, 27.2), (30.16, 1.68, 1.6), mat_idx=1)
    out["well_south_gate"] = _finalize("well_south_gate", bm, [mats["wall"], mats["pillar"], mats["iron"]])

    # 6. Double-tier molded cross rib at Z=28..32 (RoofVisual).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 2.1), (90.0, 2.0, 3.8), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 0.25), (89.6, 1.1, 0.5), mat_idx=2)
    _add_box(bm, (0.0, 0.0, 1.8), (6.0, 6.0, 3.2), mat_idx=1)
    out["well_vault_rib"] = _finalize("well_vault_rib", bm, [mats["wall"], mats["pillar"], mats["bronze"]])

    # 7. NEW bespoke Floor 5 sealed central oculus well rim (flush Z<=0.04, non-glyph-like, walkable!).
    bm = bmesh.new()
    segs = 24
    r_mid = 17.8
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        ang_deg = math.degrees(a0)
        seg_len = 2.0 * math.pi * r_mid / segs + 0.12
        cx, cy = r_mid * math.cos(a0), r_mid * math.sin(a0)
        _add_box(bm, (cx, cy, 0.016), (0.85, seg_len, 0.032), (0.0, 0.0, a0), mat_idx=0)
        _add_box(bm, (17.24 * math.cos(a0), 17.24 * math.sin(a0), 0.010), (0.36, seg_len * 0.96, 0.020), (0.0, 0.0, a0), mat_idx=2)
        _add_box(bm, (18.30 * math.cos(a0), 18.30 * math.sin(a0), 0.012), (0.32, seg_len * 1.04, 0.024), (0.0, 0.0, a0), mat_idx=1)
    # 8 radial structural iron grate bars meeting a solid central hub (non-glyph architectural crosswork).
    for i in range(4):
        ang = i * (math.pi / 4.0)
        _add_box(bm, (0.0, 0.0, 0.014), (34.4, 0.44, 0.028), (0.0, 0.0, ang), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 0.018), (4.4, 4.4, 0.036), (0.0, 0.0, math.radians(45.0)), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 0.022), (3.0, 3.0, 0.044), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 0.010), (14.0, 14.0, 0.020), (0.0, 0.0, math.radians(45.0)), mat_idx=3)
    out["well_central_oculus_seal"] = _finalize("well_central_oculus_seal", bm, [mats["bronze"], mats["iron"], mats["well_seam"], mats["wall"]])

    # 8. NEW bespoke Floor 5 monumental north spire-arch apse (echoes HollowSentinel's mitred helm).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.65, 14.0), (30.0, 1.3, 28.0), mat_idx=0)
    for px in (-12.5, 12.5):
        _add_box(bm, (px, -0.35, 14.0), (2.6, 1.5, 28.0), mat_idx=1)
        for cz in (6.5, 14.0, 21.5):
            _add_box(bm, (px, -1.14, cz), (2.78, 0.14, 0.40), mat_idx=2)
    # Recessed lancet frame (X in [-6.0, +6.0]) + triple-stepped pointed mitred spire arch.
    _add_box(bm, (-6.5, -0.45, 10.5), (1.4, 1.25, 21.0), mat_idx=1)
    _add_box(bm, (6.5, -0.45, 10.5), (1.4, 1.25, 21.0), mat_idx=1)
    _add_box(bm, (-3.3, -0.52, 22.8), (7.6, 1.24, 1.35), (0.0, -0.56, 0.0), mat_idx=1)
    _add_box(bm, (3.3, -0.52, 22.8), (7.6, 1.24, 1.35), (0.0, 0.56, 0.0), mat_idx=1)
    _add_box(bm, (0.0, -0.64, 25.4), (1.6, 1.44, 2.2), mat_idx=1)
    _add_box(bm, (0.0, -0.66, 26.8), (0.62, 0.62, 2.0), mat_idx=3)  # Soaring bronze spire finial
    # Recessed forged-iron lancet grille (Z=2..21) + 3 dimmed vertical #B8491C hearth slits (NO "T").
    for gx in (-4.8, -3.2, -1.6, 0.0, 1.6, 3.2, 4.8):
        _add_box(bm, (gx, -0.40, 11.4), (0.20, 0.22, 18.8), mat_idx=2)
    for gz in (4.5, 9.5, 14.5, 19.5):
        _add_box(bm, (0.0, -0.40, gz), (11.6, 0.24, 0.28), mat_idx=2)
    _add_box(bm, (0.0, 0.02, 11.2), (11.4, 0.22, 18.4), mat_idx=2)
    for sx, sz, sh in ((-2.4, 9.2, 6.2), (0.0, 11.4, 8.8), (2.4, 9.2, 6.2)):
        _add_box(bm, (sx, -0.09, sz), (0.16, 0.14, sh), mat_idx=4)
    # Two tall tattered crimson banners bolted straight into basalt wall (iron brackets!).
    for bx in (-9.6, 9.6):
        _add_box(bm, (bx - 1.0, -0.02, 19.5), (0.22, 0.48, 0.28), mat_idx=2)
        _add_box(bm, (bx + 1.0, -0.02, 19.5), (0.22, 0.48, 0.28), mat_idx=2)
        _add_box(bm, (bx, -0.18, 19.5), (2.9, 0.20, 0.20), mat_idx=2)
        _add_box(bm, (bx, -0.14, 14.8), (2.3, 0.09, 9.2), mat_idx=5)
        _add_box(bm, (bx - 0.60, -0.14, 9.1), (0.85, 0.09, 2.4), mat_idx=5)
        _add_box(bm, (bx + 0.62, -0.14, 9.6), (0.76, 0.09, 1.4), mat_idx=5)
        _add_box(bm, (bx, -0.20, 15.8), (0.22, 0.06, 5.2), mat_idx=3)
    _add_box(bm, (0.0, -0.24, 27.22), (30.0, 1.66, 1.56), mat_idx=3)
    out["well_north_sentinel_apse"] = _finalize(
        "well_north_sentinel_apse",
        bm,
        [mats["wall"], mats["pillar"], mats["iron"], mats["bronze"], mats["well_ember"], mats["banner"]],
    )

    # 9. NEW bespoke Floor 5 hanging octagonal fire-crown brazier (origin at Z=28 ceiling, hangs to -9.5).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -0.18), (1.3, 1.3, 0.36), mat_idx=0)  # Ceiling mount plate
    for li in range(6):
        lz = -0.75 - li * 0.88
        ry = 0.0 if (li % 2 == 0) else 0.78
        _add_box(bm, (0.0, 0.0, lz), (0.18, 0.36, 1.04), (0.0, 0.0, ry), mat_idx=0)
    # Central junction hub welds bottom chain link (-5.67) solidly to all 4 diagonal struts.
    _add_box(bm, (0.0, 0.0, -5.65), (0.58, 0.58, 0.52), mat_idx=0)
    for i in range(4):
        ang = math.radians(45.0 + i * 90.0)
        _add_box(bm, (0.775 * math.cos(ang), 0.775 * math.sin(ang), -6.825), (0.14, 0.14, 3.15), (0.0, 0.583, ang), mat_idx=0)
    for i in range(8):
        ang = i * (math.pi / 4.0)
        cx, cy = 1.55 * math.cos(ang), 1.55 * math.sin(ang)
        _add_box(bm, (cx, cy, -8.35), (0.28, 1.42, 0.92), (0.0, 0.0, ang), mat_idx=0)
        _add_box(bm, (1.62 * math.cos(ang), 1.62 * math.sin(ang), -7.65), (0.16, 0.24, 0.65), (0.0, 0.0, ang), mat_idx=0)  # Crown spike
    _add_box(bm, (0.0, 0.0, -8.72), (2.9, 2.9, 0.26), mat_idx=0)  # Pan floor
    _add_box(bm, (0.0, 0.0, -8.20), (1.85, 1.85, 0.72), (0.0, 0.0, math.radians(45.0)), mat_idx=1)  # Warm coals
    out["well_hanging_crown_brazier"] = _finalize("well_hanging_crown_brazier", bm, [mats["iron"], mats["crown_fire"]])

    # 10. NEW bespoke Floor 5 twin-prong spire wall torch (local +X extends inward, zero gaps).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.0), (0.22, 0.72, 2.2), mat_idx=0)
    _add_box(bm, (0.45, 0.0, 0.42), (1.10, 0.20, 0.22), (0.0, -0.52, 0.0), mat_idx=0)
    _add_box(bm, (0.90, 0.0, 0.72), (0.76, 0.76, 0.22), mat_idx=0)
    for py in (-0.34, 0.34):
        _add_box(bm, (0.90, py, 1.40), (0.12, 0.12, 1.45), mat_idx=0)
    _add_box(bm, (0.90, 0.0, 1.10), (0.44, 0.44, 0.64), (0.0, 0.0, 0.78), mat_idx=1)
    _add_box(bm, (0.90, 0.0, 1.56), (0.24, 0.24, 0.44), (0.0, 0.0, 0.32), mat_idx=1)
    out["well_wall_spire_sconce"] = _finalize("well_wall_spire_sconce", bm, [mats["iron"], mats["crown_fire"]])

    # 11. NEW bespoke Floor 5 perimeter-only grounded rubble & wall-anchored iron chain.
    bm = bmesh.new()
    for rx, ry, rz, sx, sy, sz, yaw in (
        (0.08, -2.0, 0.36, 0.96, 1.4, 0.72, 0.22),
        (0.20, -1.05, 0.24, 0.74, 0.96, 0.48, -0.28),
        (0.06, 1.9, 0.44, 1.0, 1.6, 0.88, -0.18),
        (0.18, 2.8, 0.22, 0.68, 0.86, 0.44, 0.45),
    ):
        _add_box(bm, (rx, ry, rz), (sx, sy, sz), (0.0, 0.0, yaw), mat_idx=0)
    _add_box(bm, (-0.32, 0.0, 13.8), (1.0, 0.42, 0.36), mat_idx=1)
    for li in range(7):
        lz = 13.3 - li * 0.78
        ry = 0.0 if (li % 2 == 0) else 0.78
        _add_box(bm, (0.16, 0.0, lz), (0.16, 0.34, 0.92), (0.0, 0.0, ry), mat_idx=1)
    out["well_perimeter_rubble_chains"] = _finalize("well_perimeter_rubble_chains", bm, [mats["pillar"], mats["iron"]])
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
        for attr, val in (("glare_type", "FOG_GLOW"), ("quality", "MEDIUM"), ("threshold", 1.65), ("mix", -0.60), ("size", 6)):
            if hasattr(glare, attr):
                setattr(glare, attr, val)
        links.new(rl.outputs["Image"], glare.inputs["Image"])
        links.new(glare.outputs["Image"], comp.inputs["Image"])
    except Exception as exc:  # pragma: no cover
        print(f"NOTE: skipped optional compositor glare ({exc})")


def generate(out_dir: Path, seed: int = 2026, render: bool = False, export_fbx: bool = False) -> dict[str, Any]:
    if not HAS_BLENDER:
        raise RuntimeError("Run inside Blender 4.x/5.x: blender --background --python sentinel_well_kit.py -- ...")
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
        "floor": _make_textured_mat("WellSanctumSlate", tex_paths["well_sanctum_slate_albedo"], tex_paths["well_sanctum_slate_roughness"], metallic=0.02, uv_scale=7.5),
        "wall": _make_textured_mat("WellBasaltWall", tex_paths["sentinel_basalt_wall_albedo"], tex_paths["sentinel_basalt_wall_roughness"], metallic=0.04, uv_scale=1.8),
        "pillar": _make_textured_mat("WellPillarGranite", tex_paths["sentinel_pillar_granite_albedo"], tex_paths["sentinel_pillar_granite_roughness"], metallic=0.04, uv_scale=1.6),
        "iron": _make_textured_mat("WellForgedIron", tex_paths["sentinel_forged_iron_albedo"], tex_paths["sentinel_forged_iron_roughness"], metallic=0.85, uv_scale=1.8),
        "bronze": _make_textured_mat("WellBurnishedBronze", tex_paths["sentinel_burnished_bronze_albedo"], tex_paths["sentinel_burnished_bronze_roughness"], metallic=0.74, uv_scale=1.6),
        "banner": _make_solid_mat("WellBannerCrimson", PALETTE["banner_crimson"], roughness=0.94, metallic=0.0),
        "well_ember": _make_solid_mat("WellEmberSeam", PALETTE["well_ember"], roughness=0.45, metallic=0.0, emission_hex=PALETTE["well_ember"], emission_strength=1.45),
        "well_seam": _make_solid_mat("WellFloorSubtleSeam", "#4A2A1E", roughness=0.72, metallic=0.15, emission_hex="#4A2A1E", emission_strength=0.25),
        "crown_fire": _make_solid_mat("WellCrownFire", PALETTE["crown_fire"], roughness=0.42, metallic=0.0, emission_hex=PALETTE["crown_fire"], emission_strength=4.5),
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
    for n, c, s in COLLISION_PROXIES:
        bm = bmesh.new()
        _add_box(bm, (0.0, 0.0, 0.0), s)
        po = bpy.data.objects.new(n, _finalize(n, bm, []))
        po.location = Vector(c)
        po.hide_render = True
        po.hide_viewport = True
        cols["CollisionProxies"].objects.link(po)

    if tris > BUDGET["maxEnvironmentTriangles"]:
        raise ValueError(f"Sentinel Well triangle budget exceeded: {tris}")

    ex = out_dir / "exports"
    kit_dir = ex / "kit"
    kit_dir.mkdir(parents=True, exist_ok=True)

    # Save world background & all 5 lights inside .blend (GLB exports strictly mesh-only).
    world = bpy.data.worlds.new("SentinelWellWorld")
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
            ld.shadow_soft_size = 1.8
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
    _safe_gltf(ex / f"{ASSET_ID}.glb", [o for o in objs if o not in roof])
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
        cd = bpy.data.cameras.new("WellCamera")
        co = bpy.data.objects.new("WellCamera", cd)
        scene.collection.objects.link(co)
        scene.camera = co
        scene.render.resolution_x, scene.render.resolution_y = 1280, 720

        cd.type, cd.lens = "PERSP", 26.0
        co.location = (0.0, -40.0, 9.5)
        co.rotation_euler = (Vector((0.0, 34.0, 8.5)) - Vector((0.0, -40.0, 9.5))).to_track_quat("-Z", "Y").to_euler()
        p1 = rd / f"{ASSET_ID}_south_entry_perspective.png"
        scene.render.filepath = str(p1)
        bpy.ops.render.render(write_still=True)
        renders["southEntryPerspective"] = str(p1)

        co.location = (-10.0, -14.0, 5.5)
        co.rotation_euler = (Vector((0.0, 26.0, 9.0)) - Vector((-10.0, -14.0, 5.5))).to_track_quat("-Z", "Y").to_euler()
        p2 = rd / f"{ASSET_ID}_central_well_boss_hero.png"
        scene.render.filepath = str(p2)
        bpy.ops.render.render(write_still=True)
        renders["centralWellBossHero"] = str(p2)

        for o in cols["RoofVisual"].objects:
            o.hide_render = True
        cd.type, cd.ortho_scale = "ORTHO", 98.0
        co.location, co.rotation_euler = (0.0, 0.0, 64.0), (0.0, 0.0, 0.0)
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
    ap = argparse.ArgumentParser(description="Generate Floor 5 Sentinel Well kit (v2 look-dev)")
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
