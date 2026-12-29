"""F1-F5 Modular Progression Armor Kit — Procedural Blender 4.x/5.x generator.

Built for Joshua's F1-F5 priority directive (#8176667806, Item 6: Armor visual concepts
and rig-compatible modular pieces). Isolated from ART-05 (#116 cosmetics_and_chests_kit.py)
and all runtime contracts.

3 Visual Progression Tiers (11 modular pieces across 4 equip slots: Chest, Shoulders, Hands, Back):
  - Tier 1: ashen_guard     (F1-F2) — Cuirass, Pauldrons, Bracers           (572 tris)
  - Tier 2: sanctuary_iron  (F2-F3) — Cuirass (+CuirassSigil), Pauldrons,
                                      Gauntlets, Mantle                    (892 tris)
  - Tier 3: sentinel_plate  (F4-F5) — Cuirass (+PlateCrest), Pauldrons,
                                      Gauntlets, Mantle                    (1,024 tris)

Constraints:
  - Visual overlays only: CanCollide=false, CanQuery=false, CanTouch=false, Massless=true.
  - Mobile LOD hide threshold: 70 studs (base avatar remains visible).
  - R15 + R6 compatibility metadata with (X, Z, -Y) Roblox pivots & weld offsets.
  - Untextured accent slots (CuirassSigil, PlateCrest) export strictly pure white #FFFFFF
    with emission=0.0 so Roblox multiplies clean runtime tints (Flame/Lightning/Frost/Sanctuary).
  - Zero yellow/gold enemy tell hexes.
  - 4 deterministic pure-Python 256x256 RGB PNGs (3 albedos + 1 shared roughness).
  - Self-contained: zero third-party deps, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender required):
    python3 assets/blender/gemini/validate_f1_5_armor.py
    python3 assets/blender/gemini/f1_5_armor_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/f1_5_armor_kit.py -- \
      --out-dir /tmp/ascend-test/f1_5_armor --seed 2026 --only all
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import math
from pathlib import Path
import struct
import sys
from typing import Any, Sequence
import zlib

try:
    import bmesh  # type: ignore[import-not-found]
    import bpy  # type: ignore[import-not-found]
    from mathutils import Euler, Matrix, Vector  # type: ignore[import-not-found]

    IN_BLENDER = True
except ImportError:
    bmesh = None  # type: ignore[assignment]
    bpy = None  # type: ignore[assignment]
    Euler = Matrix = Vector = None  # type: ignore[assignment]
    IN_BLENDER = False


PIECE_TRIANGLE_BUDGET = 320
TIER_TRIANGLE_BUDGET = 1100
TEXTURE_BUDGET = 4
MOBILE_LOD_HIDE_STUDS = 70
BEVEL_BOX_TRIS = 44
PLAIN_BOX_TRIS = 12

TIER_PALETTES: dict[str, dict[str, str]] = {
    "ashen_guard": {
        "primary": "#4E4A56",
        "dark": "#2F2C38",
        "trim": "#7C6A54",  # muted bronze
    },
    "sanctuary_iron": {
        "primary": "#5A6070",
        "dark": "#363B48",
        "trim": "#92A0B2",  # brushed steel
    },
    "sentinel_plate": {
        "primary": "#5A5568",  # matches HollowSentinel (#109)
        "dark": "#3A3548",
        "trim": "#A7B4C2",  # cold iron edge
    },
}

RUNTIME_TINT_SWATCHES: dict[str, str] = {
    "sanctuary": "#966EDC",
    "flame": "#FF7A38",
    "lightning": "#68C8FF",
    "frost": "#8CE6FF",
}


@dataclass(frozen=True)
class AccentSlotSpec:
    name: str
    parent_piece: str
    pivot_blender: tuple[float, float, float]
    bbox_min: tuple[float, float, float]
    bbox_max: tuple[float, float, float]
    planned_tris: int
    textured: bool = False
    emissive: bool = False
    resting_hex: str = "#FFFFFF"
    note: str = ""


@dataclass(frozen=True)
class ArmorPieceSpec:
    tier_id: str
    name: str
    slot: str  # Chest | Shoulders | Hands | Back
    sub_parts: tuple[str, ...]
    r15_attachment: str
    r15_part: str
    r6_part: str
    pivot_blender: tuple[float, float, float]
    bbox_min: tuple[float, float, float]
    bbox_max: tuple[float, float, float]
    beveled_boxes: int
    plain_boxes: int
    accent_slot: str | None = None
    note: str = ""

    @property
    def planned_tris(self) -> int:
        return self.beveled_boxes * BEVEL_BOX_TRIS + self.plain_boxes * PLAIN_BOX_TRIS


TIER_META: dict[str, dict[str, Any]] = {
    "ashen_guard": {
        "displayName": "Ashen Guard",
        "tier": 1,
        "floorBand": "F1-F2",
        "albedoTexture": "ashen_guard_albedo.png",
        "roughnessTexture": "armor_shared_roughness.png",
        "palette": TIER_PALETTES["ashen_guard"],
        "visualNotes": "Weathered soot-slate gambeson plate with muted bronze rivets; grounded starter armor silhouette.",
    },
    "sanctuary_iron": {
        "displayName": "Sanctuary Iron",
        "tier": 2,
        "floorBand": "F2-F3",
        "albedoTexture": "sanctuary_iron_albedo.png",
        "roughnessTexture": "armor_shared_roughness.png",
        "palette": TIER_PALETTES["sanctuary_iron"],
        "visualNotes": "Brushed sanctuary steel with layered pauldrons, split gothic half-cape, and untextured CuirassSigil slot.",
    },
    "sentinel_plate": {
        "displayName": "Sentinel Plate",
        "tier": 3,
        "floorBand": "F4-F5",
        "albedoTexture": "sentinel_plate_albedo.png",
        "roughnessTexture": "armor_shared_roughness.png",
        "palette": TIER_PALETTES["sentinel_plate"],
        "visualNotes": "Angular monolith-inspired plate matching HollowSentinel (#109) slate & cold steel with PlateCrest accent slot.",
    },
}

PIECE_SPECS: tuple[ArmorPieceSpec, ...] = (
    # --- Tier 1: Ashen Guard (3 pieces, 572 tris) ---
    ArmorPieceSpec(
        tier_id="ashen_guard",
        name="AshenGuard_Cuirass",
        slot="Chest",
        sub_parts=("AshenGuard_Cuirass",),
        r15_attachment="BodyFrontAttachment",
        r15_part="UpperTorso",
        r6_part="Torso",
        pivot_blender=(0.0, 0.0, 0.0),
        bbox_min=(-1.06, -0.58, -0.82),
        bbox_max=(1.06, 0.56, 0.90),
        beveled_boxes=5,
        plain_boxes=0,
        note="Ribbed chest plate + abdominal lames + back strap + twin bronze collar rivets",
    ),
    ArmorPieceSpec(
        tier_id="ashen_guard",
        name="AshenGuard_Pauldrons",
        slot="Shoulders",
        sub_parts=("AshenGuard_LeftPauldron", "AshenGuard_RightPauldron"),
        r15_attachment="LeftShoulderRigAttachment / RightShoulderRigAttachment",
        r15_part="LeftUpperArm / RightUpperArm",
        r6_part="Left Arm / Right Arm",
        pivot_blender=(0.0, 0.0, 0.48),
        bbox_min=(-1.62, -0.46, 0.14),
        bbox_max=(1.62, 0.46, 0.88),
        beveled_boxes=4,
        plain_boxes=0,
        note="Low single-lame shoulder guards (2 beveled boxes per side)",
    ),
    ArmorPieceSpec(
        tier_id="ashen_guard",
        name="AshenGuard_Bracers",
        slot="Hands",
        sub_parts=("AshenGuard_LeftBracer", "AshenGuard_RightBracer"),
        r15_attachment="LeftWristRigAttachment / RightWristRigAttachment",
        r15_part="LeftLowerArm / RightLowerArm",
        r6_part="Left Arm / Right Arm",
        pivot_blender=(0.0, 0.0, -0.35),
        bbox_min=(-1.58, -0.36, -0.68),
        bbox_max=(1.58, 0.36, -0.02),
        beveled_boxes=4,
        plain_boxes=0,
        note="Wrapped slate forearm bracers with muted bronze cuff bands",
    ),
    # --- Tier 2: Sanctuary Iron (4 pieces, 892 tris) ---
    ArmorPieceSpec(
        tier_id="sanctuary_iron",
        name="SanctuaryIron_Cuirass",
        slot="Chest",
        sub_parts=("SanctuaryIron_Cuirass",),
        r15_attachment="BodyFrontAttachment",
        r15_part="UpperTorso",
        r6_part="Torso",
        pivot_blender=(0.0, 0.0, 0.0),
        bbox_min=(-1.10, -0.62, -0.84),
        bbox_max=(1.10, 0.58, 0.96),
        beveled_boxes=6,
        plain_boxes=1,
        accent_slot="CuirassSigil",
        note="Beveled breastplate, gorget collar, tasset belt, plus untextured #FFFFFF CuirassSigil",
    ),
    ArmorPieceSpec(
        tier_id="sanctuary_iron",
        name="SanctuaryIron_Pauldrons",
        slot="Shoulders",
        sub_parts=("SanctuaryIron_LeftPauldron", "SanctuaryIron_RightPauldron"),
        r15_attachment="LeftShoulderRigAttachment / RightShoulderRigAttachment",
        r15_part="LeftUpperArm / RightUpperArm",
        r6_part="Left Arm / Right Arm",
        pivot_blender=(0.0, 0.0, 0.50),
        bbox_min=(-1.72, -0.50, 0.10),
        bbox_max=(1.72, 0.50, 0.98),
        beveled_boxes=6,
        plain_boxes=0,
        note="Layered 2-tier gothic shoulder caps with steel edge trim (3 boxes per side)",
    ),
    ArmorPieceSpec(
        tier_id="sanctuary_iron",
        name="SanctuaryIron_Gauntlets",
        slot="Hands",
        sub_parts=("SanctuaryIron_LeftGauntlet", "SanctuaryIron_RightGauntlet"),
        r15_attachment="LeftWristRigAttachment / RightWristRigAttachment",
        r15_part="LeftLowerArm / RightLowerArm",
        r6_part="Left Arm / Right Arm",
        pivot_blender=(0.0, 0.0, -0.38),
        bbox_min=(-1.60, -0.40, -0.76),
        bbox_max=(1.60, 0.40, 0.00),
        beveled_boxes=4,
        plain_boxes=0,
        note="Flared iron vambraces with armored knuckle cuffs",
    ),
    ArmorPieceSpec(
        tier_id="sanctuary_iron",
        name="SanctuaryIron_Mantle",
        slot="Back",
        sub_parts=("SanctuaryIron_Mantle",),
        r15_attachment="BodyBackAttachment",
        r15_part="UpperTorso",
        r6_part="Torso",
        pivot_blender=(0.0, 0.54, 0.72),
        bbox_min=(-1.04, 0.52, -0.82),
        bbox_max=(1.04, 0.88, 0.86),
        beveled_boxes=4,
        plain_boxes=0,
        note="Split gothic half-cape seated clear of torso backswing",
    ),
    # --- Tier 3: Sentinel Plate (4 pieces, 1,024 tris) ---
    ArmorPieceSpec(
        tier_id="sentinel_plate",
        name="SentinelPlate_Cuirass",
        slot="Chest",
        sub_parts=("SentinelPlate_Cuirass",),
        r15_attachment="BodyFrontAttachment",
        r15_part="UpperTorso",
        r6_part="Torso",
        pivot_blender=(0.0, 0.0, 0.0),
        bbox_min=(-1.14, -0.66, -0.86),
        bbox_max=(1.14, 0.60, 1.02),
        beveled_boxes=6,
        plain_boxes=1,
        accent_slot="PlateCrest",
        note="Monolith-notched plate, raised brow gorget, twin chest ribs, plus untextured #FFFFFF PlateCrest",
    ),
    ArmorPieceSpec(
        tier_id="sentinel_plate",
        name="SentinelPlate_Pauldrons",
        slot="Shoulders",
        sub_parts=("SentinelPlate_LeftPauldron", "SentinelPlate_RightPauldron"),
        r15_attachment="LeftShoulderRigAttachment / RightShoulderRigAttachment",
        r15_part="LeftUpperArm / RightUpperArm",
        r6_part="Left Arm / Right Arm",
        pivot_blender=(0.0, 0.0, 0.52),
        bbox_min=(-1.80, -0.54, 0.08),
        bbox_max=(1.80, 0.54, 1.08),
        beveled_boxes=6,
        plain_boxes=0,
        note="Angular notched citadel pauldrons echoing HollowSentinel (#109) shoulders",
    ),
    ArmorPieceSpec(
        tier_id="sentinel_plate",
        name="SentinelPlate_Gauntlets",
        slot="Hands",
        sub_parts=("SentinelPlate_LeftGauntlet", "SentinelPlate_RightGauntlet"),
        r15_attachment="LeftWristRigAttachment / RightWristRigAttachment",
        r15_part="LeftLowerArm / RightLowerArm",
        r6_part="Left Arm / Right Arm",
        pivot_blender=(0.0, 0.0, -0.38),
        bbox_min=(-1.64, -0.44, -0.78),
        bbox_max=(1.64, 0.44, 0.06),
        beveled_boxes=6,
        plain_boxes=0,
        note="Notched vambraces with elbow fins and armored metacarpal plates (3 boxes per side)",
    ),
    ArmorPieceSpec(
        tier_id="sentinel_plate",
        name="SentinelPlate_Mantle",
        slot="Back",
        sub_parts=("SentinelPlate_Mantle",),
        r15_attachment="BodyBackAttachment",
        r15_part="UpperTorso",
        r6_part="Torso",
        pivot_blender=(0.0, 0.56, 0.78),
        bbox_min=(-1.16, 0.54, -1.04),
        bbox_max=(1.16, 0.96, 0.94),
        beveled_boxes=5,
        plain_boxes=0,
        note="Twin-tail sanctuary cloak with notched yoke crest",
    ),
)

ACCENT_SLOTS: tuple[AccentSlotSpec, ...] = (
    AccentSlotSpec(
        name="CuirassSigil",
        parent_piece="SanctuaryIron_Cuirass",
        pivot_blender=(0.0, -0.60, 0.14),
        bbox_min=(-0.18, -0.66, -0.18),
        bbox_max=(0.18, -0.56, 0.46),
        planned_tris=PLAIN_BOX_TRIS,
        textured=False,
        emissive=False,
        resting_hex="#FFFFFF",
        note="Untextured pure-white sternum diamond sigil for runtime elemental/Sanctuary tinting",
    ),
    AccentSlotSpec(
        name="PlateCrest",
        parent_piece="SentinelPlate_Cuirass",
        pivot_blender=(0.0, -0.62, 0.16),
        bbox_min=(-0.14, -0.70, -0.26),
        bbox_max=(0.14, -0.58, 0.58),
        planned_tris=PLAIN_BOX_TRIS,
        textured=False,
        emissive=False,
        resting_hex="#FFFFFF",
        note="Untextured pure-white vertical monolith slit echoing HollowSentinel Chest slot",
    ),
)


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def compute_weld_offset_roblox(mn: Sequence[float], mx: Sequence[float], pivot: Sequence[float]) -> list[float]:
    return blender_to_roblox_vec((
        (mn[0] + mx[0]) * 0.5 - pivot[0],
        (mn[1] + mx[1]) * 0.5 - pivot[1],
        (mn[2] + mx[2]) * 0.5 - pivot[2],
    ))


def build_manifest() -> dict[str, Any]:
    tiers_out: dict[str, Any] = {}
    for tier_id, meta in TIER_META.items():
        tier_pieces = [p for p in PIECE_SPECS if p.tier_id == tier_id]
        tier_tris = sum(p.planned_tris for p in tier_pieces)
        pieces_out: list[dict[str, Any]] = []
        for p in tier_pieces:
            pieces_out.append({
                "name": p.name,
                "slot": p.slot,
                "subParts": list(p.sub_parts),
                "r15Attachment": p.r15_attachment,
                "r15Part": p.r15_part,
                "r6Part": p.r6_part,
                "pivotBlender": list(p.pivot_blender),
                "pivotRoblox": blender_to_roblox_vec(p.pivot_blender),
                "bboxMinBlender": list(p.bbox_min),
                "bboxMaxBlender": list(p.bbox_max),
                "weldOffsetRoblox": compute_weld_offset_roblox(p.bbox_min, p.bbox_max, p.pivot_blender),
                "beveledBoxes": p.beveled_boxes,
                "plainBoxes": p.plain_boxes,
                "plannedTriangles": p.planned_tris,
                "pieceTriangleBudget": PIECE_TRIANGLE_BUDGET,
                "accentSlot": p.accent_slot,
                "canCollide": False,
                "canQuery": False,
                "canTouch": False,
                "massless": True,
                "mobileLodHideStuds": MOBILE_LOD_HIDE_STUDS,
                "note": p.note,
            })
        tiers_out[tier_id] = {
            **meta,
            "pieceCount": len(tier_pieces),
            "plannedTriangles": tier_tris,
            "triangleBudget": TIER_TRIANGLE_BUDGET,
            "pieces": pieces_out,
        }

    accents_out = {
        a.name: {
            "parentPiece": a.parent_piece,
            "pivotBlender": list(a.pivot_blender),
            "pivotRoblox": blender_to_roblox_vec(a.pivot_blender),
            "bboxMinBlender": list(a.bbox_min),
            "bboxMaxBlender": list(a.bbox_max),
            "plannedTriangles": a.planned_tris,
            "textured": a.textured,
            "emissive": a.emissive,
            "restingHex": a.resting_hex,
            "note": a.note,
        }
        for a in ACCENT_SLOTS
    }

    return {
        "assetId": "f1_5_progression_armor_kit_v1",
        "displayName": "ASCEND F1-F5 Modular Progression Armor Kit v1",
        "status": "EXECUTABLE_SCRIPT_UNTESTED_IN_BLENDER",
        "directiveRef": "#8176667806 (Item 6)",
        "facingBlender": "-Y",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "slots": ["Chest", "Shoulders", "Hands", "Back"],
        "totalPieces": len(PIECE_SPECS),
        "totalPlannedTriangles": sum(p.planned_tris for p in PIECE_SPECS),
        "pieceTriangleBudget": PIECE_TRIANGLE_BUDGET,
        "tierTriangleBudget": TIER_TRIANGLE_BUDGET,
        "textureBudget": TEXTURE_BUDGET,
        "textures": [
            "ashen_guard_albedo.png",
            "sanctuary_iron_albedo.png",
            "sentinel_plate_albedo.png",
            "armor_shared_roughness.png",
        ],
        "mobileLodHideStuds": MOBILE_LOD_HIDE_STUDS,
        "runtimeTintSwatches": RUNTIME_TINT_SWATCHES,
        "accentSlots": accents_out,
        "tiers": tiers_out,
    }


# --------------------------- Pure-Python deterministic PNG textures ---------------------------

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
        total += _tile_noise(u, v, freq, seed + i * 37) * amp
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


def _generate_albedo_png(size: int, primary_hex: str, dark_hex: str, trim_hex: str, seed: int) -> bytes:
    c_pri = hex_to_rgb(primary_hex)
    c_drk = hex_to_rgb(dark_hex)
    c_trm = hex_to_rgb(trim_hex)
    rows: list[bytes] = []
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed)
            n2 = _fbm(u, v, 16, 2, seed + 53)
            seam = 1.0 if ((x % max(8, size // 4)) < 2 or (y % max(8, size // 4)) < 2) else 0.0
            rivet = 1.0 if (y % max(8, size // 4) in (3, 4) and x % max(8, size // 8) in (3, 4)) else 0.0
            if rivet > 0.5:
                r, g, b = c_trm
                mul = 0.90 + 0.18 * n2
            elif seam > 0.5:
                r, g, b = c_drk
                mul = 0.85 + 0.25 * n1
            else:
                r, g, b = c_pri
                mul = 0.78 + 0.44 * n1 + (n2 - 0.5) * 0.12
            row.extend((_clamp_u8(r * mul), _clamp_u8(g * mul), _clamp_u8(b * mul)))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def _generate_roughness_png(size: int, seed: int) -> bytes:
    rows: list[bytes] = []
    for y in range(size):
        v = y / size
        row = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed + 131)
            seam = 1.0 if ((x % max(8, size // 4)) < 2 or (y % max(8, size // 4)) < 2) else 0.0
            val = _clamp_u8(120 + 78 * (1.0 - n1) + 28 * seam)
            row.extend((val, val, val))
        rows.append(bytes(row))
    return _encode_png_rgb(size, size, rows)


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    return {
        "ashen_guard_albedo.png": _generate_albedo_png(
            size,
            TIER_PALETTES["ashen_guard"]["primary"],
            TIER_PALETTES["ashen_guard"]["dark"],
            TIER_PALETTES["ashen_guard"]["trim"],
            seed + 11,
        ),
        "sanctuary_iron_albedo.png": _generate_albedo_png(
            size,
            TIER_PALETTES["sanctuary_iron"]["primary"],
            TIER_PALETTES["sanctuary_iron"]["dark"],
            TIER_PALETTES["sanctuary_iron"]["trim"],
            seed + 29,
        ),
        "sentinel_plate_albedo.png": _generate_albedo_png(
            size,
            TIER_PALETTES["sentinel_plate"]["primary"],
            TIER_PALETTES["sentinel_plate"]["dark"],
            TIER_PALETTES["sentinel_plate"]["trim"],
            seed + 47,
        ),
        "armor_shared_roughness.png": _generate_roughness_png(size, seed + 71),
    }


# --------------------------- Blender-only builders ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if not bsdf:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (2.0, 2.0, 1.0)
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


def _make_untextured_white_mat(name: str) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba("#FFFFFF")
        bsdf.inputs["Roughness"].default_value = 0.40
        bsdf.inputs["Metallic"].default_value = 0.0
    return mat


def _add_box(
    bm: Any,
    center: Sequence[float],
    size: Sequence[float],
    rot: Sequence[float] = (0.0, 0.0, 0.0),
    mat_idx: int = 0,
) -> None:
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(rot, "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def _finalize_obj(name: str, bm: Any, mats: Sequence[Any], col: Any, bevel: bool = False) -> Any:
    if bevel:
        edges = list(bm.edges)
        if edges:
            bmesh.ops.bevel(bm, geom=edges, offset=0.02, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                loop[uv].uv = (co.x * 0.5, co.y * 0.5)
            elif ax >= ay:
                loop[uv].uv = (co.y * 0.5, co.z * 0.5)
            else:
                loop[uv].uv = (co.x * 0.5, co.z * 0.5)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    return obj


def _safe_gltf(path: Path, objs: Sequence[Any]) -> None:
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


def _build_ashen_guard(mat: Any, col: Any) -> list[Any]:
    objs: list[Any] = []
    # Cuirass: 5 beveled boxes = 220 tris
    bm = bmesh.new()
    _add_box(bm, (0.0, -0.34, 0.24), (1.92, 0.44, 0.96))
    _add_box(bm, (0.0, -0.30, -0.44), (1.76, 0.40, 0.56))
    _add_box(bm, (0.0, 0.34, 0.14), (1.88, 0.42, 1.32))
    _add_box(bm, (-0.56, -0.10, 0.80), (0.34, 0.86, 0.18))
    _add_box(bm, (0.56, -0.10, 0.80), (0.34, 0.86, 0.18))
    objs.append(_finalize_obj("AshenGuard_Cuirass", bm, (mat,), col, bevel=True))

    # Pauldrons: 2 sides x 2 beveled boxes = 176 tris
    for label, sx in (("Left", -1.24), ("Right", 1.24)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, 0.62), (0.72, 0.86, 0.36), (0.0, sx * -0.14, 0.0))
        _add_box(bm, (sx * 1.08, 0.0, 0.34), (0.62, 0.78, 0.34), (0.0, sx * -0.10, 0.0))
        objs.append(_finalize_obj(f"AshenGuard_{label}Pauldron", bm, (mat,), col, bevel=True))

    # Bracers: 2 sides x 2 beveled boxes = 176 tris
    for label, sx in (("Left", -1.28), ("Right", 1.28)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, -0.30), (0.56, 0.66, 0.56))
        _add_box(bm, (sx, 0.0, -0.58), (0.60, 0.70, 0.18))
        objs.append(_finalize_obj(f"AshenGuard_{label}Bracer", bm, (mat,), col, bevel=True))
    return objs


def _build_sanctuary_iron(mat: Any, accent_mat: Any, col: Any) -> list[Any]:
    objs: list[Any] = []
    # Cuirass: 6 beveled boxes (264 tris) + plain CuirassSigil (12 tris) = 276 tris
    bm = bmesh.new()
    _add_box(bm, (0.0, -0.36, 0.28), (1.98, 0.48, 0.98))
    _add_box(bm, (0.0, -0.32, -0.44), (1.82, 0.44, 0.56))
    _add_box(bm, (0.0, 0.36, 0.16), (1.94, 0.44, 1.38))
    _add_box(bm, (0.0, -0.18, 0.84), (1.16, 0.72, 0.22))
    _add_box(bm, (-0.64, -0.36, -0.68), (0.64, 0.44, 0.30))
    _add_box(bm, (0.64, -0.36, -0.68), (0.64, 0.44, 0.30))
    objs.append(_finalize_obj("SanctuaryIron_Cuirass", bm, (mat,), col, bevel=True))

    bm_sigil = bmesh.new()
    _add_box(bm_sigil, (0.0, -0.61, 0.14), (0.28, 0.10, 0.56), (0.0, 0.0, 0.0))
    objs.append(_finalize_obj("CuirassSigil", bm_sigil, (accent_mat,), col, bevel=False))

    # Pauldrons: 2 sides x 3 beveled boxes = 264 tris
    for label, sx in (("Left", -1.28), ("Right", 1.28)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, 0.74), (0.78, 0.94, 0.36), (0.0, sx * -0.18, 0.0))
        _add_box(bm, (sx * 1.10, 0.0, 0.46), (0.68, 0.84, 0.34), (0.0, sx * -0.12, 0.0))
        _add_box(bm, (sx * 1.14, 0.0, 0.20), (0.58, 0.76, 0.22))
        objs.append(_finalize_obj(f"SanctuaryIron_{label}Pauldron", bm, (mat,), col, bevel=True))

    # Gauntlets: 2 sides x 2 beveled boxes = 176 tris
    for label, sx in (("Left", -1.28), ("Right", 1.28)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, -0.26), (0.60, 0.72, 0.52))
        _add_box(bm, (sx, 0.0, -0.60), (0.64, 0.78, 0.30))
        objs.append(_finalize_obj(f"SanctuaryIron_{label}Gauntlet", bm, (mat,), col, bevel=True))

    # Mantle: 4 beveled boxes = 176 tris
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.62, 0.72), (1.96, 0.26, 0.28))
    _add_box(bm, (-0.52, 0.72, 0.08), (0.92, 0.22, 1.18), (-0.10, 0.0, 0.0))
    _add_box(bm, (0.52, 0.72, 0.08), (0.92, 0.22, 1.18), (-0.10, 0.0, 0.0))
    _add_box(bm, (0.0, 0.68, -0.44), (1.44, 0.16, 0.72), (-0.14, 0.0, 0.0))
    objs.append(_finalize_obj("SanctuaryIron_Mantle", bm, (mat,), col, bevel=True))
    return objs


def _build_sentinel_plate(mat: Any, accent_mat: Any, col: Any) -> list[Any]:
    objs: list[Any] = []
    # Cuirass: 6 beveled boxes (264 tris) + plain PlateCrest (12 tris) = 276 tris
    bm = bmesh.new()
    _add_box(bm, (0.0, -0.34, 0.26), (2.06, 0.50, 1.06))
    _add_box(bm, (0.0, -0.32, -0.48), (1.88, 0.46, 0.60))
    _add_box(bm, (0.0, 0.36, 0.18), (2.02, 0.46, 1.44))
    _add_box(bm, (0.0, -0.14, 0.88), (1.28, 0.76, 0.26))
    _add_box(bm, (-0.58, -0.52, 0.28), (0.50, 0.24, 0.96))
    _add_box(bm, (0.58, -0.52, 0.28), (0.50, 0.24, 0.96))
    objs.append(_finalize_obj("SentinelPlate_Cuirass", bm, (mat,), col, bevel=True))

    bm_crest = bmesh.new()
    _add_box(bm_crest, (0.0, -0.64, 0.16), (0.24, 0.12, 0.80))
    objs.append(_finalize_obj("PlateCrest", bm_crest, (accent_mat,), col, bevel=False))

    # Pauldrons: 2 sides x 3 beveled boxes = 264 tris
    for label, sx in (("Left", -1.32), ("Right", 1.32)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, 0.82), (0.86, 1.00, 0.40), (0.0, sx * -0.22, 0.0))
        _add_box(bm, (sx * 1.12, 0.0, 0.50), (0.76, 0.90, 0.36), (0.0, sx * -0.14, 0.0))
        _add_box(bm, (sx * 1.16, 0.0, 0.22), (0.64, 0.80, 0.26))
        objs.append(_finalize_obj(f"SentinelPlate_{label}Pauldron", bm, (mat,), col, bevel=True))

    # Gauntlets: 2 sides x 3 beveled boxes = 264 tris
    for label, sx in (("Left", -1.30), ("Right", 1.30)):
        bm = bmesh.new()
        _add_box(bm, (sx, 0.0, -0.22), (0.64, 0.78, 0.52))
        _add_box(bm, (sx, 0.0, -0.60), (0.68, 0.82, 0.34))
        _add_box(bm, (sx * 1.18, 0.08, -0.06), (0.28, 0.48, 0.30))
        objs.append(_finalize_obj(f"SentinelPlate_{label}Gauntlet", bm, (mat,), col, bevel=True))

    # Mantle: 5 beveled boxes = 220 tris
    bm = bmesh.new()
    _add_box(bm, (0.0, 0.64, 0.78), (2.22, 0.30, 0.32))
    _add_box(bm, (-0.56, 0.76, 0.02), (0.98, 0.24, 1.38), (-0.12, 0.0, 0.0))
    _add_box(bm, (0.56, 0.76, 0.02), (0.98, 0.24, 1.38), (-0.12, 0.0, 0.0))
    _add_box(bm, (-0.56, 0.84, -0.76), (0.82, 0.16, 0.56), (-0.16, 0.0, 0.0))
    _add_box(bm, (0.56, 0.84, -0.76), (0.82, 0.16, 0.56), (-0.16, 0.0, 0.0))
    objs.append(_finalize_obj("SentinelPlate_Mantle", bm, (mat,), col, bevel=True))
    return objs


def _generate(out_dir: Path, seed: int, only: str) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender (bpy) required; use --print-manifest-json offline.")
    _clear_scene()
    tex_dir = out_dir / "textures"
    exp_dir = out_dir / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True)
    exp_dir.mkdir(parents=True, exist_ok=True)

    pngs = generate_texture_pngs(size=256, seed=seed)
    for fn, data in pngs.items():
        (tex_dir / fn).write_bytes(data)

    rough_path = tex_dir / "armor_shared_roughness.png"
    accent_mat = _make_untextured_white_mat("armor_accent_untextured_white")
    selected = list(TIER_META.keys()) if only == "all" else [only]

    built: dict[str, Any] = {}
    for tier_id in selected:
        meta = TIER_META[tier_id]
        metallic = 0.22 if tier_id == "ashen_guard" else (0.55 if tier_id == "sanctuary_iron" else 0.42)
        mat = _make_textured_mat(f"armor_{tier_id}", tex_dir / meta["albedoTexture"], rough_path, metallic=metallic)
        col = bpy.data.collections.new(f"Armor_{tier_id}")
        bpy.context.scene.collection.children.link(col)
        if tier_id == "ashen_guard":
            objs = _build_ashen_guard(mat, col)
        elif tier_id == "sanctuary_iron":
            objs = _build_sanctuary_iron(mat, accent_mat, col)
        else:
            objs = _build_sentinel_plate(mat, accent_mat, col)

        tris = sum(len(o.data.polygons) for o in objs)
        glb_path = exp_dir / f"{tier_id}_v1.glb"
        _safe_gltf(glb_path, objs)
        built[tier_id] = {"measuredTriangles": tris, "objects": len(objs), "glb": str(glb_path)}

    blend_path = exp_dir / "f1_5_progression_armor_v1.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    manifest = build_manifest()
    manifest["status"] = "GENERATED_IN_BLENDER"
    manifest["builtTiers"] = built
    manifest["files"] = {"blend": str(blend_path), "textures": sorted(pngs.keys())}
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser(description="ASCEND F1-F5 Modular Progression Armor Kit generator")
    p.add_argument("--out-dir", default="/tmp/ascend-test/f1_5_armor")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--only", choices=("all", "ashen_guard", "sanctuary_iron", "sentinel_plate"), default="all")
    p.add_argument("--print-manifest-json", action="store_true")
    return p.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    if args.print_manifest_json:
        print(json.dumps(build_manifest(), indent=2))
        return
    manifest = _generate(Path(args.out_dir), args.seed, args.only)
    print(json.dumps({"assetId": manifest["assetId"], "builtTiers": manifest["builtTiers"]}, indent=2))


if __name__ == "__main__":
    main()
