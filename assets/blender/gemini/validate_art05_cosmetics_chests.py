"""Offline Python 3 validator for ART-05 cosmetics and earned reward chest generator.

Runs without Blender installed. Checks:
1. AST safety rules:
   - Never uses removed Blender 4.1+ `use_auto_smooth`.
   - Never calls global multi-island `recalc_face_normals`.
   - Defines and calls `_enforce_outward_normals` inside convex primitive builders.
   - Hides `CollisionProxies` in both renders and viewports (`hide_render` & `hide_viewport`).
2. PR #94 `COSMETIC_CONCEPTS.md` fidelity:
   - All 6 cosmetics present with exact part counts, attachments, materials, sizes, and budgets.
   - Zero Neon, zero emission, zero particles/lights/audio, massless, no collisions/queries/touch.
   - Mobile detail hide distance == 60 studs.
3. Fixed-content earned reward chest (`docs/ECONOMY.md`):
   - Exact 4 visual MeshParts + 1 hidden `Proxy_ChestCollision`.
   - Seated at Z == 0.0; rear hinge pivot == (0.0, 0.72, 1.05); open rotation X == -92.0 deg.
   - Pure white `#FFFFFF` untextured export with `emission == 0.0` on tintable MeshParts.
   - Every resting `Part.Color` variant is >= 120 RGB distance from hostile tellGold (`#F5C542`).
   - Total planned tris <= 1,400; `fixedContentOnly` and `noRandomnessOrLootbox` are True.
"""

from __future__ import annotations

import ast
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
KIT_PATH = HERE / "cosmetics_and_chests_kit.py"

if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import cosmetics_and_chests_kit as kit  # noqa: E402


EXPECTED_COSMETICS = {
    "pilgrim_stitch": {
        "partCount": 1,
        "attachments": ["BodyFrontAttachment"],
        "material": "Fabric",
        "size": [0.80, 0.80, 0.05],
        "budget": 100,
    },
    "ashen_cuffs": {
        "partCount": 2,
        "attachments": ["LeftWristRigAttachment", "RightWristRigAttachment"],
        "material": "Leather",
        "size": [0.90, 0.35, 0.90],
        "budget": 240,
    },
    "keepers_knot": {
        "partCount": 1,
        "attachments": ["WaistFrontAttachment"],
        "material": "Fabric",
        "size": [0.70, 0.60, 0.15],
        "budget": 300,
    },
    "quiet_bell_pin": {
        "partCount": 1,
        "attachments": ["BodyFrontAttachment"],
        "material": "Metal",
        "size": [0.45, 0.55, 0.15],
        "budget": 200,
    },
    "stair_sigil": {
        "partCount": 1,
        "attachments": ["BodyBackAttachment"],
        "material": "Fabric",
        "size": [1.20, 1.40, 0.05],
        "budget": 100,
    },
    "hearthweave_hem": {
        "partCount": 1,
        "attachments": ["WaistBackAttachment"],
        "material": "Fabric",
        "size": [1.80, 0.80, 0.08],
        "budget": 200,
    },
}


def check_ast() -> None:
    source = KIT_PATH.read_text(encoding="utf-8")
    tree = ast.parse(source, filename=str(KIT_PATH))

    code_attrs = set()
    func_defs = {}
    calls_enforce = set()
    has_hide_render = False
    has_hide_viewport = False

    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute):
            code_attrs.add(node.attr)
            if node.attr == "hide_render":
                has_hide_render = True
            if node.attr == "hide_viewport":
                has_hide_viewport = True
        elif isinstance(node, ast.FunctionDef):
            func_defs[node.name] = node

    assert "use_auto_smooth" not in code_attrs, "Forbidden Blender 4.1+ removed attr: use_auto_smooth"
    assert "recalc_face_normals" not in code_attrs, "Forbidden global recalc_face_normals call"
    assert "_enforce_outward_normals" in func_defs, "Missing _enforce_outward_normals helper"
    assert has_hide_render and has_hide_viewport, "CollisionProxies must set both hide_render and hide_viewport"
    arc_src = ast.get_source_segment(source, func_defs["_add_arc_wedge"]) or ""
    assert "all_verts" in arc_src and "mid_r" not in arc_src, "_add_arc_wedge must use true vertex centroid (not mid_r approx)"

    for builder_name in ("_add_box", "_add_prism", "_add_frustum", "_add_triangular_patch", "_add_arc_wedge"):
        fn = func_defs.get(builder_name)
        assert fn is not None, f"Missing primitive builder: {builder_name}"
        called = any(
            isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == "_enforce_outward_normals"
            for n in ast.walk(fn)
        )
        assert called, f"{builder_name} must call _enforce_outward_normals"
        calls_enforce.add(builder_name)

    assert len(calls_enforce) == 5


def check_manifest() -> None:
    m = kit.manifest_summary()
    assert m["status"] == "PROPOSED_VISUAL_PROTOTYPE_NOT_IMPORTED"
    assert m["runtimeGameplayChanges"] is False
    assert m["shopOrEconomyWiring"] is False

    cosmetics = {c["id"]: c for c in m["cosmetics"]}
    assert set(cosmetics.keys()) == set(EXPECTED_COSMETICS.keys()), "Cosmetic set mismatch vs PR #94"

    for cid, exp in EXPECTED_COSMETICS.items():
        c = cosmetics[cid]
        assert c["partCount"] == exp["partCount"], f"{cid} partCount mismatch"
        assert c["attachments"] == exp["attachments"], f"{cid} attachments mismatch"
        assert c["material"] == exp["material"], f"{cid} material mismatch"
        assert c["sizeWHDStuds"] == exp["size"], f"{cid} size mismatch"
        assert c["triangleBudget"] == exp["budget"], f"{cid} budget mismatch"
        assert 0 < c["plannedTriangles"] <= exp["budget"], f"{cid} planned tris out of budget"
        con = c["constraints"]
        assert con["visualOnly"] is True
        assert con["canCollide"] is False
        assert con["canQuery"] is False
        assert con["canTouch"] is False
        assert con["massless"] is True
        assert con["hideBeyondStuds"] == 60
        assert con["zeroNeon"] is True
        assert con["zeroEmission"] is True
        assert con["zeroParticlesLightsAudio"] is True
        assert con["zeroCombatAdvantage"] is True

    assert cosmetics["quiet_bell_pin"]["attachmentOffset"] == [0.5, 0.0, 0.0]

    chest = m["earnedRewardChest"]
    assert chest["seatedFloorZ"] == 0.0
    assert chest["hingePivotBlender"] == [0.0, 0.72, 1.05]
    assert chest["hingePivotRoblox"] == [0.0, 1.05, -0.72]
    assert chest["lidOpenRotationXDeg"] == -92.0
    assert chest["triangleBudget"] == 1400
    assert 0 < chest["plannedTotalTriangles"] <= 1400

    parts = {p["name"]: p for p in chest["parts"]}
    assert set(parts.keys()) == {"ChestBase", "ChestLid", "ChestLockSigil", "ChestInteriorGlow"}
    for pname in ("ChestLockSigil", "ChestInteriorGlow"):
        assert parts[pname]["untextured"] is True
        assert parts[pname]["exportColorHex"] == "#FFFFFF"
        assert parts[pname]["emission"] == 0.0

    # Verify hinge opening direction numerically: front lip at (0, -1.44, 0) swings UP (+Z) and slightly +Y
    theta = __import__("math").radians(chest["lidOpenRotationXDeg"])
    y_open = -1.44 * __import__("math").cos(theta)
    z_open = -1.44 * __import__("math").sin(theta)
    assert z_open > 1.3 and y_open > 0.0, f"ChestLid open angle swings wrong way: y={y_open}, z={z_open}"

    tell_gold = m["hostileTellGoldHex"]
    min_dist = m["minTellGoldRgbDistance"]
    assert min_dist >= 120.0
    for variant, hex_val in chest["restingPartColorVariants"].items():
        dist = kit.rgb_distance(hex_val, tell_gold)
        assert dist >= min_dist, f"Resting chest color {variant} ({hex_val}) too close to tellGold: {dist:.1f}"

    proxy = chest["collisionProxy"]
    assert proxy["name"] == "Proxy_ChestCollision"
    assert proxy["hiddenInRender"] is True
    assert proxy["hiddenInViewport"] is True
    assert proxy["excludedFromVisualGlb"] is True

    cc = chest["constraints"]
    assert cc["visualOnly"] is True
    assert cc["fixedContentOnly"] is True
    assert cc["noRandomnessOrLootbox"] is True
    assert cc["noPaidCurrency"] is True


def main() -> None:
    check_ast()
    check_manifest()
    print("PASS: validate_art05_cosmetics_chests (AST rules, 6 PR #94 cosmetics, earned reward chest, tellGold spacing)")


if __name__ == "__main__":
    main()
