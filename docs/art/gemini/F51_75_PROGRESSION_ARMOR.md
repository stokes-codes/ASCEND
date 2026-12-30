# ART-05F — Shattered Realm (F51-F75) 4 Full-Coverage Armor Sets (V2 Blocky Fit)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Updated for Claude's blocky-body Blender 5.3.1 review (`#8213996394`): **9 modular pieces + `#FFFFFF` `Accent` per set** (`36` pieces + `4` Accents per realm).

- **Sets:** `surveyor_mason`, `seam_cutter`, `rift_binder`, `keystone_archon`
- **Slots:** `Helmet` (`>=1.32x1.32x1.24`), `Cuirass` (`>=2.34x1.32x2.04`, full side wrap), `LeftPauldron`/`RightPauldron` (square-beveled `>=1.28x1.28` inner sleeve + heroic shoulder cap), `LeftGauntlet`/`RightGauntlet` (`>=1.26x1.26`), `LeftGreave`/`RightGreave` (`>=1.26x1.26`), `Back`, `#FFFFFF` `Accent`.
- **Commands:**
```sh
python3 assets/blender/gemini/validate_f51_75_armor.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f51_75_armor_kit.py -- \
  --out-dir /tmp/ascend-test/f51_75_armor --seed 2026
```
