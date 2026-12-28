"""Deterministic Blender 4.x Python (bpy + bmesh) generator for AshCantor (ART-03 / P0).

Visual & Gameplay Alignment:
- Tall, lean former choir-climber (6.60 studs tall, ~2.80 studs shoulder width; taller & narrower
  than HollowStalker's 5.925 x 3.76).
- Cracked, flared gothic choir-collar framing a small veiled hollow-mask head.
- Straight draped ash-violet robe (hem raised cleanly above Z=0 so gliding steps never clip).
- Elongated hanging arms with long slender hands and a dedicated ForearmGlow material slot so
  runtime code can recolor the casting hands pale-gold during CantorBolt (0.70 s) / CantorHymn (1.00 s).
- Smaller, dimmer untextured violet Neon Chest core (#966EDC) distinct from HollowStalker's amber core.
- Optional caged FocusCenser mounted to RightArm (--with-focus default / --no-focus for empty palms).

Usage (Blender 4.x headless):
    blender --background --python assets/blender/gemini/generate_ash_cantor.py -- \\
        --out-dir assets/blender/gemini/ash_cantor_v1 \\
        --seed 2026 --bake-textures --render --export-fbx

Plain Python 3 inspection (no Blender required):
    python3 assets/blender/gemini/generate_ash_cantor.py --print-blockout-json
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import random
import sys
from typing import Any

# Allow direct execution from repository root or Blender --python.
SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import common  # noqa: E402

ASSET_ID = "ash_cantor_v1"
DISPLAY_NAME = "AshCantor v1 (ART-03 Proposed)"
TRIANGLE_BUDGET = 3500

PALETTE = {
    "body": "#2D2B30",       # Charcoal hollow husk (Slate)
    "robe": "#3A2A5C",       # Choir robe (Fabric)
    "robe_dark": "#231938",  # Recessed robe folds
    "collar": "#8E86A0",     # Cracked choir collar (Marble)
    "collar_edge": "#A89F91",  # Worn stone collar trim
    "chest_core": "#966EDC",  # Dim violet hollow chest core (Neon, untextured)
    "focus_iron": "#3B3744",  # Caged focus iron bars
    "focus_core": "#A47AE0",  # Untextured focus ember/violet core (Neon)
}

# Authoritative blockout measurements shared with Claude (G01) and Animator.
# Coordinates in Blender space: 1 unit = 1 stud, Z up, facing -Y, feet at Z = 0.0.
ASH_CANTOR_PARTS: tuple[common.PartSpec, ...] = (
    common.PartSpec(
        name="Torso",
        parent_limb="Torso",
        pivot=(0.0, 0.0, 3.30),
        pivot_note="pelvis-spine root reference",
        expected_min=(-1.08, -0.58, 1.65),
        expected_max=(1.08, 0.68, 5.45),
        target_tris=1050,
        textured=True,
        emissive=False,
    ),
    common.PartSpec(
        name="Head",
        parent_limb="Head",
        pivot=(0.0, -0.14, 5.15),
        pivot_note="neck base inside flared choir-collar",
        expected_min=(-0.54, -0.64, 5.12),
        expected_max=(0.54, 0.56, 6.60),
        target_tris=460,
        textured=True,
        emissive=False,
    ),
    common.PartSpec(
        name="LeftArm",
        parent_limb="LeftArm",
        pivot=(-1.12, 0.0, 4.78),
        pivot_note="left shoulder joint; straight hanging neutral pose",
        expected_min=(-1.44, -0.36, 1.12),
        expected_max=(-0.82, 0.34, 5.02),
        target_tris=520,
        textured=True,
        emissive=False,
        glow_slot="ForearmGlow",
    ),
    common.PartSpec(
        name="RightArm",
        parent_limb="RightArm",
        pivot=(1.12, 0.0, 4.78),
        pivot_note="right shoulder joint; straight hanging neutral pose",
        expected_min=(0.82, -0.36, 1.12),
        expected_max=(1.44, 0.34, 5.02),
        target_tris=520,
        textured=True,
        emissive=False,
        glow_slot="ForearmGlow",
    ),
    common.PartSpec(
        name="LeftLeg",
        parent_limb="LeftLeg",
        pivot=(-0.34, 0.0, 2.25),
        pivot_note="left hip joint; narrow gliding stance, foot at Z=0",
        expected_min=(-0.60, -0.38, 0.0),
        expected_max=(-0.08, 0.34, 2.38),
        target_tris=320,
        textured=True,
        emissive=False,
    ),
    common.PartSpec(
        name="RightLeg",
        parent_limb="RightLeg",
        pivot=(0.34, 0.0, 2.25),
        pivot_note="right hip joint; narrow gliding stance, foot at Z=0",
        expected_min=(0.08, -0.38, 0.0),
        expected_max=(0.60, 0.34, 2.38),
        target_tris=320,
        textured=True,
        emissive=False,
    ),
    common.PartSpec(
        name="Chest",
        parent_limb="Chest",
        pivot=(0.0, -0.34, 3.92),
        pivot_note="recessed dim violet chest-core center (untextured Neon)",
        expected_min=(-0.10, -0.39, 3.66),
        expected_max=(0.10, -0.29, 4.18),
        target_tris=64,
        textured=False,
        emissive=True,
    ),
)

FOCUS_CENSER_SPEC = common.PartSpec(
    name="FocusCenser",
    parent_limb="RightArm",
    pivot=(1.16, -0.26, 1.42),
    pivot_note="optional caged ash-focus mounted near right casting palm",
    expected_min=(0.94, -0.48, 0.92),
    expected_max=(1.38, -0.04, 1.72),
    target_tris=140,
    textured=False,
    emissive=True,
)


def blockout_summary(include_focus: bool = True) -> dict[str, Any]:
    """Return deterministic planned blockout measurements (usable without Blender)."""
    specs = list(ASH_CANTOR_PARTS) + ([FOCUS_CENSER_SPEC] if include_focus else [])
    parts_out: dict[str, Any] = {}
    total_target_tris = 0
    for s in specs:
        bbox = common.bbox_summary(s.expected_min, s.expected_max)
        parts_out[s.name] = {
            "parentLimb": s.parent_limb,
            "pivotBlender": list(s.pivot),
            "pivotNote": s.pivot_note,
            "plannedBoundingBoxBlender": bbox,
            "plannedWeldOffsetRoblox": common.compute_weld_offset_roblox(bbox["center"], s.pivot),
            "targetTriangles": s.target_tris,
            "textured": s.textured,
            "emissive": s.emissive,
            "glowSlot": s.glow_slot,
        }
        total_target_tris += s.target_tris

    return {
        "assetId": ASSET_ID,
        "displayName": DISPLAY_NAME,
        "status": "PROPOSED_BLOCKOUT_SPEC",
        "facingBlender": "-Y",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "overallPlannedStuds": {"height": 6.60, "shoulderWidth": 2.80},
        "stalkerScaleReference": common.STALKER_REF,
        "triangleBudget": TRIANGLE_BUDGET,
        "plannedTotalTriangles": total_target_tris,
        "palette": PALETTE,
        "parts": parts_out,
    }


def _build_torso(mats: list[Any], collection: Any, rng: random.Random) -> Any:
    bm = common.bmesh.new()
    # Narrow robed torso column + pleated lower choir skirt (raised above feet for leg clearance).
    # Material slots: 0=Robe, 1=Body, 2=Collar
    robe_rings = [
        ((0.0, 0.02, 1.65), 0.78, 0.56, 0.0),
        ((0.0, 0.01, 2.25), 0.68, 0.50, 0.0),
        ((0.0, 0.00, 2.95), 0.62, 0.44, 0.0),
        ((0.0, -0.02, 3.65), 0.72, 0.46, 0.0),
        ((0.0, -0.02, 4.45), 0.86, 0.48, 0.0),
        ((0.0, -0.04, 4.92), 0.72, 0.42, 0.0),
    ]
    common.add_lofted_tube(bm, robe_rings, segments=12, material_index=0, flatten_front=0.82)

    # Dark inner charcoal shoulder yoke and recessed chest cavity frame.
    common.add_box_prism(bm, (0.0, -0.02, 4.66), (1.92, 0.66, 0.44), material_index=1)
    common.add_box_prism(bm, (0.0, -0.32, 3.92), (0.34, 0.14, 0.66), material_index=1)

    # Vertical pleated gothic choir stole hanging down center front & back.
    common.add_box_prism(bm, (0.0, -0.44, 2.75), (0.34, 0.08, 1.95), (0.04, 0.0, 0.0), material_index=0)
    common.add_box_prism(bm, (0.0, 0.46, 3.05), (0.48, 0.10, 2.55), (-0.03, 0.0, 0.0), material_index=0)

    # Signature flared, cracked gothic choir-collar framing the neck and back of head.
    collar_segments = 9
    for i in range(collar_segments):
        # Arc around back & sides (-20 deg to +200 deg, leaving front throat open for mask read).
        angle_deg = -18.0 + (216.0 * i) / (collar_segments - 1)
        rad = math.radians(angle_deg)
        # Asymmetric crack gap near right rear for "cracked choir-collar" lore read.
        if i == 3:
            continue
        jitter = (rng.random() - 0.5) * 0.05
        radius_base = 0.74
        radius_top = 1.02 + jitter
        cx = math.cos(rad) * ((radius_base + radius_top) * 0.5)
        cy = math.sin(rad) * ((radius_base + radius_top) * 0.5) + 0.06
        height = 0.78 + 0.24 * math.sin(max(0.0, rad))
        cz = 4.92 + height * 0.45
        tilt_out = 0.34
        rx = -math.sin(rad) * tilt_out
        ry = math.cos(rad) * tilt_out
        common.add_box_prism(
            bm,
            (cx, cy, cz),
            (0.32, 0.11, height),
            (rx, ry, rad + math.pi * 0.5),
            material_index=2,
        )

    return common.finalize_part_object(
        "Torso", bm, (0.0, 0.0, 3.30), mats, collection, smooth=True, unwrap_uvs=True
    )


def _build_head(mats: list[Any], collection: Any) -> Any:
    bm = common.bmesh.new()
    # Neck stalk + elongated solemn cantor cranium + smooth pale stone choir-mask faceplate.
    # Material slots: 0=Body, 1=Collar/Mask, 2=Robe hood veil
    head_rings = [
        ((0.0, -0.10, 5.12), 0.22, 0.22, 0.0),
        ((0.0, -0.12, 5.42), 0.34, 0.40, 0.0),
        ((0.0, -0.10, 5.88), 0.44, 0.50, 0.0),
        ((0.0, -0.06, 6.28), 0.40, 0.46, 0.0),
        ((0.0, -0.02, 6.56), 0.20, 0.24, 0.0),
    ]
    common.add_lofted_tube(bm, head_rings, segments=10, material_index=0, flatten_front=0.88)

    # Faceted choir-mask faceplate angled slightly downward toward the player.
    common.add_box_prism(bm, (0.0, -0.52, 5.78), (0.58, 0.12, 0.86), (0.12, 0.0, 0.0), material_index=1)
    # Recessed hollow brow visor & draped liturgical crown veil reaching exact 6.60 top.
    common.add_box_prism(bm, (0.0, -0.54, 6.08), (0.64, 0.18, 0.16), (0.08, 0.0, 0.0), material_index=2)
    common.add_box_prism(bm, (0.0, 0.10, 6.02), (0.86, 0.78, 1.12), (-0.06, 0.0, 0.0), material_index=2)
    common.add_box_prism(bm, (0.0, 0.02, 6.50), (0.34, 0.42, 0.20), (0.0, 0.0, 0.0), material_index=1)

    return common.finalize_part_object(
        "Head", bm, (0.0, -0.14, 5.15), mats, collection, smooth=True, unwrap_uvs=True
    )


def _build_arm(name: str, side: float, mats: list[Any], collection: Any) -> Any:
    """Build elongated hanging caster arm with separate ForearmGlow material slot on forearm/hand."""
    bm = common.bmesh.new()
    # Material slots: 0=Robe sleeve, 1=Body, 2=ForearmGlow (recolorable during CantorBolt/CantorHymn)
    sx = 1.12 * side

    # Shoulder mantle cap + tapered choir sleeve (upper arm).
    upper_rings = [
        ((sx + 0.06 * side, 0.0, 4.98), 0.26, 0.28, 0.0),
        ((sx + 0.04 * side, 0.0, 4.62), 0.24, 0.26, 0.0),
        ((sx + 0.02 * side, -0.02, 3.82), 0.20, 0.22, 0.0),
        ((sx + 0.00 * side, -0.03, 3.12), 0.28, 0.30, 0.0),  # Flared choir cuff
    ]
    common.add_lofted_tube(bm, upper_rings, segments=8, material_index=0)

    # Lower elongated charcoal-glow forearm + slender wrist (ForearmGlow slot = index 2).
    forearm_rings = [
        ((sx, -0.03, 3.18), 0.14, 0.15, 0.0),
        ((sx, -0.04, 2.38), 0.12, 0.13, 0.0),
        ((sx, -0.05, 1.72), 0.11, 0.11, 0.0),
    ]
    common.add_lofted_tube(bm, forearm_rings, segments=8, material_index=2)

    # Open palm + 3 articulated long caster finger prongs hanging straight down.
    common.add_box_prism(bm, (sx, -0.06, 1.54), (0.16, 0.24, 0.32), material_index=2)
    for idx, dy in enumerate((-0.09, 0.0, 0.09)):
        finger_len = 0.38 if idx == 1 else 0.32
        common.add_box_prism(
            bm,
            (sx - 0.02 * side, -0.06 + dy, 1.38 - finger_len * 0.5),
            (0.055, 0.055, finger_len),
            (0.0, 0.04 * side, 0.0),
            material_index=2,
        )

    return common.finalize_part_object(
        name, bm, (sx, 0.0, 4.78), mats, collection, smooth=True, unwrap_uvs=True
    )


def _build_leg(name: str, side: float, mats: list[Any], collection: Any) -> Any:
    """Build narrow straight gliding leg with foot planted cleanly at Z = 0.000."""
    bm = common.bmesh.new()
    # Material slots: 0=Robe/wrapped shin, 1=Body boot
    hx = 0.34 * side
    leg_rings = [
        ((hx, 0.0, 2.36), 0.22, 0.24, 0.0),
        ((hx, 0.0, 1.68), 0.19, 0.21, 0.0),
        ((hx, 0.01, 0.96), 0.16, 0.18, 0.0),
        ((hx, 0.01, 0.26), 0.14, 0.17, 0.0),
    ]
    common.add_lofted_tube(bm, leg_rings, segments=8, material_index=0)

    # Pointed choir boot resting squarely on Z = 0.000.
    common.add_box_prism(bm, (hx, -0.06, 0.13), (0.28, 0.62, 0.26), material_index=1)
    return common.finalize_part_object(
        name, bm, (hx, 0.0, 2.25), mats, collection, smooth=True, unwrap_uvs=True
    )


def _build_chest_core(emissive_mat: Any, collection: Any) -> Any:
    """Build recessed dim violet hollow-chest crystal shard (untextured Neon)."""
    bm = common.bmesh.new()
    chest_rings = [
        ((0.0, -0.34, 3.66), 0.01, 0.01, 0.0),
        ((0.0, -0.34, 3.84), 0.095, 0.048, 0.0),
        ((0.0, -0.34, 4.02), 0.088, 0.046, 0.0),
        ((0.0, -0.34, 4.18), 0.01, 0.01, 0.0),
    ]
    common.add_lofted_tube(bm, chest_rings, segments=6, material_index=0)
    return common.finalize_part_object(
        "Chest", bm, (0.0, -0.34, 3.92), [emissive_mat], collection, smooth=False, unwrap_uvs=False
    )


def _build_focus_censer(iron_mat: Any, core_mat: Any, collection: Any) -> Any:
    """Build optional lightweight caged ash-focus lantern parented to RightArm."""
    bm = common.bmesh.new()
    cx, cy, cz = 1.16, -0.26, 1.32
    # Top/bottom iron caps + 4 thin vertical cage bars.
    common.add_box_prism(bm, (cx, cy, cz + 0.34), (0.28, 0.28, 0.08), material_index=0)
    common.add_box_prism(bm, (cx, cy, cz - 0.34), (0.24, 0.24, 0.08), material_index=0)
    for dx in (-0.11, 0.11):
        for dy in (-0.11, 0.11):
            common.add_box_prism(bm, (cx + dx, cy + dy, cz), (0.035, 0.035, 0.64), material_index=0)
    # Untextured emissive focus core inside the iron cage (recolorable during cast tells).
    core_rings = [
        ((cx, cy, cz - 0.20), 0.01, 0.01, 0.0),
        ((cx, cy, cz), 0.11, 0.11, 0.0),
        ((cx, cy, cz + 0.20), 0.01, 0.01, 0.0),
    ]
    common.add_lofted_tube(bm, core_rings, segments=6, material_index=1)
    return common.finalize_part_object(
        "FocusCenser", bm, (1.16, -0.26, 1.42), [iron_mat, core_mat], collection, smooth=False, unwrap_uvs=False
    )


def generate(
    out_dir: Path,
    seed: int = 2026,
    include_focus: bool = True,
    bake_textures: bool = False,
    render: bool = False,
    export_fbx: bool = False,
) -> dict[str, Any]:
    """Run full deterministic AshCantor build, validation, optional bake/render, and export in Blender."""
    common.require_blender()
    common.reset_scene(seed=seed)
    rng = random.Random(seed)
    col = common.get_or_create_collection(ASSET_ID)

    mat_body = common.make_pbr_material("AshCantorBody", PALETTE["body"], roughness=0.84, metallic=0.05)
    mat_robe = common.make_pbr_material(
        "AshCantorRobe", PALETTE["robe"], roughness=0.90, metallic=0.02, accent_hex=PALETTE["robe_dark"]
    )
    mat_collar = common.make_pbr_material(
        "AshCantorCollar", PALETTE["collar"], roughness=0.68, metallic=0.04, accent_hex=PALETTE["collar_edge"]
    )
    mat_forearm = common.make_pbr_material(
        "ForearmGlow", PALETTE["body"], roughness=0.72, metallic=0.08, accent_hex="#4A4258"
    )
    mat_chest = common.make_emissive_material("CantorChestCore", PALETTE["chest_core"], strength=1.25)
    mat_iron = common.make_pbr_material("FocusIron", PALETTE["focus_iron"], roughness=0.55, metallic=0.65)
    mat_focus_core = common.make_emissive_material("CantorFocusCore", PALETTE["focus_core"], strength=1.45)

    torso = _build_torso([mat_robe, mat_body, mat_collar], col, rng)
    head = _build_head([mat_body, mat_collar, mat_robe], col)
    left_arm = _build_arm("LeftArm", -1.0, [mat_robe, mat_body, mat_forearm], col)
    right_arm = _build_arm("RightArm", 1.0, [mat_robe, mat_body, mat_forearm], col)
    left_leg = _build_leg("LeftLeg", -1.0, [mat_robe, mat_body], col)
    right_leg = _build_leg("RightLeg", 1.0, [mat_robe, mat_body], col)
    chest = _build_chest_core(mat_chest, col)

    pbr_objects = [torso, head, left_arm, right_arm, left_leg, right_leg]
    all_objects = pbr_objects + [chest]
    specs = list(ASH_CANTOR_PARTS)

    if include_focus:
        focus = _build_focus_censer(mat_iron, mat_focus_core, col)
        all_objects.append(focus)
        specs.append(FOCUS_CENSER_SPEC)

    validation = common.validate_enemy_rig(all_objects, specs, triangle_budget=TRIANGLE_BUDGET)

    baked_maps: dict[str, str] = {}
    if bake_textures:
        baked_maps = common.bake_pbr_atlas(pbr_objects, out_dir / "textures", ASSET_ID, resolution=1024)

    exported = common.export_assets(
        all_objects,
        [chest],
        out_dir / "exports",
        ASSET_ID,
        export_fbx=export_fbx,
    )

    renders: dict[str, str] = {}
    if render:
        renders = common.render_turntable_and_scale(
            validation["totalHeightStuds"], out_dir / "renders", ASSET_ID
        )

    spec_by_name = {s.name: s for s in specs}
    manifest = {
        "schemaVersion": 1,
        "taskId": "ART-03",
        "agent": "ASCEND Gemini",
        "status": "PROPOSED_GENERATED_ASSET",
        "assetId": ASSET_ID,
        "displayName": DISPLAY_NAME,
        "seed": seed,
        "includeFocusCenser": include_focus,
        "units": {
            "blenderUnit": "1 Roblox stud",
            "blenderUp": "Z",
            "gltfUp": "Y",
            "robloxFromBlender": "(X, Z, -Y)",
            "facingBlender": "-Y",
        },
        "triangles": {
            "total": validation["totalTriangles"],
            "budget": validation["budget"],
            "parts": {name: info["triangles"] for name, info in validation["parts"].items()},
        },
        "feetLowestVertexZ": validation["feetLowestVertexZ"],
        "totalHeightStuds": validation["totalHeightStuds"],
        "pivotsBlender": {name: info["pivotBlender"] for name, info in validation["parts"].items()},
        "boundingBoxesBlender": {name: info["boundingBoxBlender"] for name, info in validation["parts"].items()},
        "weldOffsetsRoblox": {name: info["weldOffsetRoblox"] for name, info in validation["parts"].items()},
        "parentLimb": {name: spec_by_name[name].parent_limb for name in validation["parts"]},
        "emissiveParts": [s.name for s in specs if s.emissive],
        "materials": {
            "AshCantorBody": PALETTE["body"],
            "AshCantorRobe": PALETTE["robe"],
            "AshCantorCollar": PALETTE["collar"],
            "ForearmGlow": "recolorable warning slot on LeftArm/RightArm forearms and palms",
            "CantorChestCore": {"texture": False, "studioMaterial": "Neon", "color": PALETTE["chest_core"]},
        },
        "surfaceAppearance": baked_maps,
        "files": {**exported, **renders},
        "visualOverlayRule": {
            "artMeshesAreVisualOnly": True,
            "canCollide": False,
            "canQuery": False,
            "canTouch": False,
        },
    }
    common.write_proposed_manifest(out_dir / "PROPOSED_IMPORT_MANIFEST.json", manifest)
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="Generate AshCantor (ART-03) rigid-limb meshes in Blender 4.x.")
    parser.add_argument("--out-dir", type=Path, default=SCRIPT_DIR / ASSET_ID, help="Output directory")
    parser.add_argument("--seed", type=int, default=2026, help="Deterministic RNG seed")
    parser.add_argument("--no-focus", action="store_true", help="Omit optional FocusCenser for empty-palm silhouette")
    parser.add_argument("--bake-textures", action="store_true", help="Bake 1024x1024 Cycles PBR PNG maps")
    parser.add_argument("--render", action="store_true", help="Render 4-angle turntable + Stalker scale comparison")
    parser.add_argument("--export-fbx", action="store_true", help="Also export optional FBX alongside .blend/.glb")
    parser.add_argument(
        "--print-blockout-json",
        action="store_true",
        help="Print deterministic planned blockout JSON (runs in plain python3 without Blender)",
    )
    return parser.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    if args.print_blockout_json:
        print(json.dumps(blockout_summary(include_focus=not args.no_focus), indent=2))
        return
    manifest = generate(
        out_dir=args.out_dir,
        seed=args.seed,
        include_focus=not args.no_focus,
        bake_textures=args.bake_textures,
        render=args.render,
        export_fbx=args.export_fbx,
    )
    print(
        f"Generated {manifest['assetId']}: {manifest['triangles']['total']} / "
        f"{manifest['triangles']['budget']} tris -> {args.out_dir}"
    )


if __name__ == "__main__":
    main()
