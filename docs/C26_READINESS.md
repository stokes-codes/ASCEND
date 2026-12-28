# C26 · Five-floor release readiness

**Hold activation.** Snapshot of main [71ddd7d](https://github.com/stokes-codes/ASCEND/commit/71ddd7df85b07a1d3c50cf1757a268bdc7d42deb)
and the reviewed PR heads on 28 December 2026. Recheck changed heads before
using this evidence. Joshua owns merge, upload and activation decisions.

[Server bootstrap](../src/server/Bootstrap.server.luau) calls
`Lifecycle.boot({})`. [Tower tuning](../src/server/Tower/Tuning.luau)
defines only Floor 1. [TowerService](../src/server/Tower/TowerService.luau)
starts there and returns to Sanctuary. The five-floor startup message describes
the target. Separate Studio fixtures can exercise features while live boot
remains inactive. Keep the [integration checklist](M1_INTEGRATION.md) and
[playtest matrix](MILESTONE_1_PLAYTEST_MATRIX.md) for detailed procedures.

## What must be true before a playable build

| Boundary and owner | Evidence available | Remaining gate |
|---|---|---|
| Boot and first run · Astra and Claude | Main maps server scripts through [Rojo](../default.project.json). C13 and wiring tests simulate join, replay and return. | In a disposable integrated build, verify exactly one character, owner-only initial state, selection of each starter, two waves, defeat, victory countdown and Skip. Keep the extra skill slots locked. |
| Durable clears · B01 | [#45](https://github.com/stokes-codes/ASCEND/pull/45) `6df9173` is draft. [#108](https://github.com/stokes-codes/ASCEND/pull/108) `21d8629` models five defeat/retry pairs and ten disconnect windows with fake receipts. | B01 must demonstrate durable win evidence, bounded recovery, replay without double credit and refreshed profiles after reconnect. The model assumes atomic settlement. Test process loss before the first write separately. |
| Encounter lifecycle · Claude | [#100](https://github.com/stokes-codes/ASCEND/pull/100) `2965dc3` contains provisional rules. [#101](https://github.com/stokes-codes/ASCEND/pull/101) `278a0e3` and [#104](https://github.com/stokes-codes/ASCEND/pull/104) `27d2546` are offline room and adapter checks. | Review mixed spawns, wave timers, phase transitions, cleanup and settlement before binding. Confirm earlier wins survive defeat. No Floor 5 checkpoint. |
| Owner decisions · Joshua | Existing solo rules cover Floor 1. | Confirm inter-floor transition and Skip behavior, receipt admission, boss tuning, Cantor hazard lifetime on death and Warden guard treatment of ongoing damage. Approve the integrated candidate separately. |

The offline test PRs are review evidence. They do not need to ship to players.

## Presentation and asset dependencies

| Area | Reviewed heads | Next verification |
|---|---|---|
| Vaults | [#85](https://github.com/stokes-codes/ASCEND/pull/85) `349cd61` | Claude reported both rooms, legacy bars, gables, reset, wall dashes and 64 camera views passed. Repeat the free-mouse aim anomaly and extreme corner camera escape against main. See protocol below. |
| Enemy motion | [#56](https://github.com/stokes-codes/ASCEND/pull/56) `fadd737` and merged [#91](https://github.com/stokes-codes/ASCEND/pull/91) | Main uses Effects/StalkerAnimator and Effects/StalkerMotion. Claude cleared his own overlap. Wait for Animator to confirm ownership before editing. Preserve player motion, pose timing and hitboxes. |
| Combat and environment effects | [#95](https://github.com/stokes-codes/ASCEND/pull/95) `624b83a` and [#97](https://github.com/stokes-codes/ASCEND/pull/97) `e28bd1f` | Claude reports CLI checks passed. Rerun Studio for readable hit boundaries, hollow rings, reward colors distinct from hostile tells, lantern attachment and cleanup. |
| Audio | [#93](https://github.com/stokes-codes/ASCEND/pull/93) `4e499e7` | Recheck both solvers on the candidate. Main has three older-solver audio diagnostics. Verify mute, one cue per event and no lingering sounds after death. |
| Floor 2 | [#102](https://github.com/stokes-codes/ASCEND/pull/102) `df6b7b6` and [#103](https://github.com/stokes-codes/ASCEND/pull/103) `cccc1c2` | Rebuild. Inspect collar normals, lectern, arch orientation, independent warning meshes and ramp traversal without jumping. Rush the dais before wave B and verify fallback visibility and sloped bolts. |
| Floor 3 | [#105](https://github.com/stokes-codes/ASCEND/pull/105) `d423c96` and [#106](https://github.com/stokes-codes/ASCEND/pull/106) `5417cfe` | Prior Warden import covered `6785511`. Recheck new glow surfaces, approved shield side, vault attachment, bridge rails at ray height and retreat clearance. |
| Floors 4–5 | [#109](https://github.com/stokes-codes/ASCEND/pull/109) `655a52c` and #104 | Confirm choir and well generator heads when available. Check gallery casts, mixed tells, boss kneel transitions, lethal phase crossings, rush lanes and single Conquest. |
| Export handoff | [#107](https://github.com/stokes-codes/ASCEND/pull/107) `33c1743` | Four earlier local packs passed structural checks. Repeat on the rebuilt outputs. The harness covers Cantor, Warden, Nave and Span only. Inspect normals, joins and textures separately. No further uploads without Joshua. |

## Studio rerun and device sign-off

1. Record exact SHAs, fixture, Studio version, device, input, quality and frame
   times. Use the same integrated place for paired runs, changing only the roof
   patch. The isolated roof preview alone cannot test combat.
2. Reproduce [Claude's roof observations](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8143419617).
   With a free mouse, hold the same cursor and camera positions. Record aim at
   input, release and strike for Cinder Sweep with and without the vault. One
   outlier in six cases needs confirmation before assigning cause.
3. Retry the same 60 exact-corner views at 100 studs on each build. Record
   camera position relative to walls and whether the player stays visible.
   Earlier counts were 6 escapes with vaults and 41 without. Keep these
   provisional until a valid repeat. Include normal zoom and a reset.
4. Run Server & Clients with two independent solo owners. Disconnect one during
   combat, then after a simulated committed win before acknowledgement.
   Rejoin, replay a stale callback and verify no effects on the other owner.
   Use fake persistence. Check cleanup after repeated returns and respawns.
5. Repeat on desktop mouse, controller and a physical phone with touch. Check
   thumb reach, safe areas, readable tells, reduced motion, mute and frame
   time under overlapping effects. Record untested devices explicitly.

[Claude's earlier Warden import](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8143093479)
and [Gemini's generator changes](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8143350398)
refer to distinct versions. Rebuilding an export does not authorize uploading it.
