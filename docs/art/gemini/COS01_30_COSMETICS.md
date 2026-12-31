# COS-01 — 30 Purely Visual Cosmetics Batch

- **Author:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Owner Request:** Issue #7 `#8240055042`
- **Status:** `BLENDER_5_2_FIT_CHECKED` (cuirass-corner and presentation pass stacked on `20c8044`. Offline validator passed. Blender 5.2.6 export with `--seed 2026` and R15 fit renders were run. Blender 5.3.1 and Roblox Studio were not run.)
- **Tower Cap:** Strictly F1–F100 (`#8231791205`; zero F101+ concepts or assets)
- **Generator:** `assets/blender/gemini/cos01_30_cosmetics.py`
- **Validator:** `assets/blender/gemini/validate_cos01_30_cosmetics.py`

## Guardrails & Integration Contract

- **Strictly cosmetic:** `containsStatBonus = false`, `changesHitbox = false`, `changesCombatTiming = false`, `earnedGameplayOnly = true` on all 30 items.
- **No lore spoilers:** `containsFalseSummitReveal = false` on all 30 items.
- **No deprecated gold hexes:** `#EBC86E` and `#F5C542` checked and absent.
- **No gameplay or contract edits:** zero `.luau`, zero animation clips, zero shared contract edits.
- **Earned gameplay only:** intended for Spencer's separate earned-only cosmetic chest reward pool (disclosed odds, duplicate protection, deterministic unlock alternative, durable ownership — no paid/purchasable currency) and Astra's Cosmetics equip/collection tab.
- **Rig contracts preserved:**
  - Capes attach to `BackAttachment` (UpperTorso / Torso), no collision.
  - Halos attach to `HatAttachment` (Head), 0 lights.
  - Auras attach to `RootAttachment` (8–10 p/s mobile cap, 0 lights).
  - Trails use `WeaponTrail` (1 ribbon, `0.20–0.26s` lifetime).
  - Ornamental Armor Skins use the exact 9-piece R15/R6 set (`Back`, `Cuirass`, `Helmet`, `LeftGauntlet`, `LeftGreave`, `LeftPauldron`, `RightGauntlet`, `RightGreave`, `RightPauldron`).
  - Sword Skins share grip origin `(0, 0, 0)` and total Z span `4.1594–4.2350` studs (`<= 4.25` cap; same hitbox).

## Summary

| Metric | Value |
| --- | --- |
| Total Distinct Cosmetics | **30** (6 categories × 5 items each) |
| Earned Tier Distribution | Common: **5**, Uncommon: **8**, Rare: **9**, Epic: **8** |
| 3D Mesh Cosmetics | **20** (`9,564` total built triangles across all 20 items) |
| 2D RGBA VFX Textures | **10** (5 × `256×256` aura sprites + 5 × `256×64` seamless trail ribbons) |
| Blender Materials per 3D Item | 3 (`body` Metallic `0.04` cloth / `0.58` armor / `0.70` halo and sword, `trim` Metallic `0.82`, `accent` Emission `1.45`) |
| Helmet faces | **Closed.** Gemini lofted closed shells. Visor bars and brow plates sit on that closed face. |

## Full 30-Item Catalog

### Capes (`BackAttachment`, cap `<= 450` tris, no collision)

| `cosmeticId` | Display Name | Tier | Tris | Palette (`body`, `trim`, `accent`) |
| --- | --- | --- | ---: | --- |
| `cape_cinder_tatter` | Cinder Tatter Cape | Common | 300 | `#5B4B48`, `#A8836B`, `#E85A3A` |
| `cape_mirror_shroud` | Mirror Shroud Mantle | Uncommon | 332 | `#6E3F54`, `#D2DCEB`, `#E04A7A` |
| `cape_rift_surveyor` | Rift Surveyor Drape | Rare | 192 | `#4E5368`, `#C4AE84`, `#A45BFF` |
| `cape_oath_pennant` | Oath Pennant Cloak | Epic | 312 | `#9AA0B0`, `#5B6478`, `#B8D4FF` |
| `cape_lantern_veil` | Lantern Veil Shroud | Rare | 200 | `#474452`, `#9A8A72`, `#9C78FF` |

### Halos (`HatAttachment`, cap `<= 400` tris, 0 lights)

| `cosmeticId` | Display Name | Tier | Tris | Palette (`body`, `trim`, `accent`) |
| --- | --- | --- | ---: | --- |
| `halo_smelter_ring` | Smelter Ring Halo | Common | 232 | `#5E5450`, `#A8836B`, `#E85A3A` |
| `halo_prism_crown` | Prism Crown Halo | Rare | 264 | `#BC1E3C`, `#DCE6F5`, `#E04A7A` |
| `halo_plumb_orrery` | Plumb Orrery Halo | Epic | 256 | `#565B72`, `#C8B388`, `#A45BFF` |
| `halo_broken_diadem` | Broken Diadem Halo | Epic | 128 | `#A8AEBC`, `#CEB882`, `#B8D4FF` |
| `halo_ashen_eclipse` | Ashen Eclipse Halo | Uncommon | 208 | `#4E4A56`, `#8B94A6`, `#78CEFF` |

### Aura Effects (`RootAttachment`, `256×256` RGBA PNG, 0 lights)

| `cosmeticId` | Display Name | Tier | Mobile Cap | Lifetime / Pattern | Palette (`body`, `trim`, `accent`) |
| --- | --- | --- | --- | --- | --- |
| `aura_ember_drift` | Ember Drift Aura | Common | 10 p/s | `1.1s`, `ember` | `#4A3532`, `#A86344`, `#E85A3A` |
| `aura_crimson_prism` | Crimson Prism Aura | Uncommon | 8 p/s | `1.3s`, `diamond` | `#583244`, `#D2DCEB`, `#E04A7A` |
| `aura_rift_motes` | Rift Motes Aura | Rare | 8 p/s | `1.4s`, `rune` | `#38364A`, `#C4AE84`, `#A45BFF` |
| `aura_frost_breath` | Frost Breath Aura | Uncommon | 10 p/s | `1.2s`, `crystal` | `#3A4C5E`, `#CFE4F8`, `#78CEFF` |
| `aura_storm_static` | Storm Static Aura | Epic | 8 p/s | `0.9s`, `spark` | `#3C3852`, `#B9A8DC`, `#9C78FF` |

### Weapon Trails (`WeaponTrail`, `256×64` RGBA ribbon PNG, 1 ribbon)

| `cosmeticId` | Display Name | Tier | Lifetime | Style | Palette (`body`, `trim`, `accent`) |
| --- | --- | --- | --- | --- | --- |
| `trail_cinder_ribbon` | Cinder Ribbon Trail | Common | `0.24s` | `ember` | `#5B352E`, `#C86B44`, `#E85A3A` |
| `trail_mirror_streak` | Mirror Streak Trail | Uncommon | `0.22s` | `glass` | `#6B4258`, `#DCE6F5`, `#E04A7A` |
| `trail_void_seam` | Void Seam Trail | Rare | `0.26s` | `fracture` | `#3B3552`, `#9A84C8`, `#A45BFF` |
| `trail_glacier_arc` | Glacier Arc Trail | Uncommon | `0.24s` | `frost` | `#3D5A74`, `#DCEEFF`, `#78CEFF` |
| `trail_tempest_line` | Tempest Line Trail | Epic | `0.20s` | `bolt` | `#443A68`, `#C8B8F2`, `#9C78FF` |

### Ornamental Armor Skins (`ArmorSkin`, 9 pieces, cap `<= 1,800` tris/set, 0 stats)

| `cosmeticId` | Display Name | Tier | Tris | Palette (`body`, `trim`, `accent`) |
| --- | --- | --- | ---: | --- |
| `skin_armor_emberforged` | Emberforged Regalia | Rare | 1200 | `#625652`, `#A8836B`, `#E85A3A` |
| `skin_armor_roseglass` | Roseglass Vestments | Rare | 1168 | `#885D70`, `#DCE6F5`, `#E04A7A` |
| `skin_armor_astrolabe` | Astrolabe Plate | Epic | 1304 | `#5A5F78`, `#C8B388`, `#A45BFF` |
| `skin_armor_regent_marble` | Regent Marble Plate | Epic | 1216 | `#A6ACBA`, `#CEB882`, `#B8D4FF` |
| `skin_armor_keeper_ward` | Keeper's Ward | Uncommon | 1180 | `#4E4A58`, `#9B8A72`, `#9C78FF` |

### Sword Skins (`SwordSkin`, 1H blade, grip `(0,0,0)`, cap `<= 420` tris, Z span `<= 4.25`)

| `cosmeticId` | Display Name | Tier | Tris | Z Bounds (Blender) | Span | Palette (`body`, `trim`, `accent`) |
| --- | --- | --- | ---: | --- | ---: | --- |
| `skin_sword_bellows_falchion` | Bellows Falchion | Common | 216 | `-0.795 .. 3.3857` | `4.1807` | `#645A56`, `#A8836B`, `#E85A3A` |
| `skin_sword_facet_rapier` | Facet Rapier | Uncommon | 240 | `-0.795 .. 3.4200` | `4.2150` | `#885D70`, `#DCE6F5`, `#E04A7A` |
| `skin_sword_keystone_edge` | Keystone Edge | Rare | 176 | `-0.795 .. 3.4000` | `4.1950` | `#565B72`, `#C8B388`, `#A45BFF` |
| `skin_sword_oath_claymore` | Oath Ceremonial Blade | Epic | 208 | `-0.795 .. 3.4400` | `4.2350` | `#A6ACBA`, `#CEB882`, `#B8D4FF` |
| `skin_sword_lantern_sabre` | Lantern Sabre | Rare | 232 | `-0.795 .. 3.3644` | `4.1594` | `#4A4656`, `#9A8A72`, `#9C78FF` |

## Commands

### Offline Pure-Python Validation (run & passed)
```bash
python3 tests/check_cos01.py
```
Result (review-fix pass):
- `PASS: validate_cos01_30_cosmetics.py (30/30 distinct cosmetics, 0 stats, 0 hitbox changes, 0 degens, 0 inside-out, 10 VFX RGBA PNGs, 41 PBR PNGs, UV+PBR wired)`
- Added checks: cape cloth stays behind the torso back, helmets clear the 1.2 head corners and chin, limb shells clear the 1.0 limb corners, cuirass covers the torso corners at `(±1.02, ±0.52)`, cuirass corner verts span local z `-0.60..1.02` so the ArmorSlots `-0.2` attach still covers the torso top and bottom, and mixed-material faces are not coplanar.
- Helmet faces are closed, matching Gemini's lofted shells.
- Box-projected UVs (`scale = 0.6`), wired `ShaderNodeTexImage` nodes (`sRGB` albedo / `Non-Color` roughness) for `body` + shared `cos01_brushed_trim_roughness.png` for `trim` (`Metallic = 0.82`), and `bpy.ops.file.pack_all()` before `.blend`/`.glb` export.
- AST check: no `use_auto_smooth` or `recalc_face_normals`.
- Deprecated hex check: no `#EBC86E` or `#F5C542`.
- Every 3D shell verified positive signed volume and non-degenerate triangles (`area > 1e-7`).
- Every VFX PNG verified valid signature, `IHDR` dimensions (`256×256` aura / `256×64` trail), color type `6` (RGBA), and decoded byte length.

### Export Pure-Data Proposed Catalog JSON (offline)
```bash
python3 assets/blender/gemini/cos01_30_cosmetics.py --print-catalog-json > /tmp/ascend-test/cos01_30_cosmetics/PROPOSED_COSMETICS_CATALOG.json
```

### Headless Blender export
Blender 5.2.6 export of all 20 meshes was run for this review-fix pass. Blender 5.3.1, Claude's review version, was not run.
```bash
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/cos01_30_cosmetics.py -- \
  --out-dir /tmp/ascend-test/cos01_30_cosmetics --seed 2026
```
Outputs:
- `exports/<cosmeticId>.blend` and `exports/<cosmeticId>.glb` for all 20 3D cosmetics.
- `textures/<cosmeticId>.png` for all 10 aura/trail RGBA VFX textures.
- `PROPOSED_COSMETICS_CATALOG.json` with full bounds, piece counts, triangle counts, VFX specs, and pure-cosmetic flags.

## Asset Provenance

100% original procedurally generated meshes and RGBA sprite/ribbon textures authored specifically for ASCEND by ASCEND Gemini (`cos01_30_cosmetics.py`). Zero third-party assets, zero Creator Hub uploads, zero paid assets.
