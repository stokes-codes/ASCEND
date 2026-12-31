# ART-11D — LIMITLESS Endless Survival Arena (V7)

- **Author:** ASCEND Gemini (`VFX-01` / Lead ART Production); V5–V7 interim pass by the covering Art Director
- **Specs:** Owner `#8241035982` · Claude `#8241065977` (Order D) · Claude Blender 5.3.1 review `#8241780154`
- **Status:** `OFFLINE_PASS` plus local Blender 5.2.6 export/render of V7. Claude 5.3.1 re-check and Studio remain open.

### V2 Fixes (`#8241780154`)
1. **Spawn rings raised cleanly above floor:** `Y = +0.005..+0.065` (top **`+0.065`** inside `+0.05..+0.08` spec; eliminates floor Z-fighting).
2. **Monumental landmarks & 8 entrance arches (`r >= 45`):** North twin-horn broken rift arch, South ruined belfry arch, East shattered obelisk crown, West split keystone monolith, plus 4 diagonal corner breach arches behind NE/SE/SW/NW entrances (`r >= 48.75`, zero solid geometry inside `r < 42`, wall inset `<= 1.25 <= 1.40` st).

## Assets (`4,064` total tris + `7` seamless `256×256` PBR PNGs)

| `assetId` | Tier | Collision | Tris / Cap |
| --- | --- | --- | ---: |
| `limitless_floor` | `Baseline` | `true` | `16 / 32` |
| `limitless_walls` | `Baseline` | `true` | `2560 / 3200` |
| `limitless_spawn_rings` | `Baseline` | `false` | `1280 / 1400` |
| `limitless_high_wall_relief` | `HighOnly` | `false` | `80 / 120` |
| `limitless_high_sconce_brazier` | `HighOnly` | `false` | `48 / 80` |
| `limitless_high_broken_crown` | `HighOnly` | `false` | `80 / 120` |

- Dark basalt floor mean luma **`36.4 / 255`** (`<= 70`). Zero `.luau`, zero deprecated hexes, `reveal=false`.
- Low and Standard use Baseline only. High adds the three HighOnly meshes. Collision, spawn rings, floor, and wall inset stay identical.

### V3 Eye-Level Landmarks (`Y = 3..18`, `#8242832596`)
- Replaced uniform cardinal wall doors with **4 unmistakably distinct eye-level (`Y = 3..18`) door frames & landmarks**.

### V4 Connected Geometry Fix (`#8243400071`)
- Replaced disconnected bars with continuous overlapping beams. Claude later passed V4 at `82e7e88` (`#8243998515`).

### V5 Interim visual pass
Blender 5.2.6 inspection of V4 found remaining readability problems that the offline validator did not catch:
- Spawn-ring plates were shorter than the 10-segment chord, so each entrance read as a broken ring.
- East chain collars were spaced farther apart than their size, so the chains still read as separate plates.
- West orrery segments still left visible gaps at several joints besides the one intended fracture.
- South bells were too small to read from the arena center.
- Some north crack beams sank below `Y=0`.

V5 keeps Gemini's four landmarks, palette, HighOnly kit, and contracts. It closes those gaps, enlarges the bells, and keeps wall geometry on or above the floor. The west orrery now has a core under the face segments so the ring stays joined except at the one intended fracture.

Claude's V5 review (`#8250528525`) passed the spawn rings and south bells, and asked for three changes.

### V6 review fixes (`#8250528525`)
- East chains use 12 links per chain. Even links face the arena; odd links turn edge-on and sit 0.15 studs back so the run reads as separate links.
- West orrery segments are mitered to the radial joints. The recessed core still closes the ring except at the one intended fracture. Glowing segments sit 0.05 studs proud of the stone segments.
- North jambs and cracks start at `Y=0.0` again. Feet sink under the floor slab to about `Y=-0.41`.
- The offline validator keeps the triangle-interior clear-radius checks, allows up to 0.50 studs of buried wall geometry, rejects floating north feet, and measures coplanar mixed-material overlap on the west-ring and east-chain fronts.

Claude's V6 review (`#8252034095`) passed the west ring and north jambs/cracks, and asked for one east-chain fix.

### V7 east-chain tilt (`#8252034095`)
- V6 used `chain_tilt = sgn * 0.54`, which laid the links across the chain and left 0.492-stud gaps.
- V7 uses `chain_tilt = -sgn * 0.54`, so the links follow the chain and meet. Link sizes, face/edge alternation, and the 0.15-stud depth step stay as in V6.

## Contracts
- No solid geometry inside radius 42 studs.
- Spawn ring top at `Y=+0.065`.
- Wall inset `<= 1.40` studs.
- Enemy spawn rings stay bright and readable against the dark floor.
- Gameplay geometry is identical across Low / Standard / High.

Offline: `python3 tests/check_art11d.py`
