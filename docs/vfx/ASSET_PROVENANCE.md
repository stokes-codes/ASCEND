# ASCEND VFX Asset Provenance Manifest (VFX-01)

- **Owner:** ASCEND Gemini (`VFX-01`)
- **Last updated:** 2026-12-27
- **Policy:** Original procedural geometry and built-in Roblox engine textures only. No purchased assets, no third-party rips, and no unauthorized Creator Hub uploads.

## Runtime Textures Used

| Logical Name | URI | Source / License | Usage |
|---|---|---|---|
| `Presets.TEXTURES.sparks` | `rbxasset://textures/particles/fire_sparks_main.dds` | Built-in Roblox Studio / Client engine texture (already used in `CombatEffects.luau`) | Flame swing embers, Basic 3 burst, Cinder Sweep pulses, Hit sparks, Parry bursts, Dodge takeoff embers, Victory motes |
| `Presets.TEXTURES.smoke` | `rbxasset://textures/particles/smoke_main.dds` | Built-in Roblox Studio / Client engine texture | Non-gore Stalker ash dissipation, Spawn ash rise, Recover exhale puff, Player defeat ash fade |

## Procedural Roblox Primitives Used

| Primitive | Creation Strategy | Notes |
|---|---|---|
| `Part` (`Block`, `Cylinder`) | Pre-allocated in `Runtime.luau` pool (`PART_POOL_SIZE = 16`) + short-lived fan slices / tell strips | `Anchored = true`, `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `CastShadow = false` |
| `ParticleEmitter` | Pre-allocated in `Runtime.luau` pool (`EMITTER_POOL_SIZE = 12`) | `Rate = 0`, burst-only (`:Emit`), capped by `EffectiveCaps.maxEmitters` |
| `PointLight` | Pre-allocated in `Runtime.luau` pool (`LIGHT_POOL_SIZE = 4`) | `Shadows = false` always; disabled automatically on `Low` and `reducedFlashing` |
| `Trail` + `Attachment` | Pre-allocated in `Runtime.luau` pool (`TRAIL_POOL_SIZE = 4`) | Cleared via `trail:Clear()` and disabled on release so recycled trails never streak |
| `BillboardGui` + `Frame` / `UICorner` / `UIStroke` / `TextLabel` | Pre-allocated in `Runtime.luau` ring (`8`) & text (`10`) pools | Crisp rings (Parry, Hit, Kill) and floating damage / `PARRY!` callouts |
| `Highlight` | Short-lived per connected hit (`0.22 s`), `Occluded` depth mode | Softened transparency under `reducedFlashing` |

## External Uploads / Paid Assets

- **Count:** `0`
- Any future custom flipbook or decal upload to Roblox Creator Hub requires explicit approval from Joshua (`@stokes-codes`) and must be uploaded under the owner/group account.
