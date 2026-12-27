# Slice 0 — first playable vertical slice (proposal)

Status: **D01 proposal**, except the three **Approved owner decisions** below. Not implemented. Balance numbers are provisional until a Studio playtest.

This document is the Milestone 0 design for the first playable loop. It sits in front of the five-floor prototype in [MILESTONE_1_FIVE_FLOOR.md](MILESTONE_1_FIVE_FLOOR.md). [GAME_DESIGN.md](GAME_DESIGN.md) remains the long-term design source of truth. [API_CONTRACTS.md](API_CONTRACTS.md) remains the shared interface contract. Nothing here changes those files or the Luau type modules.

## Approved owner decisions (27 Dec 2026)

Source: [Joshua, Issue #7](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8126366571). These three items are **Approved owner decisions**. They are distinct from the remaining D01 proposals in this file. They supersede the earlier 2.0 s victory-return proposal and any 10 s reward-retry cutoff. Defeat still uses the approved 2.0 s Sanctuary respawn.

This record does not add remotes, type fields, or Luau. Astra owns the shared run / victory-deadline / Skip contract. U01 binds to that contract and must not invent a parallel remote. Until durable reward recovery exists, it is a **blocker**. Do not claim production readiness.

### 1. Victory precedence (Approved)

- Victory takes priority if the final enemy and the player are defeated in the same authoritative encounter resolution step.
- Keep ordinary defeat behavior for earlier player deaths. Award victory only once.
- Require deterministic tests for both resolution orders (final enemy first, then player; player first, then final enemy) and for stale or later damage after that step.

### 2. Victory countdown and Skip (Approved)

Supersedes the earlier 2-second victory return.

- On victory (`Cleared`), display a 5-second decreasing/sliding progress bar with the remaining countdown and a clear **Skip** button.
- At zero, automatically return to Sanctuary.
- Clicking or tapping Skip returns immediately. Keyboard, touch, and controller must all reach Skip.
- Defeat has no victory countdown. Defeat keeps ordinary defeat/return behavior (2.0 s, then Sanctuary).
- The server owns the victory state, deadline, and transition. Accept Skip only from that run’s owner in the victory phase, idempotently. Ignore stale, duplicate, or cross-player requests.
- The client displays the server deadline. The client is not the authority.
- Skip and the countdown are not paid features.

### 3. Reliable reward recovery (Approved)

Replaces any 10-second cutoff that can lose rewards.

- Reliable reward recovery is required.
- Do not tie rewards or their retries to the countdown, Skip, or arena lifetime.
- Require a stable transaction ID, idempotent application, a durable pending/recovery design across disconnects and server restarts, and partial-failure handling without double granting.
- If durable recovery is not ready, mark it as a blocker and do not claim production readiness.

## Purpose

Prove that third-person combat in ASCEND is readable, responsive, and worth expanding. Joshua should be able to play one short floor, die, and return to Sanctuary, then say whether the loop feels fun.

Slice 0 is a feel gate. It is the first playable loop in front of the five-floor prototype. Shop stays out. Starter choice stays session-scoped. Durable pending reward recovery after a clear is an approved requirement and a blocker until it exists.

## Scope

In scope:

- One tower floor (Floor 1, Forgotten Depths greybox).
- One starter power: **Flame**.
- One enemy type: **HollowStalker**.
- Core combat: basic combo, dodge, parry, Block (approved action, see below), cooldowns, mana.
- Server-authoritative hit and damage validation.
- Player health, death, and respawn back to Sanctuary.

Out of scope for Slice 0:

- Lightning and Frost.
- AshCantor, VaultWarden, HollowSentinel.
- Floors 2–5, rest rooms, merchants, relics, skill trees.
- Live DataStores for full profile persistence, purchases, Soul Shards, Ascension Crystals. Durable pending/recovery for a cleared encounter remains required; until it exists, it is a blocker.
- Co-op.
- Permanent checkpoints.

G01 remains assigned the full five-floor, three-power slice in [TASKS.md](TASKS.md). Slice 0 is the recommended first playable gate inside that work, not a reassignment.

## Why Flame

Flame is the Slice 0 starter because it is the strongest single power for validating combat feel:

1. **Readable hits.** A short cone of fire makes server hit results obvious. Joshua can see whether a swing connected without reading logs.
2. **Spacing test.** HollowStalker is a melee pursuer. Flame asks the player to hold mid-range, which is the core third-person loop.
3. **Honest timing.** Flame does not dash through tells (Lightning) or freeze the enemy (Frost). Dodge and parry stay necessary, so the feel test is not hidden by mobility or crowd control.
4. **Device coverage.** Cone aim works on mouse, touch, and stick. Lightning’s dash and Frost’s ground fields need extra camera and targeting work before they are a fair first test.
5. **Failure is informative.** If Flame feels weak, sluggish, or spammy, the combat kernel is wrong. If Flame feels good, Lightning and Frost can be added as identity layers on a proven kernel.

Lightning is the better mobility fantasy and Frost is the better control fantasy. Neither is the better first feel probe.

## Player loop

1. Spawn in **Sanctuary**, a small safe room with the Keeper as a non-combat marker.
2. Choose Flame if the session has no starter yet (`ChoosePower`).
3. Enter the tower (`StartRun` with `modeId = "Solo"`).
4. Fight Floor 1 until every HollowStalker is dead, or until the player dies.
5. On floor clear, phase becomes `Cleared`. Show the 5-second victory countdown and Skip. At zero, or immediately on Skip, the server returns the player to Sanctuary. Earned XP and Gold recover independently of the countdown, Skip, and arena lifetime. Slice 0 has no Floor 2.
6. On death, respawn in Sanctuary at full health and mana, same session Flame, no purchase prompt. No victory countdown on defeat.

Disconnects must not count as defeat and must not grant rewards.

## Sanctuary and Floor 1 greybox

Placeholder parts are acceptable. Original names and layout only.

**Sanctuary**

- Flat room, about 40×40 studs, charcoal floor, gold trim, purple ambient light.
- Spawn pad, Keeper marker, tower gate.
- No combat, no damage, no enemy pathing.

**Floor 1 — Cinder Landing**

- Rectangular arena, about 80×60 studs, two low pillars for line-of-sight breaks, no pits.
- Player enters at the south gate.
- Encounter `F1-Stalkers`: four HollowStalkers. Two spawn immediately. Two spawn when the first pair is dead or after 8 seconds, whichever comes first.
- Floor clears only after the second wave has spawned **and** every HollowStalker is dead, including deaths from Burn after the last `ApplyDamage` return. `GetAliveCount == 0` between waves is not a clear.
- If the final HollowStalker and the player are defeated in the same authoritative resolution step, victory wins. An earlier player death stays ordinary defeat. Award victory only once. Stale or later damage after that step does not change the result.
- No boss. No loot chests. No paid prompts.

Lighting must keep enemy tells readable. Reduced-effects mode may simplify particles; tell shapes and timing stay.

## Flame kit for Slice 0

Slice 0 ships Flame’s identity, not the full Milestone 1 kit. Skill2, Skill3, and Ultimate stay locked until Milestone 1 so the first playtest isolates combo, dodge, parry, mana, and one skill.

| Action | Slice 0 behavior | Mana | Cooldown |
|---|---|---|---|
| Basic | Three-hit combo. Hits 1–2 are short forward swipes. Hit 3 is a wider Flame burst. Combo resets after 0.70 s without a Basic. | 0 | 0.28 s between hits |
| Dodge | 12-stud dash over 0.28 s. Client sends the current move vector in `aim`, or facing if the move vector is near zero. Server flattens Y, rejects NaN/infinite values, falls back to the server-side `HumanoidRootPart` look vector below `1e-3`, then normalizes, and keeps the 12-stud distance server-fixed. I-frames for 0.22 s starting 0.04 s after accept. | 10 | 1.10 s |
| Parry | 0.18 s timed window on the server, plus a configurable latency grace capped at 0.10 s. Grace uses server-side data only, such as clamped `Player:GetNetworkPing()`. No client timestamp is sent. Success: negate the triggering hit, stagger the attacker 0.80 s, restore 8 mana. Fail: recover 0.35 s, no i-frames. | 0 | 1.40 s |
| Block | Hold. Incoming frontal damage ×0.50. Move speed ×0.45. Drain 8 mana per second while held. Ends on release, death, stun, 0 mana, or another accepted action. | drain | none while held |
| Skill1 **Cinder Sweep** | 70° cone, 16 studs, one pulse. Direct hit 22. Applies **Burn** 4 damage/s for 3 s, ticking once per second. | 22 | 5.0 s |
| Skill2 | Locked in Slice 0 | — | — |
| Skill3 | Locked in Slice 0 | — | — |
| Ultimate | Locked in Slice 0 | — | — |

Basic and Cinder Sweep timings:

| Action | Wind-up | Active hit window | Damage | Reach | Arc |
|---|---|---|---|---|---|
| Basic 1 | 0.08 s | 0.12 s | 10 | 8 studs | 50° |
| Basic 2 | 0.08 s | 0.12 s | 12 | 8 studs | 50° |
| Basic 3 | 0.12 s | 0.16 s | 18 | 10 studs | 80° |
| Cinder Sweep | 0.18 s | 0.10 s | 22 | 16 studs | 70° |

The 0.28 s Basic chain spacing is the earliest next Basic, measured from accept. Hit detection uses the active window only.

The server selects targets inside the shape. The client never sends damage, hit lists, or target IDs.

## Player baseline (Slice 0)

| Stat | Value |
|---|---|
| Level | 1 |
| Max health | 100 |
| Max mana | 100 |
| Mana regen | 8 per second, starts 0.60 s after the last mana spend |
| Walk speed | Roblox default (16) unless Blocking |
| Health regen in combat | 0 |
| Health regen in Sanctuary | full restore on arrival |
| I-frames after taking a hit | 0.35 s |
| Stun | cannot act; dodge does not cancel stun |
| Slice 0 combat stats | fixed at the values above |

Death occurs when health reaches 0. Dead players cannot act (`Dead` rejection). Respawn is server-owned.

A Floor 1 clear grants 48 XP, which crosses the 40 XP needed for level 2. Slice 0 still keeps health, mana, and damage at the level-1 values so the feel test is not mixed with scaling. Level and XP may still increment on the profile and HUD. Milestone 1 scaling starts only after Slice 0 is approved.

## HollowStalker

Original melee pursuer. Former climber, now a hollow husk that hunts heat and motion. No gore. Defeat is a fade and ash burst.

| Stat | Floor 1 value |
|---|---|
| Max health | 60 |
| Move speed | 14 |
| Aggro range | 40 studs |
| Attack range | 7 studs |
| Contact / body damage | 0 (attacks only) |
| XP on kill | 12 |
| Gold on kill | 0 (Gold grants on floor clear; see rewards) |

### Tells and attacks

Every attack publishes `CombatTell` with `sourceId`, `tellId`, `duration`, and `startedAt` (server time).

| tellId | Wind-up | Attack | Damage | Counterplay |
|---|---|---|---|---|
| `StalkerSwipe` | 0.55 s. Arms glow gold, torso leans back. | 90° swipe, 7 studs | 12 | Dodge sideways or Parry |
| `StalkerLunge` | 0.80 s. Crouch, then a straight gold line on the floor. Used when the target is 8–14 studs away. | 14-stud lunge over 0.28 s | 18 | Dodge laterally; Parry if facing |
| `StalkerRecover` | 0.45 s after either attack. No damage. | none | 0 | Punish with Basic or Cinder Sweep |

Rules:

- Only one attack tell at a time per Stalker.
- After recover, idle 0.70–1.10 s (seeded) before the next tell.
- Lunge is used at most once every 6 s per Stalker.
- Two Stalkers should not start the same tell in the same 0.20 s window if a seeded offset can prevent it.
- Tells must be readable with audio muted. Color plus pose plus optional floor line.

Placeholder look: tall charcoal humanoid, hollow chest glow, no copied silhouettes from other games.

## Combat authority

Matches approved v0.1 contracts:

- Client sends `CombatAction` with `actionId`, `aim`, optional `requestId`. Dodge puts the move vector, or facing, in `aim`.
- Server validates type, rate (8 actions/s), state, cooldown, mana, phase, and aim (`Vector3`, finite, magnitude ≥ `1e-3`, then normalize). Dodge aim is flattened on Y; if the flattened magnitude is below `1e-3`, the server uses the character's facing from the server-side `HumanoidRootPart` look vector instead of rejecting.
- Server creates attack IDs. `CombatService.ApplyDamage` resolves hits.
- Rejected combat actions send rate-limited `ActionRejected`.
- `CombatService` owns health, mana, dodge/parry/block windows, and i-frames.
- Clients display `StateChanged`, `RunChanged`, `CombatTell`, and `ActionRejected` only.

Slice 0 accepted actions: `Basic`, `Dodge`, `Parry`, `Block`, `Skill1`. `Skill2`, `Skill3`, and `Ultimate` reject as `Unavailable` until Milestone 1.

Block is in the approved action list. Slice 0 includes a simple hold Block so U01 can show `isBlocking` and G01 does not have to fake a missing action. The fun gate is still combo, dodge, and parry.

## Health, death, respawn

1. `CombatService.ApplyIncomingDamage` applies enemy hits after i-frames, dodge, parry, and Block.
2. Health 0 → run phase `Defeat`. Combat stops. No further rewards from the failed encounter.
3. After 2.0 s, server respawns the player in Sanctuary at full health and mana (`SpawnPlayer`).
4. Session Flame remains chosen.
5. XP and Gold already granted from earlier successful clears stay. Slice 0 has at most one successful clear.
6. Failed Floor 1 grants no XP and no Gold.
7. No purchase prompt, no “continue for Robux”, no lost-progress scare copy.

Respawn target: under 3 seconds from death to controllable Sanctuary spawn.

## Victory return (Slice 0)

Approved owner decision. Supersedes the earlier 2.0 s victory return.

1. Floor clear sets phase `Cleared`. Combat stops. Victory is awarded once.
2. Server publishes a 5.0 s victory deadline. The HUD shows a decreasing/sliding progress bar, the remaining countdown, and **Skip**.
3. At zero, the server returns the player to Sanctuary automatically.
4. Skip from the run owner in `Cleared` returns immediately. Repeat, stale, or other-player Skip requests are ignored.
5. The client renders remaining time from the server deadline and `workspace:GetServerTimeNow()`. It does not run its own return timer as authority.
6. Defeat does not show this countdown or Skip. Defeat keeps the 2.0 s Sanctuary respawn above.
7. Rewards are not gated on the countdown reaching zero, on Skip, or on the arena still being open.

## Rewards (Slice 0)

Earned currency only. Deterministic. Server-owned transaction ID per encounter. Reliable recovery is required. A 10-second cutoff that can lose rewards is superseded.

| Event | XP | Gold |
|---|---|---|
| HollowStalker kill | 12 (feeds the floor pool; granted on clear) | 0 on kill |
| Floor 1 clear | 48 | 40 |
| Death on Floor 1 | 0 | 0 |
| HollowSentinel | not in Slice 0 | — |

Floor-clear Gold 40 is four basic-enemy equivalents at the [ECONOMY.md](ECONOMY.md) illustrative 10 Gold, paid once on clear so a wipe cannot farm partial kills. XP 48 is four kills × 12.

Grant order on clear: reserve transaction → GrantExperience → GrantGold → mark floor complete. Follow the approved partial-failure rules in [API_CONTRACTS.md](API_CONTRACTS.md). Retry only missing work with the same transaction ID. Duplicate application must not grant twice.

Do not tie the grant or its retries to the victory countdown, Skip, or arena lifetime. A pending clear grant must survive disconnect and server restart through a durable pending/recovery design. An unfinished encounter still grants nothing. Until that durable recovery exists, treat it as a blocker and do not claim production readiness.

XP and level may increment when the Milestone 1 curve is crossed. Slice 0 combat stats stay fixed. Slice 0 does not require a skill tree.

## HUD minimum for Slice 0

U01 can ship a debug HUD if art is not ready. Required readable data:

- Health and max health
- Mana and max mana
- Flame selected
- Cooldowns for Basic, Dodge, Parry, Skill1
- `isDodging`, `isParrying`, `isBlocking`, `isStunned`
- Floor number and run phase
- Each living enemy’s health / max health
- Active tell: which enemy, which tell, remaining wind-up
- Death and Sanctuary return
- On victory: 5-second decreasing/sliding progress bar, remaining countdown from the server deadline, and a clear Skip button
- Action rejection reason for the local player (short, non-spammy)

Keyboard, touch, and controller must all be able to Basic, Dodge, Parry, Block, Skill1, and Skip. Timing cues cannot rely on color alone. Skip is not a paid control.

## Acceptance criteria

Slice 0 is acceptable only when all of the following are true on a Studio playtest of the integrated branch. Static checks alone do not pass this gate.

### Functional

- [ ] Sanctuary spawn, Flame choice, and Solo start work without Output errors.
- [ ] Floor 1 spawns four HollowStalkers in two waves and clears only when all four are dead.
- [ ] Basic combo, Dodge, Parry, Block, and Cinder Sweep all function.
- [ ] Skill2, Skill3, and Ultimate cannot be used.
- [ ] Server rejects invalid aim, unknown actions, cooldown spam, empty mana, actions while dead, and rates above 8/s.
- [ ] Client-supplied damage, XP, Gold, or target IDs have no effect.
- [ ] Enemy tells appear before damage.
- [ ] Parry success negates the hit and staggers the Stalker.
- [ ] Dodge i-frames can avoid a telegraphed hit.
- [ ] Health reaching 0 ends the run and returns the player to Sanctuary at full health and mana. Defeat shows no victory countdown.
- [ ] Same-step final-enemy and player defeat awards victory once. Earlier player death stays ordinary defeat. Deterministic tests cover both orders and stale/later damage.
- [ ] Victory shows a 5-second decreasing/sliding progress bar, remaining countdown, and Skip. At zero the server returns to Sanctuary. Skip returns immediately on keyboard, touch, and controller.
- [ ] The client renders the server deadline. Skip is accepted only from that run’s owner in `Cleared`, idempotently. Stale, duplicate, and cross-player Skip requests are ignored.
- [ ] Death grants no Floor 1 rewards. Clear grants 48 XP and 40 Gold once.
- [ ] Replaying the clear transaction does not grant twice.
- [ ] Rewards and retries are independent of countdown, Skip, and arena lifetime. Partial failure retries only missing work. Disconnect or restart after a clear must not lose the pending grant once durable recovery exists.
- [ ] Disconnect during an unfinished Floor 1 grants nothing and does not count as a recorded defeat reward skip exploit.
- [ ] No purchase UI appears on death, clear, countdown, or Skip.
- [ ] Durable reward recovery is a blocker until it exists. Do not claim production readiness without it.

### Feel (Joshua)

Joshua plays at least three clears and two intentional deaths on PC. Repeat a shorter pass on touch or controller if those devices are available.

Pass the feel gate only if Joshua agrees with all of these:

- [ ] I can tell when a Stalker is about to hit me.
- [ ] Dodge and parry feel like my timing, not lag or a coin flip.
- [ ] Flame hits feel connected to the swing or cone, not delayed or random.
- [ ] Mana and cooldowns stop me from holding one button, without making me wait around.
- [ ] Death is clear and returning to Sanctuary is quick enough to try again.
- [ ] Victory countdown and Skip are readable, and Skip is easy to reach on the device I am using.
- [ ] I want to run Floor 1 again.

If any feel item fails, do not start Milestone 1 content expansion. Tune Slice 0 first.

## Roblox Studio playtest script

Use a disposable Baseplate. Do not publish. Record the commit SHA, device, and results. Do not invent results.

1. `rojo serve`, connect Rojo, Play. Confirm ASCEND ready lines still appear.
2. Confirm Sanctuary spawn and that ServiceTypes is absent on the client.
3. Choose Flame. Confirm a second ChoosePower is rejected.
4. Start Solo. Confirm Floor 1 and four Stalkers across two waves.
5. Clear using combo only. Note time-to-clear and leftover health.
6. Clear using dodge against lunges. Confirm i-frames.
7. Clear using at least three successful parries. Confirm stagger.
8. Hold Block through a swipe. Confirm reduced damage and mana drain.
9. Spend mana to 0. Confirm Skill1 and Dodge reject with `InsufficientMana` and Block drops.
10. Die on purpose. Confirm Sanctuary respawn after 2.0 s, full resources, Flame still selected, no Gold/XP from the failed run, no purchase prompt, and no victory countdown.
11. Clear again. Confirm phase `Cleared`, 5-second countdown bar, remaining time, and Skip. Let the countdown reach zero and confirm Sanctuary return. Confirm 48 XP and 40 Gold once. Repeat the completion path if a debug retry exists; totals must not double.
12. Clear again and Skip. Confirm immediate Sanctuary return. Repeat Skip on a second input device if available. Confirm a second Skip does nothing extra.
13. Spam Basic faster than 8/s. Confirm `RateLimited` and no extra hits.
14. Repeat steps 5 and 10 on a second input device if available.
15. Stop Play, start Play again. Session Flame resets until persistence exists.
16. If a debug path can defeat the last Stalker and the player in the same resolution step, confirm victory once. Confirm an earlier player death stays Defeat.

## Exit to Milestone 1

Slice 0 is done when acceptance and feel gates pass and Joshua approves. Then Milestone 1 adds Lightning, Frost, the remaining Flame skills and Ultimate, AshCantor, VaultWarden, Floors 2–5, and the HollowSentinel test boss, using [MILESTONE_1_FIVE_FLOOR.md](MILESTONE_1_FIVE_FLOOR.md).

## Known limitations

- No Studio playtest has been run for this proposal.
- Greybox art and audio are placeholders.
- Persistence is out of scope for starter choice; starter choice is session-scoped per approved contracts.
- Durable reward recovery across disconnects and server restarts is approved and still unimplemented. Until it exists, it is a blocker. Do not claim production readiness.
- Astra still owns the shared Skip / victory-deadline contract. This file does not name a new remote.
- Numbers will move after Joshua’s feel pass.
