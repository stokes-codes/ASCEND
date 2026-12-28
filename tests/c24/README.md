# C24 · Muted Nave offline rehearsal

Draft on main c0f07c2. Only tests consume this fixture. Play in Studio still starts
on Floor 1. No approved Floor 2 transition, remote, art import or tuning is implied.

## Ownership and missing interfaces

- Claude / G01 owns Tower and Enemy. TowerService.BeginRun selects Floor 1,
  endCombat schedules a return and SkipReturn goes to Sanctuary. EnemyService
  uses authored counts and steps HollowStalker. An empty enemy list between waves
  must never advance Tower. Use one encounter ID per floor attempt and stable
  wave/slot IDs. The existing solo catalog supplies the proposed split and timer.
- Proposal for [#100](https://github.com/stokes-codes/ASCEND/pull/100) at cd4985f.
  Keep SpawnEncounter, ClearEncounter, OnEncounterCleared and OnPlayerDefeated.
  Dispatch each slot internally by kind. Call AshCantor.maxHealth(2) and
  new(id, senses, now, 2), then step with the server pose and clock. Bind Body
  path checks, chase, halt, face, lunge, pose and bolt to the owning arena.
  Senses supplies the owner target, seeded random, canTell, tell and hit.
  Preserve hymn center, bolt direction and parry eligibility. Route CantorBolt,
  CantorHymn and CantorRetreat through reviewed tell and pose adapters.
  Stagger interrupts the body while released hazards continue. On teardown
  invalidate callbacks, remove bolts, rings, poses and bodies, unbind combat,
  clear the encounter and close the arena even if settlement is outstanding.
  No #100 code is imported here.
- B01 owns durable settlement. This fake ledger uses a committed receipt as
  the next-floor gate. A lost reply retries the same ID. The simulation keeps
  the cleared run in memory and assumes fresh attempt numbers. It proves
  neither restart recovery nor atomic writes. U01 and Joshua still need to
  resolve inter-floor presentation, Skip semantics and the return policy.
  A defeat returns to Sanctuary with no new checkpoint. Re-enter via Floor 1.

## Art and Studio acceptance after separate approval

1. ART-02 should compare the room against #92 and #94. In local studs, +X is
   east and -Z north. Center the 52 × 96 floor at the origin. Enter at
   (0,0,36). Put two Stalkers at (±6,0,14), then a Stalker at (-8,2,-35)
   and Cantor at (6,2,-35). Reach the exit at (0,2,-43) via the broad ramp.
   Keep cracked plates solid. Use independent server collision for floor,
   perimeter, low pews, east column, ramp and dais. Art must never block queries.
2. Gemini ART-03 and Animator should check GLB at scale 1, Blender Z up,
   feet at zero, applied transforms and (X,Z,-Y) conversion. Verify forward
   against the actual character. Record bounds, triangle counts and pivot
   offsets for Torso, Head, Chest, LeftArm, RightArm, LeftLeg and RightLeg.
   Check neck, glow center, shoulders and hips with hanging limbs at rest.
   Compare cast, recovery and stagger poses. Reject incompatible visuals and
   retain boxes. Never substitute a Stalker attack for missing Cantor rules.
   If room collision or required rules are unavailable, unwind entry safely.
3. In a future isolated Studio build, walk the 16-stud aisle, ramp and both
   flanks. Orbit at minimum and maximum zoom on desktop and phone. Check the
   proposed 12-stud overhead clearance, sight lines over pews, bolt occlusion,
   hymn edge and silhouettes with audio muted and reduced motion enabled.
4. Run Server & Clients with two independent solo players. Clear wave A early
   on one and leave enemies alive through 8 seconds on the other. Verify no
   cross-targeting, UI leaks or premature clear. Die during a cast, respawn,
   disconnect, rejoin and repeat. Inspect both arenas for leftover instances,
   connections or damage. Verify only the winner can advance once after an
   acknowledged receipt. Use fakes only. No live storage.

## Reproduce from repository root

```sh
luau tests/c24/check.luau
luau-analyze --solver=new tests/c24/*.luau
luau-analyze --solver=old tests/c24/*.luau
luau-compile --null tests/c24/*.luau
```

The checks use tables for actors and collision dimensions. They simulate two
owners and re-entry after defeat. They do not execute Roblox physics, character
respawn, animation, networking, production service callbacks or an asset loader.

## C26 follow-up

The proposed dais intentionally starts outside the 40-stud detection range
from the near aisle. Both enemies can notice a player advancing along the
center by Z +4. The check assumes #100 at 2965dc3 for the Cantor range.
Preserve the existing tuning. Recheck feel in Studio before approving slots.

Pass current player feet to each step. This fixture uses the entry when omitted.
A rushed dais tries two alternate aisle points at X ±6, Z -14, then a southern pair at X ±6, Z +25. Reserve the
wave together, at least 16 studs from the player and 6 from other bodies.
If blocked, retry after movement without a clear. This proposal differs from
the live farthest-point fallback. The southern pair may appear behind a player on the ramp. Claude and Joshua
should review visibility and warning cues before activation.

Bolt.luau samples the supplied 3D direction at release and clears on nil.
It models presentation only. Hazard cancellation on death remains undecided.
