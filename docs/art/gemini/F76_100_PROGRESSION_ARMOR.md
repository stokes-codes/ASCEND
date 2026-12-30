# ART-05G — Fallen Kingdom (F76–F100) 4 Sculpted Progression Armor Sets

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> **`containsFalseSummitReveal = false`** — zero false-summit spoilers anywhere.
> Builds on `#137`, `#176`, and `#178` for Item 4 of `#8212891710`.

- **Branch:** `feature/gemini-art05g-f76-100-armor` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **4 Sets (6 modular pieces + `#FFFFFF` `Accent` each):** `oath_squire` (F76–80), `banner_knight` (F81–85), `throne_seneschal` (F86–90), `uncrowned_champion` (F91–100).
- **Commands:**
```sh
python3 assets/blender/gemini/validate_f76_100_armor.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f76_100_armor_kit.py -- \
  --out-dir /tmp/ascend-test/f76_100_armor --seed 2026
```
