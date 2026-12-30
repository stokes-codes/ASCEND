# ART-07 Batch 5 — Procedural Enemy Generators (`CenserWarden`, Elite `FurnacePrecentor`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Completes all **14 / 14 Forgotten Depths (F6–F25)** archetypes from **ART-07 Roster Plan (`#125`)** on the single-source `PART_SHAPES` architecture (`#126`–`#163`): exact pre-bevel rotated shape bounds, 3D OBB SAT grip/clearance checks, parent-limb weld offsets, `Chest → Torso`, exposed tell surfaces, and zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch5-enemies` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch5_enemies.py`
  - `assets/blender/gemini/validate_art07_batch5.py`
  - `docs/art/gemini/ART07_BATCH5_ENEMIES.md`

---

## 1. Included Enemies (Final 2 Forgotten Depths Silhouettes)

*(Handedness: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `LeftArm` `X < 0` = game `RightArm`, and Blender `RightArm` `X > 0` = game `LeftArm`.)*

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Exposed `Chest` (`parent=Torso`) | Exposed Tell Glow (`#FFFFFF`) |
|---|---|---|---:|---:|---|---|
| **`CenserWarden`** | Area-control (pendulum censer) | F14–F24 | `3,100 / 3,500` | 4 × 256×256 PNG | `#B8491C` | `CenserGlow` (`LeftArm`, tint `#FF5C1C`) |
| **`FurnacePrecentor`** | **Elite / Miniboss** (3 organ pipes + crozier) | **F15, F20** | `4,120 / 4,500` | 4 × 256×256 PNG | `#8F62C8` | Split `LeftPipeGlow` / `CenterPipeGlow` / `RightPipeGlow` (`Torso`, `#9822FF`), `CrozierGlow` (`LeftArm`, `#9822FF`) |

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art07_batch5.py
python3 assets/blender/gemini/art07_batch5_enemies.py --enemy all --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_batch5_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_batch5 --seed 2026
```
