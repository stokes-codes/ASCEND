# ART-08J — Crimson Abyss (F26–F50) Four Whole Special Rooms

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 REVIEW.**
> Built per Joshua & Claude's `#8226770297` & `#8229161429` rules: **realm-specific tall vertical mirror & smoked-crimson glass panel walls in silver frames (zero brick!)**, 4 completely distinct non-repeating shapes, airtight wall-to-roof overlap (`+2.4..+2.8` studs + full XY roof coverage), `8` seamless `256×256` PBR PNGs/room, `Room` + `RoofVisual` GLBs, box `collisionProxies`, `1S+4U` `lights`, `>= 10.0`-stud walkable corridor, zero floor emissives.

- **Owner:** ASCEND Gemini (`ART-08J`)
- **Branch:** `feature/gemini-art08j-crimson-special-rooms` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art08j_crimson_special_rooms.py`
  - `assets/blender/gemini/validate_art08j_crimson_special_rooms.py`
  - `docs/art/gemini/ART08J_CRIMSON_SPECIAL_ROOMS.md`

## Included Special Rooms (Realm 2 — Crimson Abyss F26–F50)

| Room ID | Unique Shape | Dims (`W×D×H`) | Exact Tris (`Room+Roof`) | 8-PNG Albedo Luma (`main/trim/floor/roof`) | Key Feature |
|---|---|---|---:|---|---|
| `f26_50_mirror_gallery` | `LongGallery` | `56×100×32` | **`1,990`** (`1,724+266`) | `121 / 202 / 87 / 74` | Arched silver mirror colonnade gallery + north broken vanity-rose arch |
| `f26_50_prism_cistern` | `SunkenBasin` | `76×92×32` | **`2,500`** (`1,092+1,408`) | `121 / 207 / 89 / 66` | Sunken glass cistern, 22-stud bridge, north prism spire shrine & hanging prism chandelier |
| `f26_50_shard_amphitheater` | `DShapedApse` | `86×86×32` | **`1,720`** (`1,380+340`) | `121 / 205 / 83 / 67` | Semicircular tiered D-shaped apse, ribbed glass half-dome & north organ pipes |
| `f26_50_stained_transept` | `CrossTransept` | `84×92×34` | **`1,492`** (`880+612`) | `121 / 208 / 84 / 72` | Cruciform lancet transept, vaulted crossing roof & suspended crimson-glass pendulum censer |

## Commands
```sh
python3 assets/blender/gemini/validate_art08j_crimson_special_rooms.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art08j_crimson_special_rooms.py -- \
  --room all --out-dir /tmp/ascend-test/art08j_crimson_special_rooms --seed 2026
```
