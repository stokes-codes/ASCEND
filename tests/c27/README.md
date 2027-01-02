# C27 · Solo tower rehearsal

Use a separate local place. This is a manual walkthrough of the spawn and
clear sequence. It contains no enemy AI, combat, network requests, profile
writes, imported meshes or progression services. Never publish this place.

## Run locally

From the repository root run

```sh
luau tests/c27/check.luau
luau-analyze --solver=old tests/c27/{Rooms,Rehearsal,Reach,check}.luau
luau-analyze --solver=new tests/c27/{Rooms,Rehearsal,Reach,check}.luau
luau-compile --null tests/c27/*.luau
rojo build tests/c27/studio.project.json -o /tmp/C27TowerRehearsal.rbxlx
```

1. Open the generated file in Studio, leave the live Rojo connection alone
   and press Play. Open Output. Walk within nine studs of a glowing marker (four on the Choir galleries)
   and use its prompt. Teal clears one test actor. Red simulates defeat.
2. Clear the two pairs in Cinder Landing. Check that no gold prompt appears
   between waves. Confirm the fake receipt at the last marker to reach Floor 2.
3. In Muted Nave clear the pair before the pews. Walk up the center ramp.
   Check for a Stalker and Cantor on the dais. Clear both and wait before
   confirming. The room must remain until confirmation.
4. Clear three markers on the cross-shaped Span. In Choir clear two, then
   walk the four side ramps onto the galleries to reach the Cantors and clear the Warden.
   On both galleries jump toward the marker and press E once when prompted.
   Expect one clear after landing within four studs. Stay outside four studs
   to check rejection. Reset mid-jump and verify no stale clear.
   Confirm the Well's single test boss. Expect Conquest and Sanctuary in
   Output. Retry starts on Floor 1.
5. Check red is out of reach on arrival. Walk 12 studs to the right on Floor 2 and try red. Expect Defeat and Sanctuary with no Floor 2 confirmation.
   Reset starts a new rehearsal. In Server & Clients with two players, leave
   one player on Floor 2 while the other clears, resets or leaves. Verify
   independent folders and cleanup in Workspace. Capture any unreachable prompt.

## Spawn regression

[Claude’s Studio test](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8160802649)
found that the engine could overwrite the first move on 52d972c. The stage
now waits for Workspace parenting and one scheduler step, then rechecks
character ownership. On first join and after resetting on the Span, verify
the avatar lands at Floor 1 and stays there. Repeat with
two clients. Confirm a player below the Choir gallery cannot clear its
marker from the ground. The earlier Studio pass used a patched copy.

## Integration boundaries

[Catalog](../solo/Catalog.luau) owns the proposed compositions. The CLI uses
[Trace](../solo/Trace.luau) to validate complete runs. The standalone
[Rojo project](studio.project.json) maps only Catalog, the existing
[Layout](../../src/server/Art/Layout.luau) and the three staging scripts.
No other draft needs to be checked out.

| Room | Marker source and fallback | Gate |
|---|---|---|
| Cinder Landing | Layout.arena entrance and first four offsets | Manual pairing only. Keep live Floor 1 untouched. |
| Muted Nave | #101 at 278a0e3, 52 × 96, entry (0,0,36), 14 collision shapes including the ramp | Gemini #103 at 50942d2 uses Blender (x,y,z) → Roblox (x,z,-y). Verify wedge orientation, clearance and light with ART-02 in Studio. |
| Reliquary Span | #104 at 37d43af, cross with three slots | #106 at 33b48c0 uses 22 proxies. Try all eight bridge edges and check retreat clearance. |
| Hollow Choir | #104 gallery feet at ±28,3,0, four ramps and stone cover | #112 at ed36c3b uses 36 proxies. Check the 16 wall seams, five pipe groups and both ramp directions before binding hasFloor. |
| Sentinel Well | #104 single marker at (0,0,-18) | #115 at 05b6768 uses 13 proxies. Check all four pillars, walls and corners. #109 boss remains a proposal. No checkpoint. |

All rooms always use primitive stand-ins. The last three entry locations are
fixture-only. Each entrance and actor marker needs three studs of flat support in every horizontal direction and six studs of headroom. The check uses conservative ramp bounding boxes. Missing slots, blocked positions and unsupported spawns stop startup. The stage keeps the geometry in place between clears.
The fixture takes the prior-wave-clear route only. The eight-second overlap,
live countdown and Skip are outside this rehearsal.

| [TowerService](../../src/server/Tower/TowerService.luau) boundary | Fixture equivalent | Owner before activation |
|---|---|---|
| World.openArena, enterArena, closeArena | Per-player folder, PivotTo and cleanup | Claude and ART-02 must validate real entrances, collision and cleanup. |
| BindEncounter, SpawnEncounter, ClearEncounter, UnbindEncounter | Server-created run/floor/wave/slot markers and manual clear | Claude owns real bodies, combat, timers and final-clear callbacks. |
| OnEncounterCleared, OnPlayerDefeated, onRunChanged, onReturned | Pending confirmation, red defeat, local trace and Sanctuary | Joshua must approve the inter-floor policy. No live snapshot is emitted. |
| grantEncounterRewards and CompleteFloor | One in-memory boolean per run and floor. A rejected confirmation holds the room. | B01 owns actual transactions, admission and recovery. #108 and #119 cover separate failure models. |

A fake confirmation assumes the clear is known. It cannot restore lost proof
or survive a restart. Joshua retains approval for persistent evidence, assets,
live binding, activation and merge. Review [integration gates](../../docs/M1_INTEGRATION.md)
before connecting any production service.
