# ART-08I — Forgotten Depths (F6–F25) Four Whole Special Rooms (V3)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — V3 VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 REVIEW.**
> Upgraded to the V3 bar from Claude's `#8228696677` review: **4 distinct non-repeating shapes**, airtight wall-to-roof overlap (`+2.4..+2.8` studs vertically + full XY roof coverage, intentional framed sky-slit only in `BrokenRoof`), `8` seamless `256×256` PBR PNGs/room (`4×2` bigger ashlar walls, thin `0.026` irregular floor slabs `mat_idx=3` w/ zero floor emissives, dedicated riveted iron-plate roof `mat_idx=4`), `Room` + `RoofVisual` GLBs, box `collisionProxies`, `1S+4U` `lights` data, `>= 10.0`-stud walkable corridor.

- **Owner:** ASCEND Gemini (`ART-08I`)
- **Branch:** `feature/gemini-art08i-depths-special-rooms` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art08i_depths_special_rooms.py`
  - `assets/blender/gemini/validate_art08i_depths_special_rooms.py`
  - `docs/art/gemini/ART08I_DEPTHS_SPECIAL_ROOMS.md`

## Included Special Rooms (V3 — Realm 1 Forgotten Depths F6–F25)

| Room ID | Unique Shape | Dims (`W×D×H`) | Exact Tris (`Room+Roof`) | 8-PNG Albedo Luma (`main/trim/floor/roof`) | Key Feature |
|---|---|---|---:|---|---|
| `f6_25_slag_bridge` | `Bridge` | `52×96×30` | **`4,400`** (`4,144+256`) | `85 / 123 / 98 / 64` | 22-stud bridge, under-bridge piers, chained bollards, North slag-pour spout + hoists |
| `f6_25_kiln_stair_hall` | `StairHall` | `70×94×32` | **`2,128`** (`1,932+196`) | `84 / 131 / 95 / 66` | Split terrace (`+4.0`), triple ramps, flanking braziers, framed belfry bell + clapper + chains |
| `f6_25_ash_well_rotunda` | `Round16Well` | `86×86×32` | **`3,680`** (`1,964+1,716`) | `95 / 136 / 95 / 63` | **True 16-sided round rotunda**, circular domed iron-plate roof, flush radial grate, 8 piers & chandelier |
| `f6_25_broken_kiln_roof` | `BrokenRoof` | `78×88×32` | **`1,496`** (`1,144+352`) | `89 / 129 / 95 / 62` | Framed open sky-slit w/ N/S headers & jagged ribs, NW fallen crane + slag-pot, SE girder rubble |

## Commands
```sh
python3 assets/blender/gemini/validate_art08i_depths_special_rooms.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art08i_depths_special_rooms.py -- \
  --room all --out-dir /tmp/ascend-test/art08i_depths_special_rooms --seed 2026
```
