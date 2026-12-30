# ART-08I — Forgotten Depths (F6–F25) Four Whole Special Rooms

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> First realm set of 4 whole special rooms (16 total across 4 realms) per Joshua & Claude's `#8226770297`: separate `Room` + `RoofVisual` GLBs, simple box `collisionProxies`, `1S+4U` `lights` data, `entryPoint` + `northGate` markers, walkable path `>= 10.0` studs clear, zero floor warning marks, and seamless non-pillowing PBR PNGs.

- **Owner:** ASCEND Gemini (`ART-08I`)
- **Branch:** `feature/gemini-art08i-depths-special-rooms` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art08i_depths_special_rooms.py`
  - `assets/blender/gemini/validate_art08i_depths_special_rooms.py`
  - `docs/art/gemini/ART08I_DEPTHS_SPECIAL_ROOMS.md`

## Included Special Rooms (Realm 1 — Forgotten Depths F6–F25)

| Room ID | Shape | Dims (`W×D×H`) | Exact Tris (`Room+Roof`) | Albedo Luma | Key Feature |
|---|---|---|---:|---|---|
| `f6_25_slag_bridge` | `Bridge` | `52×96×28` | **`3,848`** (`3,592+256`) | `88 / 120` | 22-stud arched bridge, chained guardrails & north slag-pour spout |
| `f6_25_kiln_stair_hall` | `StairHall` | `70×94×30` | **`1,364`** (`1,168+196`) | `87 / 129` | Split two-level hall, 3 wide gentle ramps & hanging belfry bell |
| `f6_25_ash_well_rotunda` | `RoundWell` | `84×84×30` | **`3,280`** (`1,796+1,484`) | `94 / 133` | 8 octagonal piers, flush sealed matte center grate & cupola chandelier |
| `f6_25_broken_kiln_roof` | `BrokenRoof` | `78×88×30` | **`1,352`** (`1,032+320`) | `92 / 126` | Shattered sky-slit vault ribs & NW fallen crane counterweight |

## Commands
```sh
python3 assets/blender/gemini/validate_art08i_depths_special_rooms.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art08i_depths_special_rooms.py -- \
  --room all --out-dir /tmp/ascend-test/art08i_depths_special_rooms --seed 2026
```
