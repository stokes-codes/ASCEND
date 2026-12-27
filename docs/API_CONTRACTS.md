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
