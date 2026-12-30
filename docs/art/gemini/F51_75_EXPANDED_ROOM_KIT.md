# ART-08E — Shattered Realm (F51–F75) Expanded 24-Piece Modular Room Kit & 5 Moods

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Meets Item 3 of `#8212891710`: distinct fractured-masonry, surveyor-plumbline & floating-keystone geometry (**NOT forge or mirror pieces**) across **24 grid-snapping (4-stud) pieces**, **5 landmarks**, **2 light sources**, and **5 distinct lighting moods**.

- **Owner:** ASCEND Gemini (`ART-08E`)
- **Branch:** `feature/gemini-art08-f51-75-expanded-kit` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f51_75_expanded_kit.py`
  - `assets/blender/gemini/validate_f51_75_expanded.py`
  - `docs/art/gemini/F51_75_EXPANDED_ROOM_KIT.md`

---

## 1. Piece Roster (24 Pieces — Distinct Shattered Realm Silhouettes)
- **Walls (5):** `wall_ashlar_rift`, `wall_surveyor_gauge`, `wall_keystone_bay`, `wall_sheared_breach`, `wall_rift_arch` (`4.4W × 8.0H` corbelled portal)
- **Floors (5):** `floor_shifted_slab`, `floor_survey_grid`, `floor_rift_channel`, `floor_chasm_grate` (concentric radial grate), `stair_2stud_offset` (4 cantilevered treads)
- **Columns (3):** `col_surveyor_pillar`, `col_floating_keystone`, `col_plumb_column` (hanging plumb-bob chain)
- **Cover (4, 2.6–3.7H):** `cover_datum_block`, `cover_fallen_lintel`, `cover_transit_table`, `cover_wedge_barricade`
- **Landmarks (5):** `landmark_rift_obelisk`, `landmark_suspended_arch`, `landmark_collapsed_viaduct`, `landmark_plumbline_frame`, `landmark_monolith_altar`
- **Lights (2, untextured `#FFFFFF` `LightCore`):** `light_plumb_sconce`, `light_beacon_pylon`

## 2. Five Color & Lighting Moods
| Mood ID | Floors | Wall Tint | Fog Color | Fog End | Light Color |
|---|---|---|---:|---:|---|
| `fractured_ledge` | 51–55 | `#7F8496` | `#262536` | `160` | `#B8A4E6` |
| `plumbline_shaft` | 56–60 | `#788092` | `#222434` | `145` | `#9EB8DE` |
| `suspended_span` | 61–65 | `#88809C` | `#2C243D` | `170` | `#C6A4F0` |
| `seam_cistern` | 66–70 | `#737A8A` | `#1F2430` | `140` | `#8EB6D6` |
| `keystone_chasm` | 71–75 | `#8B82A2` | `#2E2240` | `165` | `#CEAEF8` |

## 3. Commands
```sh
python3 assets/blender/gemini/validate_f51_75_expanded.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f51_75_expanded_kit.py -- \
  --out-dir /tmp/ascend-test/f51_75_expanded --seed 2026
```
