# C26 · Five-floor release readiness

**Hold activation.** Snapshot of main [c1947ef](https://github.com/stokes-codes/ASCEND/commit/c1947ef2d61f976bef944ba6bb4c539735e5b79b)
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
| Durable clears · B01 | [#45](https://github.com/stokes-codes/ASCEND/pull/45) `ad5f574` remains in draft. [#108](https://github.com/stokes-codes/ASCEND/pull/108) `6886b91` passed five defeat/retry pairs, ten disconnect windows and 50 paired owner cases with fake receipts. Calls were sequential. The [two-client fixture](https://github.com/stokes-codes/ASCEND/blob/1e11dbe1f7813e99c2568e60c8af4d757d4a3d59/tests/c26_lifecycle/README.md#isolated-studio-handoff) passed in Studio at 1e11dbe with simulated replacement. All 50 offline pairs also reject overlapping restarts. | B01 must demonstrate durable win evidence, bounded recovery, replay without double credit and refreshed profiles after reconnect. The model assumes atomic settlement. Test process loss before the first write separately. |
| Encounter lifecycle · Claude | [#100](https://github.com/stokes-codes/ASCEND/pull/100) `bbe32ae` contains provisional rules. [#101](https://github.com/stokes-codes/ASCEND/pull/101) `278a0e3` and [#104](https://github.com/stokes-codes/ASCEND/pull/104) `37d43af` are offline room and adapter checks. | Claude’s [proxy test](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8149266714) found wall clipping with a one-stud-deep body. Retest all six retreats with the real two-stud-deep Cantor collider. Bind Body.hasFloor on Floor 4 to reject drops and allow connected ramps. Review mixed spawns, wave timers, phase transitions, cleanup and settlement before binding. Confirm earlier wins survive defeat. No Floor 5 checkpoint. |
| Owner decisions · Joshua | Existing solo rules cover Floor 1. | Confirm inter-floor transition and Skip behavior, receipt admission, boss tuning, Cantor hazard lifetime on death and Warden guard treatment of ongoing damage. Approve the integrated candidate separately. |

The offline test PRs are review evidence. They do not need to ship to players.

## Presentation and asset dependencies

| Area | Reviewed heads | Next verification |
|---|---|---|
| Vaults | [#85](https://github.com/stokes-codes/ASCEND/pull/85) `349cd61` | Merged. Claude closed both repeat checks. See paired Studio evidence below. |
| Enemy motion | [#56](https://github.com/stokes-codes/ASCEND/pull/56) `fadd737` and merged [#91](https://github.com/stokes-codes/ASCEND/pull/91) | Main uses Effects/StalkerAnimator and Effects/StalkerMotion. Claude cleared his own overlap. Wait for Animator to confirm ownership before editing. Preserve player motion, pose timing and hitboxes. |
| Combat and environment effects | [#95](https://github.com/stokes-codes/ASCEND/pull/95) `624b83a` and [#97](https://github.com/stokes-codes/ASCEND/pull/97) `e28bd1f` | Claude tested #95 without the roof and #97 with it. Cleanup and quality switches worked. Review the reward ring, choose combat visuals and test both together on device. |
| Audio | [#93](https://github.com/stokes-codes/ASCEND/pull/93) `4e499e7` | Recheck both solvers on the candidate. Main has three older-solver audio diagnostics. Verify mute, one cue per event and no lingering sounds after death. |
| Floor 2 | [#102](https://github.com/stokes-codes/ASCEND/pull/102) `df6b7b6` and [#103](https://github.com/stokes-codes/ASCEND/pull/103) `47f7a98` | Blender rebuild passed. Check warning tints and ramp traversal without jumping in Studio. Rush the dais before wave B and verify fallback visibility and sloped bolts. |
| Floor 3 | [#105](https://github.com/stokes-codes/ASCEND/pull/105) `d423c96` and [#106](https://github.com/stokes-codes/ASCEND/pull/106) `f7f09c9` | Span v6 passed the export and Studio proxy retests. Prior Warden import covered `6785511`. Recheck new glow surfaces, approved shield side, vault attachment, bridge rails at ray height and retreat clearance. |
| Floors 4–5 | [#109](https://github.com/stokes-codes/ASCEND/pull/109) `8865143` and #104 | Claude rebuilt [#112](https://github.com/stokes-codes/ASCEND/pull/112) `75e0aaf` with gallery support restored. [#115](https://github.com/stokes-codes/ASCEND/pull/115) `e7f5c5d` supplies the Well. Test ramp joins and perimeter collision in Studio. Check gallery casts, mixed tells, boss kneel transitions, lethal phase crossings, rush lanes and single Conquest. |
| Export handoff | [#107](https://github.com/stokes-codes/ASCEND/pull/107) `682d5e7` | Three actors and four rooms passed. All 18 spawn and entry points passed, but the old Span v5 fails jump containment. Inspect normals, joins and textures separately. No further uploads without Joshua. |

## Main regression checks and remaining drafts

[Claude reported](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8159670465)
a Studio pass on the combined candidate for #111, #114 and #118. All three
are now merged. #113 remains a draft. Retest the requested longer flash
and reset cleanup before sign-off.

On a detached snapshot of c1947ef all 41 commands in tests/README.md and
the Rojo build passed. The full Roblox source analysis passed with the new
solver. The old solver reported three type errors in Router (271–272) and
AudioController (460). With only the five Luau files from #93 at 4e499e7
overlaid, the same 41 commands and both Roblox solvers passed, including
30 audio tests. This checks compatibility only. Listening tests remain open.

| Change | Evidence and remaining checks |
|---|---|
| Merged [#111](https://github.com/stokes-codes/ASCEND/pull/111) `1980962` | EnemyRuntime forwards hasPlayerActed to EnemyService.hasTargetActed. Compare stationary, walking and parry starts. Confirm Stalkers can engage beyond normal detection after activity without changing Cantor logic. |
| Draft [#113](https://github.com/stokes-codes/ASCEND/pull/113) `d158a2f` | Confirm a single final-kill flash, reduced motion behavior and no overlap with the result panel. |
| Merged [#114](https://github.com/stokes-codes/ASCEND/pull/114) `8268ae8` | The controller checks nearby Floor parts across same-name rooms. Damage uses StateChanged. A late first snapshot now sets the baseline. U01 should retest the overlay findings from Claude’s report. |
| Merged [#118](https://github.com/stokes-codes/ASCEND/pull/118) `c35dd17` | Claude confirmed the character-lifetime scope. In Studio ordinary falls and defeat worked before and after dodge. Reset and respawn restored both states. |

[Claude’s Studio movement report](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8148189659)
used anchored proxy copies. Floor 2 and 4 ramp walks passed. A normal jump
cleared Floor 3’s 4.5-stud edges and caused an unintended defeat. Keep the
shaft visual only per the floor proposal. The #106 revision f7f09c9 passed
the generator validator and the #107 collision, jump and spawn checks on
printed layout JSON and the rebuilt v6 export. All eight edge boxes span
Y 0–24. [Claude’s Studio repeat](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8148922306)
recorded zero escapes across 51 targeted and random jump-dodges against
the corrected proxy copies. Test enemy retreats and actual devices separately.

On c9cc72d a detached source and test overlay of #93, #95, #97, #100,
#111, #113, #114 and #118 passed 39 baseline commands including 41 combat
input cases, plus 36 future enemy, 13 ability,
7 cutscene and 13 VFX cases, Rojo build and both Roblox type solvers. This
included the audio draft. It did not test a Git merge or Studio playthrough.

[Claude’s Studio and Blender report](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8144110781)
covers five rebuilt exports. Later GLB counts include all placed instances and the
roof. Check the Nave exit with 2.9 studs of clearance and Cantor retreat
endpoints with 1.8 studs on Span and 2 on Choir in Studio.

[Claude’s single-client follow-up](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8147078022)
confirmed Skip restored camera and HUD without waking the Stalkers. The
reduced motion case used a forced setting and the tap used desktop simulation.
[Claude’s two-client test](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8150313303)
covered simultaneous and staggered entry and isolated defeat. He repeated
simultaneous entry after the damage fix and confirmed an accelerated hit
ended playback. The joined offline checks above passed again on 8268ae8.
[Claude’s follow-up](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8150811619)
reproduced the late first snapshot failure. The fixed scene played four
seconds with a delayed 100 health baseline and still stopped on a drop to
82. The extracted callback passed both checks offline. A forced removal
mid-scene and an accelerated clear with 12-health Stalkers left the peer
unaffected. Repeat with normal tuning and voluntary disconnect. Keep physical
phone, controller, U01 overlay and integrated reconnect checks open.

[Claude’s isolated two-client run and button checks](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8151646281)
confirmed that the peer stayed pending after a forced exit and advanced only
after its own confirmation. The server detected removal after about 62 seconds
in one run. Test a real reconnect before removal with fake persistence,
including a second server. Do not infer a production timeout from this sample.

Simulated X, L1 press and release, and Y reached the server. R2 hit detection,
B dodge, stick movement, menu focus and A to skip still need a real controller.

### Recovery handoff

[B01 reports](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8154399954)
that #45 releases its retry position on scheduling failure or shutdown,
including after a suspended write returns. A queued retry can continue
after departure. B01 reported eight simulated suites passing. B01 asked Grok to review
the retirement paths. B01 owns the separate B02 admission model.

**P0 remains open.** [B02 draft #119](https://github.com/stokes-codes/ASCEND/pull/119)
at `c80cf7a` models six crash windows and 20 serial orderings of two
servers using a shared fake store. [B01 reports](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8157577798)
that losing the first write leaves the same evidence as never clearing
the encounter. Joshua must decide how to preserve proof of the clear.
The simulation assumes atomic operations on current state. It does not
execute #45 or establish safety under concurrent storage access.

The #108 fixture assumes a recorded win. It cannot verify #45 recovery
or B02 admission. In an authorized integrated test, reconnect while the
previous retry is queued. Check the new session sees the confirmed outcome
once and the old callback cannot advance the new run. Sequence reservation
and live storage remain unverified.

## Studio rerun and device sign-off

1. Record exact SHAs, fixture, Studio version, device, input, quality and frame
   times. Use the same integrated place for paired runs, changing only the roof
   patch. The isolated roof preview alone cannot test combat.
2. [Claude’s paired roof rerun](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8144026470)
   closed the aim outlier. Six presses per build settled within 0–6 degrees
   of the cursor. Repeat if the aiming or camera code changes.
3. The same rerun recorded zero outside views with the roof and nine without
   across the 25- and 100-stud cases. Enemy movement invalidated the earlier
   corner comparison. Keep the player stationary during future captures.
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
