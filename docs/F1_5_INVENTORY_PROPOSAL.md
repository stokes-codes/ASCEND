# Sanctuary inventory and equipment proposal

For Spencer and Joshua to review. This proposal changes no contracts. Spencer owns the migration and server implementation. Original Astra owns the preview UI and integration review.

## One record per player

The strict #45 encounter journal and #129 chest schema cannot currently share a record. Adding fields to the old profile can block future grants. Retire incompatible writers before enabling a migration. Use one versioned record and one authoritative earned Gold balance for encounter grants and spending.

- Preserve level, XP, Gold, outstanding obligations and encounter history. Carry forward claim receipts, permanent power and armor ownership and equipped item IDs by slot. Keep a monotonic revision.
- Validate the entire source before migration. Initialize defaults only for confirmed new accounts or fields absent by design in a documented older version. On an unknown version, malformed data or conflicting balances, stop writes and preserve the source for recovery.
- Serialize grants, debits and equipment changes against the latest record. Check session ownership on commit. Write the balance, ownership, receipt and revision atomically. Never publish intermediate state or repeat side effects inside retryable transforms.

## Sanctuary flow

1. Keep Flame available for free. Prioritize permanent powers and armor over cosmetic offers. List exact fixed contents for earned Gold. No premium currency or random rewards.
2. Follow [API_CONTRACTS](API_CONTRACTS.md) for BuyItem(offerId) and EquipItem(itemId, slot). Validate payloads, rate, session, Sanctuary eligibility, catalog, ownership, slot and level on the server. Never accept a client price, stat or balance. Use immutable offer IDs. Reject expired offers and refresh the catalog.
3. For one-time purchases, deduplicate by permanent entitlement or immutable claim. Retry after a lost response by reading committed ownership and receipts. A rejected attempt must allow a fresh purchase after funds or requirements change. Defer repeatable offers until there is an approved per-operation identity. Setting the same equipped item twice must be harmless.
4. Propose an owner-only full snapshot with session identity, revision, earned Gold, owned IDs, claimed offers and equipped IDs by slot. Ignore stale revisions and prior sessions. Refresh on reconnect or uncertain replies. Show pending until authoritative state arrives. Keep #137 mesh attachment points separate from gameplay slots and stats.

## Before binding

Spencer should supply a candidate SHA and define supported source versions, session fencing and receipt retention. Replay old and new records, duplicate grants, insufficient funds followed by earnings, interrupted migrations, conflicting saves, lost replies and reconnects. Verify one debit per claim, no lost encounter rewards, no double grants, no negative Gold and no cross-player disclosure. Joshua must approve the snapshot and slot semantics before any shared interface edits. Until then the shop stays preview-only.
