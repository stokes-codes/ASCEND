# Solo unified record rehearsal

Draft for [step 1](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8177114729). No runtime imports, storage activation, approved prices or shared type changes.

In a disposable copy of this branch, overlay the six src/server/Data/Reward*.luau modules from #45 ad5f574. Copy tests/b03/unified_replay.luau.in to tests/b03/unified_replay.luau. Run:

```
luau tests/b03/check.luau
luau tests/b03/checkpoint.luau
luau tests/b03/unified_replay.luau
luau-analyze --solver=new tests/b03/*.luau
luau-analyze --solver=old tests/b03/*.luau
luau-compile --null tests/b03/*.luau
```

Schema 2 wraps an intact schema 1 journal with owner and inventory. Only journal.profile.gold is persisted. The chest view is temporary. Bind the authenticated account to its own profile key and supply the historical trusted issue ledger. Existing journal receipts and pending XP/Gold survive unchanged. New accounts initialize through a journal write. A missing profile is never reconstructed by a purchase. Standalone synthetic B03 saves are not production inputs and cannot be merged as another wallet.

The injected update must atomically commit a returned value or throw, cancel on nil and retry against the latest value on contention. Never publish a provisional result. On unknown outcome retry the same ID after reload. Immutable issuance and valid catalog terms through commit remain prerequisites. An independent closed-ID history is still needed to detect deleted refusals during restores. Validate receipt capacity, rollback and migration cost before live use. Existing #45 writers reject the envelope. Coordinate all readers and writers before any cutover. Do not downgrade, discard inventory or run a mixed fleet.

The fixture drops one reply at each migration, refusal, payout and purchase boundary. It also discards a provisional refusal when a concurrent settlement wins. Equipment, narrative flags, power effects, snapshot contracts, Studio and real backend behavior are outside this rehearsal.

## Solo reconnect control

The adapter must return the committed value on write. If a session change cancels a proposed edit, return nil or throw. The claim reports Unavailable on cancellation of a proposed write. A read-only replay can still return the stored outcome. Check the server session on every attempt, including retries, and suppress replies to a departed session. Keep already admitted reward recovery independent of that session.

The six reconnect cases simulate replacement before the edit, after a discarded proposal and after a commit with a lost reply. They cover both sufficient and insufficient funds. Use server-issued confirmation IDs across reconnects. A UI request token can restart on join. The fixture does not implement a production session lease.
