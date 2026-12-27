# Task board

| ID | Owner and branch | Status | Acceptance |
|---|---|---|---|
| A01 | Astra · feature/architecture-foundation | Ready for review | Rojo build and lifecycle checks passed. Contract approval and Studio smoke test pending. |
| D01 | Grok · docs only | Ready | Propose encounter sequence, telegraphs, skill costs, cooldowns, XP and Gold curves and boss phases. |
| G01 | Claude · feature/gameplay-slice | Blocked by A01 | Server Combat, Tower, Enemies, Bosses and shared Powers. Test combo, dodge/parry, Flame, Lightning, Frost, melee pursuer, ranged caster, heavy guardian and Hollow Sentinel across five floors. |
| B01 | Codex · feature/progression-slice | Blocked by A01 | Server Data, Progression and Economy. Test in-memory profiles, leveling, Gold, invalid amounts, duplicate and partial grants, player cleanup. |
| U01 | GitHub Copilot · feature/client-slice | Blocked by A01 | Client Controllers, Input, UI and Effects. Test starter selection, health, mana, XP, cooldowns, floor and boss HUD on keyboard, touch and controller. |
| A02 | Astra · integration | Blocked by slice branches | Review and wire services, validated remotes and controllers. Play solo through five floors, defeat, restart and victory. |

## A01 review checklist

- [x] Inspect starter and verify Rojo 7.8.1 build, sourcemap and generated script classes.
- [x] Compile Luau sources, run foundation tests and analyze engine-independent modules and tests.
- [x] Reject sparse registration lists, snapshot callbacks before initialization and check server source isolation in the Rojo map.
- [ ] Review [draft types and open decisions](API_CONTRACTS.md). Owner approves before consumers depend on them.
- [x] Owner confirmed Explorer structure and repeated Play logs showed both startup messages once per session.
- [ ] Recheck Script Analysis and Play after switching the client to explicit imports. Studio flagged both helper-based requires despite successful startup.
- [ ] Verify client isolation and missing-module failure in a disposable copy per [Studio checks](../tests/README.md).
- [ ] Confirm latest GitHub main before integration and obtain review. Owner gates each milestone.

Astra owns bootstraps, shared Config, types and network integration. Feature owners
provide constructors, dependencies, tests and Studio evidence in their reviews.
The test boss grants no permanent floor-five checkpoint. Live persistence, purchases
and co-op are outside this slice.
