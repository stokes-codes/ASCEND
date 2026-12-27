# First smoke test
1. From repository root run `rojo build -o ASCEND-test.rbxlx`; check it completes.
2. Run `rojo serve`, connect Studio in a fresh Baseplate, then press Play.
3. Confirm both [ASCEND] startup messages in Output and no errors.
4. Verify ReplicatedStorage.ASCEND.Config, ServerScriptService.ASCEND.Bootstrap and StarterPlayer.StarterPlayerScripts.ASCEND.Bootstrap exist.
5. Stop, restart, and repeat. This is a project smoke test only, not a gameplay test.

## Repeatable local checks

From the repository root with Rojo, Python 3 and the Luau CLI on PATH, run:

```sh
python3 tests/check_place.py
python3 tests/check_isolation.py
python3 tests/check_boot.py
rojo sourcemap -o sourcemap.json
luau tests/foundation.luau
luau tests/combat.luau
luau tests/combat_service.luau
luau tests/enemy_service.luau
luau tests/tower_service.luau
luau-analyze src/shared/Config.luau src/shared/Lifecycle.luau tests/foundation.luau
luau-analyze src/server/Combat/*.luau tests/combat.luau tests/combat_service.luau
luau-analyze src/server/Enemies/*.luau tests/enemy_service.luau
luau-analyze src/server/Tower/*.luau tests/tower_service.luau
luau tests/block_release.luau
luau-analyze src/server/Network/BlockRelease.luau tests/block_release.luau
luau-compile --null src/*/*.luau src/server/Combat/*.luau src/server/Combat/Roblox/*.luau src/server/Enemies/*.luau src/server/Enemies/Roblox/*.luau src/server/Tower/*.luau src/server/Tower/Roblox/*.luau src/server/Network/*.luau tests/*.luau
```

The place check walks the built XML and rejects unexpected scripts anywhere in
ReplicatedStorage and ServiceTypes outside its server path. It also checks the Rojo
source map and compares script bodies outside the server folder against server
Luau files. This detects whole-file copies with surrounding whitespace removed.
It cannot detect edited excerpts or prove server authority. The isolation test
builds four temporary projects to verify rejection of direct, nested, client and
renamed copies, including a copy replacing shared Types.

The boot check runs both bootstrap sources with simulated instance
arrival, timeout and class failures. It checks timeout arguments and log behavior,
without simulating elapsed time or real replication. The client case also covers
waiting for `game.Loaded` before those ten-second module waits. Luau tests
cover frozen prototype config, empty boot, malformed lists, registration mutation, two-phase ordering,
named failure propagation and rejected yielding callbacks. Compilation does not
check Roblox types or execute scripts.

The combat check covers the Slice 0 rules in `src/server/Combat` with plain numbers
and vectors: action validation, hit shapes, combo, mana, cooldowns, dodge, parry,
Block, damage and the action cap. Expected values are written from
SLICE_0_VERTICAL_SLICE.md, not read from Tuning. It does not cover remotes,
characters, movement, animation, enemies or feel. Those need Studio.

The combat service check drives CombatService with a hand-moved clock, in-memory
enemies and a fake world: attack windows, target choice, Burn, latency grace,
encounter binding, defeat, respawn and server stalls. Request validation and the
request limit belong to the C23 adapter check.
`Combat/Roblox/CombatRuntime` is only type checked. Its dash distance, walk speed,
character loading and frame loop need Studio once it is registered.

The enemy check drives EnemyService and HollowStalker the same way: waves, the C18
clear signal, tells, poses, swipe and lunge hits, seeded waits, stagger and lost bodies.
Its last tests join them to the real CombatService. `Enemies/Roblox` is only type
checked. Bodies, walking, pathfinding, collision groups, lunge distance, floor
markings and how the poses look need Studio.

The tower check drives TowerService with recorded calls: starting, clear, rewards
and their retries, defeat, the Sanctuary return and leaving at any point. Its last
tests join it to the real CombatService and EnemyService. `Tower/Roblox` is only
type checked. The greybox rooms, teleports and Sanctuary respawn need Studio.

### Full source type checking

Plain luau-analyze covers only engine-independent code. After generating the
sourcemap above, run Luau LSP with Roblox definitions (tested with version 1.71.0
and scripts/globalTypes.d.luau from the same release). Set ROBLOX_TYPES to that
file's absolute path. Neither tool nor definitions ship with the place.

```sh
luau-lsp analyze --platform roblox --sourcemap sourcemap.json --definitions "@roblox=$ROBLOX_TYPES" src
```

## Studio acceptance

During the smoke test above, check Script Analysis with Roblox types, confirm one
ready log per side per Play session and five floors in the server log. Verify Config,
Types and Lifecycle replicate and ServiceTypes remains server-only. In a disposable
copy with sync disconnected, remove one dependency at a time (ASCEND, Config,
Lifecycle) before Play. Allow more than ten seconds. Expect errors on both sides
and no ready log. Restore before each case. Also try restoring Lifecycle on the
server within ten seconds of startup and verify both sides recover. Finally
restart with everything present and verify one ready line per side.

## C16 integration checks

The field test exercises the standalone server predicate. The future adapter must
call it before dispatch. It cannot validate action IDs, aim, request IDs or state.
After wiring, confirm omitted and false Block flags start guarding, true ends it,
and a second valid release is silent. Try stun, death, zero mana and another
accepted action followed by release. Check the eight-action cap and malformed
flags on both Block and other actions. In Client Explorer confirm Network and
ServiceTypes are absent from the ASCEND shared folder.

## Future acceptance before remote integration

Reject unknown IDs, nonfinite or non-unit aim, forged damage, XP, Gold, run,
floor, target and transaction fields, cooldown spam and stale actions. Replay a
completion concurrently and after a partial grant failure. Expect one XP grant,
one Gold grant and one floor advance in total. Verify a second player cannot
affect the first player's run and the test boss grants no permanent checkpoint.
These require future handlers and services.
