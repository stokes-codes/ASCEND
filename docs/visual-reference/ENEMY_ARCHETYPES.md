# Enemy archetypes

> **CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET.** See the [pack overview](README.md) for shared rules and budgets.

The three existing archetypes follow [Milestone 1](../MILESTONE_1_FIVE_FLOOR.md), the [Slice 0 visual brief](../SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md), and the [Milestone 1 visual brief](../MILESTONE_1_VISUAL_AND_TELEGRAPH_BRIEF.md). Existing attack timings are retained. New scale and material details are proposals. Some source documents do not specify whether a circle value is a radius or diameter; preserve the existing implementation and confirm with G01 rather than reinterpreting those values here.

![Enemy archetypes — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/enemy-archetypes.png)

The hold frame is part of the listed wind-up. Cantor never uses Hymn twice in a row. Wind-ups do not shrink on later floors.

## HollowStalker — Melee pursuer

**Silhouette.** Tall, forward-leaning hollow climber with long arms, a narrow waist, and an open chest cavity. The existing lean v2.1 model and the chunky default remain ART-02 options; this diagram does not replace either.

**Scale.** 5.9 studs tall (existing lean model: 5.925), about 1.07× the nominal R15 avatar; proposed visual width 3.8 studs. Keep the current hitbox.

| Use | Hex | Roblox material |
|---|---|---|
| Body | `#2D2B30` | Slate or existing SurfaceAppearance |
| Tattered mantle | `#5C4A6E` | Fabric |
| Head and edge planes | `#8C8496` | SmoothPlastic |
| Chest core | `#FFB040` | Neon, small area only |
| Hunt accent | `#E8763A` | Neon, eyes only |

### Attack anticipation

![HollowStalker attack anticipation — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/stalker-attack-poses.png)

| Attack | Timing | Windup | Hold/Tell | Strike or action | Recovery | Player answer |
|---|---|---|---|---|---|---|
| StalkerSwipe | 0.55 s wind-up | Lean back; open both arms | Hold open arms; 90° fan fills | Sweep across the 7-stud fan | Overextend; chest dims | Dodge sideways or Parry |
| StalkerLunge | 0.80 s wind-up | Lower into a deep crouch | Hold; 14-stud lane completes | Rush for 0.28 s | 0.45 s recovery; punish | Dodge laterally or Parry |

### Animation brief

| State | Direction |
|---|---|
| Locomotion | Long, slightly uneven pursuit stride at the existing speed 14. Feet stay planted; no jumping over pillars. |
| Idle | Weight on the back foot, head lowered toward heat. Chest glow breathes slowly; this is not a tell. Idle between attacks remains 0.70–1.10 s. |
| Turn | Head turns first, then shoulders and two short steps. Finish the turn before the tell begins. |
| Attack | Swipe: lean back with both arms open, then sweep through the 90° fan. Lunge: deep crouch, then a low 0.28 s rush along the straight lane. |
| Recovery and defeat | 0.45 s overextended recovery with dim chest. A valid Parry gives the existing 0.80 s stagger: chest folds and arms drop. Defeat is an ash fade. |

**Mobile readability.** Keep the chest cavity readable from the front and the long arms readable from the side. Do not let the idle chest glow replace the 90° swipe fan or the straight lunge lane. Offset overlapping Stalker tells as already specified.

**Budget.** ≤ 3,500 triangles (existing model 3,460); ≤ 8 parts; shared 512–1024 atlas; ≤ 8 draw calls; 0 dynamic lights.

## AshCantor — Ranged caster

**Silhouette.** Tall, narrow former choir-climber. A cracked, flared choir-collar frames a small head; long fingers and empty palms extend from a straight robe. The chest cavity is smaller and dimmer than the Stalker's.

**Scale.** Proposed 6.6 studs tall, 1.20× R15; 2.8 studs wide at the shoulders. Taller and narrower than HollowStalker.

| Use | Hex | Roblox material |
|---|---|---|
| Body | `#2D2B30` | Slate |
| Robe | `#3A2A5C` | Fabric |
| Collar and rim | `#8E86A0` | Marble |
| Worn collar edge | `#A89F91` | Slate |
| Dim chest light | `#966EDC` | Neon, small area only |

### Attack anticipation

![AshCantor attack anticipation — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/cantor-attack-poses.png)

| Attack | Timing | Windup | Hold/Tell | Strike or action | Recovery | Player answer |
|---|---|---|---|---|---|---|
| CantorBolt | 0.70 s wind-up | Bring palms together | Round mote grows; torso squares | Release slow 28-stud bolt | Lower hands; no damage shape | Strafe, Dodge, or close distance |
| CantorHymn | 1.00 s wind-up + 0.35 s delay | Raise both arms overhead | Hold; ring at player's feet | Arms lower; burst after 0.35 s delay | Return to centered stance | Leave the ring; Parry fails |
| CantorRetreat | 0.40 s non-damaging cue | Turn shoulders; shift weight back | Hold rear weight; no damage ring | Backstep 10 studs | Resume preferred range | Chase or use a ranged skill |

### Animation brief

| State | Direction |
|---|---|
| Locomotion | Short gliding steps and sideways shuffles that maintain 18–28 studs, preferably 22. No jumping; robe hem stays above the floor. |
| Idle | Weight centered, hands low, collar still. Occasional slow finger movement only. |
| Turn | Shoulders rotate first, followed by small pivot steps; hands remain low until casting. |
| Attack | Bolt: cup both hands and release a slow round bolt. Hymn: raise both arms; the ring remains for 0.35 s after the tell before detonating. Retreat: shift weight backward and backstep 10 studs without a damage shape. |
| Recovery and defeat | Lower both arms to the centered idle. Valid Parry stagger lasts 0.80 s: arms drop, collar falls, knees buckle. Parrying does not cancel a delayed hymn. Defeat fades to ash. |

**Mobile readability.** Show the round pale-gold bolt with a dark outline and a short tail; it must differ from the player's Frost shard. Keep the hymn ring at the player's feet visible under the avatar. Two Cantors on Floor 3 use the same design and are distinguished by position.

**Budget.** ≤ 3,500 triangles; ≤ 8 parts; shared 512–1024 atlas; ≤ 8 draw calls; 0 dynamic lights.

## VaultWarden — Heavy guardian

**Silhouette.** Broad armored husk with a rectangular slab shield on the left arm and a blunt vault-maul on the right. Wide planted feet and a nearly closed chest plate with a thin cold slit.

**Scale.** Proposed 7.2 studs tall, 1.31× R15; 5.6 studs wide including shield. Widest regular enemy, still smaller than HollowSentinel.

| Use | Hex | Roblox material |
|---|---|---|
| Body | `#2A2833` | Slate |
| Plate armor | `#56515F` | CorrodedMetal |
| Shield rim | `#8A8178` | Metal |
| Shield face | `#3A2A5C` | Slate |
| Cold chest slit | `#A7B4C2` | Neon, thin slit only |

### Attack anticipation

![VaultWarden attack anticipation — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/warden-attack-poses.png)

| Attack | Timing | Windup | Hold/Tell | Strike or action | Recovery | Player answer |
|---|---|---|---|---|---|---|
| WardenSlam | 0.95 s wind-up | Lift maul; lower shield | Maul overhead; 10-stud circle | Drive maul into floor | Heavy lift back to idle | Leave circle or Block |
| WardenSweep | 0.75 s wind-up | Widen stance; draw maul across | Hold; 140° fan fills | Sweep through 9-stud fan | Ground maul; reset shield | Dodge through or Parry |
| WardenGuard | 0.50 s raise + 1.20 s guard | Raise slab shield | Frontal rectangular shield plane | Hold guard 1.20 s; no damage | Lower shield | Flank or wait |

### Animation brief

| State | Direction |
|---|---|
| Locomotion | Slow, heavy alternating steps at existing speed 9; shield stays in front and maul hangs low. |
| Idle | Shield low, maul resting on the ground, weight even. |
| Turn | Plant, pivot, and reset one foot at a time. No spinning during a committed slam or sweep. |
| Attack | Slam: raise maul overhead and drop shield to hip. Sweep: widen stance and draw maul across the body. Guard: raise the shield and tuck the maul. |
| Recovery and defeat | Lift the maul slowly and reset the shield. A successful Parry negates the hit but does not stagger the Warden: feet remain planted. Defeat cracks the armor visually, then fades to ash. |

**Mobile readability.** Rim the shield and maul with lighter edge planes. The slam is a circle, the sweep is a 140° fan, and Guard is a rectangular shield plane without a damage marker. Keep the shield from covering the floor tell from the default camera angle.

**Budget.** ≤ 5,000 triangles including shield and maul; ≤ 10 parts; shared 512–1024 atlas; ≤ 10 draw calls; 0 dynamic lights.
