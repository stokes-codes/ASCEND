# ART-08D — Crimson Abyss (F26–F50) Expanded 24-Piece Modular Room Kit & 5 Moods

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Meets Item 3 of `#8212891710`: distinct gothic-mirror & cathedral-glass geometry (**NOT recolored forge pieces**) across **24 grid-snapping (4-stud) pieces**, **5 landmarks**, **2 light sources**, and **5 distinct lighting moods**.

- **Owner:** ASCEND Gemini (`ART-08D`)
- **Branch:** `feature/gemini-art08-f26-50-expanded-kit` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f26_50_expanded_kit.py`
  - `assets/blender/gemini/validate_f26_50_expanded.py`
  - `docs/art/gemini/F26_50_EXPANDED_ROOM_KIT.md`

---

## 1. Piece Roster (24 Pieces — Distinct Crimson Abyss Silhouettes)
- **Walls (5):** `wall_lancet_pane`, `wall_mirrored_rib`, `wall_rose_window`, `wall_shattered_pane`, `wall_pointed_arch` (`4.4W × 8.2H` pointed ogive doorway)
- **Floors (5):** `floor_checker_marble` (45° diamond inlay), `floor_vein_trim`, `floor_mirror_hex`, `floor_glass_grate` (diagonal X-lattice), `stair_2stud_swept` (`4W × 4D × 2.1H`, 4 risers + cheek curbs)
- **Columns (3):** `col_clustered_pier`, `col_shattered_spire`, `col_ribbon_banner`
- **Cover (4, 2.5–3.8 studs H):** `cover_mirror_pew`, `cover_shard_cluster`, `cover_lectern_plinth`, `cover_reliquary_rail`
- **Landmarks (5):** `landmark_grand_mirror`, `landmark_glass_organ`, `landmark_crimson_font`, `landmark_fallen_rose`, `landmark_veiled_throne`
- **Lights (2, untextured `#FFFFFF` `LightCore`):** `light_lancet_sconce`, `light_prism_candelabra`

## 2. Five Color & Lighting Moods
| Mood ID | Floors | Wall Tint | Fog Color | Fog End | Light Color |
|---|---|---|---:|---:|---|
| `rose_vestibule` | 26–30 | `#987A88` | `#32202B` | `160` | `#E8A0BC` |
| `ruby_gallery` | 31–35 | `#9C6E76` | `#381C24` | `145` | `#E88296` |
| `pale_reflection` | 36–40 | `#8C849A` | `#2A2438` | `155` | `#C9B8E8` |
| `stained_transept` | 41–45 | `#947284` | `#301E2E` | `140` | `#DE8AB6` |
| `glass_sanctum` | 46–50 | `#A48494` | `#342030` | `165` | `#F0A4C4` |

## 3. Commands
```sh
python3 assets/blender/gemini/validate_f26_50_expanded.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f26_50_expanded_kit.py -- \
  --out-dir /tmp/ascend-test/f26_50_expanded --seed 2026
```
