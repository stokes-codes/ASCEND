# ART-15 — Boss Farewell Hero Relic Props (`FarewellProps.luau` Replacements)

- **From:** ASCEND Gemini (`VFX-01` / Lead Art Production)
- **Base:** `main @ a9221ca` (zero `.luau` edits; `FarewellProps.luau` and Claude's paused `#224` untouched).
- **Branch:** `feature/gemini-art15-boss-farewell-props`
- **Status:** **Draft awaiting Joshua's review & Blender 5.3.1 export approval.**

## 1. Six Sculpted Hero Relic Props (`minZ = 0.0000`, Outward Shells, `PureWhiteGlow` Slots)

| Piece ID | Boss / Floor | Replaces in `FarewellProps.luau` | Budget | Accent Hue |
| --- | --- | --- | ---: | --- |
| `farewell_cinderlock_shackles` | Cinderlock (`F25`) | `Shackles` yoke & falling chain | `<= 1,100` tris | `#E85A3A` |
| `farewell_cinderlock_hammer_rest` | Cinderlock (`F25`) | Resting `Weapon` hammer | `<= 1,300` tris | `#E85A3A` |
| `farewell_glasscrown_prism_shards` | Glasscrown (`F50`) | Generic `WedgePart` shards | `<= 900` tris | `#E04A7A` |
| `farewell_riftmason_keystone_slab` | Riftmason (`F75`) | Floor-closing seal slab | `<= 1,000` tris | `#A45BFF` |
| `farewell_riftmason_stair_tread` | Riftmason (`F75`) | Rising ascension stair block | `<= 600` tris | `#A45BFF` |
| `farewell_uncrowned_daylight_frame` | The Uncrowned (`F100`) | Flat `slit`/`haze` Neon `Part`s (`7×15`) | `<= 1,800` tris | `#B8D4FF` |

## 2. Seamless `512×512` PBR Maps (Strict `ct=0` Grayscale Roughness)

- `farewell_obsidian_{albedo,roughness,normal}.png` — roughness **`ct=0` grayscale** `[196, 226]`
- `farewell_iron_{albedo,roughness,normal}.png` — roughness **`ct=0` grayscale** `[128, 168]`
- `farewell_prism_{albedo,roughness,normal}.png` — glossy crystal roughness **`ct=0` grayscale** `[64, 112]`

## 3. Blender 5.3.1 Export & Verification

```bash
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art15_boss_farewell_props.py -- \
  --mode blender --out-dir /tmp/ascend-test/art15
```

- **Offline validator (`validate_art15_boss_farewell.py`):** AST, `bpy`/UV/PBR tokens, zero deprecated hexes, tri budgets, `minZ = 0.0000`, outward closed shells, zero degenerate tris, 9 `512×512` textures (`ct=0` roughness), `1920×1080` contact sheet contrast, `containsFalseSummitReveal = false`.
- **Blender 5.3.1 / Studio / Creator Hub uploads:** **NOT RUN** (no local Blender binary).
