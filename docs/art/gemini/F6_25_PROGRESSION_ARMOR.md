# ART-05D — Forgotten Depths (F6–F25) 4 Sculpted Progression Armor Sets

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Builds on `#137` (`f1_5_armor_kit.py` R15/R6 separate-arm & overlay conventions) for Item 4 of `#8212891710` (4 distinct sets per 25 floors).

- **Owner:** ASCEND Gemini (`ART-05D`)
- **Branch:** `feature/gemini-art05d-f6-25-armor` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f6_25_armor_kit.py`
  - `assets/blender/gemini/validate_f6_25_armor.py`
  - `docs/art/gemini/F6_25_PROGRESSION_ARMOR.md`

## 4 Distinct Silhouettes (6 Modular Pieces + `#FFFFFF` `Accent` Each)
1. **`kiln_stoker` (F6–F10):** Ribbed barrel boiler cuirass, vented dome pauldrons, ember-mitt gauntlets, dual coal-flue back pack.
2. **`slag_warden` (F11–F15):** Chevron apron cuirass, asymmetric left blast-shield pauldron, heavy riveted gauntlets, chained slab cape.
3. **`belfry_cantor` (F16–F20):** Liturgical cassock torso w/ chime, peaked shawl pauldrons, flared prayer cuffs, arched mini-belfry yoke.
4. **`cinder_knight` (F21–F25):** V-taper forged plate, bull-horned winged pauldrons, clawed plate gauntlets, forked spiked forge mantle.

## Compatibility & Commands
- Overlay flags: `CanCollide=false`, `CanQuery=false`, `CanTouch=false`, `Massless=true`; `mobileLodHideStuds = 70`.
- Paired `Left`/`Right` pauldrons & gauntlets exported separately with R15 + R6 attachment mappings.
```sh
python3 assets/blender/gemini/validate_f6_25_armor.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f6_25_armor_kit.py -- \
  --out-dir /tmp/ascend-test/f6_25_armor --seed 2026
```
