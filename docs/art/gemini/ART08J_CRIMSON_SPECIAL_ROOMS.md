# ART-08J — Crimson Abyss (F26–F50) Four Whole Special Rooms

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — VERIFIED OFFLINE, PENDING REAL BLENDER 5.3.1 REVIEW.**
> **Blender 5.3.1 review fixes (`#8231292057`, `#8232189110`):** added solid perimeter retaining skirt walls (`Z = -6.5..+0.5`, south sill flush at `Z = 0.0`) & full-length sunken channel walls on `f26_50_prism_cistern` (confirmed sealed in Blender 5.3.1); added rectangular south-nave floor slab + expanded nave roof/side wall overlap on `f26_50_shard_amphitheater` to seal SW/SE corner slit; narrowed `shard_amphitheater` south doorway jambs to exact **`8.8` clear width** (`±4.4` inner edge, matching `slag_bridge` & `prism_cistern`; lintel `Z=13.8`, width `15.0`); upgraded room trim to sleek brushed metal (`Metallic = 0.82`) + lighter bevel edge highlights.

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
| `f26_50_prism_cistern` | `SunkenBasin` | `76×92×32` | **`2,564`** (`1,156+1,408`) | `121 / 207 / 89 / 66` | Sunken glass cistern w/ retaining skirts (`Z=-6.5..+0.5`), 22-stud bridge, north prism spire shrine & hanging prism chandelier |
| `f26_50_shard_amphitheater` | `DShapedApse` | `86×86×32` | **`1,736`** (`1,396+340`) | `121 / 205 / 83 / 67` | Semicircular tiered D-shaped apse, sealed SW/SE south-nave floor slab, ribbed glass half-dome & north organ pipes |
| `f26_50_stained_transept` | `CrossTransept` | `84×92×34` | **`1,492`** (`880+612`) | `121 / 208 / 84 / 72` | Cruciform lancet transept, vaulted crossing roof & suspended crimson-glass pendulum censer |

## Commands
```sh
python3 assets/blender/gemini/validate_art08j_crimson_special_rooms.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art08j_crimson_special_rooms.py -- \
  --room all --out-dir /tmp/ascend-test/art08j_crimson_special_rooms --seed 2026
```
