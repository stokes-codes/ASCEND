# ART-07 V2 Group 4 — Shattered Realm (F51–F75) Seven Sculpted Monsters

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 REVIEW.**
> Applies all approved lessons from `#183`/`#185`/`#187`: zero pointed hoods, 7 distinct non-barrel torsos, **`14/14` arms solidly socketed (`<= -0.15` inside torso) + flared cuffs & clenched gauntlets**, cracked slate-obsidian walls w/ `#A45BFF` violet fracture veins + weathered surveyor brass trim (`#BFA97E`–`#D2BC90`), and 100% exact `#167`/`#168` part/parent/pivot contracts.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-v2-group4-shattered-realm` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_v2_group4_shattered_enemies.py`
  - `assets/blender/gemini/validate_art07_v2_group4_shattered.py`
  - `docs/art/gemini/ART07_V2_GROUP4_SHATTERED_ENEMIES.md`

## Included Sculpted Silhouettes (7 Enemies — `<= 3,500` Tris)

| Enemy | Parts | Dims (`W×D×H`) | Exact Tris / Cap | Albedo Luma (`main / trim`) |
|---|---:|---|---:|---|
| **`SeamCutter`** | `10` | `3.52×5.53×6.97` | **`1,620 / 3,500`** | `99 / 177` |
| **`PlumblineCaster`** | `12` | `2.83×2.41×6.96` | **`1,544 / 3,500`** | `101 / 181` |
| **`ShardStrider`** | `12` | `2.70×5.18×6.20` | **`1,224 / 3,500`** | `96 / 172` |
| **`KeystoneGuard`** | `11` | `5.01×2.31×6.95` | **`1,216 / 3,500`** | `98 / 182` |
| **`MortarBinder`** | `10` | `3.23×1.99×7.12` | **`1,032 / 3,500`** | `102 / 176` |
| **`RiftTiller`** | `10` | `4.20×6.14×6.96` | **`1,276 / 3,500`** | `93 / 172` |
| **`SurveyorArchon`** *(Elite)* | `13` | `4.36×3.38×9.73` | **`1,464 / 3,500`** | `101 / 190` |

**Blender 5.3.1 look note fix (`#8231292057`):** replaced blotchy trim noise with sleek low-noise brushed brass/metal (`Metallic = 0.82`) + smooth lighter bevel edge highlights (`std=18.40, ed=0.20` albedo; `mean=85.0, std=13.41, ed=0.02` roughness on `seam_cutter`).
