# A01 contract decision record

## Recorded direction for Slice 0

- C01–C14 and C16–C22 follow the recommendations below, per the
  [owner decisions relayed by Claude](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8114992746).
  This records the reported decisions, not a new owner signature.
- C15 is **Start on approved contracts**. The
  [reported Studio pass](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8115155656)
  and [supervisor direction](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8115275397)
  supersede the earlier Hold. See [TASKS](TASKS.md) for evidence limits.
- C23 assigns the remote adapter and Slice 0 integration to Astra by supervisor
  direction. Joshua retains merge and milestone approval.
- This change updates the C16 types and adds an isolated server field check. Other decisions remain
  implementation requirements. No new network or spawn behavior ships here.
- Joshua’s 27 Dec 2026 [victory, countdown, and reward-recovery decisions](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8126366571)
  are **Approved owner decisions**. They supersede the earlier 2.0 s victory-return
  proposal and any 10 s reward-retry cutoff. Defeat keeps the C14 2.0 s Sanctuary
  respawn. Astra owns the shared run / victory-deadline / Skip contract. This sheet
  does not add that remote. Durable reward recovery is a blocker until it exists.
- Joshua’s 27 Dec 2026 [starter, reward-limit and saved-victory decisions](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8128510883)
  are also **Approved owner decisions**. They are recorded under C08, C12 and C18.

The decision index and questions below describe the original D01 review baseline.
Use the decision line under each item for its disposition.

## Repository state this sheet used

Inspected without modifying any architecture branch:

| Source | What it showed |
|---|---|
| `main` at `3cd9f48` | PR #1 merged. Owner-approved v0.1 contracts are on `main`. |
| PR #1 head `d89cad5` | Draft contracts. Open questions listed: snapshot handshake, rejection delivery, starter lifetime, rejoin, action limits, Block vs Parry, combat-stat ownership, level thresholds, partial rewards, ledger cleanup. |
| PR #5 | Recorded owner approval of those drafts, added Block, ActionRejected, enemy snapshots, tells, expanded CombatService / EnemyService / BossService, and hardened aim / requestId rules. |
| Current `docs/TASKS.md` | A01 still lists Studio checks. G01 / B01 / U01 still say blocked by A01. This D01 PR does not change those rows. |

Several questions that were open at `d89cad5` are now **already approved on `main`**. Those items still appear below so Joshua can confirm they remain the intended rule. Remaining gaps are marked **Needs decision**.

Approved rules stay unimplemented until handlers exist. Approval is not a claim that remotes work.

---

## Decision index

| ID | Topic | Original review status | D01 recommendation |
|---|---|---|---|
| C01 | Initial snapshot handshake | Approved on `main` | Confirm; add missed-snapshot recovery |
| C02 | Action rejection delivery | Approved on `main` | Confirm; set numeric rejection rate limit |
| C03 | Starter power lifetime and rejoin | Approved on `main` | Confirm session scope; keep power through death |
| C04 | Authoritative action list and rate limits | Approved on `main` | Confirm 8/s and the eight actions |
| C05 | Block vs Parry | Approved as separate actions | Confirm; adopt Slice 0 timings |
| C06 | Health / mana service ownership | Approved on `main` | Confirm CombatService ownership |
| C07 | Level thresholds | Ownership approved; curve missing | Adopt the Milestone 1 XP table |
| C08 | Partial XP / Gold failure and ledger cleanup | Approved on `main` | Confirm; map Result reasons |
| C09 | Enemy health, tells, encounter IDs for U01 | Payloads approved on `main` | Confirm; adopt Slice 0 / M1 tell IDs |
| C10 | CombatService methods and Result reasons | Expanded on `main` vs `d89cad5` | Confirm current methods; add respawn ownership note |
| C11 | TowerService → B01 reward callback shape | Still open | Narrow server adapter callback |
| C12 | ChoosePower / StartRun rejection path | Needs decision | Reuse ActionRejected-style reasons without a new combat remote |
| C13 | Client snapshot recovery | Needs decision | Server re-push on request; no client-authored state |
| C14 | Death and respawn authority | Needs decision | CombatService + TowerService, Sanctuary return |
| C15 | A01 Studio gate vs feature start | Process, not a type change | Joshua decides whether G01/B01/U01 may start |
| C16 | Block release | Needs decision | Add `released` on Block only |
| C17 | Defeat signal to Tower | Needs decision | Boot-wired `OnPlayerDefeated` |
| C18 | Floor-clear signal | Needs decision | Enemy/Boss fires `OnEncounterCleared(encounterId)`; Tower maps the player |
| C19 | Combat access to enemies | Needs decision | Keep target/damage/stagger APIs internal to server gameplay folders for Slice 0 |
| C20 | Place check vs `shared/Powers` | Needs decision | Astra updates the allowlist when Powers land |
| C21 | Boot check vs new modules | Needs decision | Astra updates boot tests when boot waits on more modules |
| C22 | Server-owned character spawn | Needs decision | Disable automatic respawn; server loads characters |
| C23 | Slice 0 integration owner | Needs decision | Joshua names adapter and Slice 0 integration owner |

---

## C01 — Initial snapshot handshake

**Question.** When does the client first receive player and run state? PR #1 at `d89cad5` left this open. Architecture still says to decide the handshake before remotes.

**Current `main`.** Approved: the server pushes a full `StateChanged` snapshot when the player joins and again after a successful `ChoosePower` or `StartRun`. The client ignores stale revisions and does not invent missing combat or run state. Version starts at 1. Revision increases per stream per player session.

**Recommendation.** Confirm the approved push model. Also require:

1. The client connects `StateChanged` and `RunChanged` listeners **before** it can send ChoosePower or StartRun.
2. Join snapshot may have `powerId = nil` and no active run.
3. After StartRun, the server also pushes `RunChanged`.
4. If the client has listeners but no snapshot after 3 seconds, it may send a client → server `RequestSnapshot` (C13). The server validates and rate-limits that request. The client still must not invent state.

**Why.** Push-on-join matches the approved text and keeps the client dumb. Listener-first ordering closes the race Architecture already warned about. Recovery is only for a missed packet, not a second source of truth.

**Decision:** Approved as recommended (reported above).

---

## C02 — Action rejection delivery

**Question.** How does the client learn that a combat action failed? PR #1 drafts had no `ActionRejected` remote.

**Current `main`.** Approved: rejected combat actions send `ActionRejected` with `actionId`, `ActionRejectReason`, and `requestId` only when the client supplied a valid one (string, ≤ 36 bytes). Invalid `requestId` rejects as `Invalid` and is not echoed. Rejection delivery is rate-limited.

**Recommendation.** Confirm. Set the missing number: at most **4** `ActionRejected` events per second per player. Drop extras. Do not queue a backlog. Combat action accept limit stays 8/s.

**Why.** U01 needs a closed reason set to show cooldown, mana, and death feedback. A separate rejection cap stops a bad client from turning 8 invalid actions into 8 UI interrupts. Dropping extras is safer than delaying combat.

**Decision:** Approved as recommended (reported above).

---

## C03 — Starter power lifetime and rejoin

**Question.** Does Flame / Lightning / Frost persist across death, respawn, and rejoin? `d89cad5` ChoosePower only said “not already chosen”.

**Current `main`.** Approved: prototype starter is session-scoped. Choose once per session. Rejoin resets the choice until live DataStore persistence exists. Disconnects must not grant rewards or skip validation.

**Recommendation.** Confirm session scope. Also decide the in-session cases the draft left implicit:

- Death and Sanctuary respawn **keep** the chosen power.
- The player cannot change power mid-session in the prototype.
- A new Play session or rejoin clears the choice and shows selection again.
- StartRun without a chosen power fails.

**Why.** Slice 0 feel tests need the same power after a death. Mid-session swapping would muddy balance. Persistence is a later owner-approved design, not a prototype shortcut.

**Decision:** Approved as recommended (reported above).

---

## C04 — Authoritative action list and rate limits

**Question.** Which actions exist, and how fast may a client send them? `d89cad5` `ActionId` had no `Block` and CombatAction had no `requestId`.

**Current `main`.** Approved actions: `Basic`, `Dodge`, `Parry`, `Block`, `Skill1`, `Skill2`, `Skill3`, `Ultimate`. At most 8 actions per second per player. Aim must be `Vector3`, finite, magnitude ≥ `1e-3`, then server-normalized. Dodge is the exception: after flattening Y, a magnitude below `1e-3` uses server-side facing instead of `Invalid`.

**Recommendation.** Confirm the list, 8/s cap, and aim rules. Slice 0 may reject `Skill2`, `Skill3`, and `Ultimate` as `Unavailable` until those skills ship. Do not remove them from the type union.

Dodge uses the same `aim` field: the client sends the current move vector, or facing if that vector is near zero. The server flattens Y, rejects NaN or infinite components, falls back to the server-side `HumanoidRootPart` look vector below `1e-3`, then normalizes. Dodge distance stays server-fixed. No extra remote field is added. Facing is never taken from a client-supplied look vector.

**Why.** G01 and U01 need a stable action vocabulary. Slice 0 can lock unused skills without a contract edit. The 8/s cap is high enough for combo + dodge and low enough to bound spam.

**Decision:** Approved as recommended (reported above).

---

## C05 — Block vs Parry

**Question.** Is Block a separate action from Parry? GAME_DESIGN says “block/parry”. The `d89cad5` action list had Parry only.

**Current `main`.** Approved: Block is a separate action from Parry. Snapshots include `isParrying` and `isBlocking`.

**Recommendation.** Confirm they stay separate. Adopt these prototype rules:

- **Parry:** tap, 0.18 s server window plus configurable latency grace capped at 0.10 s, success negates that hit, stagger eligible non-Wardens, +8 mana, 1.40 s cooldown. Grace is computed only from server-side data, for example a clamped `Player:GetNetworkPing()`. `CombatAction` gains no client timestamp.
- **Block:** hold, frontal damage ×0.50, move ×0.45, 8 mana/s drain, breaks at 0 mana.
- Parry is the skill check. Block is the safer, costlier fallback.
- Neither action is client-authoritative.

**Why.** One blended “block/parry” button hides timing quality and makes the Slice 0 feel test mushy. Separate actions match the approved types and give U01 two HUD flags. Hold-to-block works on touch and controller.

**Decision:** Approved as recommended (reported above).

---

## C06 — Health and mana service ownership

**Question.** Who owns runtime health and mana versus persistent profile fields? `d89cad5` ServiceTypes had no combat state.

**Current `main`.** Approved: `CombatService` owns runtime health, mana, dodge/parry/block windows, and i-frames. `DataService` owns persistent profile fields: level, XP, and Gold. Clients display snapshots only.

**Recommendation.** Confirm. Add these ownership notes for implementers:

- Mana spend and regen happen only in CombatService.
- DataService never writes health or mana in the prototype.
- Snapshot assembly may read both services; it still publishes one `StateChanged`.
- Sanctuary full restore is a CombatService write, triggered by Tower / respawn flow.

**Why.** Split ownership stops B01 from becoming a second combat kernel and stops G01 from writing Gold. U01 stays a listener.

**Decision:** Approved as recommended (reported above).

---

## C07 — Level thresholds

**Question.** What XP curve does `ProgressionService.GetXpToNextLevel` use? Approval on `main` says the curve is monotonic and owned by ProgressionService. It does not give numbers. `d89cad5` did not even list `GetXpToNextLevel`.

**Current `main`.** `GetXpToNextLevel(level) -> number` exists. Snapshots carry `xp` as progress within the level and `xpToNextLevel` as the target.

**Recommendation.** Adopt the Milestone 1 XP table in [MILESTONE_1_FIVE_FLOOR.md](MILESTONE_1_FIVE_FLOOR.md) as the only curve. Levels 1–10 need 40 / 55 / 70 / 90 / 110 / 135 / 160 / 190 / 220 / 255 XP to advance. After level 10, continue the documented step pattern. Do not use a separate quadratic formula.

Level 1 starts at 0 XP. Level-ups may occur in Slice 0 if the curve is crossed. No skill points in Slice 0.

**Why.** B01 cannot implement leveling against an unnamed curve. A first five-floor clear grants 407 XP and reaches level 6 on this table, without purchases.

**Decision:** Approved as recommended (reported above).

---

## C08 — Partial XP / Gold grant failure and ledger cleanup

**Question.** If XP succeeds and Gold fails, what happens? How long is the dedupe ledger kept? `d89cad5` listed this as a review item.

**Current `main`.** Approved: reserve each `(player, transactionId, operation)` before yielding work. XP, Gold, and floor advancement are separate operations on the same ID. Advance only after both grants succeed or are known to have succeeded. Concurrent retries must not repeat in-flight work. Partial failure retries only missing work. Prototype in-memory ledger cleans up on player leave and run end. Duplicate detection is scoped by player, encounter transaction ID, and grant kind so XP cannot suppress Gold.

**Recommendation.** Confirm. Map `Result.reason` as follows:

| Case | Reason |
|---|---|
| Bad amount, unknown player, malformed ID | `Invalid` |
| Profile not loaded | `Unavailable` |
| Operation already completed for that kind | `Duplicate` (treat as success for the retrying adapter) |
| Same operation already in flight | `Conflict` (adapter waits / retries later, does not grant again) |
| Floor advance after a finished transaction | `Duplicate`, no second advance |

On player leave mid-grant: finish or roll back the in-memory reservation; never persist a half grant as a live DataStore write, because persistence is out of scope.

**Why.** B01 needs a closed failure vocabulary. Treating `Duplicate` as “already done” lets the adapter complete a retry without double-paying. Ledger cleanup on leave/run end matches the approved prototype and avoids unbounded memory.

**Decision:** Approved as recommended (reported above).

**Superseded in part (27 Dec 2026):** Joshua approved reliable reward recovery. A 10-second cutoff that can lose rewards is not allowed. Do not tie rewards or retries to the victory countdown, Skip, or arena lifetime. Use a stable transaction ID, idempotent application, durable pending/recovery across disconnects and server restarts, and partial-failure handling without double granting. An unfinished encounter still grants nothing. If durable recovery is not ready, mark it as a blocker and do not claim production readiness.

**Approved addition (27 Dec 2026):** One reward pays at most 1,000 XP and 1,000 Gold. The server refuses a larger amount as `Invalid`. The value is `maxGrant` in `src/server/Data/Tuning.luau`.

- The limit applies to new rewards only. Rewards that were saved earlier stay valid if it is lowered later.
- An amount of 0 has nothing to pay and counts as done.
- `Invalid` is final. Keep the reward for checking and stop retrying it. Not built yet: Tower still retries it.
- `Unavailable` is temporary. Keep retrying, with a growing wait between tries.

---

## C09 — Regular enemy health, tells, and encounter IDs for U01

**Question.** How does the HUD show ordinary enemies, not only bosses? `d89cad5` `RunChanged` had run ID, floor, phase, and optional boss only.

**Current `main`.** Approved payloads now include `RunChanged.encounterId`, `RunChanged.enemies` (`EnemySnapshot`: `enemyId`, `archetypeId`, health, maxHealth, `isBoss`), and `CombatTell` (`sourceId`, `tellId`, `duration`, `startedAt`).

**Recommendation.** Confirm those payloads. Adopt these content rules:

- `archetypeId` is `HollowStalker`, `AshCantor`, or `VaultWarden` for regular enemies. Boss uses `HollowSentinel` and `isBoss = true`.
- `tellId` values come from the Slice 0 and Milestone 1 tables (`StalkerSwipe`, `CantorBolt`, `WardenSlam`, `SentinelCleave`, and the rest).
- U01 draws enemy health from `EnemySnapshot` and tell timing from `CombatTell` plus server time.
- Clients never send health, tell start, or encounter IDs as authority.

**Why.** U01 was blocked in part because the draft HUD could not show regular enemies or tells. The approved types now can. Design IDs keep the HUD and gameplay on one vocabulary.

**Decision:** Approved as recommended (reported above).

---

## C10 — CombatService methods and Result failure reasons

**Question.** `d89cad5` `CombatService` only had `ApplyDamage(attackId) -> Result`. Failure reasons were `Invalid | Unavailable | Conflict | Duplicate`. G01 could not bind encounters, apply incoming damage, or read combat state from the draft.

**Current `main`.** ServiceTypes now include `HandleAction`, `ApplyDamage` returning `DamageResult` with hit and killed enemy IDs, `GetCombatState`, `ApplyIncomingDamage`, `BindEncounter`, `UnbindEncounter`, `SpawnPlayer`, and `CleanupPlayer`. Failure reasons now also include `Cooldown`, `InsufficientMana`, `Dead`, `WrongPhase`, and `RateLimited`.

**Recommendation.** Confirm the current method set and reason set. Do not revert to the `d89cad5` draft. Implementation notes:

- `HandleAction` is the only entry from the validated remote adapter.
- `ApplyDamage` never accepts a client attack ID.
- `ApplyIncomingDamage` amount and `sourceId` are server-chosen.
- `SpawnPlayer` places or restores the character; it does not grant rewards.
- `CleanupPlayer` runs on leave.
- Death uses C14 and C17. `ApplyIncomingDamage` can drive health to 0; Tower still needs an explicit defeat signal.
- `DamageResult.killedEnemyIds` is not enough to clear a floor. Burn can kill after `ApplyDamage` returns, and alive count can be 0 between waves. Use C18.

**Why.** The merged signatures already close the `d89cad5` gap. Changing them again before G01 starts would churn consumers. Remaining combat design belongs in config and this decision sheet, not a new type rewrite.

**Decision:** Approved as recommended (reported above).

---

## C11 — TowerService → B01 reward callback shape

**Question.** Architecture says: pass a narrow reward callback into Tower and an encounter callback into Combat. `TowerService.CompleteFloor(player, transactionId)` returns `Result` and does not name XP or Gold. Who computes amounts, and what is the callback signature?

**Current `main`.** Still unspecified. CompleteFloor resolves run and floor from server encounter state and deduplicates. GrantExperience and GrantGold exist on B01 services.

**Recommendation.** Keep Tower free of Data / Progression / Economy requires. Boot passes one adapter callback:

```text
GrantEncounterRewards(
    player: Player,
    transactionId: string,
    xp: number,
    gold: number
) -> Result
```

Rules:

1. Tower computes `xp` and `gold` from server encounter records and the approved tables. Clients never send amounts.
2. Adapter calls `GrantExperience` then `GrantGold` with the same `transactionId`.
3. If Gold fails after XP succeeds, adapter returns the Gold failure. Tower does **not** advance. The adapter retries only the missing operation immediately, up to 3 times, with no extra client request. If those retries still fail, `CompleteFloor` returns the failure. A later `CompleteFloor` for the same `transactionId` retries only missing work and skips completed operations.
4. Adapter returns `ok = true` only when both grants are done or already done (`Duplicate` counts as done).
5. Tower then records floor completion. A second CompleteFloor for that ID returns `Duplicate`.
6. Encounter clear is **not** a Combat callback. C18 is the only clear signal: EnemyService or BossService raises `OnEncounterCleared(encounterId)`, and Tower looks up the bound player before granting. Combat does not grant rewards and does not fire `OnEncounterCleared`.
7. Defeat does not start a grant. If a reservation exists for an uncleared encounter, release it and grant nothing for that encounter.
8. Player leave cancels further retries. Clean up the in-memory ledger on leave, per the approved contract. Do not grant an unfinished encounter after leave.

**Why.** This matches the approved “narrow callback” architecture, keeps B01 as the only mutator of XP and Gold, and gives CompleteFloor a single success condition. Putting amounts on the client or inside DataService would break server authority.

**Decision:** Approved as recommended (reported above).

**Superseded in part (27 Dec 2026):** Item 8 still applies to an unfinished encounter. After a clear, a pending grant must recover across disconnect and server restart. Leave, Skip, countdown end, and arena close must not drop that pending grant. Codex (B01) owns reliable reward recovery and coordinates the transaction API with Claude.

---

## C12 — ChoosePower and StartRun rejection path

**Question.** Combat has `ActionRejected`. ChoosePower and StartRun can also fail (unknown power, already chosen, active run). How does U01 learn why selection or start failed?

**Current `main`.** Not specified. Only CombatAction rejection delivery is approved.

**Recommendation.** Add a small server → client `RequestRejected` payload, or reuse one shared rejection remote:

```text
{ request: "ChoosePower" | "StartRun", reason: ActionRejectReason }
```

Use `Invalid`, `Conflict`, `Unavailable`, `WrongPhase`, `RateLimited` as needed. Do not overload `ActionRejected.actionId` with fake combat actions. Rate-limit this path the same way as C02.

If Joshua prefers zero new remotes for the prototype, U01 may infer failure from the next snapshot not changing, but that is weaker UX. D01 prefers an explicit rejection.

**Why.** Silent failure on starter select will look like a broken button. A dedicated rejection keeps combat reasons honest.

**Decision:** Approved as recommended (reported above).

**Approved additions (27 Dec 2026):**

- The server refuses Lightning and Frost as `Unavailable` until those powers are built. The refusal does not use up the session's choice.
- `ChoosePower` and `StartRun` each accept at most 2 requests per player per second. Extra requests get `RateLimited`.
- Pressing Enter tower without a power shows “Choose a starter power first”. The server reason stays `Unavailable`, which it also uses when the character is not ready. The client shows this line only when its latest snapshot has no `powerId`. Not built yet.

---

## C13 — Client snapshot recovery

**Question.** Approved handshake is server push. Architecture also says the client connects listeners before requesting initial state. There is no RequestState remote. What if the join snapshot is missed?

**Recommendation.** Add a client → server `RequestSnapshot` remote with an empty or version-only payload. Server responds by pushing current full `StateChanged` and, if a run exists, `RunChanged`. Rate-limit to 1 request per 2 seconds per player. Ignore unknown fields. Never accept client-supplied health, XP, or floor on this path.

**Why.** Push remains primary. Recovery prevents a stuck blank HUD after a missed join packet. A tight rate limit stops snapshot spam.

**Decision:** Approved as recommended (reported above).

---

## C14 — Death and respawn authority

**Question.** Slice 0 requires death and Sanctuary respawn. Contracts mention `Dead` rejection and `SpawnPlayer`, but not the defeat sequence.

**Recommendation.**

1. CombatService sets health to 0 and marks the player dead.
2. TowerService sets run phase `Defeat`, unbinds the encounter, and grants no current-floor rewards.
3. After 2.0 s, Tower asks CombatService.SpawnPlayer to restore the character in Sanctuary at full health and mana.
4. Session power stays chosen.
5. Clients only present the Defeat snapshot and Sanctuary HUD.
6. The 2.0 s respawn timer is cancelled if the player leaves or a new run starts. Before spawning, the server re-checks that the same player and session are still present and still in Defeat. `CleanupPlayer` cancels any pending respawn for that player.

Disconnect uses CleanupPlayer and UnbindEncounter, with no Defeat rewards path.

**Why.** Death is a run-state change plus a combat-state change. Splitting it this way keeps CombatService as health owner and TowerService as run owner, matching Architecture.

**Decision:** Approved as recommended (reported above). The 2.0 s timer remains the defeat return. It is not the victory return.

---

## C15 — A01 Studio gate versus feature start

**Original question.** May feature owners start after PR #1 while individual Studio checks remain open?

**Recommendation.** Joshua records one of:

- **Hold:** G01 / B01 / U01 stay blocked until the A01 Studio checklist on `main` is recorded.
- **Start on approved contracts:** feature branches may begin against the approved v0.1 contracts while Astra / Joshua finish Studio evidence on `main`.

The later C15 decision controls the A01 handoff.

**Why.** Merging the foundation alone does not authorize a feature start.

**Decision:** Start on approved contracts. Keep outstanding Studio cases open.

---

## C16 — Block release

**Question.** Slice 0 Block is a hold, but `CombatAction` only carries `actionId`, `aim`, and `requestId`. How does the server learn the button was released?

**Recommendation.** Add optional `released: boolean?` to `CombatAction`, valid only when `actionId` is `Block`. If `released` is present it must be `typeof == "boolean"`; any other type is `Invalid`. `released = true` ends Block. Any other action that sends `released` is `Invalid`. A release while the player is not blocking is a silent no-op, not `ActionRejected`, so a late release after a 0-mana break does not interrupt the HUD. The server also ends Block on death, stun, 0 mana, or another accepted action. U01 sends press and release. The 8/s cap still applies.

**Why.** Without a release signal, hold Block cannot drop. A Block-only field keeps the approved action list closed.

**Decision:** Approved as recommended (reported above).

---

## C17 — Defeat signal to Tower

**Question.** C14 needs Tower to set `Defeat`, but no contract event tells Tower that Combat marked the player dead.

**Recommendation.** Boot wires `OnPlayerDefeated(player, encounterId) -> ()` from Combat into Tower. This is separate from C18’s clear signal. Combat calls it once when health reaches 0. Tower then runs the C14 Defeat sequence. No client remote is added. Combat does not fire `OnEncounterCleared`.

**Why.** “Tower listens” is not an interface. A narrow server callback keeps Combat as health owner and Tower as run owner.

**Decision:** Approved as recommended (reported above).

---

## C18 — Floor-clear signal

**Question.** Can Tower clear a floor from `killedEnemyIds` or a momentary `GetAliveCount == 0`?

**Recommendation.** No. After the last authored wave has spawned, EnemyService or BossService fires `OnEncounterCleared(encounterId)` once when no encounter enemies remain, including Burn kills. The signal is keyed by `encounterId` only, because `SpawnEncounter` has no player argument. Tower owns the run and `BindEncounter` state, looks up the bound player, then runs the C11 grant. Tower ignores earlier zero counts. Duplicate clears are ignored. Combat does not relay or fire this signal.

**Why.** Slice 0 has two waves and delayed Burn deaths. A single server clear event prevents a false clear and a missed clear.

**Decision:** Approved as recommended (reported above).

**Approved addition (27 Dec 2026):** Victory takes priority if the final enemy and the player are defeated in the same authoritative encounter resolution step. Keep ordinary defeat for earlier player deaths. Award victory only once. Deterministic tests must cover both resolution orders and stale or later damage.

**Approved victory return (27 Dec 2026):** On victory, show a 5-second decreasing/sliding progress bar, the remaining countdown, and Skip. At zero, return to Sanctuary. Skip returns immediately. Server owns victory state, deadline, and transition. Accept Skip only from that run’s owner in the victory phase, idempotently. Ignore stale, duplicate, or cross-player requests. Client displays the server deadline. No victory countdown on defeat. Not a paid feature. Astra owns the shared Skip contract; this sheet does not name the remote.

**Superseded in part (27 Dec 2026):** Victory is confirmed only after the full reward is safely saved, and the 5-second countdown starts at that moment. While saving is slow, show “Victory pending — securing rewards”. That wait lasts at most 10 seconds, so a storage outage cannot hold the player in the arena. After 10 seconds the player returns to Sanctuary and the unpaid reward keeps being retried. The limit never drops a reward. The 10 seconds is a prototype value and belongs in `src/server/Tower/Tuning.luau`. The pending payload is not decided yet. Not built yet: until then `returnsAt` stays at victory plus five seconds, as in [API_CONTRACTS](API_CONTRACTS.md).

---

## C19 — Combat access to enemies

**Question.** `EnemyService` only spawns, clears, and counts. Combat must find targets, apply damage, and stagger a parried attacker.

**Recommendation.** For Slice 0 and Milestone 1, G01 may keep those query, damage, and stagger methods internal to server gameplay folders. They are not remotes and not shared Types. Astra may later add them to `ServiceTypes` if integration needs a public server API. Clients still never choose targets or damage.

**Why.** This unblocks G01 without forcing a ServiceTypes rewrite before the first combat branch. Server authority stays intact.

**Decision:** Approved as recommended (reported above).

---

## C20 — Place check versus `shared/Powers`

**Question.** Architecture assigns `shared/Powers` to gameplay. `tests/check_place.py` currently allows only `Config`, `Lifecycle`, and `Types` under `ReplicatedStorage.ASCEND`. A future `Powers/Flame` module would fail that check.

**Recommendation.** Astra updates the place-check allowlist in the same change that adds the first shared Powers module. Until then, the current check is correct for `main`. D01 does not edit the test.

**Why.** The isolation check should stay strict, then expand with the first approved shared gameplay module.

**Decision:** Approved as recommended (reported above).

---

## C21 — Boot check versus new modules

**Question.** `tests/check_boot.py` expects waits for only `ASCEND`, `Config`, and `Lifecycle`, and its mock `require` accepts only Config and Lifecycle. The first bootstrap that waits on `Types` or requires another module will fail that test.

**Recommendation.** Astra updates the boot harness in the same change that adds the first extra wait or require. Registering a Lifecycle service that does not change bootstrap waits does not by itself fail the current test. D01 does not edit the test.

**Why.** The current harness matches today’s bootstraps. Feature work must update the harness with the boot change, not before.

**Decision:** Approved as recommended (reported above).

---

## C22 — Server-owned character spawn

**Question.** C14 uses a 2.0 s Sanctuary respawn. Roblox automatic character loading can respawn the player immediately and fight that sequence.

**Recommendation.** Set `Players.CharacterAutoLoads = false`. The server loads every character, including on join, through `CombatService.SpawnPlayer`. Astra owns the `default.project.json` or startup change after approval. D01 does not edit project JSON.

**Why.** Death, Sanctuary return, and join spawn must be one server path. Automatic respawn would skip Defeat timing and cleanup.

**Decision:** Approved as recommended (reported above).

---

## C23 — Slice 0 integration owner

**Question.** Slice 0 acceptance needs B01 grants, U01 input and HUD, and a remote adapter. A02 is the five-floor integration playtest. Who owns Slice 0 integration and the adapter?

**Recommendation.** Joshua names the owners. D01 suggests Astra owns the remote adapter and Slice 0 integration, because Architecture already assigns integration to Astra, while G01, B01, and U01 keep their current feature ownership. This sheet does not change TASKS.md assignments.

**Why.** Without a named integrator, Slice 0 can stall even after C01–C22 are approved.

**Assignment:** Astra owns the adapter and Slice 0 integration. G01, B01 and U01 retain their feature boundaries.

---

## Items already closed on `main` (no type edit requested)

These `d89cad5` review items were closed by owner-approved text on `main`. D01 asks Joshua only to confirm they still stand:

- Server creates attack IDs; ApplyDamage resolves from server state.
- CompleteFloor takes server player + server transaction ID; stale or uncleared encounters reject; repeats return Duplicate.
- Unknown fields, invalid IDs, non-finite aim, and client-supplied damage / XP / rewards stay rejected.
- ServiceTypes remains server-only.

## Implementation sequence

- U01 sends press and release. Astra validates the payload at the server boundary.
  G01 handles the guard state and forced exits. Coordinate all three before Play.
- C20 and C21 land with their triggering modules, keeping isolation and boot
  checks strict until then. No placeholder modules or broad allowlist entries.
- C22 stays staged until G01 supplies a functioning SpawnPlayer path. In a single
  reviewed change, disable automatic loading, connect PlayerAdded, process players
  already present exactly once and handle leave during loading. Guard against
  duplicate characters and stale delayed respawns. Verify first join, two clients,
  defeat, two-second Sanctuary return, leave during delay and rejoin in Studio.
  Revert the entire spawn change together if first join fails.
