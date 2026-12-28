# ASCEND VFX Architecture and Implementation Plan (VFX-01)

- **Owner:** ASCEND Gemini (Lead Visual Effects & Cinematic Designer)
- **Task ID:** `VFX-01`
- **Branch:** `feature/gemini-vfx-01`
- **Status:** PR #1 delivers **Phase 1 (Reusable Client VFX Foundation)** and **Phase 2 (Floor 1 Combat Visual Effects)** as a working client-only prototype. No Roblox Studio playtest has been run yet on this branch.

---

## 1. Design Principles & Guardrails

1. **Client-only presentation:** Every runtime module lives under `src/client/VFX/` and `src/client/Effects/`. VFX never touch damage calculations, hitboxes, cooldowns, combat timing, rewards, remotes, or shared contracts (`src/shared/Types.luau`, `docs/API_CONTRACTS.md`).
2. **Readable combat first:** Enemy attack warnings (`CombatTell`) are **never culled** by distance LOD or downgraded below readable shape + dark outline (`#1A1408`) + pale-gold progress (`#EBC86E`, 5.84:1 contrast on `#48454C` arena floor) at any graphics preset (`Low` / `Medium` / `High`), `reducedMotion`, or `reducedFlashing` setting.
3. **Zero runtime allocation spikes:** Particle emitters, unshadowed point lights, trail carriers, expanding rings, floating combat text, and floor primitives are pre-allocated in bounded pools with generation-token stale-release protection and automatic per-frame TTL sweeping.
4. **D02 / D03 mobile budget ceiling:** Even at `High`, live VFX caps never exceed the D02/D03 combat arena ceilings (`<= 12` active emitters, `<= 4` active trails, `<= 4` unshadowed temporary lights, `16` pooled parts).
5. **No unapproved external assets:** All runtime effects use procedural Roblox instances and built-in `rbxasset://textures/...` engine textures only. See [ASSET_PROVENANCE.md](ASSET_PROVENANCE.md).

---

## 2. Module Architecture

```
src/client/VFX/
  Settings.luau   (pure)  — Low / Medium / High presets, effectIntensity, reducedMotion,
                            reducedFlashing, cameraShakeScale, mobileSafe resolution.
  Presets.luau    (pure)  — Canonical dark-fantasy RGB palettes (Flame, Lightning, Frost,
                            Defense, Hostile Tell, Progression), WCAG contrast checker,
                            built-in engine texture manifest.
  Budget.luau     (pure)  — Distance-based LOD (with non-cullable Tell invariant),
                            particle/shake/flash scaling, live category cap tracker.
  Pool.luau       (pure)  — Generic fixed-capacity slot pool with generation tokens,
                            TTL auto-sweep, releaseAll, and teardown stats.
  TellPlan.luau   (pure)  — CombatTell validation, duplicate suppression, server-time
                            progress sampling, and non-color-only shape descriptors.
  Runtime.luau    (Roblox) — Pooled Parts, ParticleEmitters, unshadowed PointLights,
                             Trails, BillboardGui rings, and floating labels driven by
                             one shared PreRender loop + cleanup().
  TellVfx.luau    (Roblox) — Passive CombatTell ground-shape renderer (StalkerSwipe fan,
                             StalkerLunge lane, StalkerRecover non-damaging ash exhale).

src/client/Effects/
  CombatEffects.luau      — Backward-compatible Floor 1 combat VFX facade preserving
                            every CombatController signature verbatim while routing
                            through src/client/VFX/*.
```

### Pure vs. Roblox split
The five core logic modules (`Settings`, `Presets`, `Budget`, `Pool`, `TellPlan`) contain zero Roblox engine globals so `luau tests/vfx.luau` and `luau-analyze` can verify every budget rule, pool lifecycle, LOD curve, accessibility clamp, and contrast ratio headlessly.

---

## 3. Quality Presets & Accessibility Matrix

| Setting / Cap | Low (Mobile / Reduced) | Medium (Default) | High (PC Ceiling) | D02/D03 Arena Cap |
|---|---:|---:|---:|---:|
| `particleScale` | 0.35 | 0.70 | 1.00 | — |
| `maxEmitters` | 4 | 8 | 12 | <= 12 |
| `maxTrails` | 2 | 3 | 4 | <= 4 |
| `maxLights` (unshadowed) | 0 | 2 | 4 | <= 4 |
| `maxAfterimages` (Dodge) | 1 | 2 | 3 | — |
| `maxPoolParts` | 8 | 12 | 16 | <= 16 |
| `enableGroundScorch` | No | Yes | Yes | — |
| `cameraShakeScale` | 0.40 | 0.75 | 1.00 | 0 in Reduced Motion |
| `flashAlphaCap` | 0.55 | 0.78 | 0.92 | <= 0.42 in Reduced Flashing |
| `lodNear` / `lodFar` / `maxDrawDistance` | 28 / 55 / 75 | 40 / 80 / 110 | 55 / 105 / 150 | Tells never culled |

- **`reducedMotion` (or `GuiService.ReducedMotionEnabled`):** Forces `cameraShakeScale = 0`, drops to Low particle/trail caps, keeps 1 dodge afterimage, disables ground scorch clutter, and preserves full CombatTell shapes and timing.
- **`reducedFlashing`:** Disables temporary PointLight spikes (`maxLights = 0`), caps flash opacity at `0.42`, softens Highlight fill/outline opacity, lowers particle `LightEmission`, and removes late tell brightness spikes while preserving outline contrast and progress fill growth.
- **`mobileSafe`:** Caps preset at `Medium` (down from `High`) and limits temporary unshadowed lights to `<= 1`.

---

## 4. Phased Delivery Status

| Phase | Scope | Status | Artifact / Path |
|---|---|---|---|
| **Phase 1** | Reusable client VFX foundation (pooling, presets, LOD, cleanup, accessibility) | **Working Prototype (PR #1)** | `src/client/VFX/*`, `tests/vfx.luau`, `tests/check_vfx.py` |
| **Phase 2** | Floor 1 combat VFX (trails, impacts, Cinder Sweep, Parry, Block, Dodge, Tells, spawn/defeat/victory) | **Working Prototype (PR #1)** | `src/client/Effects/CombatEffects.luau`, `src/client/VFX/TellVfx.luau` |
| **Phase 3** | Isolated Lightning & Frost elemental VFX prototypes (unwired until abilities ship) | Planned (PR #2) | `src/client/VFX/Prototypes/` |
| **Phase 4** | Sanctuary, Keeper lantern, floor transition, portal & reward VFX (coordinated with ART-02 & U01) | Planned (PR #3) | `src/client/VFX/Environment/` |
| **Phase 5** | Major Boss Cinematic Visual Direction Package (Cinderlock, Glasscrown, Riftmason, The Uncrowned) | Planned (PR #4, Concept Ref Only) | `docs/vfx/BOSS_CINEMATICS.md` |
| **Phase 6** | Performance telemetry, U01 settings binding, and Studio playtest tuning | In Progress (settings API ready in PR #1) | Pending Studio validation |

---

## 5. Integration Instructions (No Conflicts with Active PRs)

- **Immediate (no edits required to `CombatController.luau`):** Because `CombatEffects.luau` preserves every existing function signature (`swing`, `slam`, `sweep`, `prepare`, `dodge`, `hit`, `parry`, `parried`, `guard`, `hurt`), Floor 1 combat automatically uses pooled trails, impacts, scorch discs, parry rings, dodge takeoff bursts, and quality/accessibility scaling.
- **Follow-up wiring for Claude (G01) once `#85` / `#90` settle:**
  - **Do NOT wire `CombatEffects.showTell` yet:** the server (`StalkerBody.luau`) currently draws Stalker floor warnings, so wiring `showTell` now would double-draw markings. `TellPlan.luau` / `TellVfx.luau` match `TellShape.luau` (`StalkerLunge`: width `6`, from `-3` to `17`) and stay passive until server-drawn strips are handed over.
  - On blocked hit (`isBlocking` absorb): call `CombatEffects.blockedHit(body.root)`.
  - On 0-mana guard break: call `CombatEffects.guardBreak(body.root)`.
  - On run cleared / defeat / arena teardown: call `CombatEffects.playerVictory(body.root)`, `CombatEffects.playerDefeat(body.root)`, and `CombatEffects.cleanup()`.
- **Follow-up wiring for Stokes Grok Bot 2 (U01):**
  - Bind future graphics/accessibility toggles directly to `CombatEffects.setQuality`, `CombatEffects.setEffectIntensity`, `CombatEffects.setReducedMotion`, `CombatEffects.setReducedFlashing`, `CombatEffects.setSettings`, and `CombatEffects.getSettings`.

---

## 6. Studio Verification Checklist (Not Yet Run)

1. Run `rojo build -o ASCEND-test.rbxlx` and open in Roblox Studio.
2. Verify Basic 1 / 2 / 3 Flame weapon trails, Basic 3 ground scorch, and Skill1 Cinder Sweep cone readability without blocking Stalker poses.
3. Verify Parry open ring vs. Parry success double-ring + sparks + `PARRY!` callout vs. Block shield plane (never visually identical).
4. Verify Dodge takeoff burst + afterimages stay smooth with zero frame hitch across repeated dodges.
5. Toggle `CombatEffects.setQuality("Low")`, `setReducedMotion(true)`, and `setReducedFlashing(true)` and confirm:
   - Camera shake drops to zero in Reduced Motion.
   - Temporary lights drop to zero in Low / Reduced Flashing.
   - `StalkerSwipe` and `StalkerLunge` attack warnings remain clearly readable.
6. Confirm `CombatEffects.getPoolStats()` returns active counts to `0` after effects expire and after `CombatEffects.cleanup()`.
