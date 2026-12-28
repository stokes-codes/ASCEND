# C26 · Five-floor recovery rehearsal

Run these commands from the repository root.

```sh
luau tests/c26_lifecycle/check.luau
luau-analyze --solver=old tests/c26_lifecycle/check.luau
luau-analyze --solver=new tests/c26_lifecycle/check.luau
luau-compile --null tests/c26_lifecycle/check.luau
```

The offline model reuses the solo catalog and validates complete event
sequences with the existing Trace module. It injects a defeat at each floor
and retries from Floor 1. A cleared floor keeps its opaque receipt. A replay
of that same encounter cannot settle twice. A fresh run has distinct IDs.

For each floor it also detaches the session after a simulated durable win,
both before settlement and after a lost acknowledgement. Pending records
are found by owner. A prior session cannot advance or remove a new one.
Disconnects are checked separately because the trace grammar requires a
complete Sanctuary return. The first 65 fake settlements count 35 across
defeat/retry pairs and 30 across interrupted attempts including earlier floors.

The paired rehearsal keeps a second owner waiting for confirmation during
the first owner's disconnect and rejoin. All 25 floor combinations run in
both failure windows. Each pair also attempts a restart before removal.
Even a committed receipt must not allow a second active session in this model.
The check covers ordering in one process. It makes no assumption about the
time to detect a dropped connection or cross-server locking. Cross-owner calls and late callbacks must leave the
peer pending and the replacement on Floor 1. Only the peer's own confirmation
can advance or finish its run. These 50 cases add 300 simulated settlements
including earlier floors, for 365 total. The calls are sequential.

## Isolated Studio handoff

Build a disposable local place from the repository root.

```sh
rojo build tests/c26_lifecycle/studio.project.json -o /tmp/C26ReceiptTest.rbxlx
```

1. Open that file in Studio. Use Server & Clients with exactly two clients.
   Do not sync it to the game or publish it. It includes only the fake
   model, catalog and two test scripts.
2. Wait for the server to print `C26 close only the client named ...`.
   Close that named client, leaving the server and the other client running.
   The initial client messages must be Committed and Pending. Each wait has
   a 90-second deadline. If a client never joined, restart the test.
3. The remaining client must report Pending → StillPending → Advanced.
   Check server Output for `C26 PASS` and two fake settlements. Record any
   timeout or script error. Stop the test when finished.

Player removal and phase observations use real Studio clients. The server
creates a replacement model session for the same owner, waits half a second,
then replays the old callback. That replacement is simulated. The peer
observes test attributes only. A real reconnect, game HUD and production
storage are outside this fixture.

[Claude’s Studio run at 1e11dbe](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8151646281)
passed with two clients and a forced process exit. The server took roughly
62 seconds to observe removal in that run. Avoid deriving a timeout from one
observation. Test re-entry before removal separately in the integrated game
with fake persistence.

## Limits and handoff

This is an acceptance model, outside Rojo. Its in-memory table assumes a
durable win already exists and settlement is atomic. It does not prove that
production creates this evidence, survives process termination or prevents
concurrent writes. A disconnect during combat without recorded victory
earns no receipt. No real profile, amounts, purchases or storage are involved.

Claude and B01 should compare #45 and the integrated lifecycle against these
expectations before activation. In an isolated Studio fixture with fake
persistence, run two solo clients, disconnect one before acknowledgement,
rejoin and deliver the old callback late. Check the other client's HUD and
run remain unchanged. Verify a new run starts on Floor 1, earlier receipts
survive, and only confirmed outcomes advance the floor. Production activation
and real storage tests still require separate approval.
