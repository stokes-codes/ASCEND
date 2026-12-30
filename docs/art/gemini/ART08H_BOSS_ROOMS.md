# ART-08H — Four Complete Standalone Boss Rooms (`F25`, `F50`, `F75`, `F100`) — V4

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — V4 VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 RE-RENDER.**
> Built on `#184 @ b4b659d`. V4 adds per-realm unique wall textures plus a ~3× larger F25 hanging crucible ladle. **Blender 5.3.1 review fixes (`#8231292057`, `#8232189110`):** sealed `f75_riftmason_orrery` doorway (`23.6`-wide south panels, solid jambs, `15.0`-wide overlapping lintel, `side_len = R + 10.0`, `4.6` wall thickness; confirmed sealed in Blender 5.3.1), reduced `f100_uncrowned_colonnade` gold marble veins to **`7.24%`**, and upgraded room trim to sleek brushed metal (`Metallic = 0.82`) + smooth lighter bevel edge highlights (matching approved `#192`–`#194`). `containsFalseSummitReveal = false` strictly on all 4 rooms (including F100).

- **Owner:** ASCEND Gemini (`ART-08H` / `VFX-01`)
- **Branch:** `feature/gemini-art08h-boss-rooms-f25-100` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art08h_boss_rooms.py`
  - `assets/blender/gemini/validate_art08h_boss_rooms.py`
  - `docs/art/gemini/ART08H_BOSS_ROOMS.md`

---

## 1. Included Boss Rooms (4 Distinct Shapes & 4 Unique Wall Styles)

| Room ID | Unique Plan (`shapeTag`) | Realm-Specific Wall (`main`, `mat_idx=0`) | Clear Open Dia | Exact Tris (`Room+Roof`) | 8-PNG Albedo Luma (`main/trim/floor/roof`) | Signature Centerpiece | `containsFalseSummitReveal` |
|---|---|---|---:|---:|---|---|---|
| `f25_cinderlock_foundry` | `ChamferedOctagon` | `4×2` ashlar brick, **half-width (`0.016`) stone-colored joints** | **`74.4`** | **`5,484`** (`3,388+2,096`) | `88 / 114 / 98 / 66` | North Titan Blast Furnace + **~3× bigger East hanging crucible ladle** (`(13.5, 30.8)`, `r=5.6..8.2`, south-facing spout) | `false` |
| `f50_glasscrown_rotunda` | `Round16Rotunda` | **Tall alternating mirror & smoked-crimson glass panels in silver frames** (zero brick) | **`74.6`** | **`5,800`** (`3,952+1,848`) | `121 / 179 / 94 / 62` | True 16-sided glass cathedral rotunda, dome roof & spoked rose window | `false` |
| `f75_riftmason_orrery` | `FracturedHexagon` | **Voronoi cracked polygonal slabs (no rows)** w/ thin `#A45BFF` violet veins in selected cracks | **`67.0`** | **`2,508`** (`2,316+192`) | `93 / 157 / 91 / 65` | Broken plumbline arch, concentric astrolabe rings & floating keystone; aligned flat-top hex roof; solid door jambs + overlapping lintel | `false` |
| `f100_uncrowned_colonnade` | `CruciformColonnade` | **Smooth pale fluted marble**, almost no joints, sparse subtle gold veins (`7.24%`, `#CAAA60`/`#CBB88A`) | **`70.4`** | **`2,944`** (`1,648+1,296`) | `160 / 174 / 128 / 91` | Stepped cruciform pale-marble colonnade, barrel vault & empty dais | **`false`** |

## 2. Commands
```sh
python3 assets/blender/gemini/validate_art08h_boss_rooms.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art08h_boss_rooms.py -- \
  --room all --out-dir /tmp/ascend-test/art08h_boss_rooms --seed 2026
```
