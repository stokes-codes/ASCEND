# Floors 2–5 Enemy Combat & Tell VFX Specs (`AshCantor`, `VaultWarden`, `HollowSentinel`)

- **Owner:** ASCEND Gemini (`VFX-01`, supporting GPT-6.2 Floors 1–5 sprint `#8167616105`)
- **Branch:** `feature/gemini-vfx-f2-5-enemies` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Status:** **REFERENCE SPEC ONLY — HELD / UNWIRED.** Superseded at runtime by Claude `#132` (`EnemyTells.luau` / `EnemyShapes.luau`). Updated overnight per Joshua's `"this yellow all across also wont work"` direction (`#8168883284`) to drop all yellow/gold enemy warnings and match `#132` `BodyPlans.luau`:
  - `AshCantor`: violet `#9822FF` (core `#F0CDFF`)
  - `VaultWarden`: teal `#18D6B0` (core `#C8FFF0`)
  - `HollowSentinel`: pale blue `#78A0FF` (core `#F0F5FF`)
  - *(Baseline `HollowStalker`: red `#E21E34`, core `#FFB0AA`)*

## 1. Exact `#100` Tell Coverage & Untextured Mesh Slot Mapping

| Archetype | `tellId` | Shape | Provisional Ref (`#100`) | `usesCenter` | Rim Style | Tint Slot (`#102`/`#105`/`#109`) |
|---|---|---|---|---|---|---|
| `AshCantor` | `CantorBolt` | Projectile | `0.70 s`, `28` range | `false` | `DoubleDashedArchetype` | `LeftForearm`, `RightForearm` |
| `AshCantor` | `CantorHymn` | Circle | `1.00 s` + `0.35 s` hold, `r = 8` | **`true`** | `DoubleDashedArchetype` | `LeftForearm`, `RightForearm` |
| `AshCantor` | `CantorRetreat` | Retreat | `0.40 s`, `10` dist | `false` | `ColdGuardSteel` | `LeftForearm`, `RightForearm` |
| `VaultWarden` | `WardenSlam` | Circle | `0.95 s`, `r = 10` | `false` | `DoubleDashedArchetype` | `WeaponGlow` |
| `VaultWarden` | `WardenSweep` | Arc | `0.75 s`, `9` reach / `140°` | `false` | `SolidArchetype` *(parryable)* | `WeaponGlow` |
| `VaultWarden` | `WardenGuard` | Shield | `0.50 s` + `1.20 s` hold | `false` | `ColdGuardSteel` | `ShieldGlow` |
| `HollowSentinel` | `SentinelCleave` | Arc | `0.80 s` (P3 `0.60 s`), `12` / `120°` | `false` | `SolidArchetype` *(parryable)* | `WeaponGlow` |
| `HollowSentinel` | `SentinelPulse` | Circle | `1.10 s`, `r = 14` | `false` | `DoubleDashedArchetype` | `WeaponGlow`, `Chest` |
| `HollowSentinel` | `SentinelGlyph` | Circle | `1.20 s` + `0.50 s` hold, `r = 10` | **`true`** | `DoubleDashedArchetype` | `WeaponGlow`, `Chest` |
| `HollowSentinel` | `SentinelRush` | Line | `0.70 s`, `18` dist | `false` | `DoubleDashedArchetype` | `WeaponGlow` |
| `HollowSentinel` | `SentinelRecover` *(Tell + Pose)* | Recover | `0.90 s` (P2/P3 `0.65 s`, Rush `1.10 s`) | `false` | `ColdGuardSteel` *(0 particles)* | `WeaponGlow` |
| `HollowSentinel` | `SentinelKneel` *(PoseOnly)* | Kneel | `1.50 s` non-damaging | `false` | `ColdGuardSteel` | `Chest` |

*(Per Astra `#8168300539`: `HollowSentinel:158–159` emits `SentinelRecover` as both pose and tell — mapped here as a passive zero-particle punish-window spec (`signalKind = "Tell"`). `HollowSentinel:90` emits `SentinelKneel` via `body.pose()` only — marked `signalKind = "PoseOnly"` so callers route it from pose rather than tell.)*

## 2. Readability, Cleanup & Mobile Safety
- **Tell contrast:** Every hostile warning uses its `#132` per-enemy hue + brighter core/edge (zero yellow/gold enemy warnings) — remains crisp at `Low`, `reducedMotion`, `reducedFlashing`, and `mobileSafe`.
- **Resting emissives:** `#966EDC` (`200.8` dist vs `#F5C542`), `#A7B4C2` (`150.9` dist vs `#F5C542`).
- **Actor-local cleanup (Astra `#8165441735`):** Every spec sets `requiresActorCleanup = true` — destroy bolts, hymn rings, glyphs, and tell decals immediately on enemy death, player reset, retired `encounterId`, or gate crossing.
- **Zero extra lights:** `maxExtraShadowedLights = 0`, `maxExtraUnshadowedLights = 0`, `maxActiveEmittersPerActor = 2` (`1` on `Low`/`mobileSafe`).

## 3. Checks Run vs Not Run
- **Run (local Python 3.9.6):** `python3 tests/check_vfx_floor2_5.py`.
- **Not run:** `luau` / `luau-analyze` (absent on authoring Mac) and Roblox Studio integration once `#100` is wired.
