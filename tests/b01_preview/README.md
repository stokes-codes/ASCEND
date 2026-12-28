# B01 cosmetic preview

Offline proposal for [the independent sprint](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8137889967). The fixture uses made-up profiles and three example offers from Slice0Shop on c0f07c2. It has no runtime bindings. It cannot grant an actual item, change combat or spend real currency.

| Visible cosmetic | Appearance slot | Example earned Gold |
| --- | --- | ---: |
| Obsidian Cloak | cloak | 60 |
| Brushed Gold Trim | trim | 45 |
| Hollow Ember Aura | aura | 90 |

## Proposed preview flow for U01 and Claude

1. Start from a validated snapshot returned by `migrate`. Show the exact contents and Gold cost from `offers`. Let the player inspect an appearance without changing ownership.
2. On confirmation, simulate `purchase(profile, itemId, catalogVersion, requestId)`. The caller supplies a stable request ID per intent. The model resolves the price itself. Only `Purchased` creates a new snapshot with a debit and receipt together. Rejections return the original object. A lost reply can be reconciled by retrying the same intent against the latest snapshot.
3. Show `Owned` or `Duplicate` without another debit. Refresh stale terms and require confirmation again. Show insufficient funds without an automatic retry. Treat conflicting IDs as invalid. Never display an unconfirmed purchase as owned.
4. Use `equip(profile, slot, itemId)` only for owned items in their matching slot. Pass nil to clear the slot. Appearance state has no stats or combat effects.

## Proposed fixture schema

Flat v1 contains version, level, XP and Gold. Flat v2 adds ownership keyed by immutable item ID and equipment keyed by slot. A receipt stores the successful request ID, original cost and catalog version. Migration copies and freezes validated data. Missing or incompatible data fails closed. This fixture recognizes only the example catalog revision. A real migration would require historical price and retired-item handling.

These are **fixture versions only**. Never feed the journal or its profile directly to this module. Do not replace the journal or write a second balance. Production would require owner approval, compatible readers and writers, server validation, per-user atomic updates preserving reward receipts, storage limits and a rollback plan. A real transaction must re-evaluate against the latest committed state after contention. This model assumes the caller provides that state. No new shared interface is defined.

## Reproduce from repository root

```sh
luau tests/b01_preview/check.luau
luau-analyze --solver=new tests/b01_preview/*.luau
luau-analyze --solver=old tests/b01_preview/*.luau
luau-compile --null tests/b01_preview/*.luau
```

The expected runtime line is `B01 cosmetic preview checks passed`. Tests simulate both purchase orders, competing claims for one item, enough funds for two, stale offers, duplicate requests, lost replies, invalid equipment and malformed migrations. They model a stale transform retry, with no network or actual storage concurrency. Studio rendering and delivery are out of scope.
