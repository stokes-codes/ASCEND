# Slice 0 — visual, lighting, audio, and telegraph brief (D02 proposal)

Status: **D02 proposal**, except the **Approved owner decisions** for victory countdown and Skip in [SLICE_0_VERTICAL_SLICE.md](SLICE_0_VERTICAL_SLICE.md#approved-owner-decisions-27-dec-2026). Not implemented. No Studio playtest has been run.

This brief is the presentation companion to [SLICE_0_VERTICAL_SLICE.md](SLICE_0_VERTICAL_SLICE.md). It tells art, VFX, audio, and HUD work how Slice 0 should look, sound, and read. It does **not** change combat numbers, `tellId` values, rewards, or [API_CONTRACTS.md](API_CONTRACTS.md).

[GAME_DESIGN.md](GAME_DESIGN.md) remains the long-term design source of truth. [SLICE_0_VERTICAL_SLICE.md](SLICE_0_VERTICAL_SLICE.md) remains the Slice 0 combat and loop specification. [MILESTONE_1_FIVE_FLOOR.md](MILESTONE_1_FIVE_FLOOR.md) remains the five-floor and HollowSentinel specification. Where this brief restates a timing, damage value, or identifier, the D01 tables win if the two ever disagree. Combat HUD tell-timer, flag, and enemy-list rows follow Joshua’s 27 Dec 2026 full-declutter ruling in [U01_HUD_AND_ONBOARDING_HANDOFF.md](U01_HUD_AND_ONBOARDING_HANDOFF.md).

Placeholder greybox is acceptable for the first playable. Original names, silhouettes, and layouts only. No copied proprietary games, characters, or audio.

## Purpose

Slice 0 is a feel gate. Joshua should be able to see a HollowStalker wind-up, choose Dodge or Parry, land Flame, die, and return to Sanctuary without reading Output. Presentation exists to make those reads honest.

This brief covers:

- The Sanctuary
- Floor 1 Arena (Cinder Landing)
- The Flame starter kit used in Slice 0
- `HollowStalker`
- `HollowSentinel` as a later test-boss look target (not spawned in Slice 0)

It also sets readable-telegraph rules and a mobile-conscious Roblox budget.

## Shared visual language

ASCEND uses a dark-fantasy palette already named in GAME_DESIGN: **charcoal, purple, and gold**.

| Role | Look | Read rule |
|---|---|---|
| World stone | Charcoal, ash-grey, soot | Low saturation so tells stay brighter than the floor |
| Safe / hub | Warm gold trim, still air | Gold means sanctuary, not an attack |
| Hostile tell | Pale gold **shape**, pose, and motion | Shape and timing carry the tell; gold is support, never the only cue |
| Flame | Ember orange-gold, short-lived | Player-owned fire is warmer and closer to the body than enemy tells |
| Hollow | Cold charcoal body, hollow chest cavity | Enemies read as emptied climbers, not gore |
| UI | High-contrast charcoal panels, gold labels, purple accents | Contrast must hold on charcoal / purple / gold |

No blood, dismemberment, or graphic death. Defeat is a fade, ash, and a short light collapse.

Reduced-effects mode may thin particles and bloom. Tell **shapes, poses, floor lines, and timings stay**.

## The Sanctuary

Slice 0 Sanctuary is a small safe hub: spawn, starter selection, death return, and the only place the player is fully restored.

### Space and mood

- Flat room, about **40×40 studs**, charcoal floor, gold trim, purple ambient light.
- One spawn pad, one Keeper marker, one tower gate. No side rooms in Slice 0.
- Ceiling is low enough to feel sheltered and high enough that the camera does not clip.
- No combat, no damage, no enemy pathing, no loot, no shop, no purchase prompt.

The mood is quiet after a climb that went wrong. The room is a pause, not a trophy hall. Lighting is even. Shadows are soft. Nothing in Sanctuary should look like a `CombatTell`.

### Starter selection framing

If the session has no starter yet, the player chooses Flame (`ChoosePower`). Slice 0 ships Flame only; Lightning and Frost may appear as locked silhouettes so the later three-power choice has a place to land, but they must not look selectable.

Framing:

- The player stands on the spawn pad facing the Keeper marker.
- Flame is a small, still hearth-light near the Keeper, not a combat VFX.
- Selection UI is charcoal with gold type. The chosen power name is readable at a glance.
- A second `ChoosePower` is rejected. Presentation may show a short `RequestRejected` line if that D01 path is approved; it must not invent a new combat action.

After Flame is chosen, the tower gate becomes the obvious next step (`StartRun` with `modeId = "Solo"`).

### Respawn framing

On death the run phase becomes `Defeat`. After **2.0 s** the server respawns the player in Sanctuary at full health and mana. Session Flame remains chosen. Defeat has no victory countdown and no Skip button.

Presentation:

- Combat HUD chrome clears on `Defeat`.
- A short, calm return beat, then Sanctuary. No “continue for Robux”, no lost-progress scare copy, no purchase UI.
- Arrival restores health and mana in the HUD from the next `StateChanged`. The player should feel reset, not punished by missing buttons.

Respawn target remains under 3 seconds from death to controllable Sanctuary spawn.

### Victory countdown and Skip

Approved owner decision. Supersedes the earlier 2.0 s victory return.

On a real clear the run phase becomes `Cleared`. Presentation:

- Combat HUD chrome clears. Show a short victory result.
- A **5-second** decreasing/sliding progress bar, the remaining countdown, and a clear **Skip** button.
- Remaining time follows the server deadline. The bar slides as that deadline approaches. Color is support; the bar, the number, and the Skip label carry the read.
- At zero, the server returns the player to Sanctuary automatically.
- Skip returns immediately. Keyboard, touch, and controller must all reach Skip. Touch target stays large enough for a phone in landscape.
- No purchase UI, no paid Skip, no “continue for Robux”.
- Rewards are not shown as lost if the player Skips or the arena closes.

## Floor 1 Arena — Cinder Landing

Floor 1 is the first Forgotten Depths greybox. Encounter `F1-Stalkers`.

### Geometry and bounds

- Rectangular arena, about **80×60 studs**.
- Two low pillars for line-of-sight breaks.
- No pits, no fall damage, no moving platforms.
- Player enters at the **south gate**.
- Arena walls are readable charcoal masses. The player should never wonder where the fight ends.

Sightlines:

- From the south gate, both pillars and the far wall are visible.
- Pillars break a `StalkerLunge` line without hiding a whole Stalker.
- Pillar height stays below a standing Stalker’s head so a tell pose still reads over cover.
- The floor is slightly lighter than the walls so gold tell lines stay visible.

### Spawn points

- Two HollowStalkers spawn immediately.
- Two spawn when the first pair is dead **or** after **8 seconds**, whichever comes first.
- Wave-2 spawns should appear at the north or side edges, never on top of the player, and never inside a pillar.
- A spawn is a short ash rise and hollow-chest light, not a damaging attack. No `CombatTell` fires until that Stalker actually winds up.

Floor clear happens only after the second wave has spawned **and** every HollowStalker is dead, including Burn deaths after the last `ApplyDamage` return. `GetAliveCount == 0` between waves is not a clear. Presentation must not play a clear banner on that gap.

On a real clear, Floor 1 grants **48 XP** and **40 Gold** once. The victory countdown and Skip then return the player toward Sanctuary. Death grants **0** XP and **0** Gold. No purchase UI on either beat. Grant recovery is independent of the countdown, Skip, and arena lifetime.

### Lighting and combat readability

- Key light is cool and slightly overhead so silhouettes separate from the floor.
- Purple ambient stays in the walls and corners. The fight floor stays readable.
- Enemy tell gold must remain visible with bloom reduced.
- Player Flame is warmer and attached to the swing or cone, so it does not look like an enemy tell.
- No flickering strobes. Timing cues cannot rely on color alone.

### Audio bed

- Low stone room tone, distant ash.
- Each Stalker tell has a distinct onset (see HollowStalker).
- Player hits have a short ember tick. Misses stay quiet so a connected hit is obvious.
- Mute-safe: every damaging tell still has pose plus shape.

## Flame starter kit

Slice 0 ships Flame identity only: Basic combo, **Cinder Sweep** (`Skill1`), Dodge, Parry, and Block. `Skill2`, `Skill3`, and `Ultimate` stay locked and reject as `Unavailable`.

Player baseline for presentation: level 1, max health 100, max mana 100. Slice 0 combat stats stay at those values even if XP crosses level 2.

### Basic combo

Three-hit combo. Hits 1–2 are short forward swipes. Hit 3 is a wider Flame burst. Combo resets after **0.70 s** without a Basic. **0.28 s** between hits, measured from accept. Mana 0.

| Action | Wind-up | Active hit window | Damage | Reach | Arc | Presentation |
|---|---|---|---|---|---|---|
| Basic 1 | 0.08 s | 0.12 s | 10 | 8 studs | 50° | Short right-to-left ember swipe |
| Basic 2 | 0.08 s | 0.12 s | 12 | 8 studs | 50° | Short left-to-right ember swipe |
| Basic 3 | 0.12 s | 0.16 s | 18 | 10 studs | 80° | Wider burst, brighter core, heavier audio |

Hit detection uses the active window only. The client never sends damage, hit lists, or target IDs. A connected hit shows a small ash fleck on the Stalker and a short HUD health tick on that enemy. A miss shows the swipe and no enemy flash.

### Skill1 — Cinder Sweep

**Cinder Sweep**: 70° cone, 16 studs, one pulse. Wind-up **0.18 s**, active hit window **0.10 s**. Direct hit **22**. Applies **Burn** **4** damage/s for **3 s**, ticking once per second. Mana **22**. Cooldown **5.0 s**.

Presentation:

- Wind-up: both hands gather a compact ember, body squares to `aim`.
- Active: a 70° floor cone outline appears for the hit window, then a single fire pulse fills it.
- The cone outline is a shape, not a color wash. It must remain readable in reduced-effects mode.
- Direct hit: Stalker flinches; Burn begins.

### Burn DoT

Burn is a status on the enemy, not a second player attack.

Visual:

- Thin ember motes cling to the Stalker’s hollow chest and shoulders.
- Each 1 s tick gives a small brightness pulse on those motes and a one-frame health-bar hitch.
- Reapply refreshes duration. Intensity does not stack. Presentation must not look like two Burns.

Audio:

- Soft crackle while Burn is active.
- A slightly sharper tick on each 1 s damage pulse.
- On a Burn kill, the same fade-and-ash death as any other kill. No extra gore.

If the last Stalker dies to Burn after `ApplyDamage` returns, the clear banner waits for the real encounter clear. Do not celebrate on the last direct hit if Burn is still the remaining kill.

### Dodge

12-stud dash over **0.28 s**. Client sends the current move vector in `aim`, or facing if the move vector is near zero. Server flattens Y, rejects NaN/infinite values, falls back to the server-side `HumanoidRootPart` look vector below `1e-3`, then normalizes. Distance stays server-fixed. I-frames for **0.22 s** starting **0.04 s** after accept. Mana **10**. Cooldown **1.10 s**.

Presentation:

- Body leans into the dash direction the **server** accepted, including the facing fallback.
- A short charcoal-gold afterimage, not a second character.
- During i-frames the silhouette thins slightly so a successful evade is visible.
- `isDodging` is true for the dash. HUD cooldown uses the `Dodge` timestamp.

### Parry

Tap. **0.18 s** timed window on the server, plus a configurable latency grace capped at **0.10 s**. Grace uses server-side data only, such as clamped `Player:GetNetworkPing()`. No client timestamp is sent. Mana **0**. Cooldown **1.40 s**.

Success: negate the triggering hit, stagger the attacker **0.80 s**, restore **8** mana.

Fail: recover **0.35 s**, no i-frames.

Presentation:

- Window open: a small gold ring at the player’s guard, plus `isParrying`.
- Success: ring snaps shut, attacker pose breaks into stagger, mana bar ticks up by 8, distinct bright confirm sound.
- Fail: ring fizzles, player holds a short recovery pose, duller sound, no stagger on the enemy.
- Parry success must be readable with audio muted: stagger pose plus mana tick plus ring close.

### Block

Hold. Incoming frontal damage ×**0.50**. Move speed ×**0.45**. Drain **8** mana per second while held. Ends on release, death, stun, **0** mana, or another accepted action. No cooldown while held.

D01 C16 recommends optional `released: boolean?` on `CombatAction`, valid only when `actionId` is `Block`. This brief does not edit Types. Presentation still needs a hold and a release.

Presentation:

- Hold: guard pose, frontal charcoal-gold shield plane, `isBlocking` true, mana draining on the HUD.
- Incoming frontal hit while Blocking: shield flashes, health drops by the reduced amount, no full-body hit react.
- Release: shield drops immediately.
- 0-mana break: shield shatters into a few ash chips, `isBlocking` becomes false, a short `InsufficientMana` or break cue. A late `released` after that break is a silent no-op and must not flash an error.
- Block is the safer, costlier fallback. Parry remains the skill check. The two buttons must never share one visual.

## HollowStalker

Original melee pursuer. Former climber, now a hollow husk that hunts heat and motion. No gore.

Placeholder look: tall charcoal humanoid, hollow chest glow, no copied silhouettes from other games.

Floor 1 values used by presentation: max health **60**, move speed **14**, aggro range **40** studs, attack range **7** studs, contact / body damage **0**. XP on kill **12** feeds the floor pool and is granted on clear. Gold on kill **0**.

### Idle

- Weight on the back foot, head slightly lowered toward heat.
- Hollow chest glow breathes slowly. This idle glow is **not** a tell.
- After `StalkerRecover`, idle **0.70–1.10 s** (seeded) before the next tell.
- Two Stalkers should not start the same tell in the same **0.20 s** window if a seeded offset can prevent it.

### Movement

- Walk and chase use a long, slightly uneven stride. Speed reads as **14**, slower than the player’s default **16**.
- Aggro at **40** studs: chest glow tightens and the head lifts. Still not a damage tell.
- Pathing stays on the floor. Stalkers do not jump pillars.

### Attack tells

Every attack publishes `CombatTell` with `sourceId`, `tellId`, `duration`, and `startedAt` (server time). Only one attack tell at a time per Stalker. Tells must be readable with audio muted. Color plus pose plus optional floor line.

| tellId | Wind-up | Attack | Damage | Counterplay | Shape + silhouette + motion + audio |
|---|---|---|---|---|---|
| `StalkerSwipe` | **0.55 s**. Arms glow gold, torso leans back. | 90° swipe, 7 studs | 12 | Dodge sideways or Parry | Pose: lean back, both arms open. Shape: 90° fan on the floor in front of the Stalker, growing through the 0.55 s. Motion: arms travel through the fan on the active swipe. Audio: rising hollow scrape, then a short cut. |
| `StalkerLunge` | **0.80 s**. Crouch, then a straight gold line on the floor. Used when the target is 8–14 studs away. | 14-stud lunge over **0.28 s** | 18 | Dodge laterally; Parry if facing | Pose: deep crouch, chest glow pulled tight. Shape: straight floor line from Stalker toward the target, length matching the 14-stud travel. Motion: body stays crouched until the line finishes drawing, then the 0.28 s lunge. Audio: low inhale during crouch, then a dry rush. |
| `StalkerRecover` | **0.45 s** after either attack. No damage. | none | 0 | Punish with Basic or Cinder Sweep | Pose: overextended, chest glow dim. Shape: no damage fan or line. Motion: slow stand-up. Audio: spent exhale. HUD may show the recover tell so the punish window is obvious. |

Lunge is used at most once every **6 s** per Stalker.

The gold arm glow on `StalkerSwipe` is support. A color-blind or muted player still gets the lean-back pose and the 90° fan. `StalkerLunge` is unreadable if only the crouch exists; the floor line is required.

### Stagger

Successful Parry staggers the Stalker for **0.80 s**.

- Pose: chest folds, arms drop, feet plant wide.
- Motion: a short hitch, then a held stagger idle.
- HUD: enemy health remains visible; the player should see the punish window.
- No damage numbers are required. The pose change is the read.

### Death

- Fade and ash burst. Hollow chest light goes out.
- Body does not ragdoll into gore.
- Health bar leaves the living-enemy list when `EnemySnapshot` drops that `enemyId`.
- Wave-2 spawn may follow. Do not play floor-clear presentation until the encounter actually clears.

## HollowSentinel — test boss look target

HollowSentinel is **not in Slice 0**. Slice 0 has no boss. This section is the look and telegraph target for the later Floor 5 test encounter so Slice 0 art language can grow without a restyle.

Original test boss. Not a permanent floor-5 story boss. Not Hollow Guardian. Three phases. No permanent checkpoint.

Authored Floor-5 values (not floor-scaled): max health **900**, arena **90×90** studs, four pillars, XP on defeat **120**, Gold on defeat **100**. `RunChanged.boss` carries `name = "HollowSentinel"`. `isBoss = true` on its enemy snapshot.

### Silhouette

- Taller and broader than a VaultWarden, still a hollow climber, not a copied raid boss.
- Charcoal plate over a hollow torso. A vertical slit of cold light in the chest, dimmer than a Stalker’s hunt-glow.
- Weapon is a long, blunt ceremonial bar, readable at 90×90 scale.
- Four arena pillars match the D01 arena note and give phase-3 rush lanes.

### Three-phase visual escalation

Phase changes at health thresholds. `BossService.StartPhase` is server-only. Phase transition: **1.50 s** invulnerable kneel, no damage dealt, HUD phase pip updates. Players may reposition, not skip the phase.

| Phase | Health | Visual escalation |
|---|---|---|
| 1 | 100%–66% | Single tells, generous recover. Chest slit dim. Floor mostly clean. |
| 2 | 66%–33% | Adds `SentinelGlyph`. Recover shortens to **0.65 s**. Chest slit brightens. Thin ring motifs appear on the floor language. |
| 3 | 33%–0% | Adds `SentinelRush`. Cleave wind-up shortens to **0.60 s**. Chest slit pulses with each tell onset. After Rush, **1.10 s** overcommit recover is a wide, obvious punish pose. |

Escalation uses silhouette, floor shapes, and timing. It does not rely on turning the boss red.

### Exact D01 tellIds and durations

Boss tells must remain readable at reduced effects. Glyphs use shape plus a timed ring, not color alone.

**Phase 1 tells**

| tellId | Wind-up | Effect | Damage | Presentation |
|---|---|---|---|---|
| `SentinelCleave` | **0.80 s** (phase 3: **0.60 s**) | Frontal 120° cleave, 12 studs | 20 | Weapon lifts across the body. 120° floor fan grows for the wind-up. Audio: heavy stone scrape. |
| `SentinelPulse` | **1.10 s** | 14-stud ring around boss | 22 | Boss plants. Ring expands from the feet to 14 studs. Audio: low bell with a rising edge. |
| `SentinelRecover` | **0.90 s** (phase 2+: **0.65 s**) | none | 0 | Weapon lowers. Chest slit dims. No damage shape. Punish window. |

**Phase 2 adds**

| tellId | Wind-up | Effect | Damage | Presentation |
|---|---|---|---|---|
| `SentinelGlyph` | **1.20 s** | 10-stud circle at player position, detonates **0.50 s** after tell ends | 24 | Circle appears at the player’s feet with a timed inner ring that closes over the 1.20 s. After the tell ends, the circle holds **0.50 s**, then detonates. Parry is not the intended answer; leaving the circle is. Audio: choirless hollow tick, then a dull burst. |

**Phase 3 adds**

| tellId | Wind-up | Effect | Damage | Presentation |
|---|---|---|---|---|
| `SentinelRush` | **0.70 s** | 18-stud rush | 26 | Boss drops the weapon line and draws a straight 18-stud floor lane. After the rush, **1.10 s** overcommit recover: weapon stuck, chest slit wide, no new tell. |

Tell wind-ups do **not** shrink with floor, except HollowSentinel phase 3 as authored.

## Readable Attack Telegraphs & Accessible Input/Feedback

Timing cues cannot rely on color alone. Every damaging tell uses **shape + silhouette + audio + motion**. Color is allowed as support.

### Telegraph stack

For each damaging `tellId`:

1. **Silhouette / pose** — the body changes before damage.
2. **Shape** — fan, line, ring, or circle on the floor or in the air, matching the authored arc and reach.
3. **Motion** — the shape grows or the body commits across the published `duration`.
4. **Audio** — a distinct onset. Mute must still leave 1–3 intact.
5. **HUD** — under the 27 Dec declutter ruling, the text tell timer stays hidden. The active tell still reads from pose and the server floor shape, timed from `CombatTell.startedAt` and `duration` plus server time.

`CombatTell.duration` is the wind-up the HUD counts down. Presentation clocks follow `startedAt`, not a client guess.

Recover tells (`StalkerRecover`, `SentinelRecover`) use pose and a missing damage shape so the player can tell “safe to punish” from “about to hit”.

### Color and contrast

- Hostile tell shapes are pale gold on charcoal, with a dark outline so they survive gold trim in Sanctuary-like lighting.
- Player Flame is warmer and body-attached.
- Do not use red-versus-green as the only success/fail pair.
- Contrast must hold on charcoal / purple / gold.

### ActionRejected feedback

Rejected combat actions send rate-limited `ActionRejected` with `actionId`, `ActionRejectReason`, and `requestId` only when the client supplied a valid one. D01 C02 recommends at most **4** `ActionRejected` events per second per player. Drop extras. Combat action accept limit stays **8/s**.

Show a short, non-spammy local reason. Do not queue a backlog of toasts.

| Reason | Player-facing read |
|---|---|
| `Invalid` | The action could not be read. No swing. |
| `Unavailable` | That skill is locked. Slice 0 uses this for `Skill2`, `Skill3`, and `Ultimate`. |
| `Conflict` | Another action is already occupying the body. |
| `Duplicate` | Repeat request ignored. |
| `Cooldown` | The matching HUD cooldown is still running. |
| `InsufficientMana` | Mana bar flashes; the action does not start. |
| `Dead` | No combat actions. Defeat presentation owns the screen. |
| `WrongPhase` | Sanctuary, Defeat, Cleared, or another non-combat phase. |
| `RateLimited` | Too many actions. No extra hits. |

`ChoosePower` and `StartRun` failures should not overload `ActionRejected.actionId`. D01 C12 recommends `RequestRejected` with `{ request: "ChoosePower" \| "StartRun", reason }`. Until that path exists, U01 still must not fail silently.

### Block hold / release / 0-mana break

- Hold is a held button or held touch, not a toggle, unless Joshua later overrides.
- `isBlocking` drives the guard pose. The HUD flag chip stays hidden under the 27 Dec declutter ruling.
- Release ends Block immediately.
- 0 mana ends Block even if the button is still held. The HUD must show the break, then `InsufficientMana` if the player tries Dodge or Skill1 at 0 mana.
- A late release after a 0-mana break is a silent no-op.

### Parry success / stagger

- Success: hit negated, attacker stagger **0.80 s** when the attacker can be staggered, **+8** mana.
- Fail: **0.35 s** recover, no i-frames, cooldown still spent.
- HollowSentinel and later VaultWarden rules live in Milestone 1. Slice 0 only needs HollowStalker stagger.

### Mobile and controller ergonomics

Keyboard, touch, and controller must all be able to Basic, Dodge, Parry, Block, and Skill1.

| Action | Keyboard (proposal) | Controller (proposal) | Touch (proposal) |
|---|---|---|---|
| Basic | Mouse / key | Face button | Large right-side tap |
| Dodge | Key + move vector | Shoulder or face + stick | Dedicated button; aim from move stick, facing if near zero |
| Parry | Tap | Tap, not hold | Distinct tap target, not shared with Block |
| Block | Hold | Hold | Hold on a separate target; release on lift |
| Skill1 | Key | Face button | Separate tap; cone follows camera / aim assist proposal later |

Rules:

- Parry and Block are never the same control.
- Hold-to-block must work if the thumb stays down.
- Dodge aim uses the move vector; a near-zero stick still Dodges along server facing.
- Touch targets stay large enough for a phone in landscape. HUD health, mana, and the ability bar stay inside the safe area.
- Controller camera must keep the active tell shape on screen during a lunge.
- No timing cue may exist only as a color change on a tiny icon.

## Performance-Conscious Roblox Asset & Budget

Targets below are **D02 proposals** for Slice 0 greybox and first art pass. They are not measured Studio results. Tune after a device pass. Prefer simple parts and pooled client VFX over unique meshes per swing.

Mobile and low-end devices are the budget owners. PC may use the high column. Reduced-effects mode uses the low column even on PC.

### Scene budgets

| Budget | Sanctuary | Floor 1 Arena | Notes |
|---|---|---|---|
| BaseParts (approx.) | ≤ 180 | ≤ 280 | Greybox first. Decorative clutter stays under this cap. |
| MeshParts | ≤ 24 | ≤ 40 | Prefer a few reusable charcoal modules. |
| Triangle count, visible | ≤ 25k | ≤ 45k | Count the arena plus four Stalkers plus the player. |
| Unique textures | ≤ 8 | ≤ 12 | Shared charcoal / gold / purple atlas where possible. |
| Dynamic lights with shadows | 0–1 | 1 | Sanctuary can use one soft shadowed key. Arena shadows off on mobile. |
| Dynamic lights without shadows | ≤ 3 | ≤ 4 | Chest glows may be neon parts or unshadowed lights, not both at full cost. |
| ParticleEmitters alive at once | ≤ 6 | ≤ 12 | Includes Burn motes on up to four Stalkers. |
| Beams / Trails | ≤ 2 | ≤ 4 | Lunge line can be a thin part or Beam; pick one. |
| Client-only VFX pool size | 8 | 16 | Precreate; do not Instance.new during a combo. |

### Character and enemy budgets

| Asset | Triangles | Notes |
|---|---|---|
| Player | ≤ 4k | Flame VFX are particles and short parts, not extra body meshes. |
| HollowStalker | ≤ 3.5k | Hollow chest can be a negative-looking inset plus a neon core. |
| HollowSentinel (later) | ≤ 8k | Still one readable silhouette. |
| Keeper marker | ≤ 1.5k | Non-combat. |

### VFX rules

- Tell shapes are cheap parts, decals, or beams with a lifetime tied to `CombatTell.duration`.
- Hit sparks last under 0.25 s and return to the pool.
- Burn uses one emitter per burning enemy, rate-limited, disabled in reduced-effects except for a static ember decal plus the 1 s tick pulse.
- Death ash is one pooled burst, not a physics pile.
- No full-screen distortion. No persistent fire on the whole arena.

### Audio rules

- One tell onset, one hit confirm, one player-hurt, one death, one Sanctuary bed.
- Pool Sound instances. Do not spawn a new Sound per Basic hit without reuse.
- 3D tell audio helps, but mute-safe visuals remain mandatory.

### Client presentation rules

- Clients display `StateChanged`, `RunChanged`, `CombatTell`, and `ActionRejected` only.
- VFX never apply damage, grant XP, or decide a clear.
- If a snapshot is missed, D01 C13 recommends `RequestSnapshot` recovery. The client still must not invent state.

## Out of scope

- Lightning and Frost VFX kits
- AshCantor, VaultWarden, Floors 2–5 production art
- Spawning HollowSentinel in Slice 0
- Shop, cosmetics, Soul Shards, Ascension Crystals
- Live DataStores, purchases, co-op
- Changing any D01 number, `tellId`, or contract

Floor 2–5 environment variation is proposed separately in [MILESTONE_1_FLOOR_VARIATIONS.md](MILESTONE_1_FLOOR_VARIATIONS.md). Playtest steps live in [SLICE_0_PLAYTEST_MATRIX.md](SLICE_0_PLAYTEST_MATRIX.md).

## Known limitations

- Proposal only. No Studio playtest has been run for this brief.
- Greybox art and audio are placeholders until original assets exist.
- Input bindings in the ergonomics table are proposals for U01, not approved remaps.
- Performance numbers are target budgets, not measured frame times.
- D01 C12, C13, and C16 presentation paths depend on later contract approval. This brief does not edit contracts.
