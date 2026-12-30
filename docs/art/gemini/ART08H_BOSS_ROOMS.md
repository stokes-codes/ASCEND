# ART-08H — Four Complete Standalone Boss Rooms (`F25`, `F50`, `F75`, `F100`)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Whole rooms designed per Joshua & Claude's `#8226770297` ("design whole rooms, not only pieces"): separate `Room` & `RoofVisual` GLBs, simple box `collisionProxies` (excluded from GLB), structured `lights` data, `entryPoint` / `bossFocalCenter` / `northGate` markers, flat open combat circle `>= 64` studs across, walkable path `>= 10` studs wide, and zero floor warning marks.

- **Owner:** ASCEND Gemini (`ART-08H` / `VFX-01`)
- **Branch:** `feature/gemini-art08h-boss-rooms-f25-100` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art08h_boss_rooms.py`
  - `assets/blender/gemini/validate_art08h_boss_rooms.py`
  - `docs/art/gemini/ART08H_BOSS_ROOMS.md`

---

## 1. Included Boss Rooms

| Room ID | Floor / Boss | Dims (`W×D×H`) | Clear Open Dia | Exact Tris (`Room+Roof`) | Albedo Luma | Unforgettable Centerpiece | `containsFalseSummitReveal` |
|---|---|---|---:|---:|---|---|---|
| `f25_cinderlock_foundry` | F25 `Cinderlock` | `96×96×30` | **`74.0`** | **`3,956`** (`2,816+1,140`) | `91 / 122` | Colossal hooded Titan Blast Furnace & chained anvil hearth | `false` |
| `f50_glasscrown_rotunda` | F50 `Glasscrown` | `98×94×32` | **`76.6`** | **`4,932`** (`3,440+1,492`) | `99 / 156` | Shattered cathedral mirror apse & spoked rose-window organ | `false` |
| `f75_riftmason_orrery` | F75 `Riftmason` | `96×98×34` | **`78.4`** | **`2,968`** (`2,548+420`) | `98 / 150` | Broken plumbline arch framing concentric astrolabe rings & floating keystone | `false` |
| `f100_uncrowned_colonnade` | F100 `The Uncrowned` | `92×100×36` | **`69.4`** | **`3,836`** (`2,444+1,392`) | `125 / 176` | Empty fractured marble dais-arch beneath a giant split broken crown | **`false`** |

## 2. Commands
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
