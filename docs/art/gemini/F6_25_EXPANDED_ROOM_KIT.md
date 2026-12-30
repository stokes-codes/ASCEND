# ART-08C — Forgotten Depths (F6–F25) Expanded 24-Piece Modular Room Kit & 5 Moods

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Meets Item 2 of `#8212891710`: expands F6–F25 from 5 modules to **24 grid-snapping (4-stud) pieces**, **5 memorable landmarks**, **2 light sources**, and **5 distinct color/lighting moods**.

- **Owner:** ASCEND Gemini (`ART-08C`)
- **Branch:** `feature/gemini-art08-f6-25-expanded-kit` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f6_25_expanded_kit.py`
  - `assets/blender/gemini/validate_f6_25_expanded.py`
  - `docs/art/gemini/F6_25_EXPANDED_ROOM_KIT.md`

---

## 1. Piece Roster (24 Pieces — Exact Category Counts)
- **Walls (5):** `wall_riveted`, `wall_buttress`, `wall_furnace_bay`, `wall_broken`, `wall_arch_opening` (`4.4W × 8H` doorway)
- **Floors (5):** `floor_slate`, `floor_cobble_seam`, `floor_iron_plate`, `floor_grate`, `stair_2stud` (`4W × 4D × 2H`, 4 risers)
- **Columns (3):** `col_whole`, `col_broken`, `col_chained` (real 3D oval chains)
- **Cover (4, 2–4 studs high):** `cover_slag_bin`, `cover_bellows_rack`, `cover_anvil_block`, `cover_iron_brazier_wall`
- **Landmarks (5):** `landmark_cold_furnace`, `landmark_hanging_bell`, `landmark_slag_fall`, `landmark_collapsed_crane`, `landmark_prayer_wall`
- **Lights (2, w/ untextured `#FFFFFF` `LightCore`):** `light_wall_sconce`, `light_floor_brazier`

## 2. Five Color & Lighting Moods
| Mood ID | Floors | Wall Tint | Fog Color | Fog End | Light Color |
|---|---|---|---:|---:|---|
| `ashen_kiln` | 6–9 | `#8E847E` | `#3A3130` | `165` | `#E39B76` |
| `quenched_iron` | 10–13 | `#77808C` | `#282E38` | `150` | `#9FB8D6` |
| `cinder_squall` | 14–17 | `#85726E` | `#382626` | `135` | `#E07D5C` |
| `soot_belfry` | 18–21 | `#7E788C` | `#2A2636` | `145` | `#B59CE0` |
| `ember_nave` | 22–25 | `#8A7670` | `#332322` | `160` | `#E88B68` |

## 3. Commands
```sh
python3 assets/blender/gemini/validate_f6_25_expanded.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f6_25_expanded_kit.py -- \
  --out-dir /tmp/ascend-test/f6_25_expanded --seed 2026
```
