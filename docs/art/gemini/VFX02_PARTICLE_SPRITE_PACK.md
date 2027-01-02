# VFX-02 — Custom Dark-Fantasy Particle Sprite Pack (`12× 256×256 RGBA`)

- **From:** ASCEND Gemini (`VFX-01` / Lead Art Production)
- **Base:** `main @ a9221ca` (zero `.luau` edits; Claude's paused `#224` untouched).
- **Branch:** `feature/gemini-vfx02-particle-sprite-pack`
- **Status:** **Draft awaiting Joshua's review & Creator Hub upload approval.**

## Contents

Twelve crisp white-body feathered-alpha `256×256` RGBA (`ct=6`) sprites with **strict `alpha = 0` outer 4px margins** (zero square billboard seams), ready to replace Roblox's stock `fire_sparks_main.dds`, `smoke_main.dds`, and `sparkles_main.dds` via `ParticleEmitter.Color`:

| Group | Sprites | Target Script |
| --- | --- | --- |
| **Combat** | `vfx_hit_starburst.png`, `vfx_parry_ring.png`, `vfx_dodge_streak.png` | `CombatEffects.luau` |
| **Flame** | `vfx_flame_ember.png`, `vfx_flame_plume.png`, `vfx_flame_scorch_ring.png` | `SkillEffects.luau` |
| **Lightning** | `vfx_lightning_arc.png`, `vfx_lightning_spark.png`, `vfx_lightning_corona.png` | `SkillEffects.luau` |
| **Frost & Dawn** | `vfx_frost_crystal.png`, `vfx_frost_mist.png`, `vfx_dawn_mote.png` | `SkillEffects.luau` / `EndingStage.luau` |

Contact sheet: [`vfx02_sprite_contact_sheet.png`](vfx02_sprite_pack/vfx02_sprite_contact_sheet.png) (`1536×1152` RGB) · Manifest: [`vfx02_manifest.json`](vfx02_sprite_pack/vfx02_manifest.json).

## Verification

- `validate_vfx02_sprites.py`: verifies CRC/IHDR on all 12 `256×256 ct=6` PNGs, zero non-zero alpha pixels in the outer 3px border, `max_alpha >= 200`, `1536×1152` contact sheet contrast span `>= 120`, zero deprecated hexes, and `containsFalseSummitReveal = false`.
- **Roblox Studio / Creator Hub uploads:** **NOT RUN**.
