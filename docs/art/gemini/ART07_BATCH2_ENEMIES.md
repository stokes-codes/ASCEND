# ART-07 Batch 2 — Procedural Enemy Generators (`SootCleaver`, `AshBellCantor`, `GrateBulwark`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Matches **ART-07 Roster Plan (`#125`)** Forgotten Depths (F6–F25) archetypes and incorporates every lesson from Original Astra's `#126` review (`#8206574018`): single-source `PART_SHAPES`, exact pre-bevel rotated shape bounds, `plannedWeldOffsetFromParentLimbRoblox`, `accessoryPivotMinusParentPivotRoblox`, zero self-parenting `Chest`, exposed tell surfaces, and zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch2-enemies` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch2_enemies.py`
  - `assets/blender/gemini/validate_art07_batch2.py`
  - `docs/art/gemini/ART07_BATCH2_ENEMIES.md`

---

## 1. Included Enemies (3 Contrasting Forgotten Depths Silhouettes)

*(Handedness: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `LeftArm` `X < 0` = game `RightArm`, and Blender `RightArm` `X > 0` = game `LeftArm`.)*

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Exposed `Chest` (`parent=Torso`) | Exposed Tell Glow (`#FFFFFF`) |
|---|---|---|---:|---:|---|---|
| **`SootCleaver`** | Melee pursuer (butcher cleaver) | F6–F14 | `2,740 / 3,500` | 4 × 256×256 PNG | `#B8491C` | `WeaponGlow` (`LeftArm`) |
| **`AshBellCantor`** | Ranged caster (belfry stave + bell) | F7–F18 | `2,920 / 3,500` | 4 × 256×256 PNG | `#8F62C8` | `BellGlow` (`HangingBell` → `LeftArm`, tint `#9822FF`) |
| **`GrateBulwark`** | Shield guardian (curved grate shield) | F8–F17 | `3,120 / 3,500` | 4 × 256×256 PNG | `#4B7AA8` | `ShieldGlow` (`RightArm`, tint `#18D6B0`) |

---

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art07_batch2.py
python3 assets/blender/gemini/art07_batch2_enemies.py --enemy all --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_batch2_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_batch2 --seed 2026
```
