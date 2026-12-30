# ART-07 Batch 7 — Crimson Abyss (F26–F50) Batch 2 (`PrismAegis`, `EchoCantor`, `PaneShatterer`, Elite `GlassTribune`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Completes all **7 / 7 Crimson Abyss (F26–F50)** archetypes from **ART-07 Roster Plan (`#125`)** on the single-source `PART_SHAPES` architecture (`#126`–`#165`): burgundy/plum (`#6E3048`), lilac mirror facets (`#C9B8D8`), Glasscrown tell family (`#E04A7A`), solid glowing `Chest` prism, split untextured tell glows, 3D OBB SAT checks, and zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch7-crimson-abyss-2` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch7_enemies.py`
  - `assets/blender/gemini/validate_art07_batch7.py`
  - `docs/art/gemini/ART07_BATCH7_ENEMIES.md`

---

## 1. Included Enemies (Final 4 Crimson Abyss Silhouettes)

*(Handedness: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `LeftArm` `X < 0` = game `RightArm`, and Blender `RightArm` `X > 0` = game `LeftArm`.)*

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Exposed `Chest` Prism (`parent=Torso`) | Exposed Tell Glow (`#FFFFFF`) |
|---|---|---|---:|---:|---|---|
| **`PrismAegis`** | Shield guardian (kite shield + baton) | F29–F44 | `2,940 / 3,500` | 4 × 256×256 PNG | `#B53D6E` | `ShieldGlow` (`RightArm`), `BatonGlow` (`LeftArm`, `#E04A7A`) |
| **`EchoCantor`** | Support (twin dorsal mirror tines) | F31–F46 | `2,620 / 3,500` | 4 × 256×256 PNG | `#8F62C8` | Split `LeftTineGlow` / `RightTineGlow` (`Torso`, `#E04A7A`) |
| **`PaneShatterer`** | Area-control (glass maul + shard rack) | F32–F48 | `3,060 / 3,500` | 4 × 256×256 PNG | `#B53D6E` | `MaulGlow` (`LeftArm`, `#E04A7A`) |
| **`GlassTribune`** | **Elite / Miniboss** (3 mirror fins + glaive) | **F35, F45** | `4,120 / 4,500` | 4 × 256×256 PNG | `#B53D6E` | Split `LeftFinGlow` / `CenterFinGlow` / `RightFinGlow` (`Torso`), `GlaiveGlow` (`LeftArm`, `#E04A7A`) |

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art07_batch7.py
python3 assets/blender/gemini/art07_batch7_enemies.py --enemy all --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_batch7_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_batch7 --seed 2026
```
