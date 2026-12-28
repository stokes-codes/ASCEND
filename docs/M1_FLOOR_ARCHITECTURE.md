# Five-floor integration proposal

Review draft for Joshua, Claude, design and STORY-01. [Integration gates](M1_INTEGRATION.md)
still apply. Claude owns Tower and Enemy behavior. This proposes no activation,
new remotes, balance approval or competing service.

## Authored catalog

Use the [M1 design](MILESTONE_1_FIVE_FLOOR.md) as a candidate fixture.
Key immutable server definitions by realm and floor. Store layout, entrance,
ordered wave slots, enemy keys, optional boss policy and exit policy. Validate
unique keys, supported references, legal spawn bounds, nonempty waves and
reachable exits before admitting a run. Pin the catalog version for the run.
Keep mutable health, phase and timers on the encounter.

| Floor | Composition | Acceptance |
|---|---|---|
| 1 Cinder Landing | Four HollowStalkers across two waves | No clear during the gap |
| 2 Muted Nave | Three Stalkers and one AshCantor | An approach to the caster stays open |
| 3 Reliquary Span | Two Cantors and one VaultWarden | A readable guard window survives overlapping hymns |
| 4 Hollow Choir | Two Stalkers, two Cantors and one Warden | Cap simultaneous tells and retain an escape route |
| 5 Sentinel Well | HollowSentinel alone | Conquest or defeat, no checkpoint |

Vary spawn lanes, attack overlap, composition and recovery windows independently.
Reject combinations that cover all legal exits during a required dodge.
Use shape and motion plus optional sound for warnings. Keep damage timing on
the server even if a client misses an effect. Record seeded inputs for replay.
Keep the test boss at authored values without further floor scaling.
Beyond M1 add catalog pages with the same validation. Load only active rooms.
Reserve 25, 50, 75 and 100 for Cinderlock, Glasscrown, Riftmason and The Uncrowned.
Resolve the older M1 realm name against current GAME_DESIGN before expansion.

## State and failure boundaries

1. Admit only a server-validated starter and mode. Bind owner, server run ID,
   floor and unique encounter ID before spawning. Reuse that encounter ID for
   its waves and retries. Give each enemy a separate stable slot identity.
2. Schedule through the existing server step. A wave is complete only when
   spawning finished and all its members died. Require the last wave before
   clear. Preserve the existing victory priority on simultaneous lethal hits.
3. Claude's boss policy enters once, steps, then exits on transition or removal.
   At the proposed 66% and 33% crossings consume each crossed threshold once in
   order, cancel previous tells and start only the final live phase. Lethal
   damage ends the encounter without scheduling new attacks.
4. Latch the outcome once. Track each grant leg under the same authoritative
   entitlement on retries. Release arena resources independently from settlement.
   A reservation alone cannot prove a clear after a crash. Spencer's Astra owns
   durable evidence, partial recovery and destination refresh under #45.
5. Preserve Slice 0's five-second paid victory return and Skip. The proposed
   four-second inter-floor banner requires separate approval. Do not treat it
   as Sanctuary return or expose Skip for room transitions without a decision.
6. On transition, leave or defeat invalidate the encounter generation first.
   Disconnect observers, cancel timers, release targets and room ownership,
   remove effects and reject callbacks for prior generations. Rejoining with
   the same user ID must never revive the previous character's scheduled work.

## Review before implementation

- Joshua, U01 and B01 should confirm whether the proposed Returned phase uses
  the same run ID, higher revision, no returnsAt and owner-only replay until
  the next run. A return records location, never proof of payment. Keep the
  existing state-only replay until approval. Decide the representation of
  late settlement and inter-floor transitions separately.
- Claude and design should sign off on layouts, composition and phase policy
  before implementing Floor 2. Exercise seeded replay, a multi-threshold hit,
  lethal phase crossing, duplicated clear, disconnect during a tell, stale
  timers after room reuse and two owners advancing independently. Require
  zero surviving bindings after cleanup and one grant per eligible leg.
- ART-02 can run `python3 tests/check_art_manifest.py` with Python 3.9+.
  This compares export files, GLB node names and indexed triangle metadata
  with the manifest and checks visual-only flags. It cannot verify imported
  pivots, textures or live collisions. The kit lacks a source README and PBR maps.
- In a disposable Studio import, remove each skin and verify fallback geometry.
  Check Stalker arm mapping after the facing rotation, chest attachment and
  swing alignment. Preserve server hitboxes and query rules. Check the pad,
  gate and Keeper paths, the entrance and both pillar footprints. Reject
  duplicate braziers. Reconcile overlapping animation/controller edits in
  #64 and #71 before combining. Keep UI, audio and effects consumers only.
  Replay the same result twice and require one cue. Test missing audio and
  reduced motion without blocking combat or changing countdown timing.
- QA should capture client frame times, server step duration, per-owner sends
  and bytes, and remaining connections across ten runs on desktop and mobile.
  Compare one and two clients with skins on/off. Message counts from simulated
  play cannot establish device performance. Two-client acceptance remains open.
