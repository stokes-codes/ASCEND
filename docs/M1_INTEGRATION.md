# Milestone 1 integration checklist

Baseline [05516b2](https://github.com/stokes-codes/ASCEND/commit/05516b242a0f2c0ee1e9591bb7fc0aa3ff257459) · [coordination](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134205242) · feature/astra-m1-integration

**Keep activation off.** The server boot list is empty. Tower tuning contains
one floor. Five floors in Config describes the target. A passing fixture does
not establish a playable build. Joshua owns the decision to advance.

## Dependencies in execution order

| Boundary | Owner and inputs | Exit check |
|---|---|---|
| Boot and spawn | Original Astra, C22 and [session wiring](https://github.com/stokes-codes/ASCEND/pull/46) | Bind before exposing Network. One character per join or return. No delayed load after leave. |
| Selection and combat | Claude, G01 and U01 | Server accepts Flame and Solo. Invalid choices cannot start a run. Two encounters cannot target each other. |
| Encounter and room | Claude and ART-02, [models](https://github.com/stokes-codes/ASCEND/pull/71) | Keep the greybox when loading fails. Art cannot change spawn, hit or query geometry. |
| Outcome and replay | Original Astra with U01, [C13](https://github.com/stokes-codes/ASCEND/pull/49) | Lost join and return recover privately. Stale events cannot dismiss a later run. |
| Settlement | Spencer’s Astra, [draft #45](https://github.com/stokes-codes/ASCEND/pull/45), Claude for in-memory grants | One complete entitlement survives restart. Verify pre-admission safety, settlement and profile refresh separately. |
| Presentation | U01 [#65](https://github.com/stokes-codes/ASCEND/pull/65) and [#72](https://github.com/stokes-codes/ASCEND/pull/72), Claude [#62](https://github.com/stokes-codes/ASCEND/pull/62), animator [#64](https://github.com/stokes-codes/ASCEND/pull/64), SFX [#61](https://github.com/stokes-codes/ASCEND/pull/61) | Test only merged code for acceptance. One result panel per run, one cue per transition, no animation or audio altering damage deadlines. |
| Five floors | Claude, Original Grok, STORY-01 and Joshua | Accept Slice 0 first. Resolve floor transitions, boss phases and reward identity before expanding. |

## Release blockers and review decisions

1. **Potential lost clear.** At draft #45 head d315c80, RewardJournal enqueues
   before settlement. A crash before the first committed write leaves nothing
   to discover. Retry Conflict with the same user, encounter and amounts.
   A read of remaining capacity cannot reserve a slot. Test two writers at
   the final slot, interruption before admission, after admission, between
   legacy partial receipts and after commit before acknowledgement. Recover
   under a new session and verify each component once. Sequence reservation
   and receipt retirement remain unapproved.
2. **Premature victory.** TowerService currently emits Cleared and starts its
   clock before Step pays. Do not wire durable grants directly into this flow.
   Confirmation needs both balances and receipts or verified prior settlement.
   A pending arena may wait at most ten seconds. Returning must preserve debt.
   Late success refreshes the current profile without reviving an old panel.
   A failed refresh retries the read, never the grant. Test invalidation during
   leave and rejoin with Spencer’s Astra.
3. **Ambiguous return.** The current HUD can infer return from one second
   without a run reply. Simulate a delayed run reply beyond that window.
   [Reported owner decision](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133171910)
   for review with U01 and B01 is an owner-only RunChanged, same runId, higher
   revision, phase Returned, no returnsAt. Replay until a newer run. It makes
   no payment claim. No shared types change here. Confirm exact pending fields
   and stale-run handling with Joshua before editing the contract.
4. **Cleanup scope.** disconnectNetwork removes input handlers. Runtime
   heartbeat and spawn handlers live for the server lifetime. Do not reboot
   the stack inside the same server. Stop Play between fixture runs.

## Reproduction and evidence

From the repo root with Rojo, Python 3 and Luau on PATH, run these commands.

```sh
python3 tests/check_wiring.py
python3 tests/check_adapter.py
luau tests/tower_service.luau
luau tests/progression.luau
python3 tests/c13/build.py
```

| Scenario | Evidence on this branch | Still required |
|---|---|---|
| Lost join, victory and return | Simulated real server replay with HUD helpers. Dropped state reissued, lower revisions ignored, active victory retained. | Follow [C13 Studio steps](../tests/README.md#c13-missed-snapshot-test) and capture both PASS lines per player, delay and exact head SHA. |
| Two players, one win and one defeat | Controlled clock and fake geometry. A stale or foreign Skip and a defeat Skip produce no spawn. Winning Skip and defeat return once each, including the 1.99 s and 2 s boundary. | Studio with both clients and actual controls, also after reset. |
| Same user reconnect | Abandon combat, deliver stale clear, reconnect, start again. No extra grant, no inherited choice, revision restarts at one and two prior wins remain in memory. | Real disconnect, restart and delayed settlement are separate checks. |
| Combat and input | Simulated handler and Tower suites. Session requests allow two per button per second. C13 serves at most once per two seconds per owner. Skip validates a single 36-byte runId and current phase. | Controller, touch, packet delay and server load. Check intentional block-release exception separately. |

The controlled two-player segment from the second Flame choice through both
returns emitted **six StateChanged and four RunChanged calls** in simulation.
The fake heartbeat advances in discrete jumps. These counts are neither
packet sizes nor per-second rates. Compare the test print on future changes.

For Studio profiling, capture 60 seconds each of Sanctuary, active combat
and repeated returns, first solo and then with two clients. Record device,
quality, player count, frame-time median and p95, send/receive KB/s, server
script time, memory and live arena count. Compare matched runs after the
five-second arena linger. Check a physical mobile device separately. No
Studio latency, memory, bandwidth or mobile performance is claimed here.
