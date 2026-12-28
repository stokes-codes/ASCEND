"""Offline Python 3 AST & manifest validator for ART-06 reusable gothic decoration kit.

Runs without Blender installed. Checks:
1. AST safety rules:
   - Never uses removed Blender 4.1+ `use_auto_smooth`.
   - Never calls global `recalc_face_normals`.
   - Defines and calls `_enforce_outward_normals` inside `_add_box`, `_add_frustum`, `_add_wedge`.
   - Sets both `hide_render` and `hide_viewport` for `CollisionProxies`.
2. Module budgets & coverage:
   - Exact 7 modules: door, wall lantern, pillar, banner, ruined statue, floor trim, modular stairs.
   - Individual planned tris <= budget and combined total <= 2,210.
   - `gothic_modular_stairs` uses smooth `wedge_north_up` collision proxy.
   - 3 low-cost palette variants present.
3. Visual/safety invariants:
   - `LanternGlow` exports pure white `#FFFFFF` untextured with `emission == 0.0`.
   - All resting `Part.Color` variants are >= 120 RGB distance from hostile `tellGold` (`#F5C542`).
   - Zero gameplay hazards, zero cloth simulation, zero baked PointLights.
"""

from __future__ import annotations

import ast
from pathlib import Path
import sys

HERE = Path(__file__).resolve().parent
KIT_PATH = HERE / "gothic_decor_kit.py"

if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import gothic_decor_kit as kit  # noqa: E402

EXPECTED_IDS = {
    "gothic_door",
    "gothic_wall_lantern",
    "gothic_pillar",
    "gothic_banner",
    "gothic_ruined_statue",
    "gothic_floor_trim",
    "gothic_modular_stairs",
}


def check_ast() -> None:
    tree = ast.parse(KIT_PATH.read_text(encoding="utf-8"), filename=str(KIT_PATH))
    attrs = set()
    funcs = {}
    has_hide_render = False
    has_hide_viewport = False

    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute):
            attrs.add(node.attr)
            if node.attr == "hide_render":
                has_hide_render = True
            if node.attr == "hide_viewport":
                has_hide_viewport = True
        elif isinstance(node, ast.FunctionDef):
            funcs[node.name] = node

    assert "use_auto_smooth" not in attrs, "Forbidden removed attr: use_auto_smooth"
    assert "recalc_face_normals" not in attrs, "Forbidden global recalc_face_normals"
    assert "_enforce_outward_normals" in funcs, "Missing _enforce_outward_normals helper"
    assert has_hide_render and has_hide_viewport, "CollisionProxies must set hide_render and hide_viewport"

    for bname in ("_add_box", "_add_frustum", "_add_wedge"):
        fn = funcs.get(bname)
        assert fn is not None, f"Missing builder: {bname}"
        called = any(
            isinstance(n, ast.Call) and isinstance(n.func, ast.Name) and n.func.id == "_enforce_outward_normals"
            for n in ast.walk(fn)
        )
        assert called, f"{bname} must call _enforce_outward_normals"


def check_manifest() -> None:
    m = kit.manifest_summary("sanctuary_slate")
    assert m["status"] == "PROPOSED_DECOR_KIT_NOT_IMPORTED"
    assert m["runtimeGameplayChanges"] is False
    assert set(m["paletteVariants"].keys()) == {"sanctuary_slate", "muted_nave_basalt", "hollow_choir_amethyst"}

    mods = {x["moduleId"]: x for x in m["modules"]}
    assert set(mods.keys()) == EXPECTED_IDS, f"Module mismatch: {set(mods.keys())}"

    total = 0
    for mid, mod in mods.items():
        assert 0 < mod["plannedTriangles"] <= mod["triangleBudget"], f"{mid} out of budget"
        total += mod["plannedTriangles"]
        p = mod["collisionProxy"]
        if p is not None:
            assert p["hiddenInRender"] is True and p["hiddenInViewport"] is True and p["excludedFromVisualGlb"] is True

    assert total == m["plannedTotalTriangles"] <= m["combinedTriangleBudget"] <= 2210
    assert mods["gothic_modular_stairs"]["collisionProxy"]["shape"] == "wedge_north_up"

    tints = m["tintableParts"]
    assert len(tints) == 1 and tints[0]["meshPart"] == "LanternGlow"
    assert tints[0]["untextured"] is True and tints[0]["exportColorHex"] == "#FFFFFF" and tints[0]["emission"] == 0.0
    for vname, hex_val in tints[0]["restingPartColorVariants"].items():
        dist = kit.rgb_distance(hex_val, m["hostileTellGoldHex"])
        assert dist >= m["minTellGoldRgbDistance"], f"LanternGlow variant {vname} too close to tellGold: {dist:.1f}"

    con = m["constraints"]
    assert con["visualOnly"] is True
    assert con["zeroGameplayHazards"] is True
    assert con["noClothSim"] is True
    assert con["zeroBakedPointLights"] is True
    assert con["zeroEmissionOnExport"] is True


def main() -> None:
    check_ast()
    check_manifest()
    print("PASS: validate_art06_gothic_decor_kit (AST rules, 7 modules, 3 palettes, LanternGlow tellGold spacing)")


if __name__ == "__main__":
    main()
