# ART-03 — Floor 2: Muted Nave Modular Gothic Kit & Look-Dev Pass (v2)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — NOT YET BUILT/RENDERED IN BLENDER.**
> Blender is not installed on this Mac. Pure-Python AST, budget, PNG-texture, tell-gold contrast,
> and `#101` collision-proxy checks pass locally. No `.blend`, `.glb`, `.fbx`, or PNG renders have
> been generated or claimed here — ready for Claude's before/after Blender build on PR `#103`.

- **Owner:** ASCEND Gemini (`ART-03`)
- **Branch:** `feature/gemini-blender-art03-muted-nave` (PR `#103`, draft)
- **Isolated paths:** `assets/blender/gemini/muted_nave_kit.py`, `assets/blender/gemini/validate_muted_nave.py`, `docs/art/gemini/MUTED_NAVE_ART03.md`
- **Untouched:** `COLLISION_PROXIES` (exact Studio `0/36` tested set), `src/server/Art/LightingPresets.luau` (ART-02 owns it; values proposed below).

---

## 1. Look-Dev Pass Applied (Shapes → Surfaces → Light → Air & Glow)

Follows Joshua's direction from `#8159670465` (Floor 2 first, warm focal vs cold stone, **no** neon / signs / rain / mirror floors / strong sun rays):

1. **Surfaces (10 packed original PBR textures, 256×256 pure-Python PNG, zero downloads):**
   - `worn_slate_floor` (albedo + roughness, matte `#48454C` mean, mortar grime, roughness `0.83–0.97` — never glossy)
   - `sooted_basalt_wall` (ashlar masonry + vertical soot streaks)
   - `aged_arch_limestone` (chisel grain + edge soot)
   - `old_choir_wood` (dark oak plank grain + soot darkening)
   - `forged_dark_iron` (hammered patina, metallic `0.82`)
2. **More shape (wall-hugging & existing cover footprints only — 20-stud center aisle strictly clear):**
   - **Focal north far doorway:** layered pointed archivolts, keystone, forged-iron double doors with subtle `#B8491C` hearth crack & upper lancet ember slit, flanked by 2 torn dark-plum choir banners (`nave_north_wall`).
   - **Candlelight along benches:** melted wax candle clusters with warm `#C85620` flame tips on the outer wall-side ends of pews (`|X| = 21.45`, outside combat aisle) + iron candle saucer on the dais lectern.
   - **New module #11 (`nave_wall_sconce_torch`):** 8 forged-iron sconces mounted high (`Z = 6.2–7.6`) on piers and flanking the north doorway.
   - **New module #12 (`nave_side_dressing`):** 8 perimeter-only clusters of rubble, hanging iron chains, and frayed banner strips (`|X| >= 23.3`).
   - **Richer geometry:** octagonal fallen column drums (`nave_collapsed_column`), blind lancet mullions & iron tie-bars (`nave_arch_bay`), iron pier collar straps (`nave_buttress_column`), stepped visual floor edge curbs/flagstones (`nave_floor_slab`), dais curb stones & recessed iron grates (`nave_dais_platform`).
3. **Lighting (exact Floor 1 cap — 1 shadowed + 4 unshadowed):**
   - **Hero shadowed `SpotLight` (`DaisDoorwayKey`, `#E08446`, shadows ON desktop / OFF mobile):** points straight at the far north doorway, lectern, and dais steps.
   - **4 unshadowed `PointLight`s:** `ColdNaveFill` (`#6B7AA8` cool contrast fill), `WestBenchCandles` (`#D47034`), `EastBenchCandles` (`#D47034`), and `NorthApseHearth` (`#C85620`).
4. **Air & soft glow (last, lightly):**
   - 8 lightweight emitter specs (low mist, drifting ash, rising embers — halved on mobile) + subtle Blender `FOG_GLOW` compositor bloom on warm flame cores only.
   - **Tell-gold readability preserved:** `#C85620` (`dist = 124.5`) and `#B8491C` (`dist = 140.4`) stay `>= 120` Euclidean RGB distance from hostile `tellGold` `#F5C542`.

---

## 2. Floor 1 Budget Compliance

| Budget Item | Floor 1 Limit | Muted Nave v2 | Status |
|---|---|---|---|
| Unique modular MeshParts | `<= 12` | `12` | At cap |
| Placed instances (est. material-split parts) | `~280` | `68` (`~204` split est.) | Under cap |
| Total room triangles | `<= 18,000` | `8,696` exact computed | Well under cap |
| Shadowed lights | `<= 1` (off mobile) | `1` (`DaisDoorwayKey`) | At cap |
| Unshadowed lights | `<= 4` | `4` | At cap |
| Particle emitters | `<= 12` | `8` | Under cap |
| Textures (albedo + roughness, packed) | `<= 12` | `10` | Under cap |
| Walkable bounds / center aisle / cover height | `52×96` / `>=16` / `<=2.5` | `52×96` / `20.0` / `2.0–2.4` | Matches `#101` |

---

## 3. Proposed `LightingPresets.luau` Values (For ART-02 Review — NOT Applied)

Exact schema matching `src/server/Art/LightingPresets.luau`:

```luau
-- Proposed preset "MutedNave" (DO NOT apply until Joshua approves Floor 2 look)
service.Ambient = Color3.fromRGB(28, 30, 44)
service.OutdoorAmbient = Color3.fromRGB(18, 22, 34)
service.Brightness = 0.95
service.ClockTime = 23.8
service.GeographicLatitude = 0
service.EnvironmentDiffuseScale = 0.20
service.EnvironmentSpecularScale = 0.14
atmosphere.Density = 0.28 -- 0.18 when mobileSafe/reduced
atmosphere.Offset = 0.08
atmosphere.Color = Color3.fromRGB(38, 38, 56)
atmosphere.Decay = Color3.fromRGB(28, 24, 42)
atmosphere.Glare = 0
atmosphere.Haze = 1.15
bloom.Intensity = if reduced then 0.08 else 0.22
bloom.Size = 16
bloom.Threshold = 1.25
grade.Contrast = 0.14
grade.Saturation = -0.08
grade.TintColor = Color3.fromRGB(244, 238, 248)
```

*(Full Roblox coordinates for all 5 lights & 8 emitters are emitted in `PROPOSED_ROOM_MANIFEST.json` under `proposedLights` and `proposedEmitters`.)*

---

## 4. Verification & Before/After Render Commands

### Offline validation (plain Python 3 — no Blender required)
```sh
python3 assets/blender/gemini/validate_muted_nave.py
python3 assets/blender/gemini/muted_nave_kit.py --print-layout-json
```

### Blender 4.x/5.x build + 3 renders (1st matches v1 entrance camera for direct before/after)
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/muted_nave_kit.py -- \
  --out-dir /tmp/ascend-test/muted_nave_v2 \
  --seed 2026 --render --export-fbx
```

Outputs: `renders/muted_nave_v1_south_entry_perspective.png` (before/after match), `renders/muted_nave_v1_mid_aisle_focal.png` (pew candles → far doorway), `renders/muted_nave_v1_topdown_layout.png`, `exports/muted_nave_v1.glb`, `exports/muted_nave_v1_roof.glb`, `textures/*.png`, and `PROPOSED_ROOM_MANIFEST.json`.
