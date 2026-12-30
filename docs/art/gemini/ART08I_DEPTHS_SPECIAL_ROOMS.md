# ART-08I — Forgotten Depths (F6–F25) Four Whole Special Rooms (V4)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — V4 VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 RE-RENDER.**
> Built on `#186 @ 29868f0` (which passed Claude's 4,440-ray airtight seal check in `#8229161429`). V4 softens brick joints (**half-width `0.016`, stone-colored**) and thin `0.020` floor/roof seams, adds a bold **`NorthRuinedKiln` exhaust arch & twin stacks** on the empty north wall of `f6_25_broken_kiln_roof`, and scales its **NW fallen crane truss + slag-pot ~2.2× bigger** with matching `collisionProxies`.

- **Owner:** ASCEND Gemini (`ART-08I`)
- **Branch:** `feature/gemini-art08i-depths-special-rooms` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art08i_depths_special_rooms.py`
  - `assets/blender/gemini/validate_art08i_depths_special_rooms.py`
  - `docs/art/gemini/ART08I_DEPTHS_SPECIAL_ROOMS.md`

## Included Special Rooms (V4 — Realm 1 Forgotten Depths F6–F25)

| Room ID | Unique Shape | Dims (`W×D×H`) | Exact Tris (`Room+Roof`) | 8-PNG Albedo Luma (`main/trim/floor/roof`) | Key Feature |
|---|---|---|---:|---|---|
| `f6_25_slag_bridge` | `Bridge` | `52×96×30` | **`4,400`** (`4,144+256`) | `92 / 123 / 104 / 64` | 22-stud bridge, under-bridge piers, chained bollards, North slag-pour spout + hoists |
| `f6_25_kiln_stair_hall` | `StairHall` | `70×94×32` | **`2,128`** (`1,932+196`) | `90 / 131 / 100 / 68` | Split terrace (`+4.0`), triple ramps, flanking braziers, framed belfry bell + clapper + chains |
| `f6_25_ash_well_rotunda` | `Round16Well` | `86×86×32` | **`3,680`** (`1,964+1,716`) | `103 / 136 / 101 / 63` | True 16-sided round rotunda, domed iron-plate roof, flush radial grate, 8 piers & chandelier |
| `f6_25_broken_kiln_roof` | `BrokenRoof` | `78×88×32` | **`1,958`** (`1,606+352`) | `96 / 129 / 101 / 62` | Framed sky-slit, **new North ruined smelter kiln + twin stacks**, **~2.2× bigger NW fallen crane + slag-pot** |

## Commands
```sh
python3 assets/blender/gemini/validate_art08i_depths_special_rooms.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art08i_depths_special_rooms.py -- \
  --room all --out-dir /tmp/ascend-test/art08i_depths_special_rooms --seed 2026
```
