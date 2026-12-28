"""Deterministic Blender 4.x/5.x Python (bpy + bmesh) modular gothic kit & look-dev pass
for Floor 2 — Muted Nave (ART-03 / P1 Room #1, Lighting & Atmosphere v2).

Applies Joshua's cinematic look-dev direction (shapes -> surfaces -> light -> air & glow)
without modifying any collision proxy, playable aisle width, or LightingPresets.luau:
1. Surfaces: 10 deterministic packed procedural PBR textures (256x256, pure Python PNG,
   zero downloads) — worn slate floor, sooted basalt wall, aged arch limestone, old dark
   choir wood, and forged dark iron.
2. More shape (kept flush against perimeter walls / existing cover footprints): layered
   molded archivolts, uneven visual edge flagstones, forged iron bands, chain-hung wall
   sconces, torn dark-plum choir banners, rubble clusters, and bench-end melted candle
   clusters lining the 20-stud clear aisle toward the north far doorway.
3. Light (Floor 1 cap): 1 shadowed warm focal SpotLight aimed at the far north doorway &
   dais lectern + 4 unshadowed fill/accent lights (cold nave fill vs warm candle/brazier glow).
4. Air & soft glow: proposed thin mist/ash/ember emitter specs (8 <= 12) and subtle glare
   only on warm ember tips (#C85620, >= 120 RGB distance from hostile tellGold #F5C542).

Usage (Blender 4.x/5.x headless):
    blender --background --factory-startup --python-exit-code 1 \\
        --python assets/blender/gemini/muted_nave_kit.py -- \\
        --out-dir /tmp/ascend-test/muted_nave_v1 --seed 2026 --render --export-fbx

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
    bpy = None  # type: ignore
    bmesh = None  # type: ignore
    Euler = None  # type: ignore
    Matrix = None  # type: ignore
    Vector = None  # type: ignore
    HAS_BLENDER = False

ASSET_ID = "muted_nave_v1"
DISPLAY_NAME = "Floor 2 — Muted Nave Modular Gothic Kit v2 (Look-Dev & Lighting Pass)"

# Approved provisional room dimensions (1 Blender unit = 1 Roblox stud, Z up).
# Room orientation aligned with Astra C24 (#101) under raw glTF transform Roblox = (X, Z, -Y):
# - North dais sits at Blender +Y = +38 -> Roblox Z = -38 (North = -Z in Roblox)
# - South entrance sits at Blender -Y = -36 (gate at -46.8) -> Roblox Z = +36 / +46.8 (South = +Z)
# - East collapsed column sits at Blender (+16, +13, 0) -> Roblox (+16, 0, -13)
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

# Floor 1 caps respected until ART-02 sets custom budgets for Floors 2-5.
BUDGET = {
    "maxEnvironmentTriangles": 18000,
    "maxModularMeshParts": 12,
    "maxEstimatedSplitParts": 280,
    "maxShadowedLights": 1,
    "maxUnshadowedLights": 4,
    "maxRoomEmitters": 12,
    "maxTextures": 12,
}

# Matte palette preserving tell-gold (#F5C542) readability across every lighting state.
# Every emissive/accent color maintains >= 120 Euclidean RGB distance from #F5C542.
PALETTE = {
    "floor_slate": "#48454C",
    "floor_crack": "#34313A",
    "wall_basalt": "#2A2833",
    "arch_edge": "#6D6777",
    "pew_wood": "#3B2F3A",      # Aged dark choir oak with subtle plum soot
    "column_stone": "#5F5868",
    "iron_dark": "#26242C",     # Forged iron straps, sconces, hanging chains
    "banner_plum": "#38223E",   # Torn muted-violet choir banner cloth
    "wax_ivory": "#9B9082",     # Aged dull wax candle stubs
    "aisle_gold": "#9C7B38",    # Worn dull-gold inlay (subdued vs bright tellGold)
    "lectern_stone": "#4D4657",
    "ember_glow": "#C85620",    # Deep warm hearth amber (RGB dist 124.5 from #F5C542)
    "door_ember": "#B8491C",    # Deeper far-doorway hearth glow (RGB dist 140.4 from #F5C542)
    "tell_gold_ref": "#F5C542", # Reference only — never used on environment geometry!
}

EMISSIVE_PALETTE_KEYS = ("ember_glow", "door_ember")

# 10 packed deterministic PBR textures (5 albedo + 5 roughness <= 12 texture cap).
TEXTURE_SPECS: tuple[tuple[str, str, str], ...] = (
    ("worn_slate_floor_albedo", "slate_floor", "albedo"),
    ("worn_slate_floor_roughness", "slate_floor", "roughness"),
    ("sooted_basalt_wall_albedo", "basalt_wall", "albedo"),
    ("sooted_basalt_wall_roughness", "basalt_wall", "roughness"),
    ("aged_arch_limestone_albedo", "arch_stone", "albedo"),
    ("aged_arch_limestone_roughness", "arch_stone", "roughness"),
    ("old_choir_wood_albedo", "choir_wood", "albedo"),
    ("old_choir_wood_roughness", "choir_wood", "roughness"),
    ("forged_dark_iron_albedo", "dark_iron", "albedo"),
    ("forged_dark_iron_roughness", "dark_iron", "roughness"),
)

# Provisional spawn/entrance markers reconciled with Astra C24 PR #101 (tests/c24/Nave.luau)
# under Roblox = (X, Z, -Y): Entry (0,0,36), A1 (-6,0,14), A2 (6,0,14), B1 (-8,2,-35), B2 (6,2,-35).
PROVISIONAL_MARKERS = {
    "playerSouthEntranceBlender": [0.0, -36.0, 0.0],
    "northExitBlender": [0.0, 43.0, 2.0],
    "waveAStalkerSpawnsBlender": [[-6.0, -14.0, 0.0], [6.0, -14.0, 0.0]],
    "waveBStalkerSpawnBlender": [-8.0, 35.0, 2.0],
    "waveBAshCantorDaisSpawnBlender": [6.0, 35.0, 2.0],
}

# UNTOUCHED authoritative server-owned collision proxy volumes (passed Studio 0/36 escapes).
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

# Proposed Roblox LightingPresets values (DO NOT edit src/server/Art/LightingPresets.luau — ART-02 owns it!).
PROPOSED_LIGHTING_PRESET = {
    "presetName": "MutedNave",
    "ownerToApply": "ART-02 (src/server/Art/LightingPresets.luau)",
    "desktopTechnology": "Future",
    "mobileSafeTechnology": "ShadowMap",
    "GlobalShadowsDesktop": True,
    "GlobalShadowsMobile": False,
    "Ambient": [28, 30, 44],
    "OutdoorAmbient": [18, 22, 34],
    "Brightness": 0.95,
    "ClockTime": 23.8,
    "GeographicLatitude": 0,
    "EnvironmentDiffuseScale": 0.20,
    "EnvironmentSpecularScale": 0.14,
    "Atmosphere": {
        "Density": 0.28,
        "DensityMobileReduced": 0.18,
        "Offset": 0.08,
        "Color": [38, 38, 56],
        "Decay": [28, 24, 42],
        "Glare": 0.0,
        "Haze": 1.15,
    },
    "BloomEffect": {
        "Intensity": 0.22,
        "IntensityMobileReduced": 0.08,
        "Size": 16,
        "Threshold": 1.25,
    },
    "ColorCorrectionEffect": {
        "Contrast": 0.14,
        "Saturation": -0.08,
        "TintColor": [244, 238, 248],
    },
    "focalPoint": "North far doorway framed by warm hearth amber (#C85620 / #B8491C) and candlelit pew edges against cold slate/indigo basalt.",
    "excludedEffects": ["neon", "signs", "rain", "mirror_floors", "strong_sun_rays"],
}

# Exact Floor 1 lighting budget: 1 shadowed hero SpotLight (off on phones) + 4 unshadowed lights.
# Brightened ~4.6x per Joshua's choice (#8160338008); glowing emissive surfaces are NOT brightened.
WORLD_BG_COLOR = "#141524"
WORLD_BG_STRENGTH = 1.9

PROPOSED_LIGHTS: tuple[dict[str, Any], ...] = (
    {
        "name": "DaisDoorwayKey",
        "kind": "SpotLight",
        "shadows": True,
        "mobileShadows": False,
        "positionBlender": [0.0, 26.0, 17.5],
        "targetBlender": [0.0, 44.5, 5.5],
        "colorHex": "#E08446",
        "robloxBrightness": 3.4,
        "robloxRange": 42.0,
        "angleDeg": 64.0,
        "blenderEnergy": 33000.0,
        "role": "Hero warm focal key lighting the far north doorway, lectern, and dais steps.",
    },
    {
        "name": "ColdNaveFill",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, -14.0, 18.5],
        "colorHex": "#6B7AA8",
        "robloxBrightness": 1.15,
        "robloxRange": 54.0,
        "blenderEnergy": 10000.0,
        "role": "Cool stone contrast fill along the south entrance and outer walls (warm vs cold).",
    },
    {
        "name": "WestBenchCandles",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [-19.5, -9.0, 3.8],
        "colorHex": "#D47034",
        "robloxBrightness": 1.45,
        "robloxRange": 26.0,
        "blenderEnergy": 5000.0,
        "role": "Warm candlelight wash grazing the west pew row without hitting the center aisle.",
    },
    {
        "name": "EastBenchCandles",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [19.5, -9.0, 3.8],
        "colorHex": "#D47034",
        "robloxBrightness": 1.45,
        "robloxRange": 26.0,
        "blenderEnergy": 5000.0,
        "role": "Warm candlelight wash grazing the east pew row and fallen column.",
    },
    {
        "name": "NorthApseHearth",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, 42.8, 6.2],
        "colorHex": "#C85620",
        "robloxBrightness": 2.2,
        "robloxRange": 28.0,
        "blenderEnergy": 12000.0,
        "role": "Deep warm doorway hearth bounce framing the north focal silhouette.",
    },
)

# Subtle life & air: 8 lightweight emitter specs (<= 12 Floor 1 limit; mobile halves rates).
PROPOSED_EMITTERS: tuple[dict[str, Any], ...] = (
    {"name": "NaveThinMist_South", "kind": "low_mist", "positionBlender": [0.0, -20.0, 0.8], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#62607A"},
    {"name": "NaveThinMist_Mid", "kind": "low_mist", "positionBlender": [0.0, 8.0, 0.8], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#62607A"},
    {"name": "DriftingAsh_Central", "kind": "ash_motes", "positionBlender": [0.0, 0.0, 12.0], "rateDesktop": 4.0, "rateMobile": 2.0, "colorHex": "#8A8296"},
    {"name": "DaisEmbers_North", "kind": "rising_embers", "positionBlender": [0.0, 43.0, 3.2], "rateDesktop": 5.0, "rateMobile": 2.0, "colorHex": "#C85620"},
    {"name": "TorchEmbers_WestMid", "kind": "rising_embers", "positionBlender": [-23.4, 0.0, 9.8], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "TorchEmbers_EastMid", "kind": "rising_embers", "positionBlender": [23.4, 0.0, 9.8], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "DoorwaySconce_West", "kind": "rising_embers", "positionBlender": [-8.0, 45.1, 8.2], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#B8491C"},
    {"name": "DoorwaySconce_East", "kind": "rising_embers", "positionBlender": [8.0, 45.1, 8.2], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#B8491C"},
)


@dataclass(frozen=True)
class ModuleDef:
    module_id: str
    category: str  # "Room" | "Cover" | "RoofVisual" | "LoreProp" | "LightingProp" | "WallDressing"
    size_studs: tuple[float, float, float]
    collidable_proxy: bool
    planned_tris: int
    material_slots: int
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
        planned_tris=300,
        material_slots=3,
        note="Worn matte #48454C slate texture + uneven outer edge stones, soot skirt curbs, and cracked worn dull-gold aisle border.",
    ),
    ModuleDef(
        module_id="nave_arch_bay",
        category="Room",
        size_studs=(2.4, 12.0, 24.0),
        collidable_proxy=True,
        planned_tris=132,
        material_slots=3,
        note="Sooted basalt wall bay with recessed lancet mullion, chipped pointed voussoirs, plinth base, and iron tie-bar.",
    ),
    ModuleDef(
        module_id="nave_buttress_column",
        category="Room",
        size_studs=(2.4, 2.4, 24.0),
        collidable_proxy=True,
        planned_tris=96,
        material_slots=3,
        note="Stepped gothic pier with chamfered limestone base, forged iron banding straps, and carved capital.",
    ),
    ModuleDef(
        module_id="nave_vault_rib",
        category="RoofVisual",
        size_studs=(52.0, 2.0, 4.0),
        collidable_proxy=False,
        planned_tris=60,
        material_slots=2,
        note="Overhead gothic rib vault (Z = 24..28) with cross bosses in isolated RoofVisual group for camera fade.",
    ),
    ModuleDef(
        module_id="nave_broken_pew",
        category="Cover",
        size_studs=(12.0, 4.0, 2.0),
        collidable_proxy=True,
        planned_tris=192,
        material_slots=5,
        note="Old dark-wood pew (<= 2.0 studs) w/ iron straps, splintered backrest, and wall-side melted candle stubs (#C85620 embers).",
    ),
    ModuleDef(
        module_id="nave_collapsed_column",
        category="Cover",
        size_studs=(8.0, 10.0, 2.4),
        collidable_proxy=True,
        planned_tris=144,
        material_slots=3,
        note="Octagonal fallen column drums, carved capital, and rubble tucked inside #101 (16, 0, -13) 8x10x2.4 footprint.",
    ),
    ModuleDef(
        module_id="nave_dais_platform",
        category="Room",
        size_studs=(52.0, 28.0, 2.0),
        collidable_proxy=True,
        planned_tris=80,
        material_slots=4,
        note="North Cantor dais + smooth 24x8 wedge ramp w/ stone edge nosing, side curb stones, and forged-iron drain grates.",
    ),
    ModuleDef(
        module_id="nave_south_gate",
        category="Room",
        size_studs=(52.0, 2.52, 24.0),
        collidable_proxy=True,
        planned_tris=144,
        material_slots=3,
        note="Full-width closed south wall w/ molded entrance arch, keystone, forged-iron jamb bands, and 10x12 clear opening.",
    ),
    ModuleDef(
        module_id="nave_empty_lectern",
        category="LoreProp",
        size_studs=(2.2, 1.8, 2.3),
        collidable_proxy=False,
        planned_tris=96,
        material_slots=4,
        note="Empty choir lectern w/ beveled lip, forged-iron candle saucer, and split leaning song-board.",
    ),
    ModuleDef(
        module_id="nave_north_wall",
        category="Room",
        size_studs=(52.0, 2.4, 24.0),
        collidable_proxy=True,
        planned_tris=576,
        material_slots=6,
        note="Hero focal apse: recessed gothic far doorway w/ layered archivolts, iron-banded doors, dimmed uneven #B8491C ember crack, & 2 anchored torn banners.",
    ),
    ModuleDef(
        module_id="nave_wall_sconce_torch",
        category="LightingProp",
        size_studs=(1.2, 1.2, 3.0),
        collidable_proxy=False,
        planned_tris=120,
        material_slots=2,
        note="Forged-iron wall torch bracket, ribbed coal cage, hanging link, and warm #C85620 ember core.",
    ),
    ModuleDef(
        module_id="nave_side_dressing",
        category="WallDressing",
        size_studs=(1.4, 8.0, 14.0),
        collidable_proxy=False,
        planned_tris=180,
        material_slots=3,
        note="Perimeter-only grounded rubble, wall-anchored overlapping iron chain, and anchored frayed banner strip (|X| >= 23.3).",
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

    # 9 buttress piers separating bays along both long walls + 7 overhead vault ribs (Z = 24).
    for idx in range(9):
        y_pier = -48.0 + idx * 12.0
        placements.append(Placement(f"WestPier_{idx + 1}", "nave_buttress_column", (-24.4, y_pier, 0.0), 0.0, "VisualRoom"))
        placements.append(Placement(f"EastPier_{idx + 1}", "nave_buttress_column", (24.4, y_pier, 0.0), 0.0, "VisualRoom"))
        if 1 <= idx <= 7:
            placements.append(Placement(f"VaultRib_{idx}", "nave_vault_rib", (0.0, y_pier, 24.0), 0.0, "RoofVisual"))

    # Primary cover pews at X = +/-16, Y = 0 (exact #101 coordinates; inner edge |X| = 10 -> 20-stud clear aisle).
    # Secondary flanking pews at Y = -18 (both sides) and West Y = +13 (East Y = +13 holds EastCollapsedColumn).
    for i, y in enumerate((0.0, -18.0, 13.0), start=1):
        placements.append(Placement(f"WestPew_{i}", "nave_broken_pew", (-16.0, y, 0.0), 0.0, "VisualRoom"))
    for i, y in enumerate((0.0, -18.0), start=1):
        placements.append(Placement(f"EastPew_{i}", "nave_broken_pew", (16.0, y, 0.0), 180.0, "VisualRoom"))

    # 8 forged-iron wall sconces (6 flanking long nave piers + 2 framing north focal doorway pilasters).
    for i, y_sconce in enumerate((-24.0, 0.0, 24.0), start=1):
        placements.append(Placement(f"WestSconce_{i}", "nave_wall_sconce_torch", (-23.52, y_sconce, 7.6), 0.0, "VisualRoom"))
        placements.append(Placement(f"EastSconce_{i}", "nave_wall_sconce_torch", (23.52, y_sconce, 7.6), 180.0, "VisualRoom"))
    placements.append(Placement("NorthDoorSconce_West", "nave_wall_sconce_torch", (-8.0, 45.95, 6.2), -90.0, "VisualRoom"))
    placements.append(Placement("NorthDoorSconce_East", "nave_wall_sconce_torch", (8.0, 45.95, 6.2), -90.0, "VisualRoom"))

    # 8 perimeter-only wall dressing clusters (rubble + iron chains + frayed strips, strictly |X| >= 23.3).
    for i, y_dress in enumerate((-42.0, -18.0, 6.0, 30.0), start=1):
        placements.append(Placement(f"WestWallDressing_{i}", "nave_side_dressing", (-23.9, y_dress, 0.0), 0.0, "VisualRoom"))
        placements.append(Placement(f"EastWallDressing_{i}", "nave_side_dressing", (23.9, y_dress, 0.0), 180.0, "VisualRoom"))

    return placements


def blender_to_roblox_pos(pos: Sequence[float]) -> list[float]:
    return [round(float(pos[0]), 4), round(float(pos[2]), 4), round(float(-pos[1]), 4)]


def layout_summary() -> dict[str, Any]:
    """Return deterministic planned room layout, lighting, emitters & budget summary (no Blender required)."""
    mod_by_id = {m.module_id: m for m in MODULAR_CATALOG}
    placements = build_room_placements()
    estimated_total_tris = sum(mod_by_id[p.module_id].planned_tris for p in placements)
    estimated_split_parts = sum(mod_by_id[p.module_id].material_slots for p in placements)
    shadowed_count = sum(1 for l in PROPOSED_LIGHTS if l["shadows"])
    unshadowed_count = sum(1 for l in PROPOSED_LIGHTS if not l["shadows"])

    return {
        "assetId": ASSET_ID,
        "displayName": DISPLAY_NAME,
        "status": "PROPOSED_ROOM_LAYOUT",
        "units": "1 Blender unit = 1 Roblox stud (Z up; Roblox = (X, Z, -Y))",
        "roomBounds": ROOM_BOUNDS,
        "budget": BUDGET,
        "uniqueModularMeshCount": len(MODULAR_CATALOG),
        "placedInstanceCount": len(placements),
        "estimatedSplitMeshPartCount": estimated_split_parts,
        "estimatedTotalTriangles": estimated_total_tris,
        "textureCount": len(TEXTURE_SPECS),
        "shadowedLightCount": shadowed_count,
        "unshadowedLightCount": unshadowed_count,
        "emitterCount": len(PROPOSED_EMITTERS),
        "palette": PALETTE,
        "textures": [
            {"name": name, "family": fam, "channel": chan, "size": 256}
            for name, fam, chan in TEXTURE_SPECS
        ],
        "proposedLightingPreset": PROPOSED_LIGHTING_PRESET,
        "blenderWorldBackground": {"colorHex": WORLD_BG_COLOR, "strength": WORLD_BG_STRENGTH},
        "proposedLights": [
            {
                **light,
                "positionRoblox": blender_to_roblox_pos(light["positionBlender"]),
                **({"targetRoblox": blender_to_roblox_pos(light["targetBlender"])} if "targetBlender" in light else {}),
            }
            for light in PROPOSED_LIGHTS
        ],
        "proposedEmitters": [
            {**em, "positionRoblox": blender_to_roblox_pos(em["positionBlender"])}
            for em in PROPOSED_EMITTERS
        ],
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
                "materialSlots": m.material_slots,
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


# ---------------------------------------------------------------------------
# Pure-Python deterministic PNG texture generator (original, zero downloads)
# ---------------------------------------------------------------------------

def _hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _tile_noise(u: float, v: float, freq: int, seed: int) -> float:
    """Periodic bilinear value noise in [0, 1] wrapping seamlessly on [0, 1)^2."""
    x = u * freq
    y = v * freq
    x0 = int(math.floor(x)) % freq
    y0 = int(math.floor(y)) % freq
    x1 = (x0 + 1) % freq
    y1 = (y0 + 1) % freq
    tx = x - math.floor(x)
    ty = y - math.floor(y)
    sx = tx * tx * (3.0 - 2.0 * tx)
    sy = ty * ty * (3.0 - 2.0 * ty)
    c00 = _hash2(x0, y0, seed)
    c10 = _hash2(x1, y0, seed)
    c01 = _hash2(x0, y1, seed)
    c11 = _hash2(x1, y1, seed)
    return (c00 * (1.0 - sx) + c10 * sx) * (1.0 - sy) + (c01 * (1.0 - sx) + c11 * sx) * sy


def _fbm(u: float, v: float, base_freq: int, octaves: int, seed: int) -> float:
    total = 0.0
    amp = 0.5
    norm = 0.0
    freq = base_freq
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
    raw = b"".join(b"\x00" + r for r in rows)
    idat = zlib.compress(raw, level=6)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def _sample_slate_floor(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Cool matte slate flagstones (#48454C mean), visible slab/crack/soot contrast & matte roughness."""
    rows_n, cols_n = 4, 4
    gy = v * rows_n
    ri = int(math.floor(gy)) % rows_n
    stagger = 0.5 if (ri % 2 == 1) else 0.0
    gx = u * cols_n + stagger
    ci = int(math.floor(gx)) % cols_n
    fx = gx - math.floor(gx)
    fy = gy - math.floor(gy)
    edge_dist = min(fx, 1.0 - fx, fy, 1.0 - fy)
    n_macro = _fbm(u, v, 4, 3, seed + 1)
    n_micro = _fbm(u, v, 16, 2, seed + 17)
    slab_var = (_hash2(ci, ri, seed + 9) - 0.5) * 34.0
    mortar = edge_dist < 0.068 + 0.020 * (n_micro - 0.5)
    has_crack = _hash2(ci, ri, seed + 29) > 0.55
    crack = has_crack and (abs((fx - fy) + 0.18 * (n_micro - 0.5)) < 0.022)
    edge_dirt = max(0.0, 1.0 - edge_dist / 0.18)
    soot = edge_dirt * (0.50 + 0.50 * n_macro)
    bevel = 16.0 if (fx < 0.14 or fy < 0.14) else 0.0
    # Calibrated around #48454C = (72, 69, 76) after mortar, cracks and soot average in.
    base_r = 99.0 + slab_var + bevel + (n_macro - 0.5) * 24.0 + (n_micro - 0.5) * 14.0 - soot * 26.0
    base_g = 96.0 + slab_var + bevel + (n_macro - 0.5) * 23.0 + (n_micro - 0.5) * 14.0 - soot * 26.0
    base_b = 103.0 + slab_var + bevel + (n_macro - 0.5) * 25.0 + (n_micro - 0.5) * 14.0 - soot * 24.0
    if mortar:
        r, g, b = 18.0 + n_micro * 6.0, 17.0 + n_micro * 6.0, 22.0 + n_micro * 7.0
        rough = 250.0  # 0.98 dusty dark mortar
    elif crack:
        r, g, b = 24.0 + n_micro * 8.0, 22.0 + n_micro * 8.0, 28.0 + n_micro * 8.0
        rough = 248.0  # 0.97 hairline fracture
    else:
        r, g, b = base_r, base_g, base_b
        # Matte stone (0.78..0.97) — never mirror-glossy!
        rough = 204.0 + soot * 36.0 + (n_micro - 0.5) * 18.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(max(198.0, min(248.0, rough)))


def _sample_basalt_wall(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Deep gothic ashlar masonry with vertical soot streaks & bottom damp grime."""
    rows_n, cols_n = 8, 4
    gy = v * rows_n
    ri = int(math.floor(gy)) % rows_n
    gx = u * cols_n + (0.5 if (ri % 2 == 1) else 0.0)
    ci = int(math.floor(gx)) % cols_n
    fx = gx - math.floor(gx)
    fy = gy - math.floor(gy)
    edge_dist = min(fx, 1.0 - fx, fy, 1.0 - fy)
    n_macro = _fbm(u, v, 4, 3, seed + 41)
    n_streak = _fbm(u, v * 0.25, 8, 2, seed + 73)
    n_micro = _fbm(u, v, 24, 2, seed + 91)
    brick_var = (_hash2(ci, ri, seed + 55) - 0.5) * 12.0
    mortar = edge_dist < 0.055
    soot_streak = max(0.0, n_streak - 0.42) * 1.4
    if mortar:
        return (_clamp_u8(18 + n_micro * 8), _clamp_u8(17 + n_micro * 8), _clamp_u8(22 + n_micro * 9)), 246
    r = 46.0 + brick_var + (n_macro - 0.5) * 14.0 - soot_streak * 14.0 + (n_micro - 0.5) * 8.0
    g = 43.0 + brick_var + (n_macro - 0.5) * 13.0 - soot_streak * 14.0 + (n_micro - 0.5) * 8.0
    b = 55.0 + brick_var + (n_macro - 0.5) * 15.0 - soot_streak * 12.0 + (n_micro - 0.5) * 9.0
    rough = 218.0 + soot_streak * 22.0 + (n_micro - 0.5) * 16.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(rough)


def _sample_arch_stone(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Aged carved limestone trim with pitted chisel grain & edge soot."""
    n_macro = _fbm(u, v, 4, 3, seed + 111)
    n_micro = _fbm(u, v, 20, 2, seed + 131)
    joint = 1.0 if abs(((v * 3.0) % 1.0) - 0.5) > 0.46 else 0.0
    soot = max(0.0, 0.52 - n_macro) * 1.6
    r = 110.0 + (n_macro - 0.5) * 28.0 + (n_micro - 0.5) * 14.0 - soot * 26.0 - joint * 28.0
    g = 104.0 + (n_macro - 0.5) * 26.0 + (n_micro - 0.5) * 14.0 - soot * 25.0 - joint * 26.0
    b = 118.0 + (n_macro - 0.5) * 30.0 + (n_micro - 0.5) * 14.0 - soot * 22.0 - joint * 26.0
    rough = 200.0 + soot * 30.0 + joint * 36.0 + (n_micro - 0.5) * 18.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(rough)


def _sample_choir_wood(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Old dark-oak choir pew planks with wood grain & soot darkening."""
    plank_seam = 1.0 if ((v * 5.0) % 1.0) < 0.045 else 0.0
    grain_wave = math.sin((v * 22.0 + _fbm(u, v, 4, 2, seed + 171) * 4.2) * math.pi) * 0.5 + 0.5
    n_macro = _fbm(u, v, 4, 2, seed + 191)
    n_fine = _tile_noise(u, v * 3.0, 16, seed + 211)
    soot = max(0.0, 0.55 - n_macro) * 1.4
    if plank_seam > 0.5:
        return (24, 19, 26), 240
    r = 62.0 + (grain_wave - 0.5) * 18.0 + (n_fine - 0.5) * 8.0 - soot * 14.0
    g = 48.0 + (grain_wave - 0.5) * 14.0 + (n_fine - 0.5) * 7.0 - soot * 12.0
    b = 58.0 + (grain_wave - 0.5) * 16.0 + (n_fine - 0.5) * 7.0 - soot * 10.0
    rough = 196.0 + (1.0 - grain_wave) * 28.0 + soot * 24.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(rough)


def _sample_dark_iron(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Hammered forged dark iron with subtle oxidized patina."""
    n_hammer = _fbm(u, v, 8, 3, seed + 241)
    n_micro = _fbm(u, v, 24, 2, seed + 263)
    rust = max(0.0, n_hammer - 0.68) * 2.2
    r = 40.0 + (n_hammer - 0.5) * 16.0 + (n_micro - 0.5) * 10.0 + rust * 34.0
    g = 38.0 + (n_hammer - 0.5) * 14.0 + (n_micro - 0.5) * 9.0 + rust * 14.0
    b = 46.0 + (n_hammer - 0.5) * 16.0 + (n_micro - 0.5) * 10.0 - rust * 4.0
    # Slight forged sheen (0.42..0.62) for crisp candle highlights on iron straps & sconces.
    rough = 112.0 + rust * 75.0 + (n_micro - 0.5) * 24.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(rough)


_SAMPLERS: dict[str, Callable[[float, float, int], tuple[tuple[int, int, int], int]]] = {
    "slate_floor": _sample_slate_floor,
    "basalt_wall": _sample_basalt_wall,
    "arch_stone": _sample_arch_stone,
    "choir_wood": _sample_choir_wood,
    "dark_iron": _sample_dark_iron,
}


def generate_procedural_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    """Generate deterministic tileable RGB PNG bytes for all 10 PBR maps (pure Python)."""
    out: dict[str, bytes] = {}
    for family, sampler in _SAMPLERS.items():
        albedo_rows: list[bytes] = []
        rough_rows: list[bytes] = []
        for py in range(size):
            v = py / float(size)
            a_buf = bytearray(size * 3)
            r_buf = bytearray(size * 3)
            for px in range(size):
                u = px / float(size)
                (cr, cg, cb), rv = sampler(u, v, seed)
                off = px * 3
                a_buf[off] = cr
                a_buf[off + 1] = cg
                a_buf[off + 2] = cb
                r_buf[off] = rv
                r_buf[off + 1] = rv
                r_buf[off + 2] = rv
            albedo_rows.append(bytes(a_buf))
            rough_rows.append(bytes(r_buf))
        key_base = next(name.rsplit("_", 1)[0] for name, fam, chan in TEXTURE_SPECS if fam == family and chan == "albedo")
        out[f"{key_base}_albedo"] = _encode_png_rgb(size, size, albedo_rows)
        out[f"{key_base}_roughness"] = _encode_png_rgb(size, size, rough_rows)
    return out


# ---------------------------------------------------------------------------
# Blender material, mesh & lighting builders
# ---------------------------------------------------------------------------

def _hex_rgba(hex_code: str) -> tuple[float, float, float, float]:
    h = hex_code.lstrip("#")
    srgb = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]

    def lin(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (lin(srgb[0]), lin(srgb[1]), lin(srgb[2]), 1.0)


def _make_textured_mat(
    name: str,
    albedo_path: Path,
    rough_path: Path,
    metallic: float = 0.04,
    uv_scale: float = 1.0,
) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if not bsdf:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, 1.0)
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    img_a = bpy.data.images.load(str(albedo_path), check_existing=True)
    img_a.colorspace_settings.name = "sRGB"
    img_a.pack()
    tex_a = nt.nodes.new("ShaderNodeTexImage")
    tex_a.image = img_a
    nt.links.new(mapping.outputs["Vector"], tex_a.inputs["Vector"])
    nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])

    img_r = bpy.data.images.load(str(rough_path), check_existing=True)
    img_r.colorspace_settings.name = "Non-Color"
    img_r.pack()
    tex_r = nt.nodes.new("ShaderNodeTexImage")
    tex_r.image = img_r
    nt.links.new(mapping.outputs["Vector"], tex_r.inputs["Vector"])
    nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])
    return mat


def _make_solid_mat(
    name: str,
    hex_code: str,
    roughness: float = 0.85,
    metallic: float = 0.05,
    emission_hex: str | None = None,
    emission_strength: float = 0.0,
) -> Any:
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
    created_faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    bmesh.ops.recalc_face_normals(bm, faces=created_faces)
    for f in created_faces:
        f.material_index = mat_idx


def _add_oct_prism(
    bm: Any,
    center: tuple[float, float, float],
    radius: float,
    length: float,
    rot: tuple[float, float, float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
    segments: int = 8,
) -> None:
    """Create a closed outward-facing octagonal prism (local axis Z) for fallen column drums."""
    xf = Matrix.Translation(Vector(center)) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    half = length * 0.5
    bot: list[Any] = []
    top: list[Any] = []
    for i in range(segments):
        ang = (2.0 * math.pi * i) / segments
        cx = radius * math.cos(ang)
        cy = radius * math.sin(ang)
        bot.append(bm.verts.new(xf @ Vector((cx, cy, -half))))
        top.append(bm.verts.new(xf @ Vector((cx, cy, half))))
    new_faces: list[Any] = []
    for i in range(segments):
        j = (i + 1) % segments
        new_faces.append(bm.faces.new((bot[i], bot[j], top[j], top[i])))
    new_faces.append(bm.faces.new(tuple(reversed(bot))))
    new_faces.append(bm.faces.new(tuple(top)))
    bmesh.ops.recalc_face_normals(bm, faces=new_faces)
    for f in new_faces:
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
        (v0, v3, v2, v1),
        (v0, v1, v4, v5),
        (v2, v3, v5, v4),
        (v0, v5, v3),
        (v1, v2, v4),
    )
    created_faces = []
    for fv in faces:
        f = bm.faces.new(fv)
        f.material_index = mat_idx
        created_faces.append(f)
    bmesh.ops.recalc_face_normals(bm, faces=created_faces)


def _finalize_mesh(name: str, bm: Any, mats: Sequence[Any]) -> Any:
    # Normals already oriented cleanly per closed island — avoids multi-island inversion bugs.
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = False
    for mat in mats:
        mesh.materials.append(mat)
    return mesh


def _build_modular_meshes(mats: dict[str, Any]) -> dict[str, Any]:
    """Construct all 12 rich gothic modular meshes with staggered seams (zero Z-fighting)."""
    meshes: dict[str, Any] = {}

    # 1. Floor slab: matte worn slate + uneven wall-edge flagstones + cracked dull-gold aisle border.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -1.0), (52.0, 96.0, 2.0), mat_idx=0)
    # Continuous worn matte-gold runner framing the 20-stud central aisle, subtly broken in 2 spots.
    for bx in (-9.6, 9.6):
        _add_box(bm, (bx, -24.5, 0.015), (0.24, 31.0, 0.03), mat_idx=2)
        _add_box(bm, (bx, 6.2, 0.015), (0.24, 27.6, 0.03), mat_idx=2)
    _add_box(bm, (0.0, -40.0, 0.018), (19.44, 0.26, 0.032), mat_idx=2)
    _add_box(bm, (0.0, 20.0, 0.018), (19.44, 0.26, 0.032), mat_idx=2)
    # Subtle stepped flagstone plates (<= 0.04 stud high, purely visual; Proxy_Floor owns physics).
    for x, y, rz in (
        (-13.2, -8.0, 0.09), (12.6, 15.0, -0.07), (-11.0, 24.0, 0.11),
        (10.8, -16.0, -0.08), (-5.2, -29.0, 0.05), (5.8, 5.5, -0.06),
        (-22.2, -30.0, 0.14), (22.4, -30.0, -0.12), (-22.0, 22.0, -0.10), (22.1, 20.0, 0.08),
    ):
        _add_box(bm, (x, y, 0.014), (4.2, 3.2, 0.028), (0.0, 0.0, rz), mat_idx=1)
    # Edge soot-darkened curb stones running flush under long walls.
    for sx in (-23.65, 23.65):
        for seg_y in (-36.0, -12.0, 12.0, 36.0):
            _add_box(bm, (sx, seg_y, 0.08), (1.1, 20.0, 0.16), mat_idx=1)
    meshes["nave_floor_slab"] = _finalize_mesh("nave_floor_slab", bm, [mats["floor"], mats["edge"], mats["gold"]])

    # 2. Pointed gothic wall arch bay w/ recessed lancet mullion, chipped voussoirs, plinth & iron tie-bar.
    bm = bmesh.new()
    _add_box(bm, (-0.5, 0.0, 12.0), (1.4, 12.0, 24.0), mat_idx=0)   # Sooted basalt backing
    _add_box(bm, (0.35, 0.0, 0.7), (1.28, 11.9, 1.4), mat_idx=1)    # Base plinth
    _add_box(bm, (0.4, -4.8, 10.5), (1.22, 1.85, 21.0), mat_idx=1)  # Left reveal jamb
    _add_box(bm, (0.4, 4.8, 10.5), (1.22, 1.85, 21.0), mat_idx=1)   # Right reveal jamb
    _add_box(bm, (0.28, 0.0, 11.6), (0.42, 0.44, 14.4), mat_idx=1)  # Central blind lancet mullion
    _add_box(bm, (0.32, 0.0, 4.4), (0.72, 8.2, 0.56), mat_idx=1)    # Weathered lancet sill
    _add_box(bm, (0.50, 0.0, 15.8), (0.18, 8.1, 0.22), mat_idx=2)   # Forged-iron tie bar
    # Stepped pointed arch voussoirs (proud stagger = zero Z-fighting).
    _add_box(bm, (0.46, -2.4, 20.55), (1.32, 5.45, 1.32), (0.48, 0.0, 0.0), mat_idx=1)
    _add_box(bm, (0.46, 2.4, 20.55), (1.32, 5.45, 1.32), (-0.48, 0.0, 0.0), mat_idx=1)
    _add_box(bm, (0.54, 0.0, 22.05), (1.42, 1.0, 1.4), mat_idx=1)   # Apex keystone
    _add_box(bm, (0.50, 0.0, 23.22), (1.52, 12.0, 1.56), mat_idx=1) # Top cornice
    meshes["nave_arch_bay"] = _finalize_mesh("nave_arch_bay", bm, [mats["wall"], mats["edge"], mats["iron"]])

    # 3. Stepped buttress pier w/ chamfered base, mid-shaft iron bands & carved capital.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.65), (2.56, 2.56, 1.30), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 1.75), (2.22, 2.22, 0.90), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 12.0), (1.72, 1.72, 19.6), mat_idx=0)
    for bz in (6.8, 13.8, 19.6):
        _add_box(bm, (0.0, 0.0, bz), (1.88, 1.88, 0.34), mat_idx=2)  # Forged-iron collar straps
    _add_box(bm, (0.0, 0.0, 22.6), (2.18, 2.18, 0.90), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 23.45), (2.48, 2.48, 1.10), mat_idx=1)
    meshes["nave_buttress_column"] = _finalize_mesh("nave_buttress_column", bm, [mats["wall"], mats["edge"], mats["iron"]])

    # 4. Overhead gothic vault rib (isolated RoofVisual at Z=24..28) w/ molded chord & boss keystone.
    bm = bmesh.new()
    _add_box(bm, (-13.0, 0.0, 1.8), (27.5, 1.8, 1.48), (0.0, -0.14, 0.0), mat_idx=0)
    _add_box(bm, (13.0, 0.0, 1.8), (27.5, 1.8, 1.48), (0.0, 0.14, 0.0), mat_idx=0)
    _add_box(bm, (-13.0, 0.0, 1.0), (27.2, 0.88, 0.44), (0.0, -0.14, 0.0), mat_idx=1)
    _add_box(bm, (13.0, 0.0, 1.0), (27.2, 0.88, 0.44), (0.0, 0.14, 0.0), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 3.62), (3.4, 2.3, 1.46), mat_idx=1)
    meshes["nave_vault_rib"] = _finalize_mesh("nave_vault_rib", bm, [mats["wall"], mats["edge"]])

    # 5. Broken dark-wood choir pew (<= 2.0 studs high, #101 footprint) + wall-side melted candle stubs!
    bm = bmesh.new()
    _add_box(bm, (-4.4, 0.0, 0.60), (1.22, 3.22, 1.20), mat_idx=1)  # Stone feet
    _add_box(bm, (4.4, 0.0, 0.60), (1.22, 3.22, 1.20), mat_idx=1)
    _add_box(bm, (0.0, -0.2, 1.06), (11.6, 3.0, 0.44), mat_idx=0)   # Aged wood seat slab
    # Forged-iron reinforcement straps gripping seat edges.
    for ix in (-4.4, 0.0, 4.4):
        _add_box(bm, (ix, -0.2, 1.12), (0.28, 3.12, 0.36), mat_idx=2)
    # Asymmetric splintered backrest slats (height <= 2.0 studs).
    _add_box(bm, (-2.6, 1.15, 1.50), (5.4, 0.62, 0.98), mat_idx=0)
    _add_box(bm, (3.0, 1.15, 1.42), (4.2, 0.62, 0.82), (0.0, 0.06, 0.0), mat_idx=0)
    _add_box(bm, (-5.45, 0.45, 1.38), (0.58, 2.25, 0.56), mat_idx=0)  # Outer arm scroll cap
    # Outer wall-side melted candle cluster (X = -5.45 local -> |X| = 21.45 world, strictly outside combat aisle!).
    _add_box(bm, (-5.45, -0.35, 1.70), (0.62, 0.62, 0.08), mat_idx=2)  # Iron drip tray
    for cx, cy, ch in ((-5.56, -0.42, 0.30), (-5.32, -0.28, 0.22), (-5.44, -0.18, 0.16)):
        _add_box(bm, (cx, cy, 1.74 + ch * 0.5), (0.13, 0.13, ch), mat_idx=3)
        _add_box(bm, (cx, cy, 1.74 + ch + 0.065), (0.075, 0.075, 0.13), (0.0, 0.0, 0.4), mat_idx=4)
    meshes["nave_broken_pew"] = _finalize_mesh(
        "nave_broken_pew", bm, [mats["pew"], mats["edge"], mats["iron"], mats["wax"], mats["ember"]]
    )

    # 6. Collapsed east-aisle column cluster (octagonal drums + carved capital + rubble, <= 2.4 height).
    bm = bmesh.new()
    _add_oct_prism(bm, (-0.8, -1.9, 1.18), 1.16, 5.2, (math.radians(88.0), 0.0, 0.12), mat_idx=0)
    _add_oct_prism(bm, (1.25, 2.35, 1.06), 1.06, 4.6, (math.radians(86.0), 0.06, -0.18), mat_idx=0)
    _add_box(bm, (1.65, 4.35, 1.08), (2.45, 0.92, 2.12), (0.04, -0.05, -0.18), mat_idx=1)  # Fallen capital block
    # Forged-iron collar fragment around main drum.
    _add_oct_prism(bm, (-0.8, -1.4, 1.18), 1.21, 0.32, (math.radians(88.0), 0.0, 0.12), mat_idx=2)
    for rx, ry, rz, sx, sy, sz, yaw in (
        (-1.45, 1.45, 0.62, 2.2, 3.0, 1.24, 0.28),
        (1.10, -1.55, 0.56, 2.2, 2.8, 1.12, -0.22),
        (-1.95, -2.85, 0.34, 1.6, 1.5, 0.68, 0.55),
        (0.15, 0.45, 0.32, 1.6, 1.4, 0.64, -0.45),
    ):
        _add_box(bm, (rx, ry, rz), (sx, sy, sz), (0.0, 0.0, yaw), mat_idx=1)
    meshes["nave_collapsed_column"] = _finalize_mesh("nave_collapsed_column", bm, [mats["column"], mats["edge"], mats["iron"]])

    # 7. North Cantor dais + smooth 24x8 wedge ramp + edge nosing + iron side grates.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 1.0), (52.0, 20.0, 2.0), mat_idx=0)
    _add_wedge_north_up(bm, (0.0, -14.0, 1.0), (24.0, 8.0, 2.0), mat_idx=0)
    _add_box(bm, (0.0, -9.85, 2.02), (51.6, 0.32, 0.04), mat_idx=2)  # Worn dull-gold rim inlay
    # Curb stones flanking the ramp edges (purely trim <= 0.18 tall; ramp width 24 untouched).
    for cx in (-12.5, 12.5):
        _add_box(bm, (cx, -10.35, 1.06), (1.2, 0.72, 2.12), mat_idx=1)
    # Recessed forged-iron floor grates flanking the dais apron.
    for gx in (-17.5, 17.5):
        _add_box(bm, (gx, -4.5, 2.015), (3.4, 2.2, 0.03), mat_idx=3)
    meshes["nave_dais_platform"] = _finalize_mesh("nave_dais_platform", bm, [mats["floor"], mats["edge"], mats["gold"], mats["iron"]])

    # 8. Full-width closed south gate (52 x 2.52 x 24, 10x12 clear opening, staggered seams).
    bm = bmesh.new()
    _add_box(bm, (-16.5, -0.2, 12.0), (19.0, 1.60, 24.0), mat_idx=0)
    _add_box(bm, (16.5, -0.2, 12.0), (19.0, 1.60, 24.0), mat_idx=0)
    _add_box(bm, (0.0, -0.2, 20.0), (14.2, 1.52, 8.0), mat_idx=0)
    _add_box(bm, (-6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)
    _add_box(bm, (6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)
    for jx in (-6.0, 6.0):
        _add_box(bm, (jx, 1.24, 4.0), (2.14, 0.14, 0.34), mat_idx=2)
        _add_box(bm, (jx, 1.24, 9.6), (2.14, 0.14, 0.34), mat_idx=2)
    _add_box(bm, (0.0, 0.0, 14.0), (14.16, 2.52, 4.0), mat_idx=1)
    _add_box(bm, (0.0, 1.32, 14.0), (1.35, 0.24, 4.24), mat_idx=1)   # Keystone
    _add_box(bm, (0.0, 0.0, 23.2), (52.16, 2.0, 1.6), mat_idx=1)
    meshes["nave_south_gate"] = _finalize_mesh("nave_south_gate", bm, [mats["wall"], mats["edge"], mats["iron"]])

    # 9. Empty dais lectern w/ beveled lip, iron candle saucer & split song-board.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.25), (1.84, 1.54, 0.50), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 1.22), (0.86, 0.76, 1.54), mat_idx=0)
    _add_box(bm, (0.0, 0.04, 1.98), (1.56, 1.06, 0.18), (0.28, 0.0, 0.0), mat_idx=1)
    _add_box(bm, (0.0, -0.44, 1.92), (1.56, 0.14, 0.16), (0.28, 0.0, 0.0), mat_idx=2)  # Iron lip strip
    _add_box(bm, (-0.54, 0.22, 2.15), (0.26, 0.26, 0.06), mat_idx=2)  # Candle saucer
    _add_box(bm, (-0.54, 0.22, 2.30), (0.10, 0.10, 0.24), mat_idx=3)  # Wax stub
    _add_box(bm, (-0.54, 0.22, 2.48), (0.065, 0.065, 0.12), mat_idx=4) # Warm ember tip
    # Fallen split song-board leaning firmly against east side of plinth.
    _add_box(bm, (1.02, 0.12, 0.44), (0.14, 1.25, 0.96), (0.0, -0.42, 0.15), mat_idx=1)
    meshes["nave_empty_lectern"] = _finalize_mesh(
        "nave_empty_lectern", bm, [mats["edge"], mats["pew"], mats["iron"], mats["wax"], mats["ember"]]
    )

    # 10. Hero focal north choir apse: recessed far doorway w/ layered archivolts, iron double doors,
    #     deep warm hearth slit (#B8491C), and 2 flanking torn dark-plum choir banners.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.6, 12.0), (52.0, 1.2, 24.0), mat_idx=0)   # Solid outer basalt enclosure
    # Four heavy vertical buttress pilasters framing 3 tall bays.
    for px in (-22.0, -8.0, 8.0, 22.0):
        _add_box(bm, (px, -0.35, 12.0), (2.42, 1.42, 24.0), mat_idx=1)
        _add_box(bm, (px, -1.08, 2.6), (2.54, 0.14, 1.2), mat_idx=2)  # Iron base cuff
    # Pointed arch heads over all 3 bays.
    for cx, span in ((-15.0, 11.0), (0.0, 13.0), (15.0, 11.0)):
        half = span * 0.25
        _add_box(bm, (cx - half, -0.4, 19.6), (span * 0.56, 1.22, 1.32), (0.0, -0.42, 0.0), mat_idx=1)
        _add_box(bm, (cx + half, -0.4, 19.6), (span * 0.56, 1.22, 1.32), (0.0, 0.42, 0.0), mat_idx=1)
    # Recessed far doorway centerpiece (X in [-4.8, +4.8], Z in [2.0, 15.2]) — visual focal anchor!
    _add_box(bm, (-5.1, -0.42, 8.6), (1.35, 1.12, 13.2), mat_idx=1)   # Outer door jamb left
    _add_box(bm, (5.1, -0.42, 8.6), (1.35, 1.12, 13.2), mat_idx=1)    # Outer door jamb right
    _add_box(bm, (-2.6, -0.52, 15.8), (5.9, 1.18, 1.18), (0.0, -0.44, 0.0), mat_idx=1)
    _add_box(bm, (2.6, -0.52, 15.8), (5.9, 1.18, 1.18), (0.0, 0.44, 0.0), mat_idx=1)
    _add_box(bm, (0.0, -0.62, 17.2), (1.35, 1.28, 1.55), mat_idx=1)   # Hero keystone
    # Dark iron-banded double door leaves narrowed to 0.18-stud center seam (no bright "T" silhouette).
    _add_box(bm, (-2.27, -0.05, 8.2), (4.36, 0.34, 12.2), mat_idx=2)
    _add_box(bm, (2.27, -0.05, 8.2), (4.36, 0.34, 12.2), mat_idx=2)
    # Recessed staggered uneven ember crack segments behind door leaves (RGB dist 140.4 from tellGold).
    _add_box(bm, (0.0, 0.02, 3.8), (0.14, 0.16, 2.6), mat_idx=5)
    _add_box(bm, (0.02, 0.02, 7.8), (0.10, 0.16, 3.1), mat_idx=5)
    _add_box(bm, (-0.01, 0.02, 11.7), (0.08, 0.16, 2.2), mat_idx=5)
    # Recessed dark forged-iron transom lintel bar replacing horizontal glowing slit.
    _add_box(bm, (0.0, -0.12, 14.9), (4.6, 0.24, 0.42), mat_idx=2)
    for hz in (4.8, 8.2, 11.6):
        _add_box(bm, (-2.27, -0.26, hz), (4.26, 0.14, 0.28), mat_idx=2)
        _add_box(bm, (2.27, -0.26, hz), (4.26, 0.14, 0.28), mat_idx=2)
    # Two tall torn dark-plum choir banners anchored flush into the Y=0 basalt wall via iron brackets.
    for bx in (-15.0, 15.0):
        _add_box(bm, (bx - 1.8, -0.02, 16.2), (0.22, 0.44, 0.28), mat_idx=2)
        _add_box(bm, (bx + 1.8, -0.02, 16.2), (0.22, 0.44, 0.28), mat_idx=2)
        _add_box(bm, (bx, -0.18, 16.2), (4.6, 0.22, 0.22), mat_idx=2)
        _add_box(bm, (bx, -0.14, 12.2), (3.5, 0.10, 7.6), mat_idx=4)
        _add_box(bm, (bx - 0.95, -0.14, 7.35), (1.35, 0.10, 2.5), mat_idx=4)
        _add_box(bm, (bx + 1.05, -0.14, 7.95), (1.15, 0.10, 1.5), mat_idx=4)
        _add_box(bm, (bx, -0.20, 13.8), (0.28, 0.06, 4.2), mat_idx=3)
    _add_box(bm, (0.0, -0.4, 23.22), (52.0, 1.62, 1.56), mat_idx=1)
    _add_box(bm, (0.0, -0.48, 2.2), (50.0, 0.52, 0.40), mat_idx=3)
    meshes["nave_north_wall"] = _finalize_mesh(
        "nave_north_wall",
        bm,
        [mats["wall"], mats["edge"], mats["iron"], mats["gold"], mats["banner"], mats["door_ember"]],
    )

    # 11. Forged-iron wall sconce torch w/ ribbed cage & warm #C85620 ember core.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.0), (0.16, 0.52, 1.50), mat_idx=0)   # Wall mount plate
    _add_box(bm, (0.42, 0.0, 0.12), (0.76, 0.16, 0.16), (0.0, -0.30, 0.0), mat_idx=0)  # Bracket arm
    _add_box(bm, (0.72, 0.0, 0.64), (0.62, 0.62, 0.16), mat_idx=0)  # Coal tray base
    for cx, cy in ((-0.26, -0.26), (0.26, -0.26), (-0.26, 0.26), (0.26, 0.26)):
        _add_box(bm, (0.72 + cx, cy, 0.96), (0.09, 0.09, 0.54), mat_idx=0)  # Cage ribs
    _add_box(bm, (0.72, 0.0, 1.24), (0.66, 0.66, 0.10), mat_idx=0)  # Top ring band
    _add_box(bm, (0.72, 0.0, 0.98), (0.38, 0.38, 0.52), (0.0, 0.0, 0.78), mat_idx=1)  # Warm ember core
    _add_box(bm, (0.72, 0.0, 1.38), (0.20, 0.20, 0.36), (0.0, 0.0, 0.32), mat_idx=1)  # Flicker flame tip
    meshes["nave_wall_sconce_torch"] = _finalize_mesh("nave_wall_sconce_torch", bm, [mats["iron"], mats["ember"]])

    # 12. Perimeter-only wall dressing (grounded rubble + anchored chain + anchored frayed strip; |X| >= 23.3).
    bm = bmesh.new()
    # Paired rubble stones touching each other and the wall plinth.
    for rx, ry, rz, sx, sy, sz, yaw in (
        (0.05, -2.35, 0.34, 0.92, 1.35, 0.68, 0.24),
        (0.14, -1.45, 0.24, 0.72, 0.95, 0.48, -0.31),
        (0.02, 2.20, 0.42, 0.96, 1.55, 0.84, -0.18),
        (0.14, 3.05, 0.20, 0.64, 0.82, 0.40, 0.48),
    ):
        _add_box(bm, (rx, ry, rz), (sx, sy, sz), (0.0, 0.0, yaw), mat_idx=0)
    # Wall-embedded forged-iron bracket + overlapping chain links (0.14-stud overlap between links).
    _add_box(bm, (-0.35, 0.0, 14.15), (1.05, 0.42, 0.36), mat_idx=1)
    for li in range(7):
        lz = 13.65 - li * 0.78
        ry = 0.0 if (li % 2 == 0) else 0.78
        _add_box(bm, (0.14, 0.0, lz), (0.16, 0.34, 0.92), (0.0, 0.0, ry), mat_idx=1)
    # Anchored frayed banner strip beside chain (lower tail overlaps main cloth by 0.12 studs).
    _add_box(bm, (-0.28, -3.1, 12.92), (0.74, 1.24, 0.18), mat_idx=1)
    _add_box(bm, (0.02, -3.1, 10.6), (0.08, 1.12, 4.6), mat_idx=2)
    _add_box(bm, (0.02, -3.35, 7.72), (0.08, 0.56, 1.4), mat_idx=2)
    meshes["nave_side_dressing"] = _finalize_mesh("nave_side_dressing", bm, [mats["edge"], mats["iron"], mats["banner"]])

    return meshes


def _setup_subtle_compositor(scene: Any) -> None:
    """Apply restrained soft fog-glow bloom on warm flame cores (safe across Blender 4.x/5.x)."""
    try:
        scene.use_nodes = True
        nt = getattr(scene, "node_tree", None)
        if nt is None:
            return
        nodes = nt.nodes
        links = nt.links
        rl = next((n for n in nodes if n.type == "R_LAYERS"), None)
        comp = next((n for n in nodes if n.type == "COMPOSITE"), None)
        if not rl or not comp:
            return
        glare = nodes.new("CompositorNodeGlare")
        if hasattr(glare, "glare_type"):
            glare.glare_type = "FOG_GLOW"
        if hasattr(glare, "quality"):
            glare.quality = "MEDIUM"
        if hasattr(glare, "threshold"):
            glare.threshold = 1.65
        if hasattr(glare, "mix"):
            glare.mix = -0.62
        if hasattr(glare, "size"):
            glare.size = 6
        links.new(rl.outputs["Image"], glare.inputs["Image"])
        links.new(glare.outputs["Image"], comp.inputs["Image"])
    except Exception as exc:  # pragma: no cover - Blender version guard
        print(f"NOTE: skipped optional compositor glare ({exc})")


def generate(out_dir: Path, seed: int = 2026, render: bool = False, export_fbx: bool = False) -> dict[str, Any]:
    if not HAS_BLENDER:
        raise RuntimeError("Run inside Blender 4.x/5.x: blender --background --python muted_nave_kit.py -- [args]")

    random.seed(seed)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32

    # 1. Generate & write 10 deterministic tileable PBR textures locally (zero downloads).
    tex_dir = out_dir / "textures"
    tex_dir.mkdir(parents=True, exist_ok=True)
    png_map = generate_procedural_texture_pngs(size=256, seed=seed)
    tex_paths: dict[str, Path] = {}
    for name, data in png_map.items():
        p = tex_dir / f"{name}.png"
        p.write_bytes(data)
        tex_paths[name] = p

    mats = {
        "floor": _make_textured_mat("NaveFloorSlate", tex_paths["worn_slate_floor_albedo"], tex_paths["worn_slate_floor_roughness"], metallic=0.02, uv_scale=6.5),
        "wall": _make_textured_mat("NaveWallBasalt", tex_paths["sooted_basalt_wall_albedo"], tex_paths["sooted_basalt_wall_roughness"], metallic=0.04, uv_scale=1.6),
        "edge": _make_textured_mat("NaveArchLimestone", tex_paths["aged_arch_limestone_albedo"], tex_paths["aged_arch_limestone_roughness"], metallic=0.04, uv_scale=1.4),
        "pew": _make_textured_mat("NavePewWood", tex_paths["old_choir_wood_albedo"], tex_paths["old_choir_wood_roughness"], metallic=0.03, uv_scale=1.6),
        "column": _make_textured_mat("NaveColumnStone", tex_paths["aged_arch_limestone_albedo"], tex_paths["aged_arch_limestone_roughness"], metallic=0.04, uv_scale=1.5),
        "iron": _make_textured_mat("NaveForgedIron", tex_paths["forged_dark_iron_albedo"], tex_paths["forged_dark_iron_roughness"], metallic=0.82, uv_scale=1.8),
        "banner": _make_solid_mat("NaveBannerPlum", PALETTE["banner_plum"], roughness=0.94, metallic=0.0),
        "wax": _make_solid_mat("NaveWaxIvory", PALETTE["wax_ivory"], roughness=0.68, metallic=0.0),
        "gold": _make_solid_mat("NaveAisleGold", PALETTE["aisle_gold"], roughness=0.52, metallic=0.68),
        "ember": _make_solid_mat("NaveEmberGlow", PALETTE["ember_glow"], roughness=0.45, metallic=0.0, emission_hex=PALETTE["ember_glow"], emission_strength=6.5),
        "door_ember": _make_solid_mat("NaveDoorEmber", PALETTE["door_ember"], roughness=0.45, metallic=0.0, emission_hex=PALETTE["door_ember"], emission_strength=1.65),
    }

    cols = {}
    for col_name in ("VisualRoom", "RoofVisual", "LoreProps", "CollisionProxies", "Lighting"):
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

    # Smart UV unwrap each shared modular mesh once for clean tiled PBR projection.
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
        bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.015)
        bpy.ops.object.mode_set(mode="OBJECT")

    # Separate untouched greybox collision proxy volumes (hidden from renders/viewport).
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

    # Configure world background and save all 5 Floor 1 lights inside the .blend file
    # (GLB exports strictly select mesh objects only so lighting never pollutes mesh GLBs).
    world = bpy.data.worlds.new("MutedNaveCinematicWorld")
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
            ld.shadow_soft_size = 2.4
        lo = bpy.data.objects.new(lspec["name"], ld)
        lo.location = Vector(lspec["positionBlender"])
        if "targetBlender" in lspec:
            direction = Vector(lspec["targetBlender"]) - Vector(lspec["positionBlender"])
            lo.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        cols["Lighting"].objects.link(lo)

    blend_path = exports_dir / f"{ASSET_ID}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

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
        _setup_subtle_compositor(scene)

        cam_data = bpy.data.cameras.new("NaveCamera")
        cam_obj = bpy.data.objects.new("NaveCamera", cam_data)
        scene.collection.objects.link(cam_obj)
        scene.camera = cam_obj
        scene.render.resolution_x = 1280
        scene.render.resolution_y = 720

        # 1. Entrance perspective (exact same camera framing as v1 for direct before/after comparison).
        cam_data.type = "PERSP"
        cam_data.lens = 28.0
        cam_obj.location = (0.0, -38.0, 8.5)
        cam_obj.rotation_euler = (Vector((0.0, 34.0, 3.0)) - Vector((0.0, -38.0, 8.5))).to_track_quat("-Z", "Y").to_euler()
        persp_path = renders_dir / f"{ASSET_ID}_south_entry_perspective.png"
        scene.render.filepath = str(persp_path)
        bpy.ops.render.render(write_still=True)
        renders["southEntryPerspective"] = str(persp_path)

        # 2. Mid-aisle heroic focal shot showing pew candles framing the lit far doorway.
        cam_obj.location = (-3.5, -11.0, 5.2)
        cam_obj.rotation_euler = (Vector((0.0, 46.0, 7.6)) - Vector((-3.5, -11.0, 5.2))).to_track_quat("-Z", "Y").to_euler()
        focal_path = renders_dir / f"{ASSET_ID}_mid_aisle_focal.png"
        scene.render.filepath = str(focal_path)
        bpy.ops.render.render(write_still=True)
        renders["midAisleFocal"] = str(focal_path)

        # 3. Top-down orthographic layout render (hide RoofVisual vaults).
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
        "textures": {k: str(v) for k, v in tex_paths.items()},
        "kit": kit_files,
        "renders": renders,
    }
    (out_dir / "PROPOSED_ROOM_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Generate Floor 2 Muted Nave modular gothic kit (v2 look-dev) in Blender 4.x/5.x.")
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
