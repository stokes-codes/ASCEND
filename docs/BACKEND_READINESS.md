# Backend release checklist

**Hold activation pending integration evidence.** Under the [owner decision relayed by Original Astra](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8162380240), a final kill is provisional until the first durable entitlement write. That write commits the clear. Only full payment confirms victory and starts the countdown. [Tower draft #124](https://github.com/stokes-codes/ASCEND/pull/124) implements the gate separately from persistence.

This checklist covers persistence only. See [the wider readiness matrix](https://github.com/stokes-codes/ASCEND/pull/110) for the five-floor candidate. The [reconnect rehearsal](https://github.com/stokes-codes/ASCEND/pull/108) starts with fake receipts. A successful return to Sanctuary cannot establish payment.

## Evidence available on 28 December 2026

Each link pins a separate draft. These are standalone Luau results with fake data. No integrated build, Studio persistence pass or real storage test is claimed.

| Draft | Tested revision | Scope and limits |
| --- | --- | --- |
| [#45](https://github.com/stokes-codes/ASCEND/pull/45) | [`ad5f574`](https://github.com/stokes-codes/ASCEND/blob/ad5f57411b8c8033a45562295de8a767343a196f/docs/B01_PERSISTENCE_ACCEPTANCE.md) | Eight CLI suites cover journal recovery, contention, dropped replies, offline retries and cursor retirement. No real service timing or durability evidence. |
| [#119](https://github.com/stokes-codes/ASCEND/pull/119) | [`48c7b63`](https://github.com/stokes-codes/ASCEND/blob/48c7b63dd4f5e19d37031b39964de138ab1cbbcf/tests/b02/admission.luau) | Six crash cases, four interrupted recoveries and 20 two-server orderings. Atomic single-key model. A pre-write crash leaves no committed entitlement. |
| [#96](https://github.com/stokes-codes/ASCEND/pull/96) | [`0dd3005`](https://github.com/stokes-codes/ASCEND/blob/0dd30051320e54dd2e6a39194235e8faa85666eb/tests/b01_preview/check.luau) | Fake earned-Gold confirmations, stale terms, refusal replay and equipment migration. Handles depend on local object identity. |
| [#122](https://github.com/stokes-codes/ASCEND/pull/122) | [`f755be7`](https://github.com/stokes-codes/ASCEND/blob/f755be770895cf7bad46ceb28687ed2f8fde8688/tests/inventory_reconciliation/check.luau) | 216 replay combinations across XP, Gold and purchases. Compares final totals with a trusted synthetic history. Cannot establish transaction order or infer a missing win. |

## Required before gameplay activation

Record a reviewer, candidate SHA, isolated environment, reproduction steps and redacted observations for each check. Leave a box open until the candidate itself has evidence. Use synthetic accounts only. Obtain separate authorization before any real storage test.

### Clear and payment

- [ ] **P0 · Tower and B01.** Interrupt immediately before the first admission commit, discard server memory and reconnect. Expect no payment or confirmed victory, as in the no-clear control. Repeat after commit with a lost reply. Recover the saved entitlement once across two reconnects without injecting a replacement. Include the XP-only case and verify the missing Gold is paid once.
- [ ] **Tower and B01.** Resolve simultaneous final-enemy and player defeat as victory. Preserve one server-owned encounter ID and both original amounts across retries. A new win on the same floor gets a distinct ID. Reject changed amounts.
- [ ] **B01 and QA.** Race two independent test servers on one receipt. Drop each reply after commit and repeat recovery after another restart. Confirm profile metadata, one XP grant and one Gold grant. A pending XP grant must hold Gold. Verify the combined payment path separately from older partial receipts.
- [ ] **Tower and UI.** Follow the [victory decision](A01_CONTRACT_DECISIONS.md) and [grant contract](API_CONTRACTS.md). Verify advancement once after both grants and start the decreasing five-second bar only on confirmed payment. Exercise a save beyond the prototype ten-second wait. Sanctuary return must leave unpaid work recoverable. Skip, timeout and late snapshots must never trigger payment again.

### Recovery under pressure

- [ ] **B01.** Delay discovery and suppress notifications. Settle debt for an absent player and refresh a stale destination profile. Document who retries missed scans and what signals overdue debt. Measure time to drain after service returns.
- [ ] **B01.** Alternate outages, conflicts and budget denial. Verify immediate exit on shared denial and rotation after four transient failures. With one write available per pass, a failing first receipt must leave later receipts reachable. Test timer rejection and shutdown during a yield. Leaving alone must preserve offline retries.
- [ ] **B01 and QA.** Measure actual serialized size near the 12,288-receipt admission guard. Refuse unsafe new admission while paying existing debt. Test migration and rollback with a pending partial grant and an older writer. Never reset unreadable data or discard paid IDs to make space.
- [ ] **Release owner.** Capture the exact integrated revisions and independent review. Define a rollback that stops new admission while preserving existing receipts and a recovery path. Keep activation off until Joshua approves.

## Additional checks before enabling cosmetic spending

- [ ] **Joshua and B01.** Approve the debit contract and catalog history. Bind each confirmation to its owner, item, revision and session across servers. Reject copied, stale and retired confirmations after migration. Retry a lost reply and replay a refusal after new earnings. Neither may debit again.
- [ ] **B01 and QA.** Compare opening Gold plus unique settled grants minus valid debits with the final balance. Verify ownership, historical prices and equipped slots after reconnect. Repeat after conflicting commits. Pending rewards are unavailable for spending. Investigate discrepancies without automatically editing the profile.
