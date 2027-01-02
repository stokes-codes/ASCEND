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
python3 tests/check_adapter.py
python3 tests/check_random_requests.py
rojo sourcemap -o sourcemap.json
luau tests/foundation.luau
luau tests/slice0_ui.luau
luau tests/sanctuary.luau
luau tests/cutscene_overlay.luau
luau tests/cutscene.luau
luau tests/ending.luau
luau tests/victory_screen.luau
python3 tests/check_u01.py
luau tests/combat.luau
luau tests/combat_input.luau
luau tests/combat_service.luau
luau tests/enemy_service.luau
luau tests/future_enemies.luau
luau tests/mixed_enemies.luau
luau tests/turns.luau
luau tests/floor_pressure.luau
luau tests/tempo.luau
luau tests/first_run.luau
luau tests/prologue.luau
luau tests/climb.luau
luau tests/room_mix.luau
luau tests/room_plans.luau
luau tests/strike_clips.luau
luau tests/random_fights.luau
luau tests/random_server.luau
luau tests/random_waves.luau
luau tests/random_places.luau
luau tests/random_purchases.luau
luau tests/random_screens.luau
luau tests/model_queue.luau
luau tests/room_dress.luau
luau tests/wave_mix.luau
luau tests/fighter.luau
luau tests/mending.luau
luau tests/realm_mechanics.luau
luau tests/realm_support.luau
luau tests/realm_tells.luau
luau tests/realm_waves.luau
luau tests/boss_fights.luau
luau tests/boss_gaits.luau
luau tests/realm_polish.luau
luau tests/collection.luau
luau tests/gate_shop.luau
luau tests/depths_bodies.luau
luau tests/screen_look.luau
luau tests/enemy_bodies.luau
luau tests/animation.luau
luau tests/enemy_motion.luau
luau tests/limb_rig.luau
luau tests/skill_look.luau
luau tests/elemental_identity.luau
luau tests/aftermath.luau
luau tests/hero_models.luau
luau tests/floor_rooms.luau
luau tests/room_camera.luau
luau tests/see_through.luau
luau tests/menu_layout.luau
luau tests/c13/waves.luau
luau tests/portal_look.luau
luau tests/gate_layout.luau
luau tests/vault.luau
luau-analyze src/client/Art/VaultLayout.luau tests/vault.luau
luau tests/audio.luau
luau tests/tower_service.luau
luau tests/gathering.luau
luau tests/teams.luau
luau tests/hall.luau
luau tests/bystanders.luau
luau tests/team_panel.luau
luau tests/mode_screen.luau
luau tests/power_choice.luau
luau tests/player_text.luau
luau tests/travel_screen.luau
luau tests/loading_screen.luau
luau tests/lobby.luau
luau tests/bastion.luau
luau tests/practice.luau
luau tests/skill_drill.luau
luau tests/kits.luau
python3 tests/check_kits.py
luau tests/store.luau
luau tests/crates.luau
luau tests/others_gear.luau
luau tests/moves.luau
luau tests/limitless_waves.luau
luau tests/limitless.luau
luau tests/boons.luau
python3 tests/check_power_focus.py
luau tests/places.luau
luau tests/wave_panel.luau
luau tests/floor_panel.luau
luau tests/skips.luau
luau tests/checkpoints.luau
luau tests/boss_trials.luau
luau tests/admins.luau
luau tests/revives.luau
python3 tests/check_solo.py
python3 tests/check_gear.py
python3 tests/check_gear_focus.py
python3 tests/check_gear_visibility.py
python3 tests/check_remembered.py
python3 tests/check_model_looks.py
python3 tests/check_revive_focus.py
python3 tests/check_wave_focus.py
python3 tests/check_ending_focus.py
python3 tests/check_lobby_focus.py
python3 tests/check_camera_handover.py
python3 tests/check_tutorial_input.py
python3 tests/check_block_input.py
python3 tests/check_store_pick.py
python3 tests/check_roll_body.py
python3 tests/check_entry_panel.py
python3 tests/check_places.py
python3 tests/check_gate_input.py
python3 tests/collection_view.py
python3 tests/check_settings_panel.py
python3 tests/check_art_manifest.py
python3 tests/check_cos01.py
python3 tests/check_wiring.py
python3 tests/check_listed.py
python3 tests/check_leftovers.py
python3 tests/check_action_sound.py
luau tests/progression.luau
luau-analyze src/shared/Config.luau src/shared/FirstRun.luau src/shared/Lifecycle.luau tests/foundation.luau
luau-analyze src/server/Combat/*.luau tests/combat.luau tests/combat_service.luau
luau-analyze src/client/Combat/*.luau src/client/Effects/CombatPose.luau src/client/Effects/CloneGuard.luau tests/combat_input.luau
luau-analyze src/client/Effects/TellTiming.luau src/client/Effects/LimbRig.luau src/client/Effects/StrikeClips.luau tests/strike_clips.luau tests/limb_rig.luau src/client/Effects/*Motion*.luau src/client/Effects/EnemyClips.luau src/client/Effects/PlayerClips.luau src/client/Effects/DefeatMotion.luau src/client/Effects/LockedSkillPose.luau src/client/Effects/PowerFlourish.luau src/client/Effects/SkillLook.luau src/client/Effects/ElementalIdentity.luau src/client/Effects/Aftermath.luau tests/aftermath.luau src/shared/PracticeGround.luau src/client/Combat/SkillDrill.luau tests/skill_drill.luau src/client/Effects/ScreenLook.luau tests/screen_look.luau tests/animation.luau tests/enemy_motion.luau tests/skill_look.luau tests/elemental_identity.luau
luau-analyze src/client/Art/ModelLayout.luau tests/hero_models.luau
luau-analyze src/client/Art/FloorLayout.luau tests/floor_rooms.luau
luau-analyze src/server/Enemies/Moves.luau src/server/Enemies/ShatteredTuning.luau src/server/Enemies/FallenTuning.luau tests/realm_mechanics.luau tests/realm_support.luau tests/realm_tells.luau tests/realm_waves.luau src/server/Enemies/RealmWaves.luau src/client/Effects/ShatteredClips.luau src/client/Effects/FallenClips.luau src/server/Enemies/ShatteredBodies.luau src/server/Enemies/FallenBodies.luau src/server/Enemies/ShatteredPoses.luau src/server/Enemies/FallenPoses.luau src/server/Enemies/CrimsonTuning.luau src/server/Enemies/CrimsonBodies.luau src/server/Enemies/CrimsonPoses.luau src/client/Effects/CrimsonClips.luau src/server/Enemies/DepthsPoses.luau src/client/Effects/DepthsClips.luau src/server/Enemies/DepthsBodies.luau tests/depths_bodies.luau src/server/Enemies/Fighter.luau src/server/Enemies/DepthsTuning.luau tests/fighter.luau tests/mending.luau src/server/Enemies/WaveMix.luau tests/wave_mix.luau src/client/Art/RoomDress.luau src/client/Art/RoomArrival.luau tests/room_dress.luau src/client/Art/RoomCamera.luau tests/room_camera.luau
luau-analyze src/client/Effects/PortalLook.luau tests/portal_look.luau
luau-analyze src/server/Tower/GateLayout.luau tests/gate_layout.luau
luau tests/gate_layout.luau
luau-analyze src/client/Effects/CutsceneShots.luau tests/cutscene.luau
luau-analyze src/client/Audio/*.luau tests/audio.luau
luau-analyze src/server/Enemies/*.luau tests/enemy_service.luau tests/turns.luau tests/future_enemies.luau tests/mixed_enemies.luau tests/floor_pressure.luau tests/tempo.luau tests/enemy_bodies.luau
luau-analyze src/shared/Places.luau src/server/Places/*.luau tests/places.luau
luau-analyze src/server/Limitless/*.luau tests/limitless_waves.luau tests/limitless.luau tests/wave_panel.luau
luau-analyze src/server/Tower/*.luau src/shared/Modes.luau src/shared/Store.luau src/shared/Crates.luau src/server/Store/*.luau src/client/Effects/CrateMotion.luau src/client/Art/Finishes.luau tests/crates.luau src/shared/PracticeHits.luau src/shared/Moves.luau tests/practice.luau tests/store.luau tests/mode_screen.luau tests/power_choice.luau tests/travel_screen.luau src/first/LoadingLook.luau src/first/LoadingTower.luau tests/loading_screen.luau tests/random_places.luau tests/random_purchases.luau tests/lobby.luau src/shared/Bastion.luau src/client/Effects/BayStep.luau tests/bastion.luau tests/random_fights.luau tests/random_server.luau tests/random_waves.luau tests/random_screens.luau tests/model_queue.luau tests/tower_service.luau tests/teams.luau tests/hall.luau tests/bystanders.luau tests/revives.luau tests/team_panel.luau tests/climb.luau tests/room_mix.luau tests/room_plans.luau
luau-analyze src/server/Data/*.luau src/server/Progression/*.luau src/server/Economy/*.luau tests/progression.luau
luau-analyze src/server/Powers/*.luau
luau tests/block_release.luau
luau-analyze src/server/Network/BlockRelease.luau tests/block_release.luau
luau tests/art02.luau
luau tests/gear.luau
luau tests/gear_worth.luau
luau tests/gear_ui.luau
luau tests/armor_bodies.luau
luau tests/power_pictures.luau
luau tests/skills.luau
luau tests/settings.luau
luau tests/vfx_quality.luau
luau tests/max_level.luau
python3 tests/check_art02.py
python3 tests/check_multi_place.py
python3 tests/check_ui_redesign.py
python3 tests/check_integrated_draft.py
luau-analyze src/server/Art/Theme.luau src/server/Art/Layout.luau tests/art02.luau
luau-analyze src/shared/Skills.luau src/shared/Trials.luau src/server/Combat/SkillAim.luau src/client/UI/Settings.luau src/client/Effects/VfxQuality.luau src/client/Combat/ActionGate.luau tests/skills.luau tests/settings.luau tests/vfx_quality.luau
luau-analyze src/shared/Gear.luau src/client/Art/SwordShapes.luau src/client/Art/ArmorFit.luau src/client/Art/ArmorFlight.luau src/client/Art/ArmorSlots.luau tests/armor_bodies.luau src/client/Art/GearBoxes.luau src/client/Effects/ChestMotion.luau src/client/UI/GearLayout.luau src/client/UI/GearState.luau tests/gear_ui.luau
luau-compile --null src/*/*.luau src/client/*/*.luau src/server/Combat/*.luau src/server/Combat/Roblox/*.luau src/server/Enemies/*.luau src/server/Enemies/Roblox/*.luau src/server/Tower/*.luau src/server/Tower/Roblox/*.luau src/server/Network/*.luau src/server/Data/*.luau src/server/Progression/*.luau src/server/Economy/*.luau src/server/Powers/*.luau src/server/Art/*.luau tests/*.luau
```

The place check walks the built XML and rejects unexpected scripts anywhere in
ReplicatedStorage and ServiceTypes outside its server path. It also checks the Rojo
source map and compares script bodies outside the server folder against server
Luau files. This detects whole-file copies with surrounding whitespace removed.
It cannot detect edited excerpts or prove server authority. The isolation test
builds four temporary projects to verify rejection of direct, nested, client and
renamed copies, including a copy replacing shared Types.

The cutscene overlay check covers the passive U01 client module: mount/show/hide,
bottom-right Skip layout, red Skip styling, one-shot `onSkip` debounce, title and
subtitle updates, reduced-motion letterbox timing, and cleanup after destroy.
Space and ButtonB must not skip; Return and Activated/`requestSkip` fire once.
An erroring `onSkip` must not crash hide/destroy cleanup. It does not open
Roblox Studio or play a cutscene. Keyboard, touch, and gamepad Skip still need
a Studio pass after G01 wires a scene.

The victory screen check covers the cinematic floor-cleared veil: reveal timing,
reduced-motion snap, reward / countdown / Skip layout inside the Result container
on desktop and mobile sizes, hide/reset, and destroy cleanup. It does not open
Roblox Studio. C13 still looks for `ASCENDSlice0.Result`.

The boot check runs both bootstrap sources with simulated instance
arrival, timeout and class failures. It checks timeout arguments and log behavior,
without simulating elapsed time or real replication. The client case also covers
waiting for `game.Loaded` before those ten-second module waits and mocks the
client bootstrap's local `script.Parent.Controllers` and `script.Parent.UI`
modules, including the `Slice0UI` and `CombatController` requires. Luau tests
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
The wiring check covers live StateChanged updates during a fight and the server's
limit on how far a dodge may go, including a pull-back that stops at a wall on the
dodge-start side and never past the cap. Walk
speed, character loading and the frame loop need Studio once
`Combat/Roblox/CombatRuntime` is registered. `groundDash` stays because EnemyRuntime
still uses it for Stalker lunges.

The combat input check covers the client half without Studio: when a press is sent,
queued or refused, what an attack aims at, the path of a dodge along walls, and which
server updates count as a hit or a parry. It also fails when a timing in
`src/client/Combat/Timing.luau` differs from the server's Tuning. The same file
covers the pose-joint names, the clone guard and the one-time missing-remote warning.
CombatController, CombatEffects, the keys, touch and gamepad need Studio:

1. Click quickly near Stalkers beside and behind you. The character turns to one, the
   combo continues, and no "Not ready" message appears.
2. Dodge with Left Shift in the open, into a wall, along a wall and in the air. It
   starts at once, covers about 12 studs and never shakes or passes through.
3. Repeat with shift lock on, on a gamepad and on touch. Chat must still accept Shift.
4. Hold Block until mana runs out. The shield must disappear by itself.

The enemy check drives EnemyService and HollowStalker the same way: waves, the C18
clear signal, tells, poses, swipe and lunge hits, seeded waits, stagger and lost bodies.
Its last tests join them to the real CombatService. `Enemies/Roblox` is only type
checked. Bodies, walking, pathfinding, collision groups, lunge distance, floor
markings and how the poses look need Studio.

The tower check drives TowerService with recorded calls: starting, clear, rewards
and their retries, defeat, the Sanctuary return and leaving at any point. Its last
tests join it to the real CombatService and EnemyService. `Tower/Roblox` is only
type checked. The greybox rooms, teleports and Sanctuary respawn need Studio.

The ART-02 theme check covers palette anchors, tell-gold contrast on `#48454C`,
layout contracts, mobile budget caps and owner look toggles. `check_art02.py`
builds Sanctuary and CinderLanding in a Luau mock and checks spawn pad, entrance,
pillars, five Stalker spawn offsets, hero landmarks, tiny Stalker aura glow,
ash/ember emitter counts, limb welds, `LookLimb` tags, non-colliding decor and
part/light caps.
Those counts are construction checks, not Studio measurements. Teleports, lighting
feel, tell readability and device budgets still need a disposable Studio playtest.

The progression check covers profiles, the C07 level table, XP and Gold grants and the
C11 floor reward: bad input, repeated transactions, partial failure, leaving and
rejoining. Its last tests join them to the real TowerService. Everything is held in
memory. Saving, server restarts and two servers at once are not covered or built.

`check_adapter.py` also runs ChoosePower and StartRun through the real
SessionRequestAdapter, StarterPower and TowerService with fake players and remotes:
one choice per session, refusals (C12), malformed payloads, request limits, leaving
and handler errors. The buttons themselves and two real clients need Studio.
It covers RequestSnapshot (C13) through SnapshotRequestAdapter as well: a lost state,
run, victory or return, payloads that are never read, and one answer per 2 seconds.
`check_wiring.py` repeats a lost victory and a lost return on the staged server.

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

## C23 combat adapter

`check_adapter.py` inserts the unmodified server module into a Luau harness using
CLI vectors, a controllable clock, mock event senders, and an injected handler.
It exercises G01 ActionRequest.parse, BlockRelease and an eight-release burst
through PlayerCombat.tryAction. No live CombatService or remotes are required. These are local simulations.

For integration call `CombatActionAdapter.bind(input, output, CombatService.HandleAction)`
once on the server. Supply the CombatAction and ActionRejected RemoteEvents, in
that order. Keep the returned disconnect function for teardown. The optional
fourth argument is a monotonic test clock. No remotes are created by this module.

- U01 fixture: send one record `{actionId = "Block", aim = Vector3.xAxis}`,
  then the same record with `released = true`. A second valid release also
  reaches G01, which owns the silent no-op. Late release still uses the rate budget.
- C04 Dodge flattens aim and uses horizontal server root facing for degenerate
  input. Missing or unusable facing rejects as Unavailable. Other actions reject
  near-zero aim. The service owns state, cooldowns, damage and skill availability.
- Each player's first eight attempts per rolling second consume slots, including
  malformed attempts. Up to four replies per rolling second go only to that player.
  Excess attempts with recognized IDs get RateLimited if reply capacity remains.
  Non-records and unknown IDs are dropped because ActionRejected requires a known
  ActionId. No invalid requestId, arbitrary result data or combat state is echoed.
  Handler exceptions warn on the server and return a bounded Unavailable.
- The transport budget counts every attempt before parsing. Pass the validated
  action once to CombatService. Do not reparse it or reserve another transport
  slot. PlayerCombat has its own gameplay window. The burst test verifies eight
  valid requests reach the rules once each before the ninth is throttled.
- In Studio after wiring, use two clients. Exercise Block on all input devices,
  send malformed flags, verify no cross-player rejection or budget effects, then
  leave and rejoin. Check service transitions and client feedback independently.

## C16 integration checks

The field test exercises the standalone predicate. The adapter also validates
action IDs, aim and request IDs. G01 must validate combat state.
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

## C21 and C23 integration

The boot check also runs `python3 tests/check_wiring.py`. It boots the real
Lifecycle, adapter, CombatRuntime and CombatService with simulated Roblox
services, remotes, profile readers and encounter dependencies.

Studio checks pending on this branch

1. Sync the branch to the existing test baseplate. In edit mode confirm
   ServerScriptService → ASCEND → CombatWiring is a ModuleScript.
2. Open Script Analysis and Output. Play twice, stopping between runs.
   Check both ASCEND ready messages once per run, normal spawn and no new
   diagnostics. Reset the character and verify one automatic respawn.
   This branch leaves live combat inactive.

After the dependency owners enable full wiring in a test place

1. Start Server & Clients with two players. Verify one spawn per player,
   including a player present before initialization. Check one initial owner
   snapshot after profile load and no cross-player state.
2. Enter an encounter with one player. Press and release Block, repeat release
   and switch focus while holding. Verify Block clears. Use Skill1 and check
   mana and a single absolute cooldown that expires on the owning HUD.
3. Attempt an action outside an encounter on the second client. Check only
   that client receives WrongPhase. Repeat the adapter limit checks above.
4. Defeat one player and verify one respawn. Disconnect during a respawn delay,
   verify no late spawn and rejoin with a fresh revision and no old timers.

### Encounter wiring

The boot suite also exercises EncounterWiring with a simulated EnemyRuntime
and a Tower callback that immediately unbinds the owner. The separate enemy_service suite tests the enemy
rules. In Studio confirm EncounterWiring is a server ModuleScript and the
current Bootstrap remains inactive. After full integration start two clients
in separate encounters. Confirm enemies target only the bound player, a final
Burn kill advances the correct run once, and a disconnect or defeat before
a clear never rewards a stale run. Check collision groups and respawn.

### Staged Tower composition

Run `python3 tests/check_wiring.py` to exercise TowerWiring with the real
TowerRuntime, TowerService and combat stack. Roblox services, geometry,
enemy bodies, remotes and the reward adapter are simulated. Check two
concurrent runs, owner-only tells, synchronous clear, delayed grant,
defeat, leave and the state snapshot on return.

In Studio check the TowerWiring ModuleScript under ServerScriptService.ASCEND
and confirm Play still uses the normal baseplate spawn. After live integration,
start two clients in separate arenas. Verify each sees only its own tell and
run, a clear grants once, and the other player's defeat grants nothing. Leave
during the return delay and verify no extra spawn. Verify real arena placement,
latency, Sanctuary state refresh and final Burn versus a same-frame lethal hit
against the owner's ruling.

### C22 character loading

Run `python3 tests/check_wiring.py` for the staged join simulations. In Studio
check ServerScriptService → ASCEND → PlayerSpawn, then Play twice. Automatic
spawning should still work with production Bootstrap.

After activation in a test place, use Server & Clients with two players.
Check one Sanctuary character each, late join, reset outside a run, a defeat
with exactly one return after two seconds, and leaving while a character loads
or a return is pending. Rejoin and verify fresh state. Check victory timeout
versus Skip separately. A stale load or death must never replace a new character.

After live integration, reset during Cleared and wait for the five-second
deadline. Repeat with a fall and press Skip. Check no early load, exactly
one Sanctuary spawn and a single reward in each run. Reset again in Sanctuary
and verify normal spawning. On ordinary defeat without retries, measure under
three seconds to regain control including the two-second delay.

### SkipReturn binding

The wiring harness runs SkipReturnAdapter against the actual Tower runtime
with a simulated remote and clock. It covers a second sender, stale run IDs,
wrong phase, early Skip, timeout first and Skip first at the deadline.
After activation, start two clients in Studio. Check the other client stays
in its own run. Replay a previous Skip and press Skip as the countdown ends.
Expect one Sanctuary return and one reward per victory. Repeat on touch
and controller and verify a normal defeat has no Skip.

### C22 outage checks in a disposable Studio place

Status **Not run**. Use an isolated integration build with manual loading
and test rewards. Do not enable live persistence or disrupt Roblox networking.
In the disposable copy, simulate a failed load by returning false and a test
error from the protected load call on the selected attempt. Count actual
CharacterAdded events separately from attempts. Remove the fault after testing.

1. Fail the first attempt on join, after defeat, at victory timeout and on
   Skip in separate runs. Confirm recovery produces one Sanctuary character,
   no replay of the timer and one grant per win. Defeat must grant nothing.
2. During backoff let a healthy replacement finish. Confirm no second load.
   Repeat with only the original arena character and confirm retry still runs.
3. Leave while waiting and rejoin. Confirm only the new session loads.
4. Sustain the fault through the 30-second backoff cap. Record what the
   player sees and whether controls recover after removing the fault.

The room camera check covers the height on Floor 1, and on Floors 2 to 5: from every place a fight starts at, at any angle and up to a zoom of 400, the
camera stays below the wall tops, above the floor and within the end walls. It only moves along the line of sight, and
the normal fight view does not change. Studio is still needed for walls, the gate, cutscenes and going home.

The mixed enemy check runs EnemyService with the real enemies of Floors 2 to 5. For the shardlings that the Hollow
Sentinel calls at its two kneels it covers their marks a second before, never more than two alive and four in a fight,
places clear of the player, the Sentinel and each other, one win when the Sentinel falls, no bodies or marks left after
a win or on leaving, and at least 0.4 s between blows of different enemies over 30 seeded fights. Bodies stand still in
it, so walking, collisions and the look need Studio.

The enemy motion check covers how all five enemies stand, walk and attack: every attack has its own clip, a wind-up is
a clear pose held until just before the blow, the blow falls when the server lands it for any length of warning, no two
attacks look alike, a hit never bends a warning, a guard is held, and nothing jumps between frames. Each enemy walks in
its own way and steps follow the distance covered. Reduced motion keeps the walk and the blow and drops the shaking.

The animation check covers the plain numbers behind player movement: reactions are short, nothing jumps between frames
and pose tables are reused. Player checks
cover the fight-ready guard, a held Block brace, a blocked-hit absorb against the held guard, a Parry window and
successful deflection, an open hit flinch, Reduced Motion, pose-table reuse and a clean reset. It also covers the
three-beat floor-cleared flourish, distinct 25-floor checkpoint poses, waiting for `Cleared` / `Conquest`, no replay
after a Sanctuary reset, reduced-motion scaling and reused player pose tables. It also covers stunned sway and
slumped shoulders, a held-Block guard-break recoil, idle breathing, combat-enter ready-up, Sanctuary power-attune
silhouettes, and suppression of the
floor-cleared flourish on a dead player.
Locked `Skill2`, `Skill3` and
`Ultimate` clips for Flame, Lightning and Frost are distinct, smooth, halved by Reduced Motion, and suppressed
when dead or stunned. Power-up, relic and elemental surge flourishes layer over idle motion, yield while a combat
pose is busy, and do not replay after a respawn or on top of the Sanctuary attune. Regression assertions keep `Basic`, `Skill1`, `Dodge`, `Block`
and `Parry` poses and PlayerMotion signatures unchanged. A defeat is shown once:
an impact frame, then a limp body thrown away from the attacker. It does not cover joints, welds or how the result
looks. Those need Studio. Studio should also confirm a Basic or Cinder Sweep hit still reads during
a `StalkerSwipe` wind-up, and that Block and Parry stay visually distinct, including with Reduced Motion.

It also covers the player's whole-body moves: four falls that follow the blow, the legs of a floor clear and the win that
ends a run. Knees and elbows bend one way only, a foot or knee is always on the floor, nothing snaps, the limp body keeps
at least 1.3 s before the way home, and walking or jumping lets go of a win. Reduced motion has no stagger and no kneel.
How a fall lands, the hand-over to the limp body and the look need Studio.

The audio check covers the client cue table, event-to-cue routing, volume and mute math, rapid-trigger
suppression, voice caps, playbackSpeed/pitchJitter bounds and teardown. It also fails if combat cues
reuse the rejected engine clips such as `impact_water.mp3`. It does not play Sound instances or prove
mix, latency or device output. Those need Studio. It also checks the layered
sounds (`Layers.luau`): store ids only, no layer longer than its sound, sane levels, the player's own sounds
at once and the burst of a skill on its hit. How a mix sounds needs ears.

### C13 missed snapshot test

Run `python3 tests/check_wiring.py` for the simulated owner-only round trip using
the real server and HUD state helpers. For a disposable Studio test, run
`python3 tests/c13/build.py` from the repository root. The builder copies the
project to a temporary folder and writes `ASCEND-C13-QA.rbxlx` locally.
Keep this file disconnected from Rojo and do not publish it.

Run `luau tests/c13/waves.luau` to check both waves and cancellation locally.
Run the Studio file in Play. Defer Server & Clients until multiplayer resumes.
Leave controls alone. Filter Output for `[C13 QA]` and require all four lines
per player. Stop or End Session after each test.

1. `PASS join recovery` after Dropped Join. Only the HUD requests replay.
2. `PASS return recovery` after Flame, Solo, guard/release, four server-driven
   kills, paid victory and Dropped Return. The number after the ID measures
   seconds past the return deadline until a different character and Sanctuary
   with level 2, 8/55 XP and 40 Gold are observed.
3. `PASS defeat and unchanged balance` after forced damage, defeat overlay,
   attempted Skip and respawn.
4. `PASS repeat win and Skip replay` after an old Skip, a current Skip and
   a repeated request. Check 80 Gold and no extra spawn past the deadline.

Missing lines fail acceptance. Compare Join flags with server Replay timestamps.
An overdue payment observation measures client visibility, not storage latency.
The fixture uses in-memory profiles. Test actual input, disconnect during a wave,
mobile layout, audio, animation and persistence independently.

#### Solo join retry after a silent request

Run `python3 tests/c13/build.py --miss-first-request`. Open
`ASCEND-Solo-Retry.rbxlx` disconnected from Rojo. Never publish it.
Use Play with Output filtered to `[C13 QA]`. After Dropped Join, expect Join
sent 1, Request accepted, Silent join request, then Join sent 2 about three
seconds later. Expect a second acceptance, State received and all four PASS
lines. Stop Play. The extra timestamp on PASS join recovery marks HUD readiness.
Compare the server-time readings for client send, server acceptance, observer
receipt and HUD readiness. Allow for clock synchronization and scheduling.
The server cooldown is two seconds. The HUD deliberately waits three seconds.
The fixture suppresses a reply after consuming a server cooldown slot. The
CLI test separately delays a real first reply until after recovery.

#### Studio evidence (2026-12-28 UTC)

| Base | Session | Observations |
|---|---|---|
| 05516b2 | Solo | All four PASS, +1.392 s. Countdown and Skip below Result frame. |
| 05516b2 | Two clients | -1 all four PASS, +17.477 s. -2 join timeout. |
| 6e9a045 | Solo | All four PASS, +0.440 s. |
| 6e9a045 | Two clients | -1 join PASS then payment observed late. -2 join timeout, LEVEL --, replay flag absent, character root present. |

On 6e9a045 the server dropped -2 join at 00:41:00.953 and logged replay at
00:43:54.045. Studio controls also stalled. Retest on an unloaded host with
frame timing and per-client send/receive times before attributing the delay
to HUD, transport or server. Keep multiplayer open.

### Sanctuary and Cinder Landing roofs

Run `luau tests/vault.luau` for floor-local cross sections. From the
repository root, build a disposable solo place with
`rojo build tests/roof/default.project.json -o ASCEND-Roof-QA.rbxlx`.
Open that file in Studio without Rojo sync. Never publish the fixture.

1. Press Play. Filter Output for `[Roof QA]`. Require a PASS for each room
   with eight gables. Require PASS legacy bars for both rooms, including after arena replacement. Two vertical rays per wedge check its actual slope.
   The probe checks the tag, collision flags and 47 or 59 pieces respectively.
2. Orbit at the gate, then press **View Cinder Landing** and repeat at the
   pillars and walls. Inspect the ridge and both gables for sky leaks, check
   lighting and zoom recovery, and capture both rooms. The fixture uses
   WorldBuilder lighting without the gameplay controller.
3. Reset the character. Require another arena gable PASS and
   `PASS arena replacement`. The fixture rebuilds the arena on character
   removal. The old vault must leave Workspace and Sanctuary must persist.
4. Stop Play. Check dash and combat readability separately in the integrated
   solo place. This isolated place has no combat, profiles or rewards.

### Solo five-floor proposal

Run `python3 tests/check_solo.py` from the root. This exercises a candidate
catalog and synthetic traces outside Rojo. See M1_FLOOR_ARCHITECTURE and
MILESTONE_1_FLOOR_VARIATIONS for the proposed second waves on 2 and 4.
A trace pairs Combat or Boss with its resolved outcome. The Sanctuary
marker records a local return after defeat or conquest. It is never sent
as a RunChanged phase. Settlement is an input from the owner, never a grant.

The test exercises CutsceneOverlay without a GUI and inspects Result wiring
in source. When VictoryScreen exists it also runs the cinematic checks.
A base-only result does not verify the cinematic. Real phase timing, wave
spawns, display order, input, and return still need an integrated Studio run.

## Floors 2 to 5 in one run

`src/server/Tower/Tuning.luau` has `lastFloor`. At 1 the game is Slice 0: a win on Floor 1 returns to the Sanctuary.
At 5 a win leads to the next floor. The first time, a gate opens after `nextFloorDelay` and waits until the player walks
through it. Once they have been through a floor's gate, the timer alone takes them up, until they leave the server. Only
Floor 5 has the countdown and Skip.

In Studio, on a copy with `lastFloor = 5`, check that:

- every room appears on arrival, and the plain blocks underneath are hidden but solid;
- the win screen clears itself and the gate can be seen and reached on Floors 1 to 4;
- stepping into a gate draws the player in, covers the screen with light and shows them forming in the next room, and the
  camera, HUD and body are normal again after it;
- the gate has torches, dust, mist and sparks that fly into the light, more of them while the player goes through, and
  only the torches with reduced motion;
- a second climb uses the timer and shows no gate;
- a character that dies at a gate goes to the Sanctuary, keeps the paid reward and can start again;
- a death on a later floor is a defeat;
- a Stalker takes the ramp to a player on the Floor 4 gallery;
- the Sanctuary has its own light again after the run.

### Request handler replay

Run `python3 tests/check_random_requests.py 1 42` to replay seed 42. The default runs 40 seeds.
The runner inserts eight server modules into a temporary Luau harness. It uses local signals,
a simulated clock, real parsers and free revive logic. Game state is a test ledger at the service
boundary. Bursts test per-player caps and cleanup, not exact cooldown durations, live transport,
persistence or real purchases.
