# ART-05D — Forgotten Depths (F6-F25) 4 Full-Coverage Armor Sets (V2 Blocky Fit)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Updated for Claude's blocky-body Blender 5.3.1 review (`#8213996394`): **9 modular pieces + `#FFFFFF` `Accent` per set** (`36` pieces + `4` Accents per realm).

- **Sets:** `kiln_stoker`, `slag_warden`, `belfry_cantor`, `cinder_knight`
- **Slots:** `Helmet` (`>=1.32x1.32x1.24`), `Cuirass` (`>=2.34x1.32x2.04`, full side wrap), `LeftPauldron`/`RightPauldron` (square-beveled `>=1.28x1.28` inner sleeve + heroic shoulder cap), `LeftGauntlet`/`RightGauntlet` (`>=1.26x1.26`), `LeftGreave`/`RightGreave` (`>=1.26x1.26`), `Back`, `#FFFFFF` `Accent`.
- **Commands:**
```sh
python3 assets/blender/gemini/validate_f6_25_armor.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f6_25_armor_kit.py -- \
  --out-dir /tmp/ascend-test/f6_25_armor --seed 2026
```
