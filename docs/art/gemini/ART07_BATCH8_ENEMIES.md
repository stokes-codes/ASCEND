# ART-07 Batch 8 — Shattered Realm (F51–F75) Batch 1 (`SeamCutter`, `PlumblineCaster`, `ShardStrider`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> First **Shattered Realm (F51–F75)** batch from **ART-07 Roster Plan (`#125`)** on the single-source `PART_SHAPES` architecture (`#126`–`#166`): obsidian masonry slabs, stitched violet seams (`#7B5BC4`), pale slate trim (`#9A9FB0`), Riftmason tell family (`#A45BFF`), split untextured tell glows, 3D OBB SAT checks, and zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch8-shattered-realm-1` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch8_enemies.py`
  - `assets/blender/gemini/validate_art07_batch8.py`
  - `docs/art/gemini/ART07_BATCH8_ENEMIES.md`

---

## 1. Included Enemies (3 Contrasting Shattered Realm Silhouettes)

*(Handedness: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `LeftArm` `X < 0` = game `RightArm`, and Blender `RightArm` `X > 0` = game `LeftArm`.)*

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Exposed `Chest` Seam (`parent=Torso`) | Exposed Tell Glow (`#FFFFFF`) |
|---|---|---|---:|---:|---|---|
| **`SeamCutter`** | Rift-line melee (slab shoulders + cleaver) | F51–F64 | `2,980 / 3,500` | 4 × 256×256 PNG | `#7B5BC4` | `CleaverGlow` (`LeftArm`, `#A45BFF`) |
| **`PlumblineCaster`** | Geometric beam caster (plumb-frame + staff) | F53–F68 | `3,050 / 3,500` | 4 × 256×256 PNG | `#7B5BC4` | Split `LeftPlumbGlow`/`RightPlumbGlow` (`Torso`), `StaffGlow` (`LeftArm`, `#A45BFF`) |
| **`ShardStrider`** | Blink-step skirmisher (shard vanes + twin blades) | F55–F72 | `2,960 / 3,500` | 4 × 256×256 PNG | `#7B5BC4` | Split `LeftBladeGlow`/`RightBladeGlow` (`LeftArm`/`RightArm`, `#A45BFF`) |

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art07_batch8.py
python3 assets/blender/gemini/art07_batch8_enemies.py --enemy all --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_batch8_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_batch8 --seed 2026
```
