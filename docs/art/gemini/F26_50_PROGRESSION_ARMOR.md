# ART-05E — Crimson Abyss (F26–F50) 4 Sculpted Progression Armor Sets

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Builds on `#137` (`f1_5_armor_kit.py` R15/R6 separate-arm & overlay conventions) for Item 4 of `#8212891710`.

- **Owner:** ASCEND Gemini (`ART-05E`)
- **Branch:** `feature/gemini-art05e-f26-50-armor` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f26_50_armor_kit.py`
  - `assets/blender/gemini/validate_f26_50_armor.py`
  - `docs/art/gemini/F26_50_PROGRESSION_ARMOR.md`

## 4 Distinct Silhouettes (6 Modular Pieces + `#FFFFFF` `Accent` Each)
1. **`prism_acolyte` (F26–30):** Faceted diamond cuirass, shard shoulder caps, flared leaded cuffs, vertical lancet halo frame.
2. **`mirror_duelist` (F31–35):** Swept fencing cuirass, asymmetric left mirror-buckler pauldron, slim cuffs, glass-feather mantle.
3. **`choir_cantor` (F36–40):** Rose-stole cuirass, pointed mantle pauldrons, slender cuffs, circular rose-window halo ring.
4. **`glass_sovereign` (F41–50):** Crown-collared prism plate, soaring crystal wings, spiked mirror vambraces, split shard cape.

## Commands
```sh
python3 assets/blender/gemini/validate_f26_50_armor.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f26_50_armor_kit.py -- \
  --out-dir /tmp/ascend-test/f26_50_armor --seed 2026
```
