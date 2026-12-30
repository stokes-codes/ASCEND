# ART-07 Batch 3 — Procedural Enemy Generators (`KilnReaver`, `CinderScribe`, `SlagSower`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Matches **ART-07 Roster Plan (`#125`)** Forgotten Depths (F6–F25) archetypes on the single-source `PART_SHAPES` architecture (`#126 @ b34dbb2` / `#161 @ 65e2b15`): exact pre-bevel rotated shape bounds, parent-limb weld offsets, `Chest → Torso`, exposed tell surfaces, and zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch3-enemies` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch3_enemies.py`
  - `assets/blender/gemini/validate_art07_batch3.py`
  - `docs/art/gemini/ART07_BATCH3_ENEMIES.md`

---

## 1. Included Enemies (3 Contrasting Forgotten Depths Silhouettes)

*(Handedness: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `LeftArm` `X < 0` = game `RightArm`, and Blender `RightArm` `X > 0` = game `LeftArm`.)*

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Exposed `Chest` (`parent=Torso`) | Exposed Tell Glow (`#FFFFFF`) |
|---|---|---|---:|---:|---|---|
| **`KilnReaver`** | Melee bruiser (chimneys + twin gauntlets) | F11–F24 | `2,900 / 3,500` | 4 × 256×256 PNG | `#B8491C` | `LeftGauntletGlow` (`LeftArm`, tint `#E21E34`), `RightGauntletGlow` (`RightArm`, tint `#E21E34`) |
| **`CinderScribe`** | Ranged caster (dorsal ledger + stylus) | F12–F24 | `2,780 / 3,500` | 4 × 256×256 PNG | `#4B7AA8` | `StylusGlow` (`LeftArm`, tint `#78CEFF`) |
| **`SlagSower`** | Area-control (iron slag ladle) | F9–F19 | `2,940 / 3,500` | 4 × 256×256 PNG | `#B8491C` | `LadleGlow` (`LeftArm`, tint `#FF5C1C`) |

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art07_batch3.py
python3 assets/blender/gemini/art07_batch3_enemies.py --enemy all --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_batch3_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_batch3 --seed 2026
```
