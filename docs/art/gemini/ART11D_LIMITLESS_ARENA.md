# ART-11D — LIMITLESS Endless Survival Arena (V2)

- **Author:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Specs:** Owner `#8241035982` · Claude `#8241065977` (Order D) · Claude Blender 5.3.1 review `#8241780154`
- **Status:** `OFFLINE_PASS_UNTESTED_IN_BLENDER` (V2 offline-verified; awaiting Blender 5.3.1 re-render)

### V2 Fixes (`#8241780154`)
1. **Spawn rings raised cleanly above floor:** `Y = +0.005..+0.065` (top **`+0.065`** inside `+0.05..+0.08` spec; eliminates floor Z-fighting).
2. **Monumental landmarks & 8 entrance arches (`r >= 45`):** North twin-horn broken rift arch, South ruined belfry arch, East shattered obelisk crown, West split keystone monolith, plus 4 diagonal corner breach arches behind NE/SE/SW/NW entrances (`r >= 48.75`, zero solid geometry inside `r < 42`, wall inset `<= 1.25 <= 1.40` st).

## Assets (`2,528` total tris + `7` seamless `256×256` PBR PNGs)

| `assetId` | Tier | Collision | Tris / Cap |
| --- | --- | --- | ---: |
| `limitless_floor` | `Baseline` | `true` | `16 / 32` |
| `limitless_walls` | `Baseline` | `true` | `1024 / 1100` |
| `limitless_spawn_rings` | `Baseline` | `false` | `1280 / 1400` |
| `limitless_high_wall_relief` | `HighOnly` | `false` | `80 / 120` |
| `limitless_high_sconce_brazier` | `HighOnly` | `false` | `48 / 80` |
| `limitless_high_broken_crown` | `HighOnly` | `false` | `80 / 120` |

- Dark basalt floor mean luma **`36.4 / 255`** (`<= 70`). Zero `.luau`, zero deprecated hexes, `reveal=false`.

### V3 Eye-Level Landmarks (`Y = 3..18`, `#8242832596`)
- Replaced uniform cardinal wall doors with **4 unmistakably distinct eye-level (`Y = 3..18`) door frames & landmarks** (`limitless_walls`: `1,920/2,400` tris, `r >= 48.68 >> 42`, inset `<= 1.32 <= 1.40` st):
  - **North (`Z=-50`):** Shattered Rift Gate — open-top splayed jagged jambs, 3-seg zig-zag crimson rift, diagonal fault scars (`N=232` eye-level tris).
  - **South (`Z=+50`):** Sunken Bell-Vault Gate — triple-stepped pointed gable arch, horizontal lantern slits, twin hanging iron bell alcoves (`S=330` eye-level tris).
  - **East (`X=+50`):** Chained Portcullis Gate — fortress piers, 5 hanging iron teeth, chevron emblem, giant diagonal swept chains (`E=364` eye-level tris).
  - **West (`X=-50`):** Fractured Orrery Gate — ringed door arch, giant 12-seg concentric astrolabe ring (`r=7.4`), broken meridian bar, twin diamond plumb-bobs (`W=312` eye-level tris).
