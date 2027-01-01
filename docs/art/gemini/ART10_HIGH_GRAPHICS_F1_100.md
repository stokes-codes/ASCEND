# ART-10 — Additive High Graphics Preset Visual Fidelity Layer (F1–F100)

- **Author:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Owner Request:** Issue #7 `#8240086787`
- **Status:** `OFFLINE_PASS_UNTESTED_IN_BLENDER` (V1.1 — box-projected UVs + wired/packed procedural PBR nodes + shared brushed-trim roughness map added; pure-Python verified, not yet executed in Blender 5.3.1 or Roblox Studio)
- **Tower Cap:** Strictly **F1–F100** (`#8231791205`; zero F101+ concepts or assets)
- **Generator:** `assets/blender/gemini/art10_high_graphics_details.py`
- **Validator:** `assets/blender/gemini/validate_art10_high_graphics_details.py`

## Preset Integration Model (For Claude's Low / Standard / High System)

| Preset | Baseline F1–F100 Geometry & Collision | ART-10 Additive Assets | 512×512 PBR Maps | Accent Lights | Combat Warnings |
| --- | --- | --- | --- | --- | --- |
| **Low** | 100% preserved unchanged | `0` (disabled) | `0` (baseline materials) | `0` | Unchanged, full readability |
| **Standard** | 100% preserved unchanged | `0` (disabled) | `0` (baseline materials) | `0` | Unchanged, full readability |
| **High (opt-in)** | 100% preserved unchanged | `8–16` zero-collision `HighOnly` instances/room | `5` realm sets (`15` PNGs total) | `2–4` unshadowed `PointLight`s/room | Unchanged, full readability |

## Guardrails & Frozen Baseline Protection

- **Zero edits to frozen approved PRs:** `#183`–`#194` remain 100% untouched. Zero `.luau`, zero animation clips, zero shared contract edits.
- **Zero collision changes:** `hasCollision = false`, `changesCollisionGeometry = false`, `castShadow = false` on all 20 additive meshes.
- **Camera clearance respected:** All wall-mounted meshes stay strictly `<= 1.36` studs into rooms (`<= 1.40` hard cap, safely inside `tests/room_camera.luau`'s `1.60` limit). Pillar collars stay within `1.14` stud radius at `Z = 6.2..7.6`.
- **F100 floor-white rule protected:** `isFloorOverlay = false` on all 20 meshes; Fallen Kingdom pale-cerulean oath accents (`#B8D4FF`) are mounted exclusively on elevated walls/sconces/collars.
- **No lore spoilers:** `containsFalseSummitReveal = false` on all 20 meshes, 15 PBR maps, and 5 lighting accent definitions.
- **Material & palette standard:** Brushed-metal trim `Metallic = 0.82` across all 20 meshes; Fallen Kingdom meandering marble veins verified sparse at **`5.35%`** (`< 12%` target); zero deprecated yellow/gold hexes anywhere.

## Realm Bands, Palettes, PBR Sets & Lighting Accents (F1–F100)

| Realm | Floors | Motif | Palette (`stone` / `alt` / `trim` / `accent` / `vein`) | Accent Light (`color`, `range`, `brightness`, `max/room`, `shadows`) | Atmosphere Δ |
| --- | --- | --- | --- | --- | --- |
| **Ashen Entry (F1–F5)** | F1–F5 | `basalt_ashlar` | `#4B4340` / `#36302E` / `#A8836B` / `#E85A3A` / none | `#F07B4A`, `12.0` st, `1.15`, `<= 3`, `shadows=false` | `+0.02` |
| **Forgotten Depths (F6–F25)** | F6–F25 | `kiln_slag` | `#443835` / `#2E2624` / `#9A7B64` / `#F26A36` / `#7A3624` | `#F27642`, `13.0` st, `1.25`, `<= 4`, `shadows=false` | `+0.03` |
| **Crimson Abyss (F26–F50)** | F26–F50 | `faceted_obsidian` | `#5A3042` / `#3A1D2B` / `#D2DCEB` / `#E04A7A` / `#9E2448` | `#E6628E`, `13.5` st, `1.2`, `<= 4`, `shadows=false` | `+0.025` |
| **Shattered Realm (F51–F75)** | F51–F75 | `astrolabe_slate` | `#474C62` / `#2E3242` / `#C4AE84` / `#A45BFF` / `#6A44A8` | `#AE72FF`, `14.0` st, `1.18`, `<= 4`, `shadows=false` | `+0.03` |
| **Fallen Kingdom (F76–F100)** | F76–F100 | `sovereign_marble` | `#A4AAB8` / `#828A9C` / `#5B6478` / `#B8D4FF` / `#C8B07C` | `#B8D4FF`, `13.0` st, `1.05`, `<= 4`, `shadows=false` | `+0.015` |

## All 20 Additive `HighOnly` Architectural Meshes (`3,840` total unique tris)

| `assetId` | Realm | Role | Mount Zone | Tris / Cap | Wall Inset / Radius |
| --- | --- | --- | --- | ---: | ---: |
| `high_ashen_entry_wall_relief_panel` | `ashen_entry` | `wall_relief_panel` | `wall_mid` | 160 / 360 | `0.920` st |
| `high_ashen_entry_cornice_crown_trim` | `ashen_entry` | `cornice_crown_trim` | `wall_top` | 160 / 320 | `1.360` st |
| `high_ashen_entry_sconce_bracket_accent` | `ashen_entry` | `sconce_bracket_accent` | `wall_sconce` | 106 / 320 | `1.214` st |
| `high_ashen_entry_pillar_filigree_collar` | `ashen_entry` | `pillar_filigree_collar` | `pillar_high` | 304 / 320 | `1.140` st |
| `high_forgotten_depths_wall_relief_panel` | `forgotten_depths` | `wall_relief_panel` | `wall_mid` | 224 / 360 | `0.850` st |
| `high_forgotten_depths_cornice_crown_trim` | `forgotten_depths` | `cornice_crown_trim` | `wall_top` | 128 / 320 | `1.360` st |
| `high_forgotten_depths_sconce_bracket_accent` | `forgotten_depths` | `sconce_bracket_accent` | `wall_sconce` | 106 / 320 | `1.214` st |
| `high_forgotten_depths_pillar_filigree_collar` | `forgotten_depths` | `pillar_filigree_collar` | `pillar_high` | 304 / 320 | `1.140` st |
| `high_crimson_abyss_wall_relief_panel` | `crimson_abyss` | `wall_relief_panel` | `wall_mid` | 160 / 360 | `0.896` st |
| `high_crimson_abyss_cornice_crown_trim` | `crimson_abyss` | `cornice_crown_trim` | `wall_top` | 168 / 320 | `1.360` st |
| `high_crimson_abyss_sconce_bracket_accent` | `crimson_abyss` | `sconce_bracket_accent` | `wall_sconce` | 92 / 320 | `1.140` st |
| `high_crimson_abyss_pillar_filigree_collar` | `crimson_abyss` | `pillar_filigree_collar` | `pillar_high` | 292 / 320 | `1.140` st |
| `high_shattered_realm_wall_relief_panel` | `shattered_realm` | `wall_relief_panel` | `wall_mid` | 304 / 360 | `0.740` st |
| `high_shattered_realm_cornice_crown_trim` | `shattered_realm` | `cornice_crown_trim` | `wall_top` | 128 / 320 | `1.360` st |
| `high_shattered_realm_sconce_bracket_accent` | `shattered_realm` | `sconce_bracket_accent` | `wall_sconce` | 148 / 320 | `1.104` st |
| `high_shattered_realm_pillar_filigree_collar` | `shattered_realm` | `pillar_filigree_collar` | `pillar_high` | 316 / 320 | `1.080` st |
| `high_fallen_kingdom_wall_relief_panel` | `fallen_kingdom` | `wall_relief_panel` | `wall_mid` | 176 / 360 | `0.870` st |
| `high_fallen_kingdom_cornice_crown_trim` | `fallen_kingdom` | `cornice_crown_trim` | `wall_top` | 160 / 320 | `1.360` st |
| `high_fallen_kingdom_sconce_bracket_accent` | `fallen_kingdom` | `sconce_bracket_accent` | `wall_sconce` | 100 / 320 | `1.200` st |
| `high_fallen_kingdom_pillar_filigree_collar` | `fallen_kingdom` | `pillar_filigree_collar` | `pillar_high` | 304 / 320 | `1.140` st |

## 15 Seamless `512×512` Procedural PBR Maps (`3` per realm)

Each realm provides `art10_<realmId>_albedo.png` (RGB, 8-bit), `art10_<realmId>_roughness.png` (L, 8-bit), and `art10_<realmId>_normal.png` (tangent-space RGB, 8-bit, Z-up biased, periodic central-difference gradients at `strength = 18.0`).

| Realm | Maps | Approx Raw Uncompressed (per set) | Validated Tangent Normal Range (`ΔR/ΔG`, mean `Z`) | Roughness Span |
| --- | --- | --- | --- | --- |
| `ashen_entry` | albedo, roughness, normal | `1.75 MiB` (3 PNGs) | `72 / 92`, mean `Z = 253.9` | `54` |
| `forgotten_depths` | albedo, roughness, normal | `1.75 MiB` (3 PNGs) | `73 / 101`, mean `Z = 253.9` | `62` |
| `crimson_abyss` | albedo, roughness, normal | `1.75 MiB` (3 PNGs) | `97 / 98`, mean `Z = 253.7` | `84` |
| `shattered_realm` | albedo, roughness, normal | `1.75 MiB` (3 PNGs) | `233 / 233`, mean `Z = 251.9` | `74` |
| `fallen_kingdom` | albedo, roughness, normal | `1.75 MiB` (3 PNGs) | `178 / 177`, mean `Z = 252.9` | `86` |

## Per-Floor Coverage & Asset Budget Summary (All 100 Floors)

| Room Class | Floor Count | Exact Floor IDs / Rule | High Additive Instances/Room | High Delta Tris/Room | High Accent Lights/Room |
| --- | ---: | --- | --- | --- | --- |
| **Entry** | 5 | F1–F5 | `8` (`2` each role) | `1,460` | `3` |
| **Standard** | 75 | Remaining F6–F99 floors | `8` (`2` each role) | `1,424–1,792` | `2` |
| **Special** | 16 | Depths `{10,15,19,22}`, Crimson `{31,36,42,46}`, Shattered `{57,62,67,72}`, Fallen `{81,86,91,96}` | `12` (`3` relief, `4` cornice, `3` sconce, `2` collar) | `2,012–2,500` | `3` |
| **Boss** | 4 | F25, F50, F75, F100 | `16` (`4` each role) | `2,848–3,584` | `4` |

### Realm-Level Budget Rollup (Per-Floor Delta)

| Realm | Floors | Entry / Standard Δ Tris | Special Δ Tris | Boss Δ Tris |
| --- | --- | ---: | ---: | ---: |
| `ashen_entry` | F1–F5 | `1,460` | — | — |
| `forgotten_depths` | F6–F25 | `1,524` | `2,110` | `3,048` |
| `crimson_abyss` | F26–F50 | `1,424` | `2,012` | `2,848` |
| `shattered_realm` | F51–F75 | `1,792` | `2,500` | `3,584` |
| `fallen_kingdom` | F76–F100 | `1,480` | `2,076` | `2,960` |

## Commands

### Offline Pure-Python Validation (run & passed)
```bash
python3 assets/blender/gemini/validate_art10_high_graphics_details.py
```
Result (V1.1):
- `PASS: validate_art10_high_graphics_details.py (100/100 floors, 20/20 HighOnly meshes, 15/15 512x512 PBR PNGs + trim map, UV+PBR wired, 0 collisions, wall inset <=1.40, 0 degens, 0 inside-out)`
- Box-projected UVs (`scale = 0.25`), wired `ShaderNodeTexImage` nodes (`sRGB` albedo / `Non-Color` roughness & normal -> `ShaderNodeNormalMap` `Strength = 0.85`) for `stone` + shared `art10_brushed_trim_roughness.png` (`256×256` L, span `52`) for `trim` (`Metallic = 0.82`), and `bpy.ops.file.pack_all()` before `.blend`/`.glb` export.
- Fallen Kingdom sparse marble vein coverage verified at `5.35%` (`< 12%` target).
- AST check clean (`use_auto_smooth` / `recalc_face_normals` absent).
- Deprecated hex check clean.

### Emit Full Per-Floor JSON Manifest (offline)
```bash
python3 assets/blender/gemini/art10_high_graphics_details.py --print-manifest-json > /tmp/ascend-test/art10_high_graphics/HIGH_GRAPHICS_MANIFEST.json
```

### Headless Blender 5.3.1 Export (NOT YET RUN — requested for Claude/art review)
```bash
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art10_high_graphics_details.py -- \
  --out-dir /tmp/ascend-test/art10_high_graphics --seed 2026
```
Outputs `20` `.blend`/`.glb` additive meshes, `15` `512×512` procedural PBR PNGs, and `HIGH_GRAPHICS_MANIFEST.json`.

## Asset Provenance

100% original procedurally generated meshes and seamless PBR textures authored specifically for ASCEND by ASCEND Gemini (`art10_high_graphics_details.py`). Zero third-party assets, zero Creator Hub uploads, zero paid assets.
