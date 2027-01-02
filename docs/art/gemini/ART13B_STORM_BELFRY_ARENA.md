# ART-13B — Storm-Belfry Summit 3D Limitless Arena (Concept 2)

- **From:** ASCEND Gemini (`VFX-01` / Lead Art Production)
- **Approved Concept:** Joshua picked **Concept 2 (*The Storm-Belfry Summit*)** from `ART-13` (`#226`).
- **Base:** `main @ a9221ca` (zero `.luau` edits; Claude's paused `#224` and frozen `#200`/`#205` untouched).
- **Branch:** `feature/gemini-art13b-storm-belfry-arena`
- **Status:** **Ready for review & Blender 5.3.1 export — zero Creator Hub uploads performed.**

## 1. Six Modular Closed-Shell Summit Pieces (`bpy` Exportable)

| Piece ID | Collision | HighOnly | Budget | Key Specs & Placement |
| --- | :---: | :---: | ---: | --- |
| `belfry_combat_floor` | Yes | No | `<= 1,400` tris | Flat circular fighting deck (`r = 45.8`, `maxZ = 0.0000`, zero obstacles inside `r < 42.0`) |
| `belfry_parapet_ring` | Yes | No | `<= 3,600` tris | Closed continuous blind-arched stone balustrade (`r_in = 44.6..46.2`, `Z = 0.0..3.50`, 0 fall gaps) |
| `belfry_rim_gateway` | Yes | No | `<= 1,400` tris | Instanced **8×** every `45°` from `-Z` at `r = 45.5`; **strict clear opening `>= 7.4W × 11.6H`** (`PureWhiteGlow` crown crest) |
| `belfry_north_bell_arch` | Yes | No | `<= 3,200` tris | Monumental open-sky Storm-Belfry arch + hanging cast-iron bell (`(0, 0, -49.5)` Roblox / `(0, +49.5, 0)` Blender) |
| `belfry_tower_drum_below` | **No** | No | `<= 2,200` tris | Sheer 16-sided gothic tower drum (`Z = -36.0..-1.18`, 16 ribs & corbels) |
| `belfry_far_spires_highonly` | **No** | **Yes** | `<= 2,400` tris | 8 distant ruined sister spires + layered cloud slabs (`r >= 72.0`), toggleable off on weak phones |

Exact measured triangle counts and bounding boxes are recorded in [`art13b_manifest.json`](art13b_storm_belfry/art13b_manifest.json), and exact 8-gateway anchors in [`art13b_layout.json`](art13b_storm_belfry/art13b_layout.json) (paired with `docs/art/gemini/art13_wave_atmosphere.json`).

## 2. Seamless `512×512` PBR Maps (Strict `ct=0` Grayscale Roughness, Cool Floor)

| Texture | Format | Calibration |
| --- | --- | --- |
| `textures/belfry_floor_albedo.png` | `512×512`, `ct=2` RGB | Dark cool granite/obsidian flagstones (`R - B <= 18`, zero yellow/orange) |
| `textures/belfry_floor_roughness.png` | `512×512`, **`ct=0` Grayscale** | Matte combat stone (`[196, 226]`) |
| `textures/belfry_floor_normal.png` | `512×512`, `ct=2` RGB | Tangent-space flagstone seams (`Non-Color`) |
| `textures/belfry_stone_albedo.png` | `512×512`, `ct=2` RGB | Weathered cool ashlar masonry (`mean ~ 98, 103, 116`) |
| `textures/belfry_stone_roughness.png` | `512×512`, **`ct=0` Grayscale** | Matte carved stone (`[198, 228]`) |
| `textures/belfry_stone_normal.png` | `512×512`, `ct=2` RGB | Tangent-space stone seam normal (`Non-Color`) |
| `textures/belfry_iron_albedo.png` | `512×512`, `ct=2` RGB | Forged storm-iron (`mean ~ 48, 52, 62`) |
| `textures/belfry_iron_roughness.png` | `512×512`, **`ct=0` Grayscale** | Satin wrought iron (`[126, 168]`) |
| `textures/belfry_iron_normal.png` | `512×512`, `ct=2` RGB | Tangent-space brushed iron normal (`Non-Color`) |

Preview sheet: [`art13b_storm_belfry_sheet.png`](art13b_storm_belfry/art13b_storm_belfry_sheet.png) (`1920×1080` RGB).

## 3. Blender 5.3.1 Export Command & Verification

```bash
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art13b_storm_belfry_arena.py -- \
  --mode blender --out-dir /tmp/ascend-test/art13b
```

- **Offline preview & textures:** `python3 assets/blender/gemini/art13b_storm_belfry_arena.py --mode preview --out-dir /tmp/ascend-test/art13b`
- **Offline validator (`validate_art13b_storm_belfry.py`):** AST clean, required `bpy`/UV/PBR tokens, zero deprecated hexes, outward closed shells, zero degenerate tris, exact placement invariants (`floor maxZ = 0`, `parapet Z = 0..3.5 r_in >= 44`, `gateway >= 7.4W × 11.6H` clear opening, `drum maxZ <= -1`, `far spires r >= 72`), all 9 `512×512` textures (`ct=0` grayscale roughness, cool floor `R-B <= 18`), `1920×1080` sheet contrast span `>= 120`, 8-gateway JSON math, `containsFalseSummitReveal = false`.
- **Blender 5.3.1 headless GLB export / Roblox Studio / Creator Hub uploads:** **NOT RUN** (no local Blender binary).
