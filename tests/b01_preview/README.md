# B01 cosmetic preview

Offline proposal for [the independent sprint](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8137889967). The fixture uses made-up profiles and three example offers from Slice0Shop on c0f07c2. It has no runtime bindings. It cannot grant an actual item, change combat or spend real currency.

| Visible cosmetic | Appearance slot | Example earned Gold |
| --- | --- | ---: |
| Obsidian Cloak | cloak | 60 |
| Brushed Gold Trim | trim | 45 |
| Hollow Ember Aura | aura | 90 |

## Proposed preview flow for U01 and Claude

1. Start from a validated snapshot returned by `migrate`. Show the exact contents and Gold cost from `offers`. Let the player inspect an appearance without changing ownership.
2. On confirmation, simulate `purchase(profile, itemId, catalogVersion, requestId)`. Model one server-issued, strictly increasing ID per confirmation (r1, r2, …), bound to the item and catalog revision. The fixture assumes trusted issuance and does not authenticate requests. The model resolves the price itself. Only `Purchased` creates a new snapshot with a debit and receipt together. Commit the returned snapshot even for `InsufficientGold`. It advances only the confirmation counter, preventing a delayed replay from spending newly earned Gold. A lost reply can be reconciled by retrying the same intent against the latest snapshot.
3. Show `Owned` or `Duplicate` without another debit. Refresh stale terms and require confirmation again. Show pending rewards separately and wait for settlement before issuing a confirmation. On insufficient funds, require a new confirmation after the balance changes. Treat `Expired` as a closed attempt, including when a newer ID committed first. Successful receipt replay still returns `Duplicate`. Treat conflicting IDs as invalid. Never display an unconfirmed purchase as owned.
4. Use `equip(profile, slot, itemId)` only for owned items in their matching slot. Pass nil to clear the slot. Appearance state has no stats or combat effects.

## Proposed fixture schema

Flat v1 contains version, level, XP and Gold. Flat v2 adds ownership keyed by immutable item ID and equipment keyed by slot. A receipt stores the successful request ID, original cost and catalog version. Flat v3 adds the highest consumed confirmation number. Migration from v2 derives a lower bound from recognized receipt IDs. Earlier versions never recorded refusals, so outstanding legacy requests would need to be invalidated before migration. Migration copies and freezes validated data. Missing or incompatible data fails closed. The fixture accepts current prices and synthetic revision-zero prices. Unknown revisions fail closed. Production requires a complete historical price ledger and retired-item policy before any catalog change.

These are **fixture versions only**. Never feed the journal or its profile directly to this module. Do not replace the journal or write a second balance. Production would require owner approval, compatible readers and writers, server validation, per-user atomic updates preserving reward receipts, storage limits and a rollback plan. Ship compatible readers before writers and retain a compatible rollback build. The existing GrantGold interface cannot debit funds. A debit requires separate approval from Joshua. A real transaction must re-evaluate against the latest committed state after contention. This model assumes the caller provides that state. No new shared interface is defined.

## Confirmation tests

The test-only issuer in `check.luau` represents a trusted session with frozen in-memory handles. An issued handle binds one item and catalog revision. Substituting a new revision after a stale offer requires a fresh handle. The fixture rejects copied handles, handles from another issuer and late submissions after closing a session. It tries both commit orders against the latest snapshot. A newer committed serial expires a lower outstanding serial.

The migration case retains a revision-zero cloak and adds a current trim. A fresh session can reuse an uncommitted serial because the prior issuer was closed and object identities are distinct. This relies on one trusted issuer per profile and explicit retirement. Table identity cannot authenticate a network request or coordinate separate servers. A real implementation still needs a trusted owner and session binding across servers. No runtime protocol is proposed here.

## Reproduce from repository root

```sh
luau tests/b01_preview/check.luau
luau-analyze --solver=new tests/b01_preview/*.luau
luau-analyze --solver=old tests/b01_preview/*.luau
luau-compile --null tests/b01_preview/*.luau
```

The expected runtime line is `B01 cosmetic preview checks passed`. Tests simulate both purchase orders, competing claims for one item, enough funds for two, stale offers, duplicate requests, lost replies, invalid equipment and malformed migrations. They model a stale transform retry, with no network or actual storage concurrency. Studio rendering and delivery are out of scope.
