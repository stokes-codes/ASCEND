# ART-07 Batch 9 — Shattered Realm (F51–F75) Batch 2 (`KeystoneGuard`, `MortarBinder`, `RiftTiller`, Elite `SurveyorArchon`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Completes all **7 / 7 Shattered Realm (F51–F75)** archetypes from **ART-07 Roster Plan (`#125`)** on the single-source `PART_SHAPES` architecture (`#126`–`#167`): obsidian masonry slabs, stitched violet seams (`#7B5BC4`), pale slate trim (`#9A9FB0`), Riftmason tell tint (`#A45BFF`), split untextured tell glows, 3D OBB SAT checks, and zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch9-shattered-realm-2` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch9_enemies.py`
  - `assets/blender/gemini/validate_art07_batch9.py`
  - `docs/art/gemini/ART07_BATCH9_ENEMIES.md`

---

## 1. Included Enemies (Final 4 Shattered Realm Silhouettes)

*(Handedness: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `LeftArm` `X < 0` = game `RightArm`, and Blender `RightArm` `X > 0` = game `LeftArm`.)*

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Exposed `Chest` Seam (`parent=Torso`) | Exposed Tell Glow (`#FFFFFF`) |
|---|---|---|---:|---:|---|---|
| **`KeystoneGuard`** | Shield guardian (pillar shield + chisel mace) | F54–F70 | `2,960 / 3,500` | 4 × 256×256 PNG | `#7B5BC4` | `ShieldGlow` (`RightArm`), `MaceGlow` (`LeftArm`, `#A45BFF`) |
| **`MortarBinder`** | Support (twin dorsal mortar slabs) | F56–F72 | `2,620 / 3,500` | 4 × 256×256 PNG | `#7B5BC4` | Split `LeftSlabGlow` / `RightSlabGlow` (`Torso`, `#A45BFF`) |
| **`RiftTiller`** | Area-control (fracture spade + cairn rack) | F57–F74 | `3,060 / 3,500` | 4 × 256×256 PNG | `#7B5BC4` | `SpadeGlow` (`LeftArm`, `#A45BFF`) |
| **`SurveyorArchon`** | **Elite / Miniboss** (3 arch-fins + rule staff) | **F60, F70** | `4,120 / 4,500` | 4 × 256×256 PNG | `#7B5BC4` | Split `LeftArchGlow` / `CenterArchGlow` / `RightArchGlow` (`Torso`), `RuleGlow` (`LeftArm`, `#A45BFF`) |

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art07_batch9.py
python3 assets/blender/gemini/art07_batch9_enemies.py --enemy all --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_batch9_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_batch9 --seed 2026
```
