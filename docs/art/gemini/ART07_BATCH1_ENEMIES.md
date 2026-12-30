# ART-07 Batch 1 — Procedural Enemy Generators (`CinderHound`, `BrazierAcolyte`, `IroncladFlayer`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Blender is not installed on the authoring Mac (`blender` CLI and `/Applications/Blender.app` absent).
> Offline plain-Python AST, `PART_SHAPES` bounds, clearance, split-glow, PNG, pivot, budget, and non-gold checks have passed; **no `.blend`, `.glb`, or renders have been generated yet.**
> Zero Creator Hub uploads, zero combat mechanics/hitboxes, zero production wiring.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch1-enemies` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch1_enemies.py`
  - `assets/blender/gemini/validate_art07_batch1.py`
  - `docs/art/gemini/ART07_BATCH1_ENEMIES.md`

---

## 1. Pre-Binding Review Fixes Applied (`#8206574018`)
1. **Single-source `PART_SHAPES`:** Both geometry builders and `blockout_summary()` read `PART_SHAPES` (exact rotated box + cylinder envelopes, `boundsBasis = "EXACT_PRE_BEVEL_ROTATED_SHAPE_BOUNDS"`). Manifest now emits `plannedWeldOffsetRoblox`, `plannedWeldOffsetFromParentLimbRoblox`, and `accessoryPivotMinusParentPivotRoblox`.
2. **No self-parenting `Chest`:** All three `Chest` meshes now attach to `parentLimb = "Torso"` while retaining `Chest` as the untextured tint target.
3. **Split & arm/brazier-bound tell glows:**
   - `IroncladFlayer`: split single `FlailGlow` into **`LeftFlailGlow`** (`LeftArm`) and **`RightFlailGlow`** (`RightArm`), protruding past the `0.86` flail heads (`0.94`).
   - `BrazierAcolyte`: gave **`LeftBrazier`** and **`RightBrazier`** independent pivots with split exposed **`LeftBrazierGlow`** / **`RightBrazierGlow`** (`r = 0.38 > cup 0.34`, open gap `Z = 3.73..4.01`).
4. **Exposed tell surfaces & yoke clearance:**
   - `CinderHound`: exposed `Chest` beneath ribcage (`minZ = 1.21 < Torso 1.39`), lowered bottom jaw to `Z = 1.54`, and exposed `JawGlow` outside muzzle sides (`X = ±0.38`) & front (`Y = -2.76`).
   - `BrazierAcolyte`: shifted `YokeFrame` crossbar & uprights behind `Head` (`Y = +0.68`, `minY = +0.50 > Head maxY = +0.43`, clear `+0.07`).
   - `BrazierAcolyte` attack text: replaced deprecated gold wording with violet **`#9822FF`**.

*(Handedness note: models face `-Y` in Blender and turn 180° around Y in-game to face `-Z`, so Blender `Left*` = game `Right*` and vice versa.)*

---

## 2. Included Enemies (3 Sharply Contrasting Silhouettes)

| Enemy | Archetype | Floors *(proposed)* | Envelope Cap | Packed Textures | Resting Chest Color | Exposed Untextured Tell Glows (`#FFFFFF`) |
|---|---|---|---|---:|---|---|
| **`CinderHound`** | Mobile skirmisher (quadruped) | F6–F12 | `2,580 / 3,500` | 4 × 256×256 PNG | `#B8491C` (`parent=Torso`) | `JawGlow` (`Head`) |
| **`BrazierAcolyte`** | Support (yoked twin braziers) | F8–F16 | `3,164 / 3,500` | 4 × 256×256 PNG | `#8F62C8` (`parent=Torso`) | `LeftBrazierGlow` (`LeftBrazier`), `RightBrazierGlow` (`RightBrazier`) |
| **`IroncladFlayer`** | Floor 10 Elite (twin flails) | F10 / F18 | `3,876 / 4,500` | 4 × 256×256 PNG | `#B8491C` (`parent=Torso`) | `LeftFlailGlow` (`LeftArm`), `RightFlailGlow` (`RightArm`) |

---

## 3. Verification & Headless Blender 5.3.1 Commands

### Offline validation (plain Python 3)
```sh
python3 assets/blender/gemini/validate_art07_batch1.py
python3 assets/blender/gemini/art07_batch1_enemies.py --enemy all --print-blockout-json
```

### Headless Blender 5.3.1 build
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_batch1_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_batch1 --seed 2026
```
