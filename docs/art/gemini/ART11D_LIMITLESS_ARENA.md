# ART-11D — LIMITLESS Endless Survival Arena

- **Author:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Specs:** Owner `#8241035982` · Claude `#8241065977` (Order D)
- **Status:** `OFFLINE_PASS_UNTESTED_IN_BLENDER` (pure-Python verified; not yet executed in Blender 5.3.1 or Roblox Studio)
- **Coordinate System:** 1 stud = 1 unit, origin `(0,0,0)` center on floor, `+Y` up, north `-Z` (converted to Blender `(X,-Z,Y)` for exact `export_yup=True` identity).

## Contract Dimensions & Guarantees

- **Interior arena:** `100` wide (`X = -50..+50`) × `100` deep (`Z = -50..+50`), ruined monumental perimeter walls `26` high (`Y = 0..26`, jagged battlements `Y = 20..26`, open endless sky).
- **Flat dark basalt floor:** Top strictly at `Y = 0.0`, validated mean luminance **`36.4 / 255`** (`<= 70` target — zero bright/white floor so combat warnings remain unmistakable at all graphics settings).
- **Clear center combat radius:** **ZERO solid geometry within `42.0` studs** of `(0,0,0)` above `Y > 0.01`.
- **Camera clearance:** Wall pilasters protrude `1.15` st inward (`<= 1.40` hard cap, inside `room_camera.luau` `1.60` limit); all `HighOnly` wall pieces strictly `<= 1.36` st.
- **8 Enemy Entrances:** Flush non-solid recessed rings (`Y = -0.02..0.00`, `hasCollision = false`) on circle `r = 38.0`, every `45°` starting at north `(0, 0, -38)`.
- **Player Start:** `(0, 0, 0)`.

## Assets (`2,272` total tris + `7` seamless `256×256` PBR PNGs)

| `assetId` | Tier | Collision | Tris / Cap | Notes |
| --- | --- | --- | ---: | --- |
| `limitless_floor` | `Baseline` | `true` | `16 / 32` | `isFloorOverlay=false`, `castShadow=false`, `reveal=false` |
| `limitless_walls` | `Baseline` | `true` | `768 / 820` | `isFloorOverlay=false`, `castShadow=false`, `reveal=false` |
| `limitless_spawn_rings` | `Baseline` | `false` | `1280 / 1400` | `isFloorOverlay=false`, `castShadow=false`, `reveal=false` |
| `limitless_high_wall_relief` | `HighOnly` | `false` | `80 / 120` | `isFloorOverlay=false`, `castShadow=false`, `reveal=false` |
| `limitless_high_sconce_brazier` | `HighOnly` | `false` | `48 / 80` | `isFloorOverlay=false`, `castShadow=false`, `reveal=false` |
| `limitless_high_broken_crown` | `HighOnly` | `false` | `80 / 120` | `isFloorOverlay=false`, `castShadow=false`, `reveal=false` |

## Presets (For Claude's Low / Standard / High Integration)

- **Low / Standard:** Baseline `limitless_floor` + `limitless_walls` + `limitless_spawn_rings` only (`0` `HighOnly` meshes, `0` accent lights).
- **High (opt-in):** Adds `HighOnly` wall reliefs, sconce braziers & broken crown trims + `<= 4` unshadowed `PointLight`s (`#E04A7A`, range `14` st, brightness `1.15`).

## 8 Enemy Spawn Coordinates (`r = 38.0`)

| Index | Angle from North (`-Z`) | Game Position `(X, Y, Z)` |
| ---: | ---: | --- |
| `0` | `0°` | `(0.0, 0.0, -38.0)` |
| `1` | `45°` | `(26.87, 0.0, -26.87)` |
| `2` | `90°` | `(38.0, 0.0, -0.0)` |
| `3` | `135°` | `(26.87, 0.0, 26.87)` |
| `4` | `180°` | `(0.0, 0.0, 38.0)` |
| `5` | `225°` | `(-26.87, 0.0, 26.87)` |
| `6` | `270°` | `(-38.0, 0.0, 0.0)` |
| `7` | `315°` | `(-26.87, 0.0, -26.87)` |

## Commands
```bash
python3 assets/blender/gemini/validate_art11d_limitless_arena.py
python3 assets/blender/gemini/art11d_limitless_arena.py --print-manifest-json
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art11d_limitless_arena.py -- \
  --out-dir /tmp/ascend-test/art11d_limitless_arena --seed 2026
```

## Asset Provenance
100% original procedurally generated meshes and seamless PBR textures authored by ASCEND Gemini (`art11d_limitless_arena.py`). Zero third-party assets, zero uploads, zero paid assets.
