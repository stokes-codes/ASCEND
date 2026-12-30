# ART-07 Batch 11 — Fallen Kingdom (F76–F100) Batch 2 (`ThroneWarden`, `BannerSquire`, `CenserSeneschal`, Elite `RegentHollow`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Completes all **7 / 7 Fallen Kingdom (F76–F100)** archetypes AND the entire **35 / 35 F6–F100 enemy roster (`#125`)** on the single-source `PART_SHAPES` architecture (`#126`–`#169`): tarnished monumental iron/marble (`#393B47`, `#5C6170`), pale stone trim (`#9BA7BD`), cool-steel chest core (`#78A0FF`), Uncrowned tell tint (`#B8D4FF`), strictly `containsFalseSummitReveal = false`, and zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch11-fallen-kingdom-2` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch11_enemies.py`
  - `assets/blender/gemini/validate_art07_batch11.py`
  - `docs/art/gemini/ART07_BATCH11_ENEMIES.md`

---

## 1. Included Enemies (Final 4 Archetypes of the 35-Enemy Roster)

*(Handedness: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `LeftArm` `X < 0` = game `RightArm`, and Blender `RightArm` `X > 0` = game `LeftArm`.)*

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Exposed `Chest` Core (`parent=Torso`) | Exposed Tell Glow (`#FFFFFF`) |
|---|---|---|---:|---:|---|---|
| **`ThroneWarden`** | Shield guardian (kite shield + halberd) | F82–F96 | `3,060 / 3,500` | 4 × 256×256 PNG | `#78A0FF` | `ShieldGlow` (`RightArm`), `HalberdGlow` (`LeftArm`, `#B8D4FF`) |
| **`BannerSquire`** | Support (twin dorsal pennants) | F84–F98 | `2,620 / 3,500` | 4 × 256×256 PNG | `#78A0FF` | Split `LeftBannerGlow` / `RightBannerGlow` (`Torso`, `#B8D4FF`) |
| **`CenserSeneschal`** | Area-control (pendulum censer) | F86–F99 | `3,000 / 3,500` | 4 × 256×256 PNG | `#78A0FF` | `CenserGlow` (`LeftArm`, `#B8D4FF`) |
| **`RegentHollow`** | **Elite / Miniboss** (3 crown-fins + greatsword) | **F85, F95** | `4,120 / 4,500` | 4 × 256×256 PNG | `#78A0FF` | Split `Left/Center/RightFinGlow` (`Torso`), `GreatswordGlow` (`LeftArm`, `#B8D4FF`) |

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art07_batch11.py
python3 assets/blender/gemini/art07_batch11_enemies.py --enemy all --print-blockout-json
```
