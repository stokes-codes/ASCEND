# B01 persistence acceptance

Draft evidence for [M1 integration](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134340573). Keep Bootstrap off. Passing tests include reproductions of known gaps.

## P0 — crash before admission

The journal's first successful commit saves the user’s encounter ID, XP and Gold together. A crash before that commit leaves exactly the same record as a run with no clear. Neither join recovery nor a full key scan can infer what was earned. An in-memory retry helps only while its server survives. A reserved ID alone cannot prove a win.

In the final scenario of [reward_integration.luau](../tests/reward_integration.luau), stop the first writer after its transform and before commit. A new server sees zero Gold and zero XP. The test then **injects** the original entitlement from outside the crashed server. That source is missing from gameplay. Lose the admission reply after commit and restart again. The stored ticket now settles to 40 Gold, level 2 and 8 XP exactly once.

**Integration decision required.** Original Astra and Claude should identify the authoritative resolution boundary with Joshua. Gate victory, its timer and advancement on confirmed durable admission. Resolve ambiguous replies by reading the same ID and verifying both amounts. If a clear must survive even before admission, require durable evidence sufficient to replay the authoritative resolution, including simultaneous player and final-enemy defeat. Define and test that boundary before activation. No sequence reservation or shared API change is assumed.

## Reproduce at the reviewed branch head

Run from the repository root with standalone Luau 0.751. No Studio session, real keys or credentials are required.

```sh
set -e
luau tests/reward_integration.luau
for suite in tests/reward_*.luau tests/progression.luau; do luau "$suite"; done
for solver in new old; do
  luau-analyze --solver="$solver" src/server/Data/Reward*.luau tests/reward_*.luau
done
luau-compile --null src/server/Data/Reward*.luau tests/reward_*.luau
```

The isolated integration command prints `Reward integration checks passed`. Each simulated server owns its timers and profile cache. Only the fake versioned store is shared. Coroutine pauses control the interleaving.

| Check | Simulated evidence | Remaining gate |
| --- | --- | --- |
| Concurrent settlement | Integration races departure against rejoin, retries a stale transform and drops the winning reply. One admission and one payout commit. | Repeat with independently running test servers. |
| P1 stale discovery | A hint during an old read misses later debt. A fresh listing containing the key recovers it. Discovery tests also drain a cycle-closing page under backpressure. | No guaranteed relist. Assign a sweep owner, pacing and overdue-debt alert. |
| P1 late refresh | The destination cache still shows zero after another server settles. Explicit recovery refreshes it without a new write. | Define what triggers reconciliation when a notification never arrives. |
| Retry pressure | Recovery tests cover four active slots, queued work and delays capped at 30 seconds. Transient retries can continue indefinitely. | Measure backlog and service budgets separately from concurrent worker count. |
| Identity and partial grants | Journal tests exercise replay, mismatched amounts, partial progress and capacity races. | Reuse the original server identity and frozen amounts across restarts. Never mint a replacement ID on retry. |
| Receipt retention | Keep pending and paid IDs. The schema 1 guard stops new admission at 12,288 entries. | Verify encoded size and headroom. Resolve capacity before starting a run. No expiry or migration without review. |

## Discovery pressure and migration

New discovery keys pause at two outstanding discovery jobs per runtime, including sleeping retries and scheduled jobs. Foreground jobs share the execution queue but do not consume discovery admission capacity. A duplicate can coalesce. A join or explicit recovery bypasses this admission gate but still shares four execution slots. The discovery test checks that the third key stays pending through budget denial and scheduler failure. With two discovery scans stalled, two unrelated joins can still run. A join for a user already being scanned waits for that scan and a fresh pass. Explicit work can still fill the pool. This local guard provides no deadline or global queue bound. Sustained failures can stall the sweep. Exercise reporting and recovery before choosing coordinator pacing.

Schema 1 rejects unknown fields, including nested profile and receipt fields. Before extending storage, deploy readers and writers that preserve both formats, drain incompatible servers and verify rollback compatibility. Test a mixed-version transform retry with pending rewards. Never reset an unreadable record to an empty profile.

## Real-storage acceptance still open

Only after separate authorization, use an isolated test universe and synthetic accounts. Record commit, run IDs, attempt counts, budget samples, observed read/write outcomes and redacted before/after totals. Never use production data.

1. Interrupt before admission, after admission and after payout. Rejoin on another server. Verify no premature Cleared snapshot, one award per earned ID and no credit for a failed run.
2. Race two servers on the same ID. Disconnect during settlement. Drop the reply, then retry. Verify metadata preservation, no duplicate balance change and no publish to the departed session.
3. Delay listing and exhaust budgets. Restore service and measure time until every known pending ID settles. Include a player who never rejoins and a destination that cached the old profile.
4. Exercise near-capacity records and partial legacy grants. Confirm existing debt remains payable when new admission is refused. Verify actual serialized sizes.
5. In Original Astra’s disposable fixture check Skip, timeout and Returned replay separately from payment. Record solo Studio output and timings. Multiplayer QA is deferred. A closed run is not a receipt.
6. Reject both a retry timer and the next grant-triggered timer. Record the pending receipt, Gold balance and publication count before any further action. A missed scan reminder has no timer of its own. With no subsequent grant, request explicit recovery or rejoin. Separately replay the new grant and verify the older debt settles once without another payment for the replayed ID.
