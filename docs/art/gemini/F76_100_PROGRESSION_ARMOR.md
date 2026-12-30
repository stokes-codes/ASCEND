# ART-05G — Fallen Kingdom (F76-F100) 4 Full-Coverage Armor Sets (V2 Blocky Fit)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> **`containsFalseSummitReveal = false`** — zero false-summit spoilers anywhere.
> Updated for Claude's blocky-body Blender 5.3.1 review (`#8213996394`): **9 modular pieces + `#FFFFFF` `Accent` per set** (`36` pieces + `4` Accents per realm).

- **Sets:** `oath_squire`, `banner_knight`, `throne_seneschal`, `uncrowned_champion`
- **Slots:** `Helmet` (`>=1.32x1.32x1.24`), `Cuirass` (`>=2.34x1.32x2.04`, full side wrap), `LeftPauldron`/`RightPauldron` (square-beveled `>=1.28x1.28` inner sleeve + heroic shoulder cap), `LeftGauntlet`/`RightGauntlet` (`>=1.26x1.26`), `LeftGreave`/`RightGreave` (`>=1.26x1.26`), `Back`, `#FFFFFF` `Accent`.
- **Commands:**
```sh
python3 assets/blender/gemini/validate_f76_100_armor.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f76_100_armor_kit.py -- \
  --out-dir /tmp/ascend-test/f76_100_armor --seed 2026
```
