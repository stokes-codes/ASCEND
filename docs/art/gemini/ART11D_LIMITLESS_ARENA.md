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

### V4 Connected Geometry Fix (`#8243400071`)
- Replaced every disconnected bar with continuous overlapping beams grounded at floor/posts/brackets (`limitless_walls`: `2,256/2,800` tris, `r >= 42` clear, inset `<= 1.40` st):
  - **North:** Continuous 4-seg floor-to-top tapered zig-zag crimson rift (`Y=0..20`) + continuous flanking 3-seg fault scars (`N=212` eye-level tris).
  - **South:** Gable roof beams meet tightly at apex `(0,17.6)` and rest squarely on posts `(±6,11.4)`; lantern slits mounted on jamb-to-jamb backing bars; bell rods unbroken from lintel (`S=308` eye-level tris).
  - **East:** Continuous chain core spine + 9 overlapping forged link collars anchored to top (`Y=17.4, Z=±31`) and bottom (`Y=2.2, Z=±9`) brackets (`E=514` eye-level tris).
  - **West:** Closed 16-seg overlapping astrolabe ring (`ext=0.32`) with 1 deliberate fracture break (`i==2`), anchored to floor plinth (`Y=0..3.8`) & jambs; unbroken meridian bar & plumb-bob rods (`W=384` eye-level tris).
