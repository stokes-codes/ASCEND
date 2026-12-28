"""Deterministic Blender 4.x/5.x Python (bpy + bmesh) modular gothic kit & look-dev pass
for Floor 3 — Reliquary Span (ART-04 / Wave 2B, Lighting & Atmosphere v2).

Distinct Floor 3 architecture & mood (shapes -> surfaces -> light -> air & glow) built to
match Joshua's approved Floor 2 quality/brightness (#8160937993) and bespoke-floor direction
(#8160533875) WITHOUT modifying any of the 22 Studio-tested COLLISION_PROXIES or
src/server/Art/LightingPresets.luau:
1. Surfaces: 10 deterministic packed 256x256 pure-Python PBR PNGs (<= 12 cap, zero downloads)
   — elongated dressed bridge pavers (#48454C mean, matte 0.78-0.98), chasm basalt masonry,
   weathered ossuary violet stone, forged iron, and tarnished bronze trim.
2. Bespoke Floor 3 shapes (12/12 modular pieces, zero floating/inside-out pieces):
   - #11 span_north_shrine_focal: iron portcullis reliquary vault portal with recessed dimmed
     #B8491C ember cracks (NO glowing "T"), low #4B7AA8 cold chasm vent, & wall-anchored banners.
   - #12 span_hanging_ossuary_brazier: 8 grounded curb stanchions reaching outward over the
     dark chasm with overlapping iron chain links & warm #C85620 censer cores.
   - Cold chasm under-lip glows, octagonal-stepped dais pier & bridge girders reaching Z=-6.0,
     fluted ossuary posts, iron-banded empty biers, and molded cross-vault roof ribs.
3. Lighting saved inside .blend (Floor 1 cap: 1 shadowed SpotLight + 4 unshadowed PointLights):
   bright world bg 1.9 + warm focal north shrine key vs cool #5A8EC4 chasm underglow.
4. Air & soft glow: 8 lightweight mist/ember emitter specs (<= 12, halved on mobile) + subtle
   Blender 4.x/5.x guarded FOG_GLOW compositor bloom on warm flame cores only.

Usage (Blender 4.x/5.x headless):
    blender --background --factory-startup --python-exit-code 1 \\
        --python assets/blender/gemini/reliquary_span_kit.py -- \\
        --out-dir /tmp/ascend-test/reliquary_span_v2 --seed 2026 --render --export-fbx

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


ASSET_ID = "reliquary_span_v1"
DISPLAY_NAME = "Floor 3 — Reliquary Span Modular Gothic Kit v2 (Look-Dev & Lighting Pass)"

ROOM_BOUNDS = {
    "width": 72.0,
    "length": 72.0,
    "bridgeWidth": 24.0,             # Exceeds >= 16-stud minimum for Warden 10-stud slam circle
    "centralDaisSize": 24.0,         # 24 x 24 level central crossing
    "clearHeight": 24.0,
    "vaultPeakHeight": 28.0,
    "visualRailHeight": 1.4,         # Strictly <= 1.5 studs per PR #94
    "collisionEdgeWallHeight": 24.0, # Full wall height so normal 7-stud jumps cannot clear bridge rails (Claude 8148189659)
    "maxLowCoverHeight": 2.5,
    "southGateClearWidth": 10.0,
    "southGateClearHeight": 12.0,
    "fallHazards": False,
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

# Matte palette preserving tellGold (#F5C542) contrast across every light state.
# Every emissive color maintains >= 120 Euclidean RGB distance from #F5C542.
PALETTE = {
    "floor_slate": "#48454C",
    "underside_basalt": "#211A2D",
    "shaft_dark": "#141622",
    "niche_post_rock": "#5C4A6E",
    "rail_bronze": "#9E7B42",       # Tarnished aged bronze-gold (subdued vs bright tellGold)
    "iron_dark": "#25242E",         # Forged iron portcullis, stanchions, chains, collars
    "banner_slate": "#2C2942",      # Muted cold-indigo torn shrine bannerettes
    "cold_mist_glow": "#4B7AA8",    # Cool chasm underglow strip (RGB dist 211.9 from #F5C542)
    "ember_glow": "#C85620",        # Brazier ember core (RGB dist 124.5 from #F5C542)
    "reliquary_crack": "#B8491C",   # Dimmed north shrine slit (RGB dist 140.4 from #F5C542)
    "tell_gold_ref": "#F5C542",     # Reference only — never used on environment geometry!
}

EMISSIVE_PALETTE_KEYS = ("cold_mist_glow", "ember_glow", "reliquary_crack")

# 10 deterministic packed PBR textures (5 albedo + 5 roughness <= 12 texture cap).
TEXTURE_SPECS: tuple[tuple[str, str, str], ...] = (
    ("bridge_paver_slate_albedo", "bridge_pavers", "albedo"),
    ("bridge_paver_slate_roughness", "bridge_pavers", "roughness"),
    ("chasm_basalt_masonry_albedo", "chasm_basalt", "albedo"),
    ("chasm_basalt_masonry_roughness", "chasm_basalt", "roughness"),
    ("ossuary_violet_stone_albedo", "ossuary_stone", "albedo"),
    ("ossuary_violet_stone_roughness", "ossuary_stone", "roughness"),
    ("forged_iron_reliquary_albedo", "forged_iron", "albedo"),
    ("forged_iron_reliquary_roughness", "forged_iron", "roughness"),
    ("tarnished_bronze_trim_albedo", "tarnished_bronze", "albedo"),
    ("tarnished_bronze_trim_roughness", "tarnished_bronze", "roughness"),
)

# Provisional encounter markers under raw glTF Roblox = (X, Z, -Y):
# Entry (0, 0, +30), VaultWarden center (0, 0, 0), AshCantors at West/East bridge ends (+/-22, 0, 0).
PROVISIONAL_MARKERS = {
    "playerSouthEntranceBlender": [0.0, -30.0, 0.0],
    "northExitBlender": [0.0, 32.0, 0.0],
    "vaultWardenCenterSpawnBlender": [0.0, 0.0, 0.0],
    "ashCantorBridgeSpawnsBlender": [[-22.0, 0.0, 0.0], [22.0, 0.0, 0.0]],
}

# UNTOUCHED authoritative server-owned CollisionProxies (exact 22 shapes verified in Studio 0/51 escapes).
COLLISION_PROXIES: tuple[tuple[str, tuple[float, float, float], tuple[float, float, float]], ...] = (
    ("Proxy_Floor_NS", (0.0, 0.0, -1.0), (24.0, 72.0, 2.0)),
    ("Proxy_Floor_EW", (0.0, 0.0, -1.0), (72.0, 24.0, 2.0)),
    ("Proxy_BridgeEdge_NorthWest", (-12.5, 24.0, 12.0), (1.0, 24.0, 24.0)),
    ("Proxy_BridgeEdge_NorthEast", (12.5, 24.0, 12.0), (1.0, 24.0, 24.0)),
    ("Proxy_BridgeEdge_SouthWest", (-12.5, -24.0, 12.0), (1.0, 24.0, 24.0)),
    ("Proxy_BridgeEdge_SouthEast", (12.5, -24.0, 12.0), (1.0, 24.0, 24.0)),
    ("Proxy_BridgeEdge_WestNorth", (-24.0, 12.5, 12.0), (24.0, 1.0, 24.0)),
    ("Proxy_BridgeEdge_WestSouth", (-24.0, -12.5, 12.0), (24.0, 1.0, 24.0)),
    ("Proxy_BridgeEdge_EastNorth", (24.0, 12.5, 12.0), (24.0, 1.0, 24.0)),
    ("Proxy_BridgeEdge_EastSouth", (24.0, -12.5, 12.0), (24.0, 1.0, 24.0)),
    ("Proxy_ReliquaryPost_NW", (-10.2, 10.2, 1.1), (2.2, 2.2, 2.2)),
    ("Proxy_ReliquaryPost_NE", (10.2, 10.2, 1.1), (2.2, 2.2, 2.2)),
    ("Proxy_ReliquaryPost_SW", (-10.2, -10.2, 1.1), (2.2, 2.2, 2.2)),
    ("Proxy_ReliquaryPost_SE", (10.2, -10.2, 1.1), (2.2, 2.2, 2.2)),
    ("Proxy_ReliquaryBier_WestNorth", (-33.0, 7.5, 1.1), (2.0, 4.6, 2.2)),
    ("Proxy_ReliquaryBier_WestSouth", (-33.0, -7.5, 1.1), (2.0, 4.6, 2.2)),
    ("Proxy_ReliquaryBier_EastNorth", (33.0, 7.5, 1.1), (2.0, 4.6, 2.2)),
    ("Proxy_ReliquaryBier_EastSouth", (33.0, -7.5, 1.1), (2.0, 4.6, 2.2)),
    ("Proxy_NorthWall", (0.0, 34.8, 12.0), (72.0, 2.0, 24.0)),
    ("Proxy_SouthWall", (0.0, -34.6, 12.0), (72.0, 2.0, 24.0)),
    ("Proxy_WestWall", (-34.8, 0.0, 12.0), (2.0, 72.0, 24.0)),
    ("Proxy_EastWall", (34.8, 0.0, 12.0), (2.0, 72.0, 24.0)),
)

# Brighter Floor 1 lighting matching Joshua's Floor 2 pick (#8160338008) — saved inside .blend!
WORLD_BG_COLOR = "#141928"
WORLD_BG_STRENGTH = 1.9

PROPOSED_LIGHTING_PRESET = {
    "presetName": "ReliquarySpan",
    "ownerToApply": "ART-02 (src/server/Art/LightingPresets.luau)",
    "desktopTechnology": "Future",
    "mobileSafeTechnology": "ShadowMap",
    "GlobalShadowsDesktop": True,
    "GlobalShadowsMobile": False,
    "Ambient": [28, 34, 52],
    "OutdoorAmbient": [18, 26, 44],
    "Brightness": 1.0,
    "ClockTime": 0.2,
    "GeographicLatitude": 0,
    "EnvironmentDiffuseScale": 0.22,
    "EnvironmentSpecularScale": 0.14,
    "Atmosphere": {
        "Density": 0.26,
        "DensityMobileReduced": 0.16,
        "Offset": 0.08,
        "Color": [34, 46, 68],
        "Decay": [26, 28, 48],
        "Glare": 0.0,
        "Haze": 1.2,
    },
    "BloomEffect": {
        "Intensity": 0.20,
        "IntensityMobileReduced": 0.08,
        "Size": 15,
        "Threshold": 1.28,
    },
    "ColorCorrectionEffect": {
        "Contrast": 0.13,
        "Saturation": -0.06,
        "TintColor": [238, 242, 252],
    },
    "focalPoint": "North reliquary portcullis shrine framed by warm ossuary braziers (#C86228) over cool chasm blue-slate underglow (#5A8EC4).",
    "excludedEffects": ["neon", "signs", "rain", "mirror_floors", "strong_sun_rays"],
}

PROPOSED_LIGHTS: tuple[dict[str, Any], ...] = (
    {
        "name": "NorthShrineKey",
        "kind": "SpotLight",
        "shadows": True,
        "mobileShadows": False,
        "positionBlender": [0.0, 10.0, 18.0],
        "targetBlender": [0.0, 34.0, 7.0],
        "colorHex": "#DFA064",
        "robloxBrightness": 3.2,
        "robloxRange": 44.0,
        "angleDeg": 68.0,
        "blenderEnergy": 32000.0,
        "role": "Hero shadowed focal key illuminating the north reliquary shrine portal and bridge approach.",
    },
    {
        "name": "ChasmUnderglow_North",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, 20.0, -3.5],
        "colorHex": "#5A8EC4",
        "robloxBrightness": 1.35,
        "robloxRange": 44.0,
        "blenderEnergy": 11000.0,
        "role": "Cool blue-slate chasm glow rising beneath the north bridge edges.",
    },
    {
        "name": "ChasmUnderglow_South",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, -18.0, -3.5],
        "colorHex": "#5A8EC4",
        "robloxBrightness": 1.25,
        "robloxRange": 42.0,
        "blenderEnergy": 9500.0,
        "role": "Cool blue-slate chasm glow rising beneath the south entrance bridge.",
    },
    {
        "name": "CentralDaisFill",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, 0.0, 17.5],
        "colorHex": "#8E98BC",
        "robloxBrightness": 1.35,
        "robloxRange": 56.0,
        "blenderEnergy": 13500.0,
        "role": "Clean neutral-cool overhead readability fill keeping VaultWarden & bridge tells crisp.",
    },
    {
        "name": "NorthShrineBraziers",
        "kind": "PointLight",
        "shadows": False,
        "positionBlender": [0.0, 30.5, 6.5],
        "colorHex": "#C86228",
        "robloxBrightness": 2.0,
        "robloxRange": 28.0,
        "blenderEnergy": 9000.0,
        "role": "Warm amber brazier bounce framing the north ossuary portcullis.",
    },
)

# 8 lightweight ambient emitters (<= 12 Floor 1 limit; halved on mobile).
PROPOSED_EMITTERS: tuple[dict[str, Any], ...] = (
    {"name": "ChasmMist_NW", "kind": "cold_mist", "positionBlender": [-20.0, 20.0, -4.5], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#4B7AA8"},
    {"name": "ChasmMist_NE", "kind": "cold_mist", "positionBlender": [20.0, 20.0, -4.5], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#4B7AA8"},
    {"name": "ChasmMist_SW", "kind": "cold_mist", "positionBlender": [-20.0, -20.0, -4.5], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#4B7AA8"},
    {"name": "ChasmMist_SE", "kind": "cold_mist", "positionBlender": [20.0, -20.0, -4.5], "rateDesktop": 2.0, "rateMobile": 1.0, "colorHex": "#4B7AA8"},
    {"name": "BrazierEmber_NW1", "kind": "rising_embers", "positionBlender": [-13.2, 16.0, 4.0], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "BrazierEmber_NE1", "kind": "rising_embers", "positionBlender": [13.2, 16.0, 4.0], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "BrazierEmber_NW2", "kind": "rising_embers", "positionBlender": [-13.2, 30.0, 4.0], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
    {"name": "BrazierEmber_NE2", "kind": "rising_embers", "positionBlender": [13.2, 30.0, 4.0], "rateDesktop": 3.0, "rateMobile": 1.0, "colorHex": "#C85620"},
)


@dataclass(frozen=True)
class ModuleDef:
    module_id: str
    category: str  # "Room" | "Cover" | "RoofVisual" | "LoreProp" | "LightingProp"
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
        module_id="span_central_dais",
        category="Room",
        size_studs=(24.0, 24.0, 6.0),
        collidable_proxy=True,
        planned_tris=180,
        material_slots=4,
        note="24x24 matte dressed-paver crossing, tarnished bronze octagonal border inlay, pier down to Z=-6.0, cold #4B7AA8 under-lip glow strips.",
    ),
    ModuleDef(
        module_id="span_bridge_segment",
        category="Room",
        size_studs=(24.0, 24.0, 6.0),
        collidable_proxy=True,
        planned_tris=120,
        material_slots=4,
        note="24-stud-wide gothic viaduct deck, basalt underside girders down to Z=-6.0, bronze edge trims, & cold #4B7AA8 under-lip glow strips.",
    ),
    ModuleDef(
        module_id="span_visual_shaft_plane",
        category="Room",
        size_studs=(72.0, 72.0, 0.5),
        collidable_proxy=False,
        planned_tris=60,
        material_slots=2,
        note="Dark chasm floor at Z=-6.0 with 4 subtle recessed cold-mist grates centered under corner voids (zero fall hazards).",
    ),
    ModuleDef(
        module_id="span_bridge_rail",
        category="Room",
        size_studs=(0.5, 24.0, 1.4),
        collidable_proxy=True,
        planned_tris=156,
        material_slots=3,
        note="1.4-stud (<= 1.5 cap) beveled basalt curb, tarnished-bronze top/mid rails, balusters & low iron finials (paired w/ 24-stud proxies).",
    ),
    ModuleDef(
        module_id="span_reliquary_post",
        category="Cover",
        size_studs=(2.2, 2.2, 2.2),
        collidable_proxy=True,
        planned_tris=60,
        material_slots=4,
        note="Low 2.2-stud (<= 2.5 max) ossuary corner post w/ carved plinth, iron strap bands & tarnished-bronze crown cap.",
    ),
    ModuleDef(
        module_id="span_end_arch_wall",
        category="Room",
        size_studs=(24.0, 2.4, 24.0),
        collidable_proxy=True,
        planned_tris=192,
        material_slots=4,
        note="West/East bridge-end arch wall w/ layered pointed archivolts, keystone, recessed iron-grated alcove & iron collars.",
    ),
    ModuleDef(
        module_id="span_outer_corner_wall",
        category="Room",
        size_studs=(24.0, 2.0, 30.0),
        collidable_proxy=True,
        planned_tris=60,
        material_slots=2,
        note="Deep chasm masonry shaft enclosure (Z=-6..24) w/ vertical buttress ribs & weathered stone cornice.",
    ),
    ModuleDef(
        module_id="span_south_gate",
        category="Room",
        size_studs=(24.0, 2.52, 24.0),
        collidable_proxy=True,
        planned_tris=144,
        material_slots=3,
        note="Full 24-stud closed south wall (10x12 clear opening) w/ forged-iron jamb bands, proud lintel, keystone & cornice.",
    ),
    ModuleDef(
        module_id="span_reliquary_niche_bier",
        category="LoreProp",
        size_studs=(4.6, 2.0, 2.2),
        collidable_proxy=False,
        planned_tris=72,
        material_slots=4,
        note="Grounded empty stone reliquary casket w/ iron bands, bronze plaque & back niche arch (set dressing only, NOT a chest).",
    ),
    ModuleDef(
        module_id="span_cross_vault_rib",
        category="RoofVisual",
        size_studs=(24.0, 24.0, 4.0),
        collidable_proxy=False,
        planned_tris=60,
        material_slots=2,
        note="Double-tier molded cross-vault rib (Z=24..28) w/ overlapping central boss keystone, isolated in RoofVisual.",
    ),
    ModuleDef(
        module_id="span_north_shrine_focal",
        category="Room",
        size_studs=(24.0, 2.6, 24.0),
        collidable_proxy=True,
        planned_tris=588,
        material_slots=6,
        note="NEW bespoke Floor 3 focal portal: stepped buttress towers, iron portcullis grille, dimmed #B8491C ember cracks, cold #4B7AA8 vent & anchored banners.",
    ),
    ModuleDef(
        module_id="span_hanging_ossuary_brazier",
        category="LightingProp",
        size_studs=(1.8, 0.8, 5.6),
        collidable_proxy=False,
        planned_tris=168,
        material_slots=2,
        note="NEW bespoke Floor 3 curb stanchion reaching outward over the chasm w/ overlapping iron chains & ribbed #C85620 censer cage.",
    ),
)


def build_room_placements() -> list[Placement]:
    """Build deterministic placements for the 72 x 72 Reliquary Span cross arena."""
    placements: list[Placement] = [
        Placement("VisualReliquaryShaft", "span_visual_shaft_plane", (0.0, 0.0, -6.0), 0.0, "VisualRoom"),
        Placement("CentralDais", "span_central_dais", (0.0, 0.0, 0.0), 0.0, "VisualRoom"),
        Placement("NorthBridge", "span_bridge_segment", (0.0, 24.0, 0.0), 0.0, "VisualRoom"),
        Placement("SouthBridge", "span_bridge_segment", (0.0, -24.0, 0.0), 180.0, "VisualRoom"),
        Placement("EastBridge", "span_bridge_segment", (24.0, 0.0, 0.0), 90.0, "VisualRoom"),
        Placement("WestBridge", "span_bridge_segment", (-24.0, 0.0, 0.0), 270.0, "VisualRoom"),
        Placement("SouthGate", "span_south_gate", (0.0, -34.8, 0.0), 0.0, "VisualRoom"),
        # Bespoke focal north reliquary shrine portal replaces generic NorthEndArch.
        Placement("NorthShrineFocal", "span_north_shrine_focal", (0.0, 34.8, 0.0), 0.0, "VisualRoom"),
        Placement("WestEndArch", "span_end_arch_wall", (-34.8, 0.0, 0.0), 90.0, "VisualRoom"),
        Placement("EastEndArch", "span_end_arch_wall", (34.8, 0.0, 0.0), 270.0, "VisualRoom"),
    ]

    for rname, loc, rot in (
        ("Rail_NorthWest", (-11.75, 24.0, 0.0), 0.0),
        ("Rail_NorthEast", (11.75, 24.0, 0.0), 0.0),
        ("Rail_SouthWest", (-11.75, -24.0, 0.0), 0.0),
        ("Rail_SouthEast", (11.75, -24.0, 0.0), 0.0),
        ("Rail_WestNorth", (-24.0, 11.75, 0.0), 90.0),
        ("Rail_WestSouth", (-24.0, -11.75, 0.0), 90.0),
        ("Rail_EastNorth", (24.0, 11.75, 0.0), 90.0),
        ("Rail_EastSouth", (24.0, -11.75, 0.0), 90.0),
    ):
        placements.append(Placement(rname, "span_bridge_rail", loc, rot, "VisualRoom"))

    # 8 grounded curb stanchion braziers cantilevered OUTWARD over the dark chasm (local +X arm).
    for bname, loc, rot in (
        ("Brazier_NW_1", (-11.8, 16.0, 0.0), 180.0),
        ("Brazier_NE_1", (11.8, 16.0, 0.0), 0.0),
        ("Brazier_NW_2", (-11.8, 30.0, 0.0), 180.0),
        ("Brazier_NE_2", (11.8, 30.0, 0.0), 0.0),
        ("Brazier_SW_1", (-11.8, -22.0, 0.0), 180.0),
        ("Brazier_SE_1", (11.8, -22.0, 0.0), 0.0),
        ("Brazier_WN_1", (-24.0, 11.8, 0.0), 90.0),
        ("Brazier_EN_1", (24.0, 11.8, 0.0), 90.0),
    ):
        placements.append(Placement(bname, "span_hanging_ossuary_brazier", loc, rot, "VisualRoom"))

    for pname, x, y in (
        ("ReliquaryPost_NW", -10.2, 10.2),
        ("ReliquaryPost_NE", 10.2, 10.2),
        ("ReliquaryPost_SW", -10.2, -10.2),
        ("ReliquaryPost_SE", 10.2, -10.2),
    ):
        placements.append(Placement(pname, "span_reliquary_post", (x, y, 0.0), 0.0, "VisualRoom"))

    for wname, loc, rot in (
        ("OuterWall_NW_N", (-24.0, 35.0, 0.0), 0.0),
        ("OuterWall_NE_N", (24.0, 35.0, 0.0), 0.0),
        ("OuterWall_SW_S", (-24.0, -35.0, 0.0), 0.0),
        ("OuterWall_SE_S", (24.0, -35.0, 0.0), 0.0),
        ("OuterWall_NW_W", (-35.0, 24.0, 0.0), 90.0),
        ("OuterWall_SW_W", (-35.0, -24.0, 0.0), 90.0),
        ("OuterWall_NE_E", (35.0, 24.0, 0.0), 90.0),
        ("OuterWall_SE_E", (35.0, -24.0, 0.0), 90.0),
    ):
        placements.append(Placement(wname, "span_outer_corner_wall", loc, rot, "VisualRoom"))

    for bname, loc, rot in (
        ("ReliquaryBier_WestNorth", (-33.0, 7.5, 0.0), 90.0),
        ("ReliquaryBier_WestSouth", (-33.0, -7.5, 0.0), 90.0),
        ("ReliquaryBier_EastNorth", (33.0, 7.5, 0.0), 270.0),
        ("ReliquaryBier_EastSouth", (33.0, -7.5, 0.0), 270.0),
    ):
        placements.append(Placement(bname, "span_reliquary_niche_bier", loc, rot, "LoreProps"))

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
        "units": "1 Blender unit = 1 Roblox stud (Z up; Roblox = (X, Z, -Y), North = +Y -> -Z)",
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
        "blenderWorldBackground": {"colorHex": WORLD_BG_COLOR, "strength": WORLD_BG_STRENGTH},
        "proposedLightingPreset": PROPOSED_LIGHTING_PRESET,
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


def _sample_bridge_pavers(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Elongated 6x3 running-bond dressed bridge pavers (#48454C mean, matte 0.78-0.98)."""
    rows_n, cols_n = 6, 3
    gy = v * rows_n
    ri = int(math.floor(gy)) % rows_n
    stagger = 0.5 if (ri % 2 == 1) else 0.0
    gx = u * cols_n + stagger
    ci = int(math.floor(gx)) % cols_n
    fx = gx - math.floor(gx)
    fy = gy - math.floor(gy)
    edge_dist = min(fx, 1.0 - fx, fy, 1.0 - fy)
    n_macro = _fbm(u, v, 4, 3, seed + 301)
    n_micro = _fbm(u, v, 16, 2, seed + 317)
    slab_var = (_hash2(ci, ri, seed + 309) - 0.5) * 32.0
    mortar = edge_dist < 0.068 + 0.018 * (n_micro - 0.5)
    has_crack = _hash2(ci, ri, seed + 331) > 0.58
    crack = has_crack and (abs((fx * 0.7 - fy) + 0.14 * (n_micro - 0.5)) < 0.022)
    edge_dirt = max(0.0, 1.0 - edge_dist / 0.18)
    soot = edge_dirt * (0.48 + 0.52 * n_macro)
    bevel = 15.0 if (fx < 0.12 or fy < 0.14) else 0.0
    base_r = 97.0 + slab_var + bevel + (n_macro - 0.5) * 24.0 + (n_micro - 0.5) * 14.0 - soot * 24.0
    base_g = 94.0 + slab_var + bevel + (n_macro - 0.5) * 23.0 + (n_micro - 0.5) * 14.0 - soot * 24.0
    base_b = 102.0 + slab_var + bevel + (n_macro - 0.5) * 25.0 + (n_micro - 0.5) * 14.0 - soot * 22.0
    if mortar:
        return (_clamp_u8(18 + n_micro * 6), _clamp_u8(18 + n_micro * 6), _clamp_u8(24 + n_micro * 8)), 250
    if crack:
        return (_clamp_u8(25 + n_micro * 8), _clamp_u8(24 + n_micro * 8), _clamp_u8(31 + n_micro * 8)), 248
    rough = 204.0 + soot * 36.0 + (n_micro - 0.5) * 18.0
    return (_clamp_u8(base_r), _clamp_u8(base_g), _clamp_u8(base_b)), _clamp_u8(max(198.0, min(248.0, rough)))


def _sample_chasm_basalt(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Dark indigo-basalt viaduct masonry with damp lower mist staining."""
    rows_n, cols_n = 7, 4
    gy = v * rows_n
    ri = int(math.floor(gy)) % rows_n
    gx = u * cols_n + (0.5 if (ri % 2 == 1) else 0.0)
    ci = int(math.floor(gx)) % cols_n
    fx = gx - math.floor(gx)
    fy = gy - math.floor(gy)
    edge_dist = min(fx, 1.0 - fx, fy, 1.0 - fy)
    n_macro = _fbm(u, v, 4, 3, seed + 341)
    n_streak = _fbm(u, v * 0.25, 8, 2, seed + 361)
    n_micro = _fbm(u, v, 24, 2, seed + 383)
    var = (_hash2(ci, ri, seed + 355) - 0.5) * 14.0
    if edge_dist < 0.058:
        return (_clamp_u8(14 + n_micro * 6), _clamp_u8(14 + n_micro * 6), _clamp_u8(22 + n_micro * 8)), 246
    damp = max(0.0, n_streak - 0.45) * 1.5
    r = 38.0 + var + (n_macro - 0.5) * 14.0 - damp * 12.0 + (n_micro - 0.5) * 8.0
    g = 34.0 + var + (n_macro - 0.5) * 13.0 - damp * 10.0 + (n_micro - 0.5) * 8.0
    b = 52.0 + var + (n_macro - 0.5) * 16.0 - damp * 6.0 + (n_micro - 0.5) * 9.0
    rough = 212.0 + damp * 26.0 + (n_micro - 0.5) * 18.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(rough)


def _sample_ossuary_stone(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Weathered carved violet-grey reliquary limestone with vertical fluting & soot crevices."""
    flute = math.sin(u * math.pi * 12.0) * 0.5 + 0.5
    n_macro = _fbm(u, v, 4, 3, seed + 401)
    n_micro = _fbm(u, v, 20, 2, seed + 421)
    joint = 1.0 if abs(((v * 3.0) % 1.0) - 0.5) > 0.455 else 0.0
    soot = max(0.0, 0.54 - n_macro) * 1.5
    r = 96.0 + (flute - 0.5) * 18.0 + (n_macro - 0.5) * 24.0 + (n_micro - 0.5) * 12.0 - soot * 22.0 - joint * 28.0
    g = 80.0 + (flute - 0.5) * 15.0 + (n_macro - 0.5) * 20.0 + (n_micro - 0.5) * 12.0 - soot * 20.0 - joint * 24.0
    b = 114.0 + (flute - 0.5) * 20.0 + (n_macro - 0.5) * 26.0 + (n_micro - 0.5) * 14.0 - soot * 22.0 - joint * 28.0
    rough = 198.0 + (1.0 - flute) * 20.0 + soot * 28.0 + joint * 36.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(rough)


def _sample_forged_iron(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Hammered dark reliquary iron with faint oxidation patina."""
    n_hammer = _fbm(u, v, 8, 3, seed + 441)
    n_micro = _fbm(u, v, 24, 2, seed + 463)
    rust = max(0.0, n_hammer - 0.70) * 2.2
    r = 39.0 + (n_hammer - 0.5) * 16.0 + (n_micro - 0.5) * 10.0 + rust * 30.0
    g = 38.0 + (n_hammer - 0.5) * 15.0 + (n_micro - 0.5) * 9.0 + rust * 12.0
    b = 49.0 + (n_hammer - 0.5) * 17.0 + (n_micro - 0.5) * 10.0 - rust * 4.0
    rough = 108.0 + rust * 78.0 + (n_micro - 0.5) * 24.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(rough)


def _sample_tarnished_bronze(u: float, v: float, seed: int) -> tuple[tuple[int, int, int], int]:
    """Aged dull bronze-gold rails/trims with dark patina soot (subdued vs tellGold)."""
    n_patina = _fbm(u, v, 6, 3, seed + 501)
    n_micro = _fbm(u, v, 24, 2, seed + 521)
    grime = max(0.0, 0.48 - n_patina) * 1.9
    r = 158.0 + (n_patina - 0.5) * 26.0 + (n_micro - 0.5) * 12.0 - grime * 58.0
    g = 123.0 + (n_patina - 0.5) * 22.0 + (n_micro - 0.5) * 10.0 - grime * 48.0
    b = 66.0 + (n_patina - 0.5) * 18.0 + (n_micro - 0.5) * 10.0 - grime * 26.0
    rough = 118.0 + grime * 70.0 + (n_micro - 0.5) * 24.0
    return (_clamp_u8(r), _clamp_u8(g), _clamp_u8(b)), _clamp_u8(rough)


_SAMPLERS: dict[str, Callable[[float, float, int], tuple[tuple[int, int, int], int]]] = {
    "bridge_pavers": _sample_bridge_pavers,
    "chasm_basalt": _sample_chasm_basalt,
    "ossuary_stone": _sample_ossuary_stone,
    "forged_iron": _sample_forged_iron,
    "tarnished_bronze": _sample_tarnished_bronze,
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
    metallic: float = 0.0,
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


def _finalize_mesh(name: str, bm: Any, mats: Sequence[Any]) -> Any:
    mesh = bpy.data.meshes.new(name + "_Mesh")
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = False
    for mat in mats:
        mesh.materials.append(mat)
    return mesh


def _build_modular_meshes(mats: dict[str, Any]) -> dict[str, Any]:
    """Construct all 12 reusable Floor 3 gothic meshes with grounded contacts & staggered seams."""
    meshes: dict[str, Any] = {}

    # 1. Central 24x24 crossing dais, stepped pier to Z=-6.0, tarnished bronze medallion & cold under-lip glow.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -0.75), (24.0, 24.0, 1.5), mat_idx=0)
    _add_box(bm, (0.0, 0.0, -2.25), (20.4, 20.4, 1.5), mat_idx=1)
    _add_box(bm, (0.0, 0.0, -4.50), (16.8, 16.8, 3.0), mat_idx=1)  # Reaches cleanly to Z=-6.0
    for dx in (-11.55, 11.55):
        _add_box(bm, (dx, 0.0, 0.015), (0.28, 22.8, 0.03), mat_idx=2)
        _add_box(bm, (dx * 0.99, 0.0, -1.54), (0.22, 18.0, 0.14), mat_idx=3)
    for dy in (-11.55, 11.55):
        _add_box(bm, (0.0, dy, 0.015), (22.8, 0.28, 0.03), mat_idx=2)
        _add_box(bm, (0.0, dy * 0.99, -1.54), (18.0, 0.22, 0.14), mat_idx=3)
    # Recessed bronze crossing medallion ring (visual center orientation for VaultWarden).
    for cx, cy, sx, sy in ((0.0, 6.2, 12.6, 0.22), (0.0, -6.2, 12.6, 0.22), (6.2, 0.0, 0.22, 12.2), (-6.2, 0.0, 0.22, 12.2)):
        _add_box(bm, (cx, cy, 0.014), (sx, sy, 0.028), mat_idx=2)
    meshes["span_central_dais"] = _finalize_mesh("span_central_dais", bm, [mats["floor"], mats["basalt"], mats["bronze"], mats["cold_glow"]])

    # 2. Broad 24x24 gothic viaduct deck, basalt underside girders down to Z=-6.0 & cold under-lip strips.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -0.75), (24.0, 24.0, 1.5), mat_idx=0)
    for dx in (-10.2, 0.0, 10.2):
        _add_box(bm, (dx, 0.0, -3.75), (2.2, 24.0, 4.5), mat_idx=1)  # Extends down to Z=-6.0
    for dy in (-8.0, 8.0):
        _add_box(bm, (0.0, dy, -4.6), (22.0, 2.0, 2.8), mat_idx=1)
    for dx in (-10.6, 10.6):
        _add_box(bm, (dx, 0.0, 0.014), (0.24, 22.8, 0.028), mat_idx=2)
    for dx in (-11.72, 11.72):
        _add_box(bm, (dx, 0.0, -1.54), (0.20, 21.0, 0.14), mat_idx=3)
    meshes["span_bridge_segment"] = _finalize_mesh("span_bridge_segment", bm, [mats["floor"], mats["basalt"], mats["bronze"], mats["cold_glow"]])

    # 3. Dark shaft floor at Z=-6.0 w/ 4 subtle cold-mist grates centered under corner voids.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, -0.25), (72.0, 72.0, 0.5), mat_idx=0)
    for gx, gy in ((-24.0, 24.0), (24.0, 24.0), (-24.0, -24.0), (24.0, -24.0)):
        _add_box(bm, (gx, gy, 0.05), (9.5, 9.5, 0.10), mat_idx=1)
    meshes["span_visual_shaft_plane"] = _finalize_mesh("span_visual_shaft_plane", bm, [mats["shaft"], mats["cold_glow"]])

    # 4. Sleek tarnished-bronze bridge rail (strictly <= 1.40 studs tall!).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.16), (0.50, 24.0, 0.32), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 1.32), (0.22, 24.0, 0.16), mat_idx=0)   # Top at Z=1.40
    _add_box(bm, (0.0, 0.0, 0.78), (0.14, 24.0, 0.12), mat_idx=0)
    for y in (-10.5, -5.25, 0.0, 5.25, 10.5):
        _add_box(bm, (0.0, y, 0.66), (0.28, 0.28, 1.32), mat_idx=2)
        _add_box(bm, (0.0, y, 1.35), (0.34, 0.34, 0.10), mat_idx=2)  # Low iron cap finial (top 1.40)
    meshes["span_bridge_rail"] = _finalize_mesh("span_bridge_rail", bm, [mats["bronze"], mats["basalt"], mats["iron"]])

    # 5. Low dais corner reliquary post (2.2x2.2x2.2 <= 2.5 max).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.25), (2.2, 2.2, 0.50), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 1.25), (1.6, 1.6, 1.50), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 0.90), (1.72, 1.72, 0.16), mat_idx=3)
    _add_box(bm, (0.0, 0.0, 1.60), (1.72, 1.72, 0.16), mat_idx=3)
    _add_box(bm, (0.0, 0.0, 2.10), (2.0, 2.0, 0.20), mat_idx=2)
    meshes["span_reliquary_post"] = _finalize_mesh("span_reliquary_post", bm, [mats["niche"], mats["basalt"], mats["bronze"], mats["iron"]])

    # 6. West/East bridge-end arch wall w/ layered pointed archivolts, keystone & recessed iron alcove.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.5, 12.0), (24.0, 1.4, 24.0), mat_idx=0)
    for dx in (-10.5, 10.5):
        _add_box(bm, (dx, -0.4, 11.0), (2.2, 1.22, 22.0), mat_idx=1)
        _add_box(bm, (dx, -1.04, 6.2), (2.34, 0.14, 0.34), mat_idx=2)
        _add_box(bm, (dx, -1.04, 14.4), (2.34, 0.14, 0.34), mat_idx=2)
    for gx in (-2.4, -0.8, 0.8, 2.4):
        _add_box(bm, (gx, -0.22, 8.6), (0.18, 0.18, 12.0), mat_idx=2)
    _add_box(bm, (0.0, -0.22, 14.6), (6.4, 0.22, 0.32), mat_idx=2)
    _add_box(bm, (-4.5, -0.42, 20.6), (9.8, 1.24, 1.4), (0.0, -0.36, 0.0), mat_idx=1)
    _add_box(bm, (4.5, -0.42, 20.6), (9.8, 1.24, 1.4), (0.0, 0.36, 0.0), mat_idx=1)
    _add_box(bm, (0.0, -0.52, 22.1), (1.5, 1.38, 1.6), mat_idx=1)
    _add_box(bm, (0.0, -0.4, 23.22), (24.0, 1.44, 1.56), mat_idx=3)
    meshes["span_end_arch_wall"] = _finalize_mesh("span_end_arch_wall", bm, [mats["basalt"], mats["niche"], mats["iron"], mats["bronze"]])

    # 7. Deep outer corner chasm shaft enclosure (Z=-6..24) w/ vertical buttress ribs & cornice.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 9.0), (24.0, 2.0, 30.0), mat_idx=0)
    for rx in (-8.0, 0.0, 8.0):
        _add_box(bm, (rx, -1.08, 9.0), (1.4, 0.36, 29.0), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 23.4), (24.0, 2.24, 1.2), mat_idx=1)
    meshes["span_outer_corner_wall"] = _finalize_mesh("span_outer_corner_wall", bm, [mats["basalt"], mats["niche"]])

    # 8. Full 24-stud closed south gate (10x12 clear opening, staggered depths, iron jamb straps).
    bm = bmesh.new()
    _add_box(bm, (-9.5, -0.2, 12.0), (5.0, 1.60, 24.0), mat_idx=0)
    _add_box(bm, (9.5, -0.2, 12.0), (5.0, 1.60, 24.0), mat_idx=0)
    _add_box(bm, (0.0, -0.2, 20.0), (14.2, 1.52, 8.0), mat_idx=0)
    _add_box(bm, (-6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)
    _add_box(bm, (6.0, 0.0, 7.96), (2.0, 2.40, 15.92), mat_idx=0)
    for jx in (-6.0, 6.0):
        _add_box(bm, (jx, 1.24, 4.0), (2.14, 0.14, 0.34), mat_idx=2)
        _add_box(bm, (jx, 1.24, 9.6), (2.14, 0.14, 0.34), mat_idx=2)
    _add_box(bm, (0.0, 0.0, 14.0), (14.16, 2.52, 4.0), mat_idx=1)
    _add_box(bm, (0.0, 1.32, 14.0), (1.35, 0.24, 4.24), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 23.2), (24.16, 2.0, 1.6), mat_idx=1)
    meshes["span_south_gate"] = _finalize_mesh("span_south_gate", bm, [mats["basalt"], mats["niche"], mats["iron"]])

    # 9. Grounded empty stone reliquary casket & back niche arch (strictly inside 4.6x2.0x2.2).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.35), (4.6, 2.0, 0.70), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 1.05), (4.2, 1.7, 0.70), mat_idx=1)
    for bx in (-1.5, 1.5):
        _add_box(bm, (bx, 0.0, 1.05), (0.20, 1.78, 0.74), mat_idx=2)
    _add_box(bm, (0.0, -0.88, 1.05), (0.95, 0.08, 0.42), mat_idx=3)
    _add_box(bm, (0.0, 0.65, 1.65), (4.6, 0.5, 1.10), mat_idx=0)
    meshes["span_reliquary_niche_bier"] = _finalize_mesh("span_reliquary_niche_bier", bm, [mats["niche"], mats["basalt"], mats["iron"], mats["bronze"]])

    # 10. Double-tier molded gothic cross-vault rib (Z=24..28 in RoofVisual, overlapping keystone).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 1.8), (24.0, 1.6, 1.4), (0.0, 0.0, math.radians(45.0)), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 1.8), (24.0, 1.6, 1.4), (0.0, 0.0, math.radians(-45.0)), mat_idx=0)
    _add_box(bm, (0.0, 0.0, 1.05), (23.6, 0.78, 0.42), (0.0, 0.0, math.radians(45.0)), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 1.05), (23.6, 0.78, 0.42), (0.0, 0.0, math.radians(-45.0)), mat_idx=1)
    _add_box(bm, (0.0, 0.0, 2.35), (2.9, 2.9, 1.7), mat_idx=1)
    meshes["span_cross_vault_rib"] = _finalize_mesh("span_cross_vault_rib", bm, [mats["basalt"], mats["niche"]])

    # 11. NEW bespoke Floor 3 hero focal north reliquary shrine portal:
    #     stepped twin buttress towers, iron portcullis grille, recessed dimmed #B8491C cracks (NO "T"),
    #     low #4B7AA8 cold chasm vent strip, apex finial keystone, & wall-anchored bannerettes.
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.6, 12.0), (24.0, 1.2, 24.0), mat_idx=0)  # Solid basalt backing
    # Stepped twin buttress towers (X = +/-10.2) w/ iron collars & capitals.
    for tx in (-10.2, 10.2):
        _add_box(bm, (tx, -0.35, 11.5), (2.8, 1.5, 23.0), mat_idx=1)
        _add_box(bm, (tx, -0.52, 1.1), (3.1, 1.7, 2.2), mat_idx=1)
        for cz in (6.5, 12.5, 18.5):
            _add_box(bm, (tx, -1.14, cz), (2.96, 0.14, 0.34), mat_idx=2)
    # Recessed shrine jambs & pointed archivolts framing central X in [-5.2, +5.2].
    _add_box(bm, (-5.7, -0.45, 7.6), (1.3, 1.2, 15.2), mat_idx=1)
    _add_box(bm, (5.7, -0.45, 7.6), (1.3, 1.2, 15.2), mat_idx=1)
    _add_box(bm, (-3.0, -0.52, 16.4), (6.4, 1.22, 1.22), (0.0, -0.44, 0.0), mat_idx=1)
    _add_box(bm, (3.0, -0.52, 16.4), (6.4, 1.22, 1.22), (0.0, 0.44, 0.0), mat_idx=1)
    _add_box(bm, (0.0, -0.62, 18.1), (1.6, 1.38, 1.8), mat_idx=1)
    _add_box(bm, (0.0, -0.64, 19.6), (0.55, 0.55, 1.5), mat_idx=3)  # Tarnished bronze apex finial
    # Subtle softened cold chasm vent strip recessed at plinth base (Z=0.22).
    _add_box(bm, (0.0, -0.02, 0.22), (8.4, 0.24, 0.22), mat_idx=4)
    # Dark iron portcullis grille spanning X in [-5.2, +5.2], Z in [0.5, 14.8] (touching jambs/lintel).
    for px in (-4.4, -2.9, -1.45, 0.0, 1.45, 2.9, 4.4):
        _add_box(bm, (px, -0.42, 7.65), (0.20, 0.22, 14.3), mat_idx=2)
    for pz in (2.8, 6.2, 9.6, 13.0, 14.7):
        _add_box(bm, (0.0, -0.42, pz), (10.4, 0.24, 0.26), mat_idx=2)
    # Dark iron inner vault door behind grille w/ 3 thin staggered recessed #B8491C cracks (NO "T").
    _add_box(bm, (0.0, 0.02, 7.6), (10.2, 0.24, 14.2), mat_idx=2)
    _add_box(bm, (-0.18, -0.09, 3.8), (0.14, 0.14, 2.7), mat_idx=5)
    _add_box(bm, (0.06, -0.09, 7.8), (0.11, 0.14, 3.2), mat_idx=5)
    _add_box(bm, (-0.08, -0.09, 11.4), (0.09, 0.14, 2.1), mat_idx=5)
    # Two flanking torn cold-indigo shrine bannerettes anchored straight into basalt wall (iron brackets!).
    for bx in (-7.9, 7.9):
        _add_box(bm, (bx - 0.85, -0.02, 16.0), (0.20, 0.48, 0.24), mat_idx=2)
        _add_box(bm, (bx + 0.85, -0.02, 16.0), (0.20, 0.48, 0.24), mat_idx=2)
        _add_box(bm, (bx, -0.18, 16.0), (2.4, 0.20, 0.20), mat_idx=2)
        _add_box(bm, (bx, -0.14, 12.6), (1.9, 0.09, 6.6), mat_idx=6)
        _add_box(bm, (bx - 0.50, -0.14, 8.65), (0.72, 0.09, 1.8), mat_idx=6)
        _add_box(bm, (bx + 0.52, -0.14, 9.05), (0.64, 0.09, 1.1), mat_idx=6)
        _add_box(bm, (bx, -0.20, 13.7), (0.20, 0.06, 3.6), mat_idx=3)
    _add_box(bm, (0.0, -0.4, 23.22), (24.0, 1.5, 1.56), mat_idx=3)
    meshes["span_north_shrine_focal"] = _finalize_mesh(
        "span_north_shrine_focal",
        bm,
        [mats["basalt"], mats["niche"], mats["iron"], mats["bronze"], mats["cold_glow"], mats["crack_ember"], mats["banner"]],
    )

    # 12. NEW bespoke Floor 3 grounded curb stanchion + cantilevered ossuary brazier (local +X arm).
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.0, 0.22), (0.58, 0.58, 0.44), mat_idx=0)   # Grounded curb base at Z=0.0
    _add_box(bm, (0.0, 0.0, 2.80), (0.22, 0.22, 5.20), mat_idx=0)   # Vertical iron stanchion (Z=0.2..5.4)
    _add_box(bm, (0.68, 0.0, 5.36), (1.56, 0.20, 0.20), mat_idx=0)  # Horizontal cantilever arm out to X=1.46
    _add_box(bm, (0.34, 0.0, 4.92), (0.94, 0.14, 0.14), (0.0, -0.78, 0.0), mat_idx=0)  # Diagonal brace
    # 3 overlapping forged-iron chain links descending from X=1.34, Z=5.32.
    for li in range(3):
        lz = 5.02 - li * 0.42
        ry = 0.0 if (li % 2 == 0) else 0.78
        _add_box(bm, (1.34, 0.0, lz), (0.12, 0.22, 0.54), (0.0, 0.0, ry), mat_idx=0)
    # Ribbed iron censer cage + warm #C85620 ember core hanging cleanly at bottom link.
    _add_box(bm, (1.34, 0.0, 3.86), (0.62, 0.62, 0.14), mat_idx=0)
    for cx, cy in ((-0.26, -0.26), (0.26, -0.26), (-0.26, 0.26), (0.26, 0.26)):
        _add_box(bm, (1.34 + cx, cy, 4.10), (0.08, 0.08, 0.44), mat_idx=0)
    _add_box(bm, (1.34, 0.0, 4.30), (0.64, 0.64, 0.09), mat_idx=0)
    _add_box(bm, (1.34, 0.0, 4.12), (0.34, 0.34, 0.38), (0.0, 0.0, 0.78), mat_idx=1)
    meshes["span_hanging_ossuary_brazier"] = _finalize_mesh("span_hanging_ossuary_brazier", bm, [mats["iron"], mats["ember"]])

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


def _setup_subtle_compositor(scene: Any) -> None:
    """Apply restrained soft fog-glow bloom on warm ember cores (safe across Blender 4.x/5.x)."""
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
        raise RuntimeError(
            "Run inside Blender 4.x/5.x: blender --background --factory-startup --python-exit-code 1 "
            "--python assets/blender/gemini/reliquary_span_kit.py -- [args]"
        )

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
    png_map = generate_procedural_texture_pngs(size=256, seed=seed)
    tex_paths: dict[str, Path] = {}
    for name, data in png_map.items():
        p = tex_dir / f"{name}.png"
        p.write_bytes(data)
        tex_paths[name] = p

    mats = {
        "floor": _make_textured_mat("SpanBridgePavers", tex_paths["bridge_paver_slate_albedo"], tex_paths["bridge_paver_slate_roughness"], metallic=0.02, uv_scale=5.5),
        "basalt": _make_textured_mat("SpanChasmBasalt", tex_paths["chasm_basalt_masonry_albedo"], tex_paths["chasm_basalt_masonry_roughness"], metallic=0.04, uv_scale=1.8),
        "niche": _make_textured_mat("SpanOssuaryStone", tex_paths["ossuary_violet_stone_albedo"], tex_paths["ossuary_violet_stone_roughness"], metallic=0.04, uv_scale=1.6),
        "iron": _make_textured_mat("SpanForgedIron", tex_paths["forged_iron_reliquary_albedo"], tex_paths["forged_iron_reliquary_roughness"], metallic=0.84, uv_scale=1.8),
        "bronze": _make_textured_mat("SpanTarnishedBronze", tex_paths["tarnished_bronze_trim_albedo"], tex_paths["tarnished_bronze_trim_roughness"], metallic=0.72, uv_scale=1.6),
        "shaft": _make_solid_mat("SpanShaftDark", PALETTE["shaft_dark"], roughness=0.96, metallic=0.0),
        "banner": _make_solid_mat("SpanBannerSlate", PALETTE["banner_slate"], roughness=0.94, metallic=0.0),
        "cold_glow": _make_solid_mat("SpanColdMistGlow", PALETTE["cold_mist_glow"], roughness=0.60, metallic=0.0, emission_hex=PALETTE["cold_mist_glow"], emission_strength=0.80),
        "ember": _make_solid_mat("SpanEmberGlow", PALETTE["ember_glow"], roughness=0.45, metallic=0.0, emission_hex=PALETTE["ember_glow"], emission_strength=4.2),
        "crack_ember": _make_solid_mat("SpanReliquaryCrack", PALETTE["reliquary_crack"], roughness=0.45, metallic=0.0, emission_hex=PALETTE["reliquary_crack"], emission_strength=1.6),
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

    # Save world background & all 5 lights inside .blend (GLB exports remain strictly mesh-only).
    world = bpy.data.worlds.new("ReliquarySpanWorld")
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
            direction = Vector(lspec["targetBlender"]) - Vector(lspec["positionBlender"])
            lo.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        cols["Lighting"].objects.link(lo)

    blend_path = exports_dir / f"{ASSET_ID}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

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
        _setup_subtle_compositor(scene)

        cam_data = bpy.data.cameras.new("SpanCamera")
        cam_obj = bpy.data.objects.new("SpanCamera", cam_data)
        scene.collection.objects.link(cam_obj)
        scene.camera = cam_obj
        scene.render.resolution_x = 1280
        scene.render.resolution_y = 720

        # 1. Exact v1 south-entry perspective for direct before/after comparison.
        cam_data.type = "PERSP"
        cam_data.lens = 28.0
        cam_obj.location = (0.0, -31.0, 8.5)
        cam_obj.rotation_euler = (Vector((0.0, 8.0, 2.5)) - Vector((0.0, -31.0, 8.5))).to_track_quat("-Z", "Y").to_euler()
        persp_path = renders_dir / f"{ASSET_ID}_south_entry_perspective.png"
        scene.render.filepath = str(persp_path)
        bpy.ops.render.render(write_still=True)
        renders["southEntryPerspective"] = str(persp_path)

        # 2. Bridge focal view showing outward hanging braziers framing the north reliquary shrine.
        cam_obj.location = (-3.2, 6.0, 5.4)
        cam_obj.rotation_euler = (Vector((0.0, 34.5, 7.6)) - Vector((-3.2, 6.0, 5.4))).to_track_quat("-Z", "Y").to_euler()
        focal_path = renders_dir / f"{ASSET_ID}_bridge_focal.png"
        scene.render.filepath = str(focal_path)
        bpy.ops.render.render(write_still=True)
        renders["bridgeFocal"] = str(focal_path)

        # 3. Top-down orthographic layout render (hide RoofVisual).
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
        "textures": {k: str(v) for k, v in tex_paths.items()},
        "kit": kit_files,
        "renders": renders,
    }
    (out_dir / "PROPOSED_ROOM_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Generate Floor 3 Reliquary Span modular gothic kit (v2 look-dev) in Blender 4.x/5.x.")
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
