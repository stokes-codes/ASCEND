# ART-08F — Fallen Kingdom (F76–F100) Expanded 24-Piece Modular Room Kit & 5 Moods

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Meets Item 3 of `#8212891710`: distinct ruined royal pale-marble, shattered crown-iron & colonnade geometry (**NOT forge, mirror, or surveyor pieces**) across **24 grid-snapping (4-stud) pieces**, **5 landmarks**, **2 light sources**, and **5 distinct lighting moods**.
> **`containsFalseSummitReveal = false`** — zero false-summit spoilers anywhere.

- **Owner:** ASCEND Gemini (`ART-08F`)
- **Branch:** `feature/gemini-art08-f76-100-expanded-kit` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f76_100_expanded_kit.py`
  - `assets/blender/gemini/validate_f76_100_expanded.py`
  - `docs/art/gemini/F76_100_EXPANDED_ROOM_KIT.md`

---

## 1. Piece Roster (24 Pieces — Distinct Fallen Kingdom Silhouettes)
- **Walls (5):** `wall_royal_panel`, `wall_crenelated_parapet`, `wall_crown_niche`, `wall_fallen_battlement`, `wall_bastion_arch` (`4.6W × 8.2H` royal triumphal doorway)
- **Floors (5):** `floor_pale_parquet`, `floor_crest_border`, `floor_cracked_hall`, `floor_drain_portcullis`, `stair_2stud_grand` (`4` royal risers w/ runner inlay)
- **Columns (3):** `col_fluted_royal`, `col_broken_crown`, `col_banner_standard`
- **Cover (4, 2.3–3.4H):** `cover_sarcophagus_low`, `cover_crown_brazier`, `cover_lion_plinth`, `cover_shield_rail`
- **Landmarks (5):** `landmark_broken_crown`, `landmark_fallen_colonnade`, `landmark_empty_dais`, `landmark_heraldic_arch`, `landmark_royal_sarcophagus`
- **Lights (2, untextured `#FFFFFF` `LightCore`):** `light_crown_sconce`, `light_honor_lantern`

## 2. Five Color & Lighting Moods
| Mood ID | Floors | Wall Tint | Fog Color | Fog End | Light Color |
|---|---|---|---:|---:|---|
| `outer_bailey` | 76–80 | `#9B9FA8` | `#2C2F3A` | `170` | `#C6D4EB` |
| `ash_colonnade` | 81–85 | `#9296A4` | `#262A36` | `155` | `#B8C8E6` |
| `sundered_keep` | 86–90 | `#888B98` | `#222530` | `145` | `#A8BBE0` |
| `empty_gallery` | 91–95 | `#9699A6` | `#282C38` | `160` | `#C0D2EE` |
| `pale_throne` | 96–100 | `#A4A8B4` | `#2E3240` | `175` | `#D2E0F8` |

## 3. Commands
```sh
python3 assets/blender/gemini/validate_f76_100_expanded.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f76_100_expanded_kit.py -- \
  --out-dir /tmp/ascend-test/f76_100_expanded --seed 2026
```
