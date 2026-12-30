# ART-07 Batch 4 — Procedural Enemy Generators (`MothVesper`, `RelicPhalanx`, `ChoirMender`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Matches **ART-07 Roster Plan (`#125`)** Forgotten Depths (F6–F25) archetypes on the single-source `PART_SHAPES` architecture (`#126 @ b34dbb2`, `#161 @ 65e2b15`, `#162 @ 5258e5c`): exact pre-bevel rotated shape bounds, parent-limb weld offsets, `Chest → Torso`, exposed tell surfaces, and zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch4-enemies` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch4_enemies.py`
  - `assets/blender/gemini/validate_art07_batch4.py`
  - `docs/art/gemini/ART07_BATCH4_ENEMIES.md`

---

## 1. Included Enemies (3 Contrasting Forgotten Depths Silhouettes)

*(Handedness: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `LeftArm` `X < 0` = game `RightArm`, and Blender `RightArm` `X > 0` = game `LeftArm`. Feet sit flush at `Z=0.000` in bind pose; `MothVesper` hover lift is applied in animation clips.)*

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Exposed `Chest` (`parent=Torso`) | Exposed Tell Glow (`#FFFFFF`) |
|---|---|---|---:|---:|---|---|
| **`MothVesper`** | Mobile skirmisher (iron-ribbed moth wings) | F13–F23 | `2,800 / 3,500` | 4 × 256×256 PNG | `#8F62C8` | `LeftWingGlow` (`LeftWing`, tint `#9822FF`), `RightWingGlow` (`RightWing`, tint `#9822FF`) |
| **`RelicPhalanx`** | Shield guardian (twin bucklers + spear) | F14–F24 | `3,060 / 3,500` | 4 × 256×256 PNG | `#8F62C8` | `SpearGlow` (`LeftArm`, tint `#9822FF`); bucklers shifted `0.09` inward (`0.0758`-stud SAT contact) |
| **`ChoirMender`** | Support (dorsal crescent shoulder harp) | F13–F24 | `2,700 / 3,500` | 4 × 256×256 PNG | `#4B7AA8` | `HarpGlow` (`Torso`, tint `#78A0FF`) |

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art07_batch4.py
python3 assets/blender/gemini/art07_batch4_enemies.py --enemy all --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_batch4_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_batch4 --seed 2026
```
