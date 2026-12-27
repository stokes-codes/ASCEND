# Architecture

Rojo maps src/shared to ReplicatedStorage.ASCEND, src/server to ServerScriptService.ASCEND and src/client to StarterPlayer.StarterPlayerScripts.ASCEND.
Shared configs and types are safe for replication, never trusted for authoritative decisions.
Server boot initializes explicit services in dependency order. Client boot initializes input and UI. Add module folders as features land; no empty service stubs masquerading as implementations.

Ownership (create folders when needed):
- Gameplay: server/Combat, Enemies, Tower, Bosses; shared/Powers. CombatService
  owns runtime health, mana and defensive windows. EnemyService and BossService
  own encounter spawn and clear.
- Backend: server/Data, Progression, Economy, Inventory; shared/Types and Config coordinated with architecture.
- UI: client/Controllers, UI, Effects, Input.
- Architecture: project JSON, bootstraps, contract changes and integration.
- Designer: docs only.

Validate all remotes on the server: types, bounds, ownership, current run, state, cooldowns, rate and feasible action. Server computes rewards and hit results. Use stable IDs, versioned profiles, safe save failure handling and tests for double rewards. No live persistence in initial skeleton. Design co-op run membership explicitly before adding shared combat. Prefer deterministic reproducible encounter seeds.

Studio-built assets remain separate until an agreed source workflow exists; do not sync an existing production place blindly.

## A01 startup

Each Bootstrap is the only registration point on its side. Require concrete modules there,
pass dependencies to their constructors, then call Lifecycle.boot once with a dense array
of named components in dependency order. No folder scanning or implicit service registry.
The empty lists are intentional until feature reviews.

- Supply bound init() and start() callbacks without a self parameter. Each must return
  promptly and must not yield. Keep module loading free of side effects. The runner
  invokes each callback on its own coroutine and rejects a yield so one component
  cannot stall later callbacks or the ready log. Spawn background work from start
  after connecting listeners.
- The runner rejects gaps and duplicate names, then runs a snapshot of validated callbacks. Initialize
  private state in init. Connect listeners and begin processing in start, after every init.
- Exceptions stop boot and prevent the ready log. Failures name the component, for
  example `[ASCEND] init failed: Combat`, and include the callback traceback. There is
  no rollback or automatic retry.
  Restart the Play session after a failure. Components own player removal and disconnection.
- Keep shared modules free of server state. The client waits for `game.Loaded` when
  the DataModel is not loaded yet, then both bootstraps wait up to ten seconds per
  required replicated instance and report missing modules. A local ready log says
  nothing about whether the server has loaded a player.

## Integration proposal for review

Astra wires Data before Progression and Economy, then Tower and Combat. Pass a narrow
reward callback into Tower and an encounter callback into Combat to avoid circular requires.
Only the server assigns run and encounter IDs. A single server adapter should validate
requests before dispatch. The client connects snapshot listeners before requesting initial
state. Decide how that handshake works before adding remotes.

For each feature review, check ownership, dependency order, contract compatibility,
failure paths, tests and Studio Output. Integrate one branch at a time and rerun the smoke
test. Keep Studio assets in a disposable test place until a source workflow is agreed.

## Staged combat wiring (C21/C23)

Server Bootstrap still leaves automatic spawning enabled. Requiring CombatWiring
does not create remotes or attach listeners. Before activating it, supply the
real C19 enemies, defeat callback, B01 profile and progression readers, power
lookup and three existing RemoteEvents from the agreed namespace. Install C22
join and respawn handling before turning off automatic loading. The flag check
alone cannot verify that C22 works.

Create one bridge per server. Register its component once in Lifecycle. Route
spawn and encounter changes through its service. After startup, process existing
and arriving players exactly once. The state owner must call publish(player)
after profile and combat readiness, on power and run changes and on combat
updates including expiry. Use non-yielding in-memory readers. A false return
means no snapshot was sent. Retry on readiness. The bridge owns session
revisions and copies public fields and future server deadlines only.
disconnectNetwork stops input and publishing. CombatRuntime retains its
server-lifetime heartbeat and player cleanup. Do not restart the bridge.

### C19 encounter composition

EncounterWiring.create takes Tower arena points and clear handling, a tell
publisher and the common combat dependencies. Register its components in the
returned order (Enemies, Combat) once. Use the returned combat bridge instead
of constructing a second one. EnemyRuntime resolves the living owner at hit
time and queues incoming damage through CombatService.

C18 calls Tower synchronously while a living owner exists. Otherwise the
bridge warns with the encounter ID. Tower validates the active run and unbinds
inside the callback to cancel queued hits. Only reward processing waits for
Tower's step. Tower owns unique encounter IDs and duplicate suppression.
Joshua approved victory precedence on 27 Dec 2026: if the final enemy and the
player are defeated in the same authoritative resolution step, victory wins.
Earlier player deaths stay ordinary defeat. Award victory only once. Live
activation still waits on integration and Studio verification.

### Tower handoff (C23)

TowerWiring.create supplies the encounter callbacks through closures that
resolve Tower after construction. Register its components once in the returned
order (Enemies, Combat, Tower). This replaces separate registration of the
nested bridges. Constructors must never call these hooks while composing.

The server routes CombatTell to the connected living encounter owner using
the original server timestamp. Tower publishes RunChanged to its runner.
The returned publishRun function resends a current run, and Tower's return
callback publishes fresh player state. StartRun and RequestSnapshot are not
bound here. CompleteFloor remains server-only. Bootstrap remains unchanged
until C22, B01, the client remotes and the remaining integration work are ready.
Victory countdown, Skip wiring, and durable reward recovery follow the
[approved Slice 0 owner decisions](SLICE_0_VERTICAL_SLICE.md#approved-owner-decisions-27-dec-2026).
Astra owns the shared Skip contract. Rewards must not depend on countdown,
Skip, or arena lifetime.

### C22 staged join lifecycle

TowerWiring registers PlayerSpawn last so Sanctuary assignment and combat
cleanup are connected before the first spawn. The join listener is connected
before enumerating current players. A player instance gets one initial spawn.
CombatRuntime owns character loading, retries and cleanup. Tower alone requests
run returns. A disconnected session cannot retry a suspended load.

Production Bootstrap still uses automatic loading. In the future activation
change, validate all dependencies before disabling CharacterAutoLoads and
starting this stack together. Roll back the switch and boot change together
if the first join fails. A failed character load retries after 1, 2, 4, 8, 16 and then 30 seconds.
Only one worker runs per player. Leave invalidates the worker. The server
logs the first three failures and every tenth failure thereafter. A persistent
outage can still delay play indefinitely. Verify player-facing feedback before release.

Joshua approved waiting for Tower's Skip or timeout when a player resets or
falls during Cleared. The server marks the current character when Tower
publishes Cleared. Its death cannot initiate another load. Replacement
characters and other players remain independent. Leave clears the reference.
This rule does not change grant processing or ordinary Sanctuary resets.
