# Slice 0 — playtest and acceptance matrix (D02 proposal)

Status: **D02 proposal**, except the **Approved owner decisions** recorded in [SLICE_0_VERTICAL_SLICE.md](SLICE_0_VERTICAL_SLICE.md#approved-owner-decisions-27-dec-2026). Not implemented. **No Roblox Studio playtest has been run. No Luau test has been run for this matrix.**

This matrix turns [SLICE_0_VERTICAL_SLICE.md](SLICE_0_VERTICAL_SLICE.md) into reproducible checks. It does not change D01 numbers, `tellId` values, rewards, or [API_CONTRACTS.md](API_CONTRACTS.md). Presentation reads come from [SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md](SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md). Victory countdown, Skip, same-step victory precedence, and durable reward recovery follow Joshua’s 27 Dec 2026 owner decisions. Combat HUD rows for the Foes list, text tell timer, flag chips, and combat Run label follow Joshua’s 27 Dec 2026 full-declutter ruling in [U01_HUD_AND_ONBOARDING_HANDOFF.md](U01_HUD_AND_ONBOARDING_HANDOFF.md).

Static reading of docs is not a playtest. A filled Observed Result cell requires a real Studio session, the tested commit SHA, the device, and the date. Until then every Observed Result stays **Not run**.

## How to use this matrix

1. Use a disposable Baseplate. Do not publish. Do not run live DataStore tests.
2. Record the commit SHA under test before Play.
3. Run **Planned checks** in order unless a row says it can stand alone.
4. Write Observed Result only after the check actually ran. If it did not run, leave **Not run**.
5. Never copy a Planned pass criterion into Observed Result.
6. Slice 0 acceptance still requires Joshua’s feel gate in the Slice 0 spec. This matrix does not replace that gate.

Placeholders for a future run:

| Field | Value for this proposal |
|---|---|
| Branch | |
| Commit | |
| Device | |
| Date | |
| Tester | |
| Studio playtest | **Not run** |
| Luau / Rojo checks | **Not run** |

## Result columns

Every check uses the same four result fields:

- **Observed Result** — `Not run` until a real session fills it with Pass, Fail, or Blocked plus a short note.
- **Commit** — blank until a real session records the SHA.
- **Date** — blank until a real session records the date.
- **Device** — blank until a real session records PC, touch, or controller.

Do not invent Pass.

## Shared setup (planned)

These steps are the common start. They are not claimed as run.

1. `rojo serve`, connect Rojo to a disposable Baseplate, Play.
2. Confirm ASCEND ready lines still appear if A01 boot is present on the tested branch.
3. Confirm Sanctuary spawn. Confirm `ServiceTypes` is absent on the client.
4. Choose Flame if the session has no starter. Confirm a second `ChoosePower` is rejected.
5. `StartRun` with `modeId = "Solo"`. Confirm Floor 1, encounter `F1-Stalkers`.

Slice 0 accepted actions: `Basic`, `Dodge`, `Parry`, `Block`, `Skill1`. `Skill2`, `Skill3`, and `Ultimate` reject as `Unavailable`.

Player baseline: level 1, max health 100, max mana 100, mana regen 8 per second starting 0.60 s after the last mana spend. Slice 0 combat stats stay at those values.

---

## 1. Combat feel

### 1.1 Basic combo

**Planned steps**

1. Enter Floor 1. Face one HollowStalker at about 6 studs.
2. Press Basic three times with less than 0.70 s between presses.
3. Wait more than 0.70 s. Press Basic once.
4. Repeat a three-hit chain and note whether hits 1–2 are short forward swipes and hit 3 is a wider Flame burst.

**Pass criteria**

- Hits 1–2: wind-up 0.08 s, active window 0.12 s, damage 10 then 12, reach 8 studs, arc 50°.
- Hit 3: wind-up 0.12 s, active window 0.16 s, damage 18, reach 10 studs, arc 80°.
- Earliest next Basic is 0.28 s from accept.
- Combo resets after 0.70 s without a Basic, so the later press is Basic 1 again.
- Mana stays 0 cost. Client-supplied damage has no effect.
- Connected hits are visible on the Stalker health from `EnemySnapshot`.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| CF-BASIC-01 | Not run | | | |

### 1.2 Flame Skill1 / Cinder Sweep

**Planned steps**

1. Stand about 10 studs from a HollowStalker.
2. Cast `Skill1` (**Cinder Sweep**).
3. Watch the cone, the direct hit, and the Burn ticks.
4. Recast immediately. Then wait 5.0 s and recast.

**Pass criteria**

- Wind-up 0.18 s, active hit window 0.10 s.
- 70° cone, 16 studs, one pulse, direct hit 22.
- Mana cost 22. Cooldown 5.0 s.
- Immediate recast rejects as `Cooldown`.
- After 5.0 s, Skill1 is usable if mana allows.
- Cone presentation matches the visual brief: shape plus pulse, not color alone.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| CF-SWEEP-01 | Not run | | | |

### 1.3 Burn DoT ticks

**Planned steps**

1. Land Cinder Sweep on a HollowStalker that will survive the direct 22 damage (Floor 1 health 60).
2. Do not hit that Stalker again.
3. Count Burn ticks for 3 s.
4. Reapply Burn with a second Cinder Sweep after cooldown if the Stalker still lives, or on a fresh Stalker.
5. Optionally leave a low-health Stalker to die from Burn after the last `ApplyDamage` return.

**Pass criteria**

- Burn deals 4 damage/s for 3 s, ticking once per second.
- Intensity does not stack. Reapply refreshes duration.
- Tick feedback is visible and audible per the visual brief.
- A Burn kill still counts as a death for encounter clear.
- Floor clear does not fire only because `ApplyDamage` returned.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| CF-BURN-01 | Not run | | | |

### 1.4 Dodge and fallback facing

**Planned steps**

1. With a move vector, Dodge sideways through a telegraphed `StalkerSwipe` or `StalkerLunge`.
2. Stand still so the move vector is near zero. Dodge again.
3. Confirm the dash still travels 12 studs.
4. Spend mana to below 10. Attempt Dodge.
5. Dodge, then immediately try to act during stun if a hit landed; confirm dodge does not cancel stun.

**Pass criteria**

- Dash is 12 studs over 0.28 s. Distance stays server-fixed.
- Client sends the current move vector in `aim`, or facing if the move vector is near zero.
- Server flattens Y, rejects NaN/infinite values, falls back to the server-side `HumanoidRootPart` look vector below `1e-3`, then normalizes.
- Facing is never taken from a client-supplied look vector.
- I-frames last 0.22 s starting 0.04 s after accept and can avoid a telegraphed hit.
- Mana cost 10. Cooldown 1.10 s.
- Dodge at insufficient mana rejects as `InsufficientMana`.
- `isDodging` is true during the dash.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| CF-DODGE-01 | Not run | | | |

### 1.5 Parry 0.18 s window and server-side latency grace

**Planned steps**

1. Face a HollowStalker and Parry so the 0.18 s server window covers `StalkerSwipe`.
2. Confirm success: hit negated, Stalker stagger 0.80 s, +8 mana.
3. Parry too early so the window expires before the hit. Confirm fail: recover 0.35 s, no i-frames, cooldown 1.40 s still spent.
4. Repeat at least three successful parries across a clear, matching the Slice 0 playtest script.
5. If a debug ping clamp exists, confirm grace uses server-side data only, such as clamped `Player:GetNetworkPing()`, and is capped at 0.10 s. Confirm `CombatAction` sends no client timestamp.

**Pass criteria**

- Server window is 0.18 s plus latency grace capped at 0.10 s.
- No client timestamp is sent or trusted.
- Success negates the triggering hit, staggers the attacker 0.80 s, restores 8 mana.
- Fail recovers 0.35 s with no i-frames.
- Failed Parry does not refund the cooldown.
- Successful Parry does not reset skill cooldowns.
- `isParrying` is true during the window.
- Parry success is readable with audio muted.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| CF-PARRY-01 | Not run | | | |

### 1.6 Block hold, release, mana drain, and 0-mana break

**Planned steps**

1. Hold Block and take a frontal `StalkerSwipe`.
2. Note health loss versus an unblocked swipe (Floor 1 swipe damage 12).
3. Watch mana while holding. Release Block.
4. Hold Block while moving. Confirm slower move.
5. Drain mana to 0 while holding Block. Confirm Block drops.
6. After the 0-mana break, send Block `released` if that D01 C16 field exists. Confirm silent no-op, not `ActionRejected`.
7. While Blocking, press Basic or Dodge. Confirm Block ends because another action was accepted.

**Pass criteria**

- Block is a hold, separate from Parry.
- Incoming frontal damage ×0.50. Move speed ×0.45.
- Drain 8 mana per second while held. No cooldown while held.
- Ends on release, death, stun, 0 mana, or another accepted action.
- `isBlocking` tracks the hold.
- 0-mana break is visible. Dodge and Skill1 then reject as `InsufficientMana` if mana is still 0.
- D01 C16: `released` is valid only on `Block`; a release while not blocking is a silent no-op. If `released` is not yet on the contract, record Blocked and do not invent a pass.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| CF-BLOCK-01 | Not run | | | |

### 1.7 Locked skills, rate limit, and invalid aim

**Planned steps**

1. Attempt `Skill2`, `Skill3`, and `Ultimate`.
2. Spam Basic faster than 8/s.
3. Send invalid aim if a debug client exists: non-Vector3, NaN, infinite, or magnitude below `1e-3` on a non-Dodge action.
4. Attempt any combat action while dead.

**Pass criteria**

- Locked skills reject as `Unavailable`.
- Rate above 8/s rejects as `RateLimited` and produces no extra hits.
- Invalid aim rejects as `Invalid`. Dodge near-zero after Y flatten uses facing fallback instead of reject.
- Dead actions reject as `Dead`.
- `ActionRejected` is rate-limited. D01 C02 recommends at most 4 rejection events per second; extras drop.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| CF-REJECT-01 | Not run | | | |

---

## 2. Wave clear and encounter lifecycle

Encounter `F1-Stalkers`: four HollowStalkers. Two spawn immediately. Two spawn when the first pair is dead or after 8 seconds, whichever comes first.

Clear signal under D01 C18: after the last authored wave has spawned, EnemyService or BossService fires `OnEncounterCleared(encounterId)` once when no encounter enemies remain, including Burn kills. Tower looks up the bound player. Combat does not fire `OnEncounterCleared`. `DamageResult.killedEnemyIds` is not enough to clear a floor.

### 2.1 Two-wave sequencing

**Planned steps**

1. Start Solo. Count living HollowStalkers at spawn.
2. Kill the first pair quickly, before 8 seconds.
3. Confirm the second pair spawns.
4. Repeat on a new run and wait 8 seconds without killing the first pair. Confirm the second pair still spawns.

**Pass criteria**

- Wave 1 is two HollowStalkers.
- Wave 2 is two HollowStalkers, spawned when the first pair is dead or after 8 seconds, whichever comes first.
- Total authored count is four.
- `RunChanged.encounterId` is present and stable for the run.
- Enemy IDs in `EnemySnapshot` are server-issued.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| WC-WAVE-01 | Not run | | | |

### 2.2 No premature clear on 0 between waves

**Planned steps**

1. Kill both wave-1 Stalkers before wave 2 has spawned.
2. Watch `GetAliveCount` if a debug read exists, and watch the HUD enemy list.
3. Confirm the run does not enter `Cleared` in the gap.
4. After wave 2 spawns, kill the remaining Stalkers and confirm clear only then.

**Pass criteria**

- `GetAliveCount == 0` between waves is not a clear.
- Tower ignores earlier zero counts.
- No clear banner, no 48 XP, no 40 Gold in the gap.
- `OnEncounterCleared(encounterId)` does not fire until the second wave has spawned and every HollowStalker is dead.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| WC-GAP-01 | Not run | | | |

### 2.3 Burn-kill clear

**Planned steps**

1. Bring the last living HollowStalker, after wave 2 has spawned, to low health.
2. Apply Cinder Sweep so Burn, not the direct hit, is what kills it.
3. Watch whether the encounter clears after the Burn death.

**Pass criteria**

- Burn death after the last `ApplyDamage` return still clears the encounter.
- `OnEncounterCleared(encounterId)` fires once.
- Duplicate clear signals are ignored.
- Combat does not grant rewards and does not fire the clear signal.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| WC-BURN-01 | Not run | | | |

### 2.4 Tells appear before damage

**Planned steps**

1. Stand in `StalkerSwipe` range and watch the 0.55 s wind-up.
2. Bait `StalkerLunge` at 8–14 studs and watch the 0.80 s crouch and floor line.
3. Confirm `StalkerRecover` 0.45 s after either attack deals no damage.
4. Mute audio and repeat one swipe and one lunge.

**Pass criteria**

- `CombatTell` publishes `sourceId`, `tellId`, `duration`, and `startedAt` before damage.
- `StalkerSwipe` duration 0.55 s, damage 12.
- `StalkerLunge` duration 0.80 s, 14-stud lunge over 0.28 s, damage 18.
- `StalkerRecover` duration 0.45 s, damage 0.
- Tells remain readable with audio muted: pose plus shape, not color alone.
- Only one attack tell at a time per Stalker.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| WC-TELL-01 | Not run | | | |

### 2.5 Same-step victory precedence

Approved owner decision. If the final enemy and the player are defeated in the same authoritative encounter resolution step, victory wins. Earlier player deaths keep ordinary defeat. Award victory only once.

**Planned steps**

1. If a debug path can defeat the last HollowStalker and the player in one resolution step, run that case with the final enemy resolved first, then the player.
2. Repeat with the player resolved first, then the final enemy.
3. After victory is recorded, apply stale or later damage. Confirm the result stays victory and is not awarded twice.
4. Kill the player while at least one HollowStalker still lives. Confirm ordinary `Defeat`.

**Pass criteria**

- Same-step mutual defeat awards `Cleared` / victory, not `Defeat`.
- Both resolution orders produce the same victory result.
- Victory is awarded only once. Duplicate clear or defeat signals do not grant twice or flip the phase.
- Stale or later damage after the resolution step does not change the result.
- A player death before the encounter is clear remains ordinary defeat, with no Floor 1 rewards and no victory countdown.
- Deterministic tests exist for both orders and for stale/later damage. If those tests or the debug path are absent, record Blocked, not Pass.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| WC-PRECEDENCE-01 | Not run | | | |

---

## 3. Defeat and 2.0 s Sanctuary respawn

D01 C14 / C17: CombatService sets health to 0. Boot-wired `OnPlayerDefeated(player, encounterId)` tells Tower. Tower sets phase `Defeat`, unbinds the encounter, and grants no current-floor rewards. After 2.0 s, Tower asks `CombatService.SpawnPlayer` to restore the character in Sanctuary at full health and mana. Session Flame stays chosen.

### 3.1 OnPlayerDefeated and Sanctuary return

**Planned steps**

1. Enter Floor 1 and die on purpose.
2. Confirm combat stops and phase becomes `Defeat`.
3. Time the return to controllable Sanctuary spawn.
4. Confirm health and mana are full.
5. Confirm Flame is still selected.
6. Confirm no purchase prompt.

**Pass criteria**

- Health 0 ends the run. Dead players cannot act (`Dead` rejection).
- `OnPlayerDefeated` runs the Defeat sequence. Combat does not fire `OnEncounterCleared`.
- After 2.0 s, server respawns the player in Sanctuary at full health and mana.
- Respawn target: under 3 seconds from death to controllable Sanctuary spawn.
- Session Flame remains chosen.
- Failed Floor 1 grants no XP and no Gold.
- Defeat shows no victory countdown and no Skip button.
- No “continue for Robux” or lost-progress scare copy.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| DF-RESPAWN-01 | Not run | | | |

### 3.2 Timer cancellation on leave or new run

**Planned steps**

1. Die on Floor 1. During the 2.0 s Defeat window, leave the experience.
2. Rejoin. Confirm no delayed Sanctuary spawn from the old timer fights the join spawn.
3. If a debug path can start a new run during Defeat, confirm the old respawn timer cancels.
4. Confirm `CleanupPlayer` cancels any pending respawn for that player.

**Pass criteria**

- The 2.0 s respawn timer is cancelled if the player leaves or a new run starts.
- Before spawning, the server re-checks that the same player and session are still present and still in Defeat.
- Disconnect is not a defeat and grants nothing.
- D01 C22: `Players.CharacterAutoLoads = false` so automatic respawn cannot skip Defeat timing. If that project change is not on the tested branch, record Blocked.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| DF-CANCEL-01 | Not run | | | |

### 3.3 Power preserved across death; full restore

**Planned steps**

1. Choose Flame. Start Solo. Die.
2. After Sanctuary return, confirm Flame is still the session power.
3. Confirm health 100 / 100 and mana 100 / 100 on the Slice 0 baseline.
4. Start Solo again without choosing a power. Confirm StartRun works.
5. Stop Play, start Play again. Confirm session Flame resets until persistence exists.

**Pass criteria**

- Death and Sanctuary respawn keep the chosen power.
- Full health and mana restore on Sanctuary arrival.
- The player cannot change power mid-session in the prototype.
- A new Play session or rejoin clears the choice and shows selection again.
- StartRun without a chosen power fails.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| DF-POWER-01 | Not run | | | |

---

## 3A. Victory countdown and Skip

Approved owner decision. Supersedes the earlier 2.0 s victory return. Defeat stays in section 3.

On `Cleared`, the server owns a 5.0 s deadline. The HUD shows a decreasing/sliding progress bar, the remaining countdown, and **Skip**. At zero the server returns the player to Sanctuary. Skip from the run owner returns immediately.

### 3A.1 Countdown bar, remaining time, and auto-return

**Planned steps**

1. Clear Floor 1. Confirm phase `Cleared`.
2. Confirm a 5-second decreasing/sliding progress bar, the remaining countdown, and a clear Skip button.
3. Do not press Skip. Watch the bar and remaining time fall toward zero.
4. At zero, confirm automatic Sanctuary return, full health and mana, Flame still chosen.
5. Confirm the displayed remaining time follows the server deadline, not a client-only timer.

**Pass criteria**

- Victory shows the 5-second bar, remaining countdown, and Skip.
- Remaining time is derived from the server deadline and `workspace:GetServerTimeNow()`.
- At zero, the server returns the player to Sanctuary.
- Combat HUD chrome is cleared. No purchase UI. Skip is not a paid control.
- Defeat does not use this countdown.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| VC-COUNTDOWN-01 | Not run | | | |

### 3A.2 Skip returns immediately and is idempotent

**Planned steps**

1. Clear Floor 1. During the countdown, activate Skip.
2. Confirm immediate Sanctuary return.
3. Activate Skip again after return, and again during a later countdown if a second clear is available.
4. If a debug client can send Skip from another player, or after the victory phase ends, send those requests.

**Pass criteria**

- Owner Skip in `Cleared` returns immediately.
- Repeat Skip is idempotent: one return, no second spawn fight, no second grant.
- Skip from a player who does not own that run is ignored.
- Stale Skip after the victory phase, or for an old run, is ignored.
- The server owns the transition. The client does not return the player on its own authority.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| VC-SKIP-01 | Not run | | | |

### 3A.3 Keyboard, touch, and controller Skip

**Planned steps**

1. Clear on keyboard. Activate Skip with the bound key or click.
2. Clear on touch. Tap Skip.
3. Clear on controller. Activate the focused Skip control.
4. Confirm each device can also wait for auto-return without using Skip.

**Pass criteria**

- Keyboard, touch, and controller can all Skip.
- Skip is a clear, reachable control. Touch target stays at least 48×48 px if the D04 presentation target is in use.
- Timing of the bar and remaining countdown does not rely on color alone.
- If a device is unavailable, record Blocked for that device, not Pass.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| VC-SKIP-UX-01 | Not run | | | |

---

## 4. XP / Gold grants and idempotency

Slice 0 rewards: HollowStalker kill feeds 12 XP into the floor pool, granted on clear. Gold on kill is 0. Floor 1 clear grants **48 XP** and **40 Gold** once. Death grants 0 / 0.

D01 C11: Tower calls `GrantEncounterRewards(player, transactionId, xp, gold)`. Adapter calls `GrantExperience` then `GrantGold` with the same `transactionId`. Grant order on clear: reserve transaction → GrantExperience → GrantGold → mark floor complete.

Approved owner decision: reliable reward recovery is required. A 10-second cutoff that can lose rewards is superseded. Do not tie rewards or retries to the countdown, Skip, or arena lifetime. Use a stable transaction ID, idempotent application, durable pending/recovery across disconnects and server restarts, and partial-failure handling without double granting. If durable recovery is not ready, mark the row Blocked and do not claim production readiness.

### 4.1 GrantEncounterRewards on clear

**Planned steps**

1. Note XP and Gold in Sanctuary.
2. Clear Floor 1.
3. Confirm +48 XP and +40 Gold once.
4. Confirm 48 XP crosses the 40 XP needed for level 2, while Slice 0 combat stats stay at level-1 values.
5. Confirm no purchase UI on clear.

**Pass criteria**

- Clear grants 48 XP and 40 Gold once.
- Clients never send amounts.
- Level and XP may increment on the profile and HUD.
- Slice 0 still keeps health, mana, and damage at the level-1 values.
- The grant is not delayed until the countdown ends, and Skip does not skip or cancel the grant.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| RW-CLEAR-01 | Not run | | | |

### 4.2 Dedupe / replay

**Planned steps**

1. After a successful clear, replay the completion path if a debug retry exists.
2. Confirm XP and Gold totals do not double.
3. Confirm a second `CompleteFloor` for that transaction returns `Duplicate` and does not advance twice.

**Pass criteria**

- Replaying the clear transaction does not grant twice.
- Duplicate detection is scoped by player, encounter transaction ID, and grant kind so XP cannot suppress Gold.
- `Duplicate` is treated as success for the retrying adapter.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| RW-DEDUPE-01 | Not run | | | |

### 4.3 Partial-grant retry

**Planned steps**

1. If a debug fault can fail Gold after XP succeeds, trigger that fault on clear.
2. Confirm Tower does not advance.
3. Confirm the adapter retries only the missing operation immediately, up to 3 times, with no extra client request.
4. If retries still fail, confirm `CompleteFloor` returns the failure.
5. Retry `CompleteFloor` for the same `transactionId` and confirm only missing work runs.

**Pass criteria**

- Partial failure retries only missing work.
- Adapter returns `ok = true` only when both grants are done or already done.
- `Conflict` means the same operation is already in flight; the adapter waits / retries later and does not grant again.
- If no fault injection exists on the tested branch, record Blocked, not Pass.
- A failed grant is not abandoned because 10 seconds passed, the countdown ended, Skip was used, or the arena closed.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| RW-PARTIAL-01 | Not run | | | |

### 4.4 No grant on Defeat or unfinished leave

**Planned steps**

1. Die on Floor 1. Confirm 0 XP and 0 Gold from the failed encounter.
2. Start a new Floor 1, then disconnect during the fight. Rejoin. Confirm no rewards for the unfinished encounter.
3. Confirm disconnect does not count as a recorded defeat reward skip exploit.

**Pass criteria**

- Defeat does not start a grant.
- If a reservation exists for an uncleared encounter, release it and grant nothing for that encounter.
- Disconnect during an unfinished encounter grants nothing for that encounter.
- Disconnects must not count as defeat and must not grant unfinished-encounter rewards.
- XP and Gold already granted from earlier successful clears stay. Slice 0 has at most one successful clear.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| RW-NONE-01 | Not run | | | |

### 4.5 Durable recovery after a clear

**Planned steps**

1. Clear Floor 1. If a debug fault can leave the grant pending, leave it pending.
2. Skip or wait out the countdown. Confirm Sanctuary return does not drop the pending grant.
3. Disconnect after the clear, then rejoin. Confirm the same transaction ID recovers the missing grant once.
4. If a restart path exists, restart the server with a pending clear grant and confirm recovery without a second grant.
5. Confirm XP success plus Gold failure still retries only Gold.

**Pass criteria**

- Rewards and retries are independent of countdown, Skip, and arena lifetime.
- Stable transaction ID. Idempotent application. No double grant.
- Pending clear grants recover across disconnect and server restart.
- Partial failure retries only missing work.
- If durable recovery is not implemented, record **Blocked**. Do not mark Pass. Do not claim production readiness.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| RW-RECOVER-01 | Not run | | | |

---

## 5. HUD and client presentation

U01 displays snapshots only. Clients display `StateChanged`, `RunChanged`, `CombatTell`, and `ActionRejected` only. Clients never author health, damage, XP, Gold, tells, or encounter IDs.

Required readable data: health and max health; mana and max mana; Flame selected; cooldowns for Basic, Dodge, Parry, Skill1; `isDodging`, `isParrying`, `isBlocking`, `isStunned`; floor number and run phase; each living enemy’s health / max health; active tell; death and Sanctuary return; local ActionRejected reason. Combat HUD presentation keeps the Foes list, text tell box, flag chips, backup HP rows, and combat Run label hidden. Enemy health reads on world BillboardGui bars. Tells read from pose and the server floor shape. A stun still dims the ability slots.

### 5.1 StateChanged

**Planned steps**

1. Join. Confirm a full `StateChanged` snapshot arrives. `powerId` may be nil.
2. Choose Flame. Confirm a new snapshot with `powerId = "Flame"`.
3. Spend mana, take damage, Dodge, Parry, Block. Confirm health, mana, and cooldown timestamps update. Flag chips stay hidden under the 27 Dec declutter ruling; a stun still dims the ability buttons.
4. Confirm stale revisions are ignored.

**Pass criteria**

- Server pushes `StateChanged` on join and again after successful `ChoosePower` or `StartRun`.
- Version starts at 1. Revision increases per stream per player session.
- Cooldowns use `ActionId` keys and absolute `workspace:GetServerTimeNow()` timestamps.
- Client does not invent missing combat state.
- Listeners connect before ChoosePower or StartRun.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-STATE-01 | Not run | | | |

### 5.2 RunChanged

**Planned steps**

1. Start Solo. Confirm `RunChanged` with run ID, floor 1, phase `Combat`, `encounterId`, and enemies.
2. Kill a Stalker. Confirm the enemy list updates.
3. Clear the floor. Confirm phase `Cleared`, combat HUD chrome clears, and the 5-second countdown bar, remaining time, and Skip appear.
4. On a later death, confirm phase `Defeat` and no victory countdown.

**Pass criteria**

- After StartRun, the server pushes `RunChanged`.
- `RunChanged.enemies` carries `EnemySnapshot` rows.
- Terminal phases `Cleared`, `Defeat`, and later `Conquest` clear combat HUD chrome and show a short result, then Sanctuary.
- `Cleared` shows the approved 5-second countdown and Skip. The client renders the server deadline. `Defeat` has no victory countdown.
- Slice 0 has no boss bar. `boss` stays empty.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-RUN-01 | Not run | | | |

### 5.3 EnemySnapshot

**Planned steps**

1. On Floor 1, confirm each living enemy shows `enemyId`, `archetypeId`, health, maxHealth, `isBoss`.
2. Confirm Floor 1 `archetypeId` is `HollowStalker`.
3. Confirm `isBoss` is false.
4. Damage a Stalker and confirm health drops from the snapshot, not from a client guess.

**Pass criteria**

- Enemy health comes from `EnemySnapshot` and reads on the world BillboardGui bars. The Foes list stays hidden under the 27 Dec declutter ruling.
- Max health 60 on Floor 1 HollowStalker.
- Dead enemies leave the living list.
- Clients never send health as authority.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-ENEMY-01 | Not run | | | |

### 5.4 CombatTell

**Planned steps**

1. Watch a `StalkerSwipe` and a `StalkerLunge`.
2. Confirm the tell reads from pose and the server floor shape. The text tell timer stays hidden under the 27 Dec declutter ruling.
3. Confirm remaining time uses `startedAt` and `duration` plus server time on the world tell, not a client guess.

**Pass criteria**

- Active tell is readable without Output and without a HUD tell timer.
- `tellId` values are `StalkerSwipe`, `StalkerLunge`, or `StalkerRecover`.
- Clients never send tell start as authority.
- Reduced-effects mode keeps tell shapes and timing.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-TELL-01 | Not run | | | |

### 5.5 ActionRejected

**Planned steps**

1. Trigger `Cooldown`, `InsufficientMana`, `Unavailable`, `Dead`, `WrongPhase`, `RateLimited`, and `Invalid` if each can be produced.
2. Supply a valid `requestId` and confirm it echoes.
3. Supply an invalid `requestId` (not a string, or longer than 36 bytes) and confirm `Invalid` with no echo.
4. Flood rejections and confirm the HUD does not spam.

**Pass criteria**

- Payload is `actionId`, `ActionRejectReason`, and optional `requestId`.
- Reason is local, short, and non-spammy.
- Rejection delivery is rate-limited.
- Invalid `requestId` is not echoed.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-AREJ-01 | Not run | | | |

### 5.6 RequestRejected

**Planned steps**

1. Send `ChoosePower` with an unknown power if a debug client exists.
2. Send `ChoosePower` a second time after Flame is chosen.
3. Send `StartRun` with no power chosen.
4. Send `StartRun` during an active run.

**Pass criteria**

- D01 C12: failure is explicit, preferably `RequestRejected` with `{ request: "ChoosePower" | "StartRun", reason }`.
- Reasons used as needed: `Invalid`, `Conflict`, `Unavailable`, `WrongPhase`, `RateLimited`.
- Combat `ActionRejected.actionId` is not overloaded with fake combat actions.
- If `RequestRejected` is not yet approved or implemented, record Blocked and note whether failure was silent. Do not mark Pass on a silent failure.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-RREJ-01 | Not run | | | |

### 5.7 RequestSnapshot recovery

**Planned steps**

1. Join with listeners connected. Confirm the push snapshot arrives.
2. If a debug tool can drop the join snapshot, drop it.
3. After 3 seconds with listeners but no snapshot, send `RequestSnapshot` if that D01 C13 remote exists.
4. Confirm the server re-pushes full `StateChanged` and, if a run exists, `RunChanged`.
5. Spam `RequestSnapshot` and confirm the rate limit.

**Pass criteria**

- Push remains primary.
- D01 C13: `RequestSnapshot` is client → server, empty or version-only.
- Server rate-limits to 1 request per 2 seconds per player.
- Unknown fields ignored. Client-supplied health, XP, or floor rejected.
- Client still does not invent state.
- If `RequestSnapshot` is not yet approved or implemented, record Blocked.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-SNAP-01 | Not run | | | |

---

## 6. Mobile and controller ergonomics

Slice 0 feel gate asks Joshua to play PC first, then a shorter pass on touch or controller if those devices are available. These rows stay **Not run** until that pass happens.

### 6.1 Hold-to-block

**Planned steps**

1. On touch, hold the Block control through a swipe, then lift to release.
2. On controller, hold the Block control through a swipe, then release.
3. Confirm Block is not the Parry control.

**Pass criteria**

- Hold-to-block works on touch and controller.
- Release drops Block.
- `isBlocking` matches the hold.
- 0-mana break still drops Block if the finger or button stays down.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-BLOCK-01 | Not run | | | |

### 6.2 Parry tap

**Planned steps**

1. On touch, tap Parry into a `StalkerSwipe`.
2. On controller, tap Parry into a `StalkerSwipe`.
3. Confirm a successful stagger and an early-fail recovery.

**Pass criteria**

- Parry is a tap, not a hold.
- Success and fail reads match section 1.5.
- Parry and Block cannot be confused on a small screen.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-PARRY-01 | Not run | | | |

### 6.3 Dodge aim

**Planned steps**

1. On touch, Dodge with the move stick held sideways.
2. On touch, Dodge with the stick at rest.
3. Repeat both on controller.
4. Confirm near-zero aim still dashes along server facing, 12 studs.

**Pass criteria**

- Dodge uses the move vector in `aim`.
- Near-zero move still Dodges; it does not reject.
- Dash direction matches the accepted server direction, including facing fallback.
- i-frames can still avoid a telegraphed hit.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-DODGE-01 | Not run | | | |

### 6.4 HUD readability

**Planned steps**

1. On a phone-sized viewport or device, confirm health, mana, cooldowns, and world enemy health stay on screen. The text tell timer stays hidden under the 27 Dec declutter ruling.
2. Confirm contrast holds on charcoal / purple / gold.
3. Mute audio. Confirm tells still read.
4. Enable reduced effects if the setting exists. Confirm tell shapes and timing stay.
5. Confirm ActionRejected text does not cover the ability bar or vitals.

**Pass criteria**

- Timing cues cannot rely on color alone.
- HUD remains readable during a two-Stalker wave.
- Death and Sanctuary return are obvious.
- Victory countdown, remaining time, and Skip stay readable on a phone-sized viewport.
- No purchase UI appears on death, clear, countdown, or Skip.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-HUD-01 | Not run | | | |

### 6.5 Full device smoke

**Planned steps**

1. Repeat Slice 0 playtest script steps 5 and 10 on a second input device if available: combo clear, then intentional death.
2. Confirm Basic, Dodge, Parry, Block, and Skill1 are all reachable.

**Pass criteria**

- Keyboard, touch, and controller can all complete those actions.
- Feel notes belong to Joshua. This row only records whether the actions were reachable and readable.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-SMOKE-01 | Not run | | | |

---

## 7. Slice 0 functional checklist crosswalk

These Slice 0 acceptance lines remain the gate. This matrix maps them to IDs. None are claimed passed.

| Slice 0 functional line | Matrix IDs | Observed Result | Commit | Date |
|---|---|---|---|---|
| Sanctuary spawn, Flame choice, and Solo start work without Output errors | Setup, HUD-STATE-01, HUD-RUN-01 | Not run | | |
| Floor 1 spawns four HollowStalkers in two waves and clears only when all four are dead | WC-WAVE-01, WC-GAP-01, WC-BURN-01 | Not run | | |
| Basic combo, Dodge, Parry, Block, and Cinder Sweep all function | CF-BASIC-01, CF-DODGE-01, CF-PARRY-01, CF-BLOCK-01, CF-SWEEP-01 | Not run | | |
| Skill2, Skill3, and Ultimate cannot be used | CF-REJECT-01 | Not run | | |
| Server rejects invalid aim, unknown actions, cooldown spam, empty mana, actions while dead, and rates above 8/s | CF-REJECT-01, CF-DODGE-01, CF-BLOCK-01 | Not run | | |
| Client-supplied damage, XP, Gold, or target IDs have no effect | CF-BASIC-01, RW-CLEAR-01 | Not run | | |
| Enemy tells appear before damage | WC-TELL-01, HUD-TELL-01 | Not run | | |
| Parry success negates the hit and staggers the Stalker | CF-PARRY-01 | Not run | | |
| Dodge i-frames can avoid a telegraphed hit | CF-DODGE-01 | Not run | | |
| Health reaching 0 ends the run and returns the player to Sanctuary at full health and mana | DF-RESPAWN-01, DF-POWER-01 | Not run | | |
| Same-step final-enemy and player defeat awards victory once | WC-PRECEDENCE-01 | Not run | | |
| Victory shows a 5-second countdown and Skip; defeat has no victory countdown | VC-COUNTDOWN-01, VC-SKIP-01, VC-SKIP-UX-01, HUD-RUN-01 | Not run | | |
| Death grants no Floor 1 rewards. Clear grants 48 XP and 40 Gold once | RW-CLEAR-01, RW-NONE-01 | Not run | | |
| Replaying the clear transaction does not grant twice | RW-DEDUPE-01 | Not run | | |
| Clear rewards recover independently of countdown, Skip, and arena lifetime | RW-PARTIAL-01, RW-RECOVER-01 | Not run | | |
| Disconnect during an unfinished Floor 1 grants nothing and does not count as a recorded defeat reward skip exploit | RW-NONE-01, DF-CANCEL-01 | Not run | | |
| No purchase UI appears on death or clear | DF-RESPAWN-01, RW-CLEAR-01, UX-HUD-01, VC-COUNTDOWN-01 | Not run | | |

## 8. Feel gate (Joshua)

Pass the feel gate only if Joshua agrees with all of these after at least three clears and two intentional deaths on PC. Observed Result stays **Not run** until Joshua records that pass.

| Feel item | Observed Result | Commit | Date |
|---|---|---|---|
| I can tell when a Stalker is about to hit me. | Not run | | |
| Dodge and parry feel like my timing, not lag or a coin flip. | Not run | | |
| Flame hits feel connected to the swing or cone, not delayed or random. | Not run | | |
| Mana and cooldowns stop me from holding one button, without making me wait around. | Not run | | |
| Death is clear and returning to Sanctuary is quick enough to try again. | Not run | | |
| Victory countdown and Skip are readable, and Skip is easy to reach on the device I am using. | Not run | | | |
| I want to run Floor 1 again. | Not run | | |

If any feel item fails, do not start Milestone 1 content expansion. Tune Slice 0 first.

## Known limitations

- Every Observed Result in this file is **Not run**.
- No Luau combat tests exist yet for these rows.
- D01 C12 `RequestRejected`, C13 `RequestSnapshot`, C16 `released`, C18 `OnEncounterCleared`, and C22 `CharacterAutoLoads` may still be unimplemented on a given branch. Those rows should be Blocked, not guessed.
- Astra still owns the shared Skip / victory-deadline contract. If that contract or remote is absent, record VC-* rows Blocked. Do not invent a parallel remote.
- Durable reward recovery across disconnects and server restarts is approved and still a blocker until implemented. RW-RECOVER-01 stays Blocked until then. Do not claim production readiness.
- Persistence is out of scope for starter choice. Starter choice is session-scoped.
- This matrix does not mark Slice 0, G01, B01, U01, or A02 complete.
