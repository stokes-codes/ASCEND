# ART-07 Batch 6 — Crimson Abyss (F26–F50) Batch 1 (`MirrorDuelist`, `ShardLancer`, `CrimsonVeil`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> First **Crimson Abyss (F26–F50)** batch from **ART-07 Roster Plan (`#125`)** on the single-source `PART_SHAPES` architecture (`#126`–`#164`): burgundy/plum (`#6E3048`), lilac mirror facets (`#C9B8D8`), Glasscrown tell family (`#E04A7A`), solid glowing `Chest` prism distinguishing real units from decoys, 3D OBB SAT weapon/torso/dorsal checks, and zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch6-crimson-abyss-1` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch6_enemies.py`
  - `assets/blender/gemini/validate_art07_batch6.py`
  - `docs/art/gemini/ART07_BATCH6_ENEMIES.md`

---

## 1. Included Enemies (3 Contrasting Crimson Abyss Silhouettes)

*(Handedness: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `LeftArm` `X < 0` = game `RightArm`, and Blender `RightArm` `X > 0` = game `LeftArm`.)*

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Exposed `Chest` Prism (`parent=Torso`) | Exposed Tell Glow (`#FFFFFF`) |
|---|---|---|---:|---:|---|---|
| **`MirrorDuelist`** | Melee decoy feint (mirror mantle + rapier) | F26–F38 | `2,960 / 3,500` | 4 × 256×256 PNG | `#B53D6E` | `BladeGlow` (`LeftArm`, tint `#E04A7A`) |
| **`ShardLancer`** | Line refraction caster (prism halo + lance) | F28–F42 | `3,040 / 3,500` | 4 × 256×256 PNG | `#8F62C8` | `LanceGlow` (`LeftArm`, `#E04A7A`), `HaloGlow` (`Torso`, `#E04A7A`) |
| **`CrimsonVeil`** | Mobile blink skirmisher (twin daggers + ribbons) | F30–F46 | `2,920 / 3,500` | 4 × 256×256 PNG | `#B53D6E` | `LeftDaggerGlow` (`LeftArm`), `RightDaggerGlow` (`RightArm`, `#E04A7A`) |

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art07_batch6.py
python3 assets/blender/gemini/art07_batch6_enemies.py --enemy all --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_batch6_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_batch6 --seed 2026
```
