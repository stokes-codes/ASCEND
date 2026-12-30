# ART-08H — Four Complete Standalone Boss Rooms (`F25`, `F50`, `F75`, `F100`) — V3

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — V3 VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 REVIEW.**
> Addresses all 4 surgical fixes from Claude's `#8228696677` review of F25 V2 and unblocks F50/F75/F100 with **4 distinct non-repeating architectural plans**, airtight wall-to-roof overlap (`+2.4` to `+2.8` studs vertically + full XY roof coverage), `4×2` larger ashlar wall blocks (`main`), thin irregular `0.026`-joint floor slabs (`floor`, `mat_idx=3`, zero floor emissives), dedicated riveted/coffered `roof` material (`mat_idx=4`), flat open combat circle `>= 64` studs across, walkable path `>= 10` studs wide, and `containsFalseSummitReveal = false` on all 4 rooms (strictly including F100).

- **Owner:** ASCEND Gemini (`ART-08H` / `VFX-01`)
- **Branch:** `feature/gemini-art08h-boss-rooms-f25-100` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art08h_boss_rooms.py`
  - `assets/blender/gemini/validate_art08h_boss_rooms.py`
  - `docs/art/gemini/ART08H_BOSS_ROOMS.md`

---

## 1. Included Boss Rooms (4 Distinct Shapes — Zero Repeated Octagons)

| Room ID | Floor / Boss | Unique Plan (`shapeTag`) | Clear Open Dia | Exact Tris (`Room+Roof`) | 8-PNG Albedo Luma (`main/trim/floor/roof`) | Signature Centerpiece | `containsFalseSummitReveal` |
|---|---|---|---:|---:|---|---|---|
| `f25_cinderlock_foundry` | F25 `Cinderlock` | `ChamferedOctagon` | **`74.4`** | **`5,056`** (`2,960+2,096`) | `82 / 114 / 93 / 65` | North Titan Blast Furnace + **one-sided East colossal hanging molten crucible ladle** | `false` |
| `f50_glasscrown_rotunda` | F50 `Glasscrown` | `Round16Rotunda` | **`74.6`** | **`5,800`** (`3,952+1,848`) | `95 / 179 / 89 / 60` | True 16-sided glass cathedral rotunda, dome roof & spoked rose window | `false` |
| `f75_riftmason_orrery` | F75 `Riftmason` | `FracturedHexagon` | **`67.0`** | **`2,476`** (`2,284+192`) | `92 / 157 / 86 / 64` | Broken plumbline arch, concentric astrolabe rings & floating keystone; flat-topped hex roof aligned to walls | `false` |
| `f100_uncrowned_colonnade` | F100 `The Uncrowned` | `CruciformColonnade` | **`70.4`** | **`2,944`** (`1,648+1,296`) | `126 / 189 / 120 / 88` | Stepped cruciform pale-marble colonnade, barrel vault & empty dais | **`false`** |

## 2. V3 Fixes Applied per `#8228696677`

1. **Airtight wall-to-roof seal:** Walls extend `+2.4` to `+2.8` studs into each room's `RoofVisual` slab (`mat_idx=4`), and `validate_art08h_boss_rooms.py` enforces both vertical overlap (`> 1.0`) and full XY roof coverage over perimeter walls (fixed F75 flat-top hex alignment so zero corner sky slits remain).
2. **Bigger wall blocks + separate roof material (`8` PNGs/room at `256×256`):** Wall `main` switched to `4×2` ashlar blocks (~2× bigger); `roof` (`mat_idx=4`) exports dedicated riveted-plate / coffered-beam albedo & roughness PNGs (`std >= 8.0`, `edge_diff <= 10.0`, `luma >= 60`).
3. **Thinner irregular floor joints:** `floor` (`mat_idx=3`) uses `0.026` thin joints with varied slab widths (`row_cols = (2, 3, 2, 4)`) and **zero emissive faces**.
4. **Asymmetric Cinderlock icon:** Added a single-sided hanging molten-iron crucible ladle & crane boom strictly **East** of F25's north furnace apse.

## 3. Commands
Offline validation:
```sh
python3 assets/blender/gemini/validate_art08h_boss_rooms.py
python3 assets/blender/gemini/art08h_boss_rooms.py --room all --print-layout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art08h_boss_rooms.py -- \
  --room all --out-dir /tmp/ascend-test/art08h_boss_rooms --seed 2026
```
