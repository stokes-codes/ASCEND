# Canon major bosses

> **CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET.** See the [pack overview](README.md) for shared rules and budgets.

The names and floors are canon. Appearances, dimensions, phase splits, and timings in this document are **proposals**. Attacks come from the unapproved [future attack library](../FUTURE_ATTACK_LIBRARY.md); Joshua must select attacks before G01 assigns numbers and tell IDs. These bosses do not appear on Floors 1–5. Floor 5 remains the temporary **HollowSentinel** encounter.

![Canon bosses — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/canon-bosses.png)

All proposed boss wind-ups are at least 0.90 s and do not shorten between phases, pending a decision on the open timing question in the future attack library. Proposed phase transitions last 1.50 s, deal no damage, and let players reposition. Bosses are never frozen solid by Frost and never become immune to Flame, Lightning, or Frost.

The future attack library leaves some player responses open. For Blink Strike, Echo Sequence, Rune Grid, Shadow Gates, and Crumbling Platforms, the responses below are proposed safety requirements for G01 to approve. Any arena geometry change must preserve a reachable escape route.

## Cinderlock — Floor 25 · Forgotten Depths

**Silhouette.** Hunched iron gatekeeper with a padlock-shaped torso, a heavy shackle arching behind the shoulders, and a giant blunt key used as a blade. Ember seams sit inside the armor rather than covering the silhouette.

**Scale.** Proposed 12 studs tall, 2.18× R15; 8 studs wide. Arena proposal: at least 100×100 studs with 28-stud overhead clearance.

| Use | Hex | Roblox material |
|---|---|---|
| Body | `#211B1D` | Basalt |
| Armor | `#4A302B` | CorrodedMetal |
| Lock plates | `#8B5A3C` | Metal |
| Ember seams | `#E8763A` | Neon, thin seams only |
| Key and trim | `#C4963E` | Metal |

**Proposed phases.** Phase 1 teaches Crescent Swipe and Ember Lunge separately. Phase 2 adds Groundbreaker and Ring of Embers; the chest lock opens by a small amount. Transition: Cinderlock drives the key into the floor and the shackle lifts, with no damage. Keep every recovery obvious.

### Attack anticipation

![Cinderlock attack anticipation — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/cinder-attack-poses.png)

| Attack | Timing | Windup | Hold/Tell | Strike or action | Recovery | Player answer |
|---|---|---|---|---|---|---|
| P1 · Crescent Swipe | Proposed 0.90 s | Draw key-blade to one side | Hold; broad frontal fan | Sweep key-blade across | Key-blade drags low | Dodge behind the boss |
| P1 · Ember Lunge | Proposed 1.00 s | Lower shoulder; level key-blade | Hold; straight lane locks | Charge along marked lane | Overshoot; lock-chest opens | Sidestep |
| P2 · Groundbreaker | Proposed 1.10 s | Raise key-blade overhead | Hold; circular slam boundary | Strike floor; circle clears | Kneel briefly over weapon | Leave the marked area |
| P2 · Ring of Embers | Proposed 1.20 s | Open chest plates and arms | Hold; show ring and its gap | Expand ring; preserve gap | Close plates; lower arms | Use the gap |

### Animation brief

| State | Direction |
|---|---|
| Locomotion | Heavy march with alternating foot plants; key held close to the right side. |
| Idle | Slow breathing through shoulder plates; key tip rests on the floor. |
| Turn | Two-step pivot with the key lifted slightly; stop turning when the lane or fan locks. |
| Attack | Use broad, weighty swings. Snap into each strike only after the full hold, and align the key with the marked shape. |
| Recovery and defeat | Key drops low and the lock-chest opens to show a punish window. Defeat: armor settles and the embers fade into ash. |

**Mobile readability.** Use dark-outlined pale-gold hostile shapes, distinct from the player's warmer Flame effects. Ring of Embers always shows a wide, unfilled gap. Limit ember particles to the chest; the ring remains readable with particles disabled.

**Budget.** ≤ 10,000 triangles; ≤ 5,000 distant LOD; ≤ 14 parts; one 1024 color atlas; ≤ 14 draw calls; 0 added dynamic lights.

## Glasscrown — Floor 50 · Crimson Abyss

**Silhouette.** Slender royal figure with a faceted crown, a long split robe, and six mirror shards arranged like a broken halo. A solid chest prism identifies the real boss.

**Scale.** Proposed 13 studs tall including crown, 2.36× R15; 9 studs across the shard halo. Arena proposal: at least 110×110 studs with 30-stud overhead clearance.

| Use | Hex | Roblox material |
|---|---|---|
| Body | `#241B29` | Slate |
| Crimson robe | `#6E3048` | Fabric |
| Robe edge | `#A65A72` | SmoothPlastic |
| Mirror facets | `#C9B8D8` | Glass, mostly opaque |
| Crown | `#7B5BC4` | SmoothPlastic |

**Proposed phases.** Phase 1 introduces Mirror Shade and Blink Strike. Phase 2 adds Prism Beam while retaining single decoy patterns. Phase 3 adds Echo Sequence, repeating only attacks already shown. Transition: shards fold inward and reopen; no damage during the transition.

### Attack anticipation

![Glasscrown attack anticipation — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/glass-attack-poses.png)

| Attack | Timing | Windup | Hold/Tell | Strike or action | Recovery | Player answer |
|---|---|---|---|---|---|---|
| P1 · Mirror Shade | Proposed 1.00 s | Cross hands before chest prism | Hold; real chest prism stays solid | Separate two hollow decoys | Decoys fade; real prism remains | Find the real enemy by its clear tell |
| P1 · Blink Strike | Proposed 1.00 s | Fold arms into torso | Mark destination and exit route | Appear and strike marked area | Real prism exposed | Leave destination; use exit route |
| P2 · Prism Beam | Proposed 1.20 s | Extend blade; align crown | Hold; show beam and rotation | Rotate beam slowly | Lower blade; crown dims | Follow the safe arc |
| P3 · Echo Sequence | Proposed 1.20 s | Raise both hands; replay symbol | Pause; repeat earlier tell shape | Repeat the previously shown attack | Lower arms; clear all echoes | Use the original counter; keep exit |

### Animation brief

| State | Direction |
|---|---|
| Locomotion | Measured, smooth steps; shards trail by a fraction of a second without hiding the torso. |
| Idle | Upright stance, blade down, shards moving slowly within a fixed envelope. |
| Turn | Glide through a quarter-turn while the shards rotate as one group. |
| Attack | Align blade and crown before Prism Beam. Before Blink Strike, mark the destination and a clear exit route; after arrival, strike only that marked area. |
| Recovery and defeat | Lower the blade and dim the crown. Clear decoys at the end of their sequence. Defeat: mirrors fade into harmless light fragments. |

**Mobile readability.** The real Glasscrown has a solid chest prism and a complete crown. Decoys have hollow chest outlines and broken crowns, readable in grayscale. Use at most two decoys. Avoid reflective floors that duplicate tells. Do not make shards resemble player Frost plates.

**Budget.** ≤ 11,000 triangles; ≤ 5,500 distant LOD; ≤ 16 parts; one 1024 color atlas; ≤ 16 draw calls. Each decoy ≤ 2,000 triangles and ≤ 6 parts; 0 added dynamic lights.

## Riftmason — Floor 75 · Shattered Realm

**Silhouette.** Massive masonry figure built from stacked stone blocks, with two separated floating shoulder stones and a broad square hammer. A violet fissure runs vertically through the torso.

**Scale.** Proposed 15 studs tall, 2.73× R15; 11 studs wide. Arena proposal: at least 120×120 studs with 34-stud overhead clearance.

| Use | Hex | Roblox material |
|---|---|---|
| Core | `#25232D` | Basalt |
| Stone body | `#514B60` | Rock |
| Stone edges | `#8B8196` | Slate |
| Deep fissure | `#3A2A5C` | Slate |
| Fissure accent | `#B39BD9` | Neon, thin fissure only |

**Proposed phases.** Phase 1 teaches Rune Grid and Shadow Gates. Phase 2 adds Gravity Well. Phase 3 adds Crumbling Platforms, combined only with one previously learned attack at a time. Transition: shoulder stones separate slightly and the boss braces on its hammer; no damage.

### Attack anticipation

![Riftmason attack anticipation — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/rift-attack-poses.png)

| Attack | Timing | Windup | Hold/Tell | Strike or action | Recovery | Player answer |
|---|---|---|---|---|---|---|
| P1 · Rune Grid | Proposed 1.20 s | Lift mason's hammer | Hold; mark alternating tiles | Strike; marked tiles activate | Hammer rests; tiles clear | Move to unmarked tiles |
| P1 · Shadow Gates | Proposed 1.20 s | Spread arms toward side walls | Hold; outline gate arches | Gates emit slow projectiles | Bring arms inward | Strafe between projectiles |
| P2 · Gravity Well | Proposed 1.20 s | Draw hands toward chest | Hold; inward chevrons and exit | Pull briefly toward center | Release hands; pull ends | Take the escape route |
| P3 · Crumbling Platforms | Proposed 1.40 s | Tap hammer once on floor | Point; mark affected sections | Marked sections dip visually | Sections restore; hammer rests | Move to stable sections |

### Animation brief

| State | Direction |
|---|---|
| Locomotion | Slow alternating block steps; floating shoulders lag slightly behind the torso. |
| Idle | Hammer head on the floor, both hands near the grip; shoulder stones drift no more than 0.2 studs. |
| Turn | Lift and replant each foot in a heavy pivot; keep the hammer clear of the camera. |
| Attack | Raise or point the hammer to establish the affected area, hold, then strike. Floor changes follow the server's marked areas. |
| Recovery and defeat | Hammer rests and the shoulder stones sink, exposing the torso fissure. Defeat: stones settle into a low pile and fade. |

**Mobile readability.** Marked grid tiles use outlined fills; safe tiles remain plain. Keep at least one continuous escape route. Crumbling sections use a broken-edge border and return afterward. Gravity Well uses inward chevrons and an open exit arrow. Avoid stacking transparent effects over the floor.

**Budget.** ≤ 12,000 triangles; ≤ 6,000 distant LOD; ≤ 16 parts; one 1024 color atlas; ≤ 16 draw calls; 0 added dynamic lights.

## The Uncrowned — Floor 100 · Fallen Kingdom

**Silhouette.** Very tall, solemn figure in a long bell-shaped mantle, carrying a slender scepter. A broken crown floats above the head with a clear gap at its center. The face is a smooth, featureless mask.

**Scale.** Proposed 18 studs tall including crown, 3.27× R15; 12 studs across the mantle. Arena proposal: at least 130×130 studs with 40-stud overhead clearance.

| Use | Hex | Roblox material |
|---|---|---|
| Body | `#1D1924` | Slate |
| Mantle | `#3A2A5C` | Fabric |
| Mask and panels | `#6D5B78` | Marble |
| Broken crown | `#C4963E` | Metal |
| Scepter accent | `#D8D0C2` | SmoothPlastic |

**Proposed phases.** Phase 1 is melee, represented here by Crescent Swipe. Phase 2 adds arena control, represented by Rune Grid. Phase 3 uses Eclipse Pulse and Tower Judgment with clear safe windows. Transition: the crown separates a little farther and the mantle opens; no damage during the transition.

### Attack anticipation

![The Uncrowned attack anticipation — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/uncrowned-attack-poses.png)

| Attack | Timing | Windup | Hold/Tell | Strike or action | Recovery | Player answer |
|---|---|---|---|---|---|---|
| P1 · Crescent Swipe | Proposed 0.90 s | Draw scepter across body | Hold; broad melee fan | Sweep scepter forward | Scepter lowers; chest exposed | Dodge behind the boss |
| P2 · Rune Grid | Proposed 1.20 s | Point scepter at floor | Hold; alternating tile warnings | Lower scepter; tiles activate | Clear tiles; reset stance | Move to unmarked tiles |
| P3 · Eclipse Pulse | Proposed 1.40 s | Open mantle; raise scepter | Hold; show hatched safe zone | Pulse arena; safe zone remains | Lower mantle; clear pulse | Stand in the visible safe zone |
| P3 · Tower Judgment | Proposed 1.40 s per stage | Raise scepter vertically | Point to next safe-zone stage | Resolve current stage | Final recovery; kneel | Follow zones; punish final recovery |

### Animation brief

| State | Direction |
|---|---|
| Locomotion | Slow, deliberate steps beneath the mantle; the hem moves as a few rigid panels rather than simulated cloth. |
| Idle | Upright and still, scepter vertical, crown floating with a slow ≤ 0.15-stud motion. |
| Turn | Small steps under the mantle; crown and shoulders turn together before the scepter settles. |
| Attack | Phase 1 uses a lateral scepter sweep. Later phases point the scepter toward the floor or raise it to announce arena patterns. Each Tower Judgment stage gets its own full tell. |
| Recovery and defeat | Lower the scepter and mantle after each attack; kneel during the final Tower Judgment recovery. Defeat: the crown settles and the figure fades into light. |

**Mobile readability.** Keep the boss's feet, the player, and the safe zone visible together; fade the mantle locally if it blocks the camera. Safe zones use white borders and internal hatching. Never cover the entire arena without a safe option. Keep the crown gap visible as the identifying silhouette.

**Budget.** ≤ 12,000 triangles; ≤ 6,000 distant LOD; ≤ 16 parts; one 1024 color atlas; ≤ 16 draw calls; 0 added dynamic lights.

## Coordination

ART-02 should block out each boss beside an R15 avatar before detailing it. Animator should check that raised weapons remain below the proposed ceiling clearance and that recovery poses read from the default camera. STORY-01 retains ownership of introductions; any intro remains short and skippable. Do not place Floor 100 story revelations in early-floor art.
