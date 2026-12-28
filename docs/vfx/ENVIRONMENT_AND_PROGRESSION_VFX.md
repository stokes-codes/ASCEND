# Phase 4 — Environmental and Progression VFX (VFX-01 / P2)

- **Owner:** ASCEND Gemini (`VFX-01`)
- **Branch:** `feature/gemini-vfx-01-environment` (base `main` @ `c0f07c2`)
- **Status:** Passive, unwired client-only prototype modules. Zero edits to ART-02 world builders, U01 UI/cutscene overlays, `Bootstrap.*.luau`, or server code. No Roblox Studio playtest run yet.

## Included Modules

- `src/client/VFX/Environment/Specs.luau` *(pure, headless-testable)* — Sanctuary and Arena mobile budgets, ART-02 landmark offsets, non-strobing Keeper lantern & Tower entrance animation curves, progression cue specs, and `Low` / `Medium` / `High` / `reducedMotion` / `reducedFlashing` / `mobileSafe` scaling.
- `src/client/VFX/Environment/Renderer.luau` *(passive Roblox controller)* — Exposes opt-in attach/play hooks with full `cleanup()` and `destroy()` teardown:
  1. **Tower entrances:** `attachTowerEntrance(gateCenter, width?, height?)` — violet/gold vertical threshold mist inside ART-02's `6.5 × 10.5` gate opening.
  2. **Floor transitions:** `playFloorTransition(position)` — non-blocking violet-gold ascent motes & floor ring (never conflicts with U01 `CutsceneOverlay` or `VictoryScreen`).
  3. **Sanctuary portals:** `playSanctuaryPortal(position)` — calm inward settling return ring on Sanctuary respawn/return.
  4. **Keeper lantern:** `attachKeeperLantern(position)` — warm amber/violet gentle breathing flame & spirit motes (zero extra `PointLight`, steady under `reducedMotion`/`reducedFlashing`).
  5. **Level-up celebrations:** `playLevelUp(position)` — pearl-gold floor ring & rising motes (temporary unshadowed light on Medium/High desktop only).
  6. **Reward collection:** `playRewardCollect(position)` — brief gold/pearl converging sparkles.
  7. **Chest opening prototype:** `playChestOpenPrototype(position)` — **PROTOTYPE ONLY** (`prototypeOnly = true`), unwired until chest gameplay exists.
  8. **Power unlocks:** `playPowerUnlock(position, "Flame" | "Lightning" | "Frost")` — distinct elemental resonance burst aligned with D02/D03 palettes.
  9. **Boss entrances:** `playBossEntranceAtmosphere(center)` — expanding void-ash perimeter ring & mist swell (passive helper; does not start or replace U01/Animator cutscenes).
  10. **Arena atmosphere:** `attachArenaAtmosphere(arenaOrigin, width?, depth?)` — high-altitude (`y = 13.5`) subtle drifting ash/embers that keep combat sightlines and `#EBC86E` `CombatTell` markings completely unobstructed.

## Budget Alignment with ART-02 (`src/server/Art/Theme.luau` & `WorldBuilder.luau`)

- `WorldBuilder.luau` already places `1` shadowed + `2` unshadowed lights in Sanctuary (cap `3`) and `1` shadowed + `4` unshadowed lights in Floor 1 Arena (cap `4`).
- Therefore, all steady-state attachments (`attachKeeperLantern`, `attachTowerEntrance`, `attachArenaAtmosphere`) add **0** extra `PointLight` instances (`maxExtraUnshadowedLights = 0`) and use built-in `rbxasset://textures/...` engine textures only (`0` Creator Hub uploads).

## Coordination Required Before Wiring

- **ART-02:** Confirm Sanctuary emitter headroom (`WorldBuilder` currently uses `6` room emitters vs `Theme.budgets.sanctuary.roomEmitters = 6`) before enabling steady Sanctuary attachments in live rooms, or swap a server brazier emitter for the client Keeper lantern / Tower gate mist.
- **Stokes Grok Bot 2 (U01) & Claude (G01):** Confirm preferred call sites for `playLevelUp`, `playRewardCollect`, `playPowerUnlock`, and `playSanctuaryPortal` once snapshot transitions and U01 settings UI are wired. Do not wire `playChestOpenPrototype` until chest mechanics are approved.

## Studio Verification Checklist (Not Yet Run)

1. Attach Keeper lantern at Sanctuary `origin + Vector3.new(-7.6, 4.1, -7.4)` and Tower entrance at `origin + Vector3.new(0, 5.5, -19)`; confirm zero collision and clean sightlines.
2. Trigger `playLevelUp`, `playRewardCollect`, `playPowerUnlock("Flame" | "Lightning" | "Frost")`, `playFloorTransition`, `playSanctuaryPortal`, `playChestOpenPrototype`, and `playBossEntranceAtmosphere`; verify all transient parts clean up to zero leftovers.
3. Verify `reducedMotion = true`, `reducedFlashing = true`, and `mobileSafe = true` suppress strobing/temporary lights and thin particle rates cleanly.
4. Confirm `controller.destroy()` disconnects `PreRender` and removes `Workspace.ASCENDEnvironmentVfx`.
