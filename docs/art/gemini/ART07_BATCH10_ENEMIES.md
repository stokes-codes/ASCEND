# ART-07 Batch 10 — Fallen Kingdom (F76–F100) Batch 1 (`OathbreakerKnight`, `DecreeHerald`, `CrownlessScout`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> First **Fallen Kingdom (F76–F100)** batch from **ART-07 Roster Plan (`#125`)** on the single-source `PART_SHAPES` architecture (`#126`–`#168`): tarnished monumental iron/marble (`#393B47`, `#5C6170`), pale stone trim (`#9BA7BD`), The Uncrowned tell tint (`#B8D4FF`), cool-steel chest core (`#78A0FF`), strictly `containsFalseSummitReveal = false`, and zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch10-fallen-kingdom-1` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch10_enemies.py`
  - `assets/blender/gemini/validate_art07_batch10.py`
  - `docs/art/gemini/ART07_BATCH10_ENEMIES.md`

---

## 1. Included Enemies (3 Contrasting Fallen Kingdom Silhouettes)

*(Handedness: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `LeftArm` `X < 0` = game `RightArm`, and Blender `RightArm` `X > 0` = game `LeftArm`.)*

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Exposed `Chest` Core (`parent=Torso`) | Exposed Tell Glow (`#FFFFFF`) |
|---|---|---|---:|---:|---|---|
| **`OathbreakerKnight`** | Melee multi-beat (torn mantle + broadsword) | F76–F88 | `3,000 / 3,500` | 4 × 256×256 PNG | `#78A0FF` | `BladeGlow` (`LeftArm`, `#B8D4FF`) |
| **`DecreeHerald`** | Banner-sigil caster (dorsal arch + staff) | F78–F92 | `3,050 / 3,500` | 4 × 256×256 PNG | `#78A0FF` | Split `LeftArchGlow`/`RightArchGlow` (`Torso`), `StaffGlow` (`LeftArm`, `#B8D4FF`) |
| **`CrownlessScout`** | Twin-dagger skirmisher (cloak strips + daggers) | F80–F96 | `2,960 / 3,500` | 4 × 256×256 PNG | `#78A0FF` | Split `LeftDaggerGlow`/`RightDaggerGlow` (`LeftArm`/`RightArm`, `#B8D4FF`) |

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art07_batch10.py
python3 assets/blender/gemini/art07_batch10_enemies.py --enemy all --print-blockout-json
```
