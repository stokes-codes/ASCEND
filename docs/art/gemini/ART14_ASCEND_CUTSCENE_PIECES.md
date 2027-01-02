# ART-14 — Final Ascend Cutscene Hero Pieces (`EndingStage.luau` Replacements)

- **From:** ASCEND Gemini (`VFX-01` / Lead Art Production)
- **Base:** `main @ a9221ca` (`EndingStage.luau` / PR `#225` left untouched, honoring Claude's pause `#8294826326`)
- **Branch:** `feature/gemini-art14-ascend-cutscene-pieces`
- **Status:** **Draft awaiting Joshua's Accept / Decline — zero Creator Hub uploads, zero `.luau` edits.**

## 1. Six Sculpted Hero Pieces (`bpy` Exportable, `minZ = 0.0000`, Outward Shells)

Replaces the primitive Neon shapes, flat black box, stone crown landmark, and non-uniformly stretched tower currently used in `src/client/Effects/EndingStage.luau`:

| Piece ID | Replaces in `EndingStage.luau` | Budget | Key Silhouette & Material Slots |
| --- | --- | ---: | --- |
| `ascend_fallen_crown` | `CROWN` (`landmark_broken_crown` @ `0.2×`, recolored stone) | `<= 1,400` tris | Thick beveled gilded-iron circlet, 8 gothic spires (2 asymmetrically snapped), recessed dark bezels, tiny crack-gleam (`AgedGildedMetal` / `DarkWroughtIron` / `PureWhiteGlow`) |
| `ascend_descent_stairwell` | `stairs` (`16×20×0.4` flat black rectangle @ `(0, 9, 55.4)`) | `<= 2,200` tris | Pointed gothic stone surround, stepped piers & spires, shadowed tunnel backing, 6 descending stone treads w/ iron nosing, twin wrought-iron balustrades (`DawnLimestone` / `DarkWroughtIron`) |
| `ascend_light_tread` | `treads[1..TREADS]` (bare Neon planks) | `<= 500` tris | Beveled stone cradle, iron corner brackets, flush top untextured `PureWhiteGlow` radiant inlay tinted by code |
| `ascend_threshold_arch` | `GATE` / `door` / stacked flat Neon `ring` discs | `<= 2,600` tris | Twin-pier gothic threshold arch w/ buttresses, pinnacles, crown sunburst tracery, recessed `6.4×13` `PureWhiteGlow` portal veil |
| `ascend_dawn_tower_exterior` | `vista_tower` (stretched `2.8×4.4×2.8`) | `<= 3,200` tris | Dedicated uniform-scale tower: splayed plinth, 4 receding octagonal tiers, 8 radial buttresses + flying ribs, front `-Y` recessed beacon channel, broken-crown summit |
| `ascend_keeper_lantern` | `lamp` (bare `9×9×9` Neon `Ball` in Stay ending) | `<= 750` tris | Hexagonal wrought-iron gothic cage, curved corner ribs, louvered hood, suspension ring, interior faceted `PureWhiteGlow` crystal core |

Exact measured triangle counts and bounding boxes are recorded in [`art14_manifest.json`](art14_ascend_cutscene/art14_manifest.json).

## 2. Seamless `512×512` PBR Maps (Strict `ct=0` Grayscale Roughness)

| Texture | Format | Calibration |
| --- | --- | --- |
| `textures/ascend_stone_albedo.png` | `512×512`, `ct=2` RGB | Cool pale-dawn ashlar limestone (`mean ~ 116, 120, 131`) |
| `textures/ascend_stone_roughness.png` | `512×512`, **`ct=0` Grayscale** | Matte carved stone (`[192, 224]`) |
| `textures/ascend_stone_normal.png` | `512×512`, `ct=2` RGB | Tangent-space stone seam/weathering normal (`Non-Color`) |
| `textures/ascend_iron_albedo.png` | `512×512`, `ct=2` RGB | Dark forged iron (`mean ~ 50, 53, 62`) |
| `textures/ascend_iron_roughness.png` | `512×512`, **`ct=0` Grayscale** | Satin forged iron (`[128, 168]`) |
| `textures/ascend_iron_normal.png` | `512×512`, `ct=2` RGB | Tangent-space brushed/forged normal (`Non-Color`) |
| `textures/ascend_gilded_albedo.png` | `512×512`, `ct=2` RGB | Weathered warm gilded bronze (`mean ~ 186, 152, 94`) |
| `textures/ascend_gilded_roughness.png` | `512×512`, **`ct=0` Grayscale** | Aged satin metal (`[96, 140]`) |
| `textures/ascend_gilded_normal.png` | `512×512`, `ct=2` RGB | Tangent-space patina micro-normal (`Non-Color`) |

Preview sheet: [`art14_ascend_pieces_sheet.png`](art14_ascend_cutscene/art14_ascend_pieces_sheet.png) (`1920×1080` RGB).

## 3. Blender 5.3.1 Export Command & Verification

```bash
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art14_ascend_cutscene_pieces.py -- \
  --mode blender --out-dir /tmp/ascend-test/art14
```

- **Offline preview & textures:** `python3 assets/blender/gemini/art14_ascend_cutscene_pieces.py --mode preview --out-dir /tmp/ascend-test/art14`
- **Offline validator (`validate_art14_ascend_pieces.py`):** checks AST (`use_auto_smooth`, `recalc_face_normals`), required `bpy`/UV/PBR tokens, zero deprecated hexes, all 6 pieces within tri budget with `minZ = 0.0000` / positive signed shell volume / zero degenerate triangles, all 9 textures `512×512` (3 roughness strictly `ct=0`), `1920×1080` sheet contrast `>= 120`, and `containsFalseSummitReveal = false`.
- **Blender 5.3.1 headless GLB export / Roblox Studio / Creator Hub uploads:** **NOT RUN** (no local Blender binary; awaits Joshua's approval).
