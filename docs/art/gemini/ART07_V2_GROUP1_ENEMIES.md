# ART-07 V2 Group 1 — Sculpted Monsters (`SootCleaver`, `BrazierAcolyte`, `GrateBulwark`, `SlagSower`)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> First post-approval batch per Joshua & Claude's `#8226770297` ("Yes, use them" on `#171 @ 75d60c8`). Matches the exact Hero V2 file format, exact preserved `#126`/`#161`/`#162` part names/parents/pivots, outward winding, `<= 3,500` triangles each, `-Y` facing, and lighter readable seamless PBR textures.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-v2-group1-depths` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_v2_group1_enemies.py`
  - `assets/blender/gemini/validate_art07_v2_group1.py`
  - `docs/art/gemini/ART07_V2_GROUP1_ENEMIES.md`

---

## 1. Included Sculpted Silhouettes (F6–F25 — Attacks Already in `DepthsTuning.luau`)

| Enemy | One Big Idea / Stance | Strike Glow (`#FFFFFF`) | Dims (`W×D×H`) | Exact Tris / Cap | Albedo Luma |
|---|---|---|---|---:|---|
| **`SootCleaver`** | Broad hunched slaughter-hollow dragging a colossal serrated butcher cleaver w/ tip ring & meat-hook wrist chain; asymmetric wide stance | `WeaponGlow` (`LeftArm` → game `RightArm`, tint `#E21E34`) | `3.92×5.01×6.38` | **`2,162 / 3,500`** | `97 / 159` |
| **`BrazierAcolyte`** | Tall slender robed penitent bent under a grand curved ox-bow shoulder yoke holding twin hollow 3-chain hanging fire cages | `LeftBrazierGlow` / `RightBrazierGlow` (`LeftBrazier`/`RightBrazier`, tint `#9822FF`) | `5.49×1.72×6.96` | **`3,204 / 3,500`** | `112 / 167` |
| **`GrateBulwark`** | Squat fortress carapace behind a towering arched furnace-grate tower shield w/ 5 real open vertical bars, stud rivets, anchor chains & crenellated ram spikes | `ShieldGlow` (`RightArm` → game `LeftArm`, tint `#18D6B0`) | `6.05×3.06×7.18` | **`2,710 / 3,500`** | `101 / 168` |
| **`SlagSower`** | Stooped foundryman w/ huge diagonal riveted slag-crucible barrel tank, boiler valve wheels, dorsal flue & overflowing long-handle pouring ladle | `LadleGlow` (`LeftArm` → game `RightArm`, tint `#FF5C1C`) | `3.99×6.41×6.00` | **`2,298 / 3,500`** | `111 / 160` |

## 2. Commands
Offline validation:
```sh
python3 assets/blender/gemini/validate_art07_v2_group1.py
python3 assets/blender/gemini/art07_v2_group1_enemies.py --enemy all --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_v2_group1_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_v2_group1 --seed 2026
```
