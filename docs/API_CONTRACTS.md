# Contracts — v0.1 (owner-approved, not implemented)

Define and approve strict Luau types before implementing remotes. The owner approved
these v0.1 contracts for G01, B01 and U01 to consume after A01 Studio verification
and merge. Runtime remotes, handlers and services are still unimplemented.

| Interface | Direction | Inputs | Result / validation |
|---|---|---|---|
| ChoosePower | client → server | powerId | known starter, not already chosen this session |
| StartRun | client → server | modeId | eligible checkpoint, no active run |
| SkipReturn | client → server | only runId | current owner, Cleared, once |
| CombatAction | client → server | actionId, aim direction, optional requestId, Block-only released | valid action, rate, state and cooldown |
| StateChanged | server → client | versioned player snapshot | UI only |
| RunChanged | server → client | run ID, floor, phase, encounter, enemies, optional returnsAt | UI only |
| ActionRejected | server → client | actionId, reason, optional requestId | UI only |
| CombatTell | server → client | sourceId, tellId, duration, startedAt | UI only |
| EquipItem | client → server | itemId, slot | ownership and requirements |
| UnlockSkill | client → server | nodeId | prerequisites, available points |
| BuyItem | client → server | offerId | fixed price, balance and eligibility |

No client-supplied damage, XP, rewards, price, checkpoint or purchase result.
Server-only service interfaces: DataService.GetProfile; ProgressionService.GrantExperience
and GetXpToNextLevel; EconomyService.GrantGold; TowerService.BeginRun/CompleteFloor;
CombatService.HandleAction/ApplyDamage and combat-state ownership; EnemyService and
BossService encounter lifecycle. Inventory, equipment, skills and shop interfaces remain deferred.
Use one server-owned reward transaction ID per encounter to prevent duplicate grants.

## Approved A01 decisions

The solo payloads live in [Types](../src/shared/Types.luau). Server signatures live in
[ServiceTypes](../src/server/ServiceTypes.luau), which must remain server-only. No runtime
module depends on them yet.

- One record per request. Derive the player from the server event. Reject unknown
  fields, invalid IDs, non-Vector3 or nonfinite aim, near-zero aim, impossible actions
  and excessive requests. Types alone cannot validate a network payload. The server
  selects targets and damage.
- Send full snapshots to the owning player. Start version at 1 and increase revision per
  stream per player session across runs. Ignore stale revisions and unsupported versions.
  XP is progress within the level, xpToNextLevel is its target. Cooldowns use `ActionId`
  keys and absolute `workspace:GetServerTimeNow()` timestamps. Terminal run phases clear the HUD.
- GetProfile returns a detached copy or nil while unavailable. Validate positive integer
  grants and configured caps before mutation. Scope duplicate detection by player,
  encounter transaction ID and grant kind so XP cannot suppress Gold. Retry only missing
  grants with the same ID. Never advance twice on a repeated floor completion.

### Initial snapshot handshake

The server pushes a full `StateChanged` snapshot when the player joins and again after
a successful `ChoosePower` or `StartRun`. The client ignores stale revisions and does
not invent missing combat or run state.

### Action rejection delivery

When the server rejects a combat action it sends `ActionRejected` with `actionId` and
an `ActionRejectReason`. Include `requestId` only when the client supplied a valid one.
Rejection delivery is rate-limited so a flood of invalid actions cannot spam the client.
If `requestId` is present it must be a string of at most 36 bytes; otherwise reject the
action as `Invalid` and do not echo the value.

### Starter power lifetime and rejoin

In the prototype the starter is session-scoped. The player chooses once per session.
Rejoining resets the choice until live DataStore persistence exists. Disconnects still
must not grant rewards or skip validation.

### Action list, aim and rate limits

Accepted actions are `Basic`, `Dodge`, `Parry`, `Block`, `Skill1`, `Skill2`, `Skill3`
and `Ultimate`. Block is a separate action from Parry. The server accepts at most
8 actions per second per player. Require `typeof(aim) == "Vector3"`. Reject NaN or
infinite aim components, and reject an aim whose `Magnitude` is below `1e-3`, before
normalizing. Then normalize the remaining aim vector on the server. Do not trust a
client-supplied unit length.

### Block press and release (C16)

U01 sends Block on press (omit `released` or send false) and again on release
(`released = true`). Both carry aim and count against the eight-action limit.
The server must reject non-boolean values and reject the field on every other
action, including `released = false`. Check presence before testing truthiness.
Use the server-only `Network/BlockRelease.isValid(actionId, released)` check
alongside action, aim, request ID and state validation. Return `Invalid` through the normal rate-limited rejection path for malformed input.

A valid release ends Block. If Block already ended, accept the release as a
silent no-op without an ActionRejected event. G01 also ends Block on death,
stun, depleted mana or another accepted action. A release never starts a new
block or spends mana. These are handler requirements. Static types alone do
not validate a remote.

### Health and mana ownership

`CombatService` owns runtime health, mana, dodge/parry/block windows and i-frames.
`DataService` owns persistent profile fields: level, XP and Gold. Clients display
snapshots only.

### Level thresholds, partial grants and ledger cleanup

`ProgressionService` owns a monotonic per-level XP curve. Reserve each
`(player, transactionId, operation)` before any yielding work. XP, Gold and floor
advancement are separate operations on the same ID. Advance only after both grants
succeed or are known to have succeeded. Concurrent retries must not repeat an
in-flight operation. A partial failure retries only missing work. In the prototype
the in-memory ledger is cleaned up on player leave and run end.

### Attack IDs and floor completion

Only the server creates attack IDs after validating an action. `ApplyDamage` resolves
the attack from server state, checks it is still valid and determines attacker, targets
and damage. Never forward an ID supplied by a client. `ApplyDamage` returns hit and
killed enemy IDs so `TowerService` can detect a floor clear.

`CompleteFloor` accepts the server-selected player and server-issued encounter
transaction ID. Resolve run and floor from the player's active server encounter.
Reject expired, foreign, stale or uncleared encounters. A retry for an already
completed transaction returns Duplicate without advancing the current floor.

These rules are approved acceptance criteria for future code. They are not implemented
guarantees until the matching handlers exist.

## Victory return

Proposed v1 RunChanged additions for coordinated client and server review.
A final kill ends combat and publishes `Securing` with no deadline or Skip.
Use the same encounter ID for every attempt. The server-only
`commitEncounterRewards(player, encounterId, xp, gold)` adapter must confirm
full settlement with `ok = true` or an explicit `ok = false, reason = "Duplicate"`
for an already settled transaction. Recording a pending claim alone cannot
confirm payment. Only Studio may substitute the in-memory grant fixture.
Keep Bootstrap inactive until the B01 journal and recovery are wired and tested.

After ten seconds in Securing, publish `Returned` without a deadline, close
the arena and restore Sanctuary. Keep retrying separately. A late result
cannot reopen that run or affect a subsequent one. Before the first durable
write, retries exist only in the current server process.

Tower sets v1 RunChanged.returnsAt only in Cleared, once at confirmation plus
five seconds in workspace:GetServerTimeNow() time. Replays retain the same
deadline. Clamp remaining seconds to [0, 5]. Missing deadlines never start
a local timer. Defeat retains its separate two-second return.

The canonical RemoteEvent path at activation is `ReplicatedStorage.ASCEND.Network.SkipReturn`. Send exactly one table containing only runId
(the opaque 36-byte run GUID from RunChanged). The server derives the player
from OnServerEvent. Bind SkipReturnAdapter once to TowerRuntime.skipReturn
when available. Tower must check that player's current run ID and Cleared
phase and consume the return once before any yield. Ignore stale, duplicate,
cross-player and malformed requests. Skip and timeout use the same transition.
Neither changes reward recovery. No client deadline, grant or player argument.
