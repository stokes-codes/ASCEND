# Proposed contracts — v0.1 (not implemented)

Define and approve strict Luau types before implementing remotes.

| Interface | Direction | Inputs | Result / validation |
|---|---|---|---|
| ChoosePower | client → server | powerId | known starter, not already chosen |
| StartRun | client → server | modeId | eligible checkpoint, no active run |
| CombatAction | client → server | actionId, aim direction | valid action, rate, state and cooldown |
| StateChanged | server → client | versioned player snapshot | UI only |
| RunChanged | server → client | run ID, floor, phase | UI only |
| EquipItem | client → server | itemId, slot | ownership and requirements |
| UnlockSkill | client → server | nodeId | prerequisites, available points |
| BuyItem | client → server | offerId | fixed price, balance and eligibility |

No client-supplied damage, XP, rewards, price, checkpoint or purchase result.
Server-only proposed service interfaces: DataService.GetProfile; ProgressionService.GrantExperience; EconomyService.GrantGold; InventoryService.GrantItem; TowerService.BeginRun/CompleteFloor; CombatService.ApplyDamage. Exact types and failure results require architecture review before code depends on them.
Use one server-owned reward transaction ID per encounter to prevent duplicate grants.

## A01 review draft only

The proposed solo payloads live in [Types](../src/shared/Types.luau) and the proposed
server signatures in [ServiceTypes](../src/server/ServiceTypes.luau). No runtime module
depends on them. Record owner approval here before integration. Inventory, equipment,
skills and shop interfaces remain deferred.

- Propose one record per request. Derive the player from the server event. Reject unknown
  fields, invalid IDs, nonfinite or non-unit aim, impossible actions and excessive requests.
  Types alone cannot validate a network payload. The server selects targets and damage.
- Send full snapshots to the owning player. Start version at 1 and increase revision per
  stream per player session across runs. Ignore stale revisions and unsupported versions.
  XP is progress within the level, xpToNextLevel is its target. Cooldowns use action IDs
  and absolute server time in seconds. Terminal run phases clear the HUD.
- GetProfile returns a detached copy or nil while unavailable. Validate positive integer
  grants and configured caps before mutation. Scope duplicate detection by player,
  encounter transaction ID and grant kind so XP cannot suppress Gold. Retry only missing
  grants with the same ID. Never advance twice on a repeated floor completion.
- Review before wiring: initial snapshot and rejection delivery, starter lifetime and
  rejoin rules, action list and rate limits, health/mana ownership, level thresholds,
  partial reward failure and ledger cleanup. Decide whether block is a separate action.

### Unapproved A01 revision for owner review

All payloads and signatures above and in both type modules remain proposals.
G01, B01 and U01 must not consume them until the owner records approval here.

- Only the server creates attack IDs after validating an action. ApplyDamage
  resolves the attack from server state, checks it is still valid and determines
  attacker, targets and damage. Never forward an ID supplied by a client.
- CompleteFloor accepts the server-selected player and server-issued encounter
  transaction ID. Resolve run and floor from the player's active server encounter.
  Reject expired, foreign, stale or uncleared encounters. A retry for an already
  completed transaction returns Duplicate without advancing the current floor.
- Reserve each (player, transaction ID, operation) before any yielding work.
  XP, Gold and floor advancement are separate operations on the same ID. Advance
  only after both grants succeed or are known to have succeeded. Concurrent retries
  must not repeat an in-flight operation. A partial failure retries only missing
  work. These are acceptance rules for future code, not implemented guarantees.
