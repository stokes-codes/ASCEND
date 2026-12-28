# Milestone 1 — visual, audio/VFX, and telegraph brief (D03 proposal)

Status: **D03 proposal**. Not approved. Not implemented. No Studio playtest has been run.

This brief is the Milestone 1 presentation companion to [MILESTONE_1_FIVE_FLOOR.md](MILESTONE_1_FIVE_FLOOR.md). It completes visual, audio/VFX, and readable-telegraph coverage alongside D02 ([SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md](SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md)) for Lightning, Frost, `AshCantor`, and `VaultWarden`. It does **not** change combat numbers, `tellId` values, rewards, or [API_CONTRACTS.md](API_CONTRACTS.md).

[GAME_DESIGN.md](GAME_DESIGN.md) remains the long-term design source of truth. [SLICE_0_VERTICAL_SLICE.md](SLICE_0_VERTICAL_SLICE.md) remains the Slice 0 combat and loop specification. [MILESTONE_1_FIVE_FLOOR.md](MILESTONE_1_FIVE_FLOOR.md) remains the five-floor, three-power, and HollowSentinel specification. [MILESTONE_1_FLOOR_VARIATIONS.md](MILESTONE_1_FLOOR_VARIATIONS.md) remains the Floor 2–5 environment and pacing proposal. Where this brief restates a timing, damage value, or identifier, the D01 tables win if the two ever disagree.

Placeholder greybox is acceptable for the first playable. Original names, silhouettes, and layouts only. No copied proprietary games, characters, or audio.

## Purpose

Milestone 1 asks a solo player to choose Flame, Lightning, or Frost, climb five Forgotten Depths floors, and read three enemy archetypes plus the Floor 5 test boss. Presentation exists so those reads stay honest on PC, mobile, and controller.

This brief covers:

- The **Lightning** starter power kit
- The **Frost** starter power kit
- Flame Milestone 1 remainder (`Hearthstep`, `Pyre Ring`, `Ashen Verdict`) so all three full kits have presentation language
- Shared Dodge, Parry, and Block language for all three powers
- `AshCantor`
- `VaultWarden`
- Non-color-only accessibility and readability
- Mobile-conscious Roblox budgets that stay inside D02’s Slice 0 caps
- A short Slice 0 combat-feel rulings addendum for G01 / U01

Floor 1 Flame, `HollowStalker`, Sanctuary, and `HollowSentinel` look targets stay in the D02 Slice 0 brief. This file does not restyle them.

## Shared visual language

ASCEND keeps the dark-fantasy palette named in GAME_DESIGN: **charcoal, purple, and gold**.

| Role | Look | Read rule |
|---|---|---|
| World stone | Charcoal, ash-grey, soot | Low saturation so tells stay brighter than the floor |
| Safe / hub | Warm gold trim, still air | Gold means sanctuary, not an attack |
| Hostile tell | Pale gold **shape**, pose, and motion | Shape and timing carry the tell; gold is support |
| Flame | Ember orange-gold, short-lived, body-attached | Player fire stays warmer and closer than enemy tells |
| Lightning | Cold white-violet arcs, thin and angular, body-attached | Player lightning is a cut or a line, never a gold floor tell |
| Frost | Pale ice-white rime, geometric plates, body-attached | Player frost is crystalline and local; Chill reads as stacked plates |
| Hollow | Cold charcoal body, hollow chest cavity | Enemies read as emptied climbers |
| UI | High-contrast charcoal panels, gold labels, purple accents | Contrast must hold on charcoal / purple / gold |

No blood, dismemberment, or graphic death. Defeat is a fade, ash, ice-dust, or a short light collapse, matching the archetype.

Reduced-effects mode may thin particles and bloom. Tell **shapes, poses, floor lines, Chill pips, and timings stay**.

Player-owned VFX never reuse the hostile pale-gold tell language. A Lightning line, a Frost field, and a Flame cone are player actions. A `CantorHymn` ring, a `WardenSlam` circle, and a `StalkerLunge` line are enemy tells.

## Sanctuary — three-power selection framing

Milestone 1 Sanctuary keeps the D02 room: about **40×40 studs**, charcoal floor, gold trim, purple ambient light, spawn pad, Keeper marker, tower gate. No combat, no shop, no purchase prompt.

If the session has no starter yet, the player chooses Flame, Lightning, or Frost (`ChoosePower`). All three are selectable. Locked later powers stay out of this prototype.

Framing:

- The player stands on the spawn pad facing the Keeper marker.
- Flame remains a small still hearth-light near the Keeper.
- Lightning is a thin, still white-violet filament in a stone cradle, not a combat arc.
- Frost is a still rime bloom on a low plinth, not a combat field.
- Selection UI is charcoal with gold type. The chosen power name is readable at a glance: `Flame`, `Lightning`, or `Frost`.
- A second `ChoosePower` is rejected. Presentation may show a short `RequestRejected` line. It must not invent a new combat action.

After a power is chosen, the tower gate becomes the obvious next step (`StartRun` with `modeId = "Solo"`). Death and Sanctuary respawn keep the session power. A new Play session or rejoin clears the choice.

## Shared defensive actions — all powers

Power identity must show up in Basic and skills. Dodge, Parry, and Block stay the same tools on Flame, Lightning, and Frost.

| Action | Mana | Cooldown | Shared presentation |
|---|---|---|---|
| Dodge | 10 | 1.10 s | 12-stud dash over 0.28 s; i-frames 0.22 s starting 0.04 s after accept |
| Parry | 0 | 1.40 s | 0.18 s server window plus latency grace capped at 0.10 s; success +8 mana |
| Block | 8 / s drain | none while held | Frontal damage ×0.50, move ×0.45, breaks at 0 mana |

### Dodge

12-stud dash over **0.28 s**. Client sends the current move vector in `aim`, or facing if the move vector is near zero. Server flattens Y, rejects NaN/infinite values, falls back to the server-side `HumanoidRootPart` look vector below `1e-3`, then normalizes. Distance stays server-fixed. I-frames for **0.22 s** starting **0.04 s** after accept. Mana **10**. Cooldown **1.10 s**.

Presentation:

- Body leans into the dash direction the **server** accepted, including the facing fallback.
- A short charcoal afterimage tinted by the chosen power: ember for Flame, white-violet for Lightning, ice-white for Frost. The afterimage is never a second character.
- During i-frames the silhouette thins slightly so a successful evade is visible.
- `isDodging` is true for the dash. HUD cooldown uses the `Dodge` timestamp.
- Volt Dash is a Lightning skill with its own path and **0.12 s** i-frames. It must never share the Dodge afterimage or the Dodge cooldown pip.

### Parry

Tap. **0.18 s** timed window on the server, plus a configurable latency grace capped at **0.10 s**. Grace uses server-side data only, such as clamped `Player:GetNetworkPing()`. No client timestamp is sent. Mana **0**. Cooldown **1.40 s**.

Success: negate the triggering hit, restore **8** mana. Eligible attackers stagger **0.80 s**. `VaultWarden` cannot be staggered by Parry; a successful Parry still negates that hit and restores mana.

Fail: recover **0.35 s**, no i-frames.

Presentation:

- Window open: a small gold ring at the player’s guard, plus `isParrying`. The ring sits in the **frontal** guard arc (see the combat-feel addendum).
- Success versus a stagger-eligible attacker: ring snaps shut, attacker pose breaks into stagger, mana bar ticks up by 8, distinct bright confirm sound.
- Success versus `VaultWarden`: ring snaps shut, mana ticks up by 8, the Warden’s shield or weapon sparks, and the Warden **keeps its feet**. No stagger pose. The player must see “hit negated, Warden still standing.”
- Fail: ring fizzles, player holds a short recovery pose, duller sound, no stagger on the enemy.
- Parry success must be readable with audio muted: ring close plus mana tick, plus stagger pose when the attacker can stagger.

### Block

Hold. Incoming frontal damage ×**0.50**. Move speed ×**0.45**. Drain **8** mana per second while held. Ends on release, death, stun, **0** mana, or another accepted action. No cooldown while held.

C16: optional `released: boolean?` on `CombatAction`, valid only when `actionId` is `Block`. U01 sends press and release. Both count against the **8/s** cap.

Presentation:

- Hold: guard pose, frontal charcoal-gold shield plane, `isBlocking` true, mana draining on the HUD.
- Incoming frontal hit while Blocking: shield flashes, health drops by the reduced amount.
- Release: shield drops immediately.
- 0-mana break: shield shatters into a few ash chips, `isBlocking` becomes false. A late `released` after that break is a silent no-op.
- Block is the safer, costlier fallback. Parry remains the skill check. The two buttons never share one visual.
- `WardenSlam` while Blocking: Block reduces damage and does not negate it. The slam circle still has to be left or blocked; the shield flash must not look like a Parry success.

## Flame Milestone 1 remainder

D02 already covers Slice 0 Flame: Ember Cuts, Cinder Sweep, Dodge, Parry, and Block. Milestone 1 unlocks the rest of the Flame kit. Numbers below are copied from D01.

| Action | Name | Mana | CD | Effect (rank 0) |
|---|---|---|---|---|
| Skill2 | Hearthstep | 18 | 7.0 s | 10-stud forward burst, 14 damage along the path, leaves a 3 s burning trail (6/s) |
| Skill3 | Pyre Ring | 28 | 10.0 s | 12-stud ring around the player, 26 damage, knockback 6 studs |
| Ultimate | Ashen Verdict | 50 | 45 s | 18-stud circle at aim point, 1.0 s delay tell on the ground, 55 damage, Burn 6/s for 4 s |

Burn does not stack intensity. Reapply refreshes duration. Bosses take Burn damage; they are not stunlocked by Burn.

### Skill2 — Hearthstep

- Wind-up: the body drops into a short forward lean, ember gathering at the feet.
- Active: a 10-stud ember lane along `aim`. The player travels that lane. Damage sits on the path.
- Trail: a 3 s burning strip on the floor, warmer than hostile gold, with a dashed edge so it reads as player-owned ground.
- Audio: a short hearth rush, then a low crackle while the trail lives.
- Hearthstep is a Flame skill. It is not Dodge. The trail is not a `CombatTell`.

### Skill3 — Pyre Ring

- Wind-up: both arms sweep outward, a 12-stud ring outline grows around the player.
- Active: one fire pulse fills the ring. Hit enemies take a short knockback pose (6 studs).
- The ring outline is a shape. Reduced-effects mode keeps the outline.
- Audio: a circular ember whoosh, distinct from `SentinelPulse` and `CantorHymn`.

### Ultimate — Ashen Verdict

- Aim: an 18-stud circle appears at the aim point.
- Delay: **1.0 s** ground tell on that circle, with a timed inner ring that closes over the 1.0 s. This is a **player** delay, drawn in ember orange-gold with a square-cut rim so it never looks like `CantorHymn` or `SentinelGlyph`.
- Detonation: one heavy fire column, then Burn motes on survivors.
- Audio: a rising hearth tone during the 1.0 s, then a single verdict strike.
- Ultimate cannot be cast during stun or defeat.

## Lightning starter kit

Fantasy: hit, leave, re-enter. Higher skill floor. Lightning identity lives in Arc Cuts and the four skills. Dodge and Parry stay the universal defensive tools.

D01 authors Lightning names, mana, cooldowns, damage, ranges, and the **0.24 s** Basic chain. D01 does **not** publish Lightning Basic wind-up, active-window, or arc numbers. This brief does not invent those combat clocks. Presentation follows the authored chain spacing and reach. G01 owns any later authored wind-up table after Joshua’s feel pass.

| Action | Name | Mana | CD | Effect (rank 0) |
|---|---|---|---|---|
| Basic 1 / 2 / 3 | Arc Cuts | 0 | 0.24 s chain | 9 / 11 / 16 damage; slightly faster, slightly shorter reach (7 studs) |
| Skill1 | Volt Dash | 16 | 4.5 s | 16-stud dash, 12 damage to enemies crossed, 0.12 s i-frames |
| Skill2 | Static Needle | 14 | 3.5 s | 28-stud line, 18 damage, brief 0.25 s interrupt on non-boss |
| Skill3 | Chain Flash | 26 | 9.0 s | Hit target plus up to 2 nearby enemies within 10 studs, 20 / 14 / 10 damage |
| Ultimate | Stormstride | 50 | 45 s | 4.0 s: move speed ×1.35, Basic chains add 6 bonus lightning damage, dodge cooldown ×0.70 |

Volt Dash is not a second Dodge. It has a shorter i-frame and a damage job. Dodge remains the universal defensive tool.

Player-owned Lightning color is cold white-violet. Hostile tells stay pale gold. A color-blind player still separates them by shape: Lightning uses thin angular cuts and straight travel lines; enemy tells use fans, rings, and crouch-plus-floor-line poses.

### Basic combo — Arc Cuts

Three-hit combo. Mana **0**. Earliest next Basic is **0.24 s** from accept. Reach **7** studs. Damage **9 / 11 / 16**.

Presentation:

- Hit 1: short right-to-left white-violet cut, compact and close to the body.
- Hit 2: short left-to-right cut, same reach, slightly brighter core.
- Hit 3: a forked burst that still stays inside the 7-stud reach. Heavier audio. The fork is the “combo finisher” read.
- A connected hit shows a small white-violet fleck on the enemy and a short HUD health tick from `EnemySnapshot`. A miss shows the cut and no enemy flash.
- Arc Cuts must look faster and shorter than Ember Cuts. The 0.24 s chain is the feel identity.

D01 does not restate a Lightning combo-reset window. Slice 0 Flame resets after **0.70 s** without a Basic. This brief does not invent a different Lightning reset.

### Skill1 — Volt Dash

**Volt Dash**: 16-stud dash, 12 damage to enemies crossed, **0.12 s** i-frames. Mana **16**. Cooldown **4.5 s**.

Presentation:

- Wind-up: the body coils along `aim`, a thin 16-stud travel line appears on the floor in white-violet, dashed, player-owned.
- Active: the player travels the 16-stud line. Enemies crossed flash once.
- I-frames last **0.12 s**, shorter than Dodge’s **0.22 s**. The silhouette thin lasts only that shorter window so players can see Volt Dash is the weaker evade.
- Audio: a dry electric snap at accept, then a short rush.
- The travel line is a straight dash lane. It is not a `StalkerLunge` tell: player lines are white-violet and dashed; Stalker lunge lines are pale gold and solid.

### Skill2 — Static Needle

**Static Needle**: 28-stud line, 18 damage, brief **0.25 s** interrupt on non-boss. Mana **14**. Cooldown **3.5 s**.

Presentation:

- Wind-up: one hand draws a needle of light back along the body, squared to `aim`.
- Active: a 28-stud white-violet line fires once. The line is thin, with a bright tip, readable on a phone screen.
- Non-boss interrupt: the target hitches for **0.25 s**. Pose: a short freeze-frame hitch, then resume. This is an interrupt, not a Parry stagger.
- Bosses take the 18 damage and skip the interrupt hitch. `HollowSentinel` must not look stunned by Static Needle.
- Audio: a high thin crack. Distinct from Arc Cuts.

### Skill3 — Chain Flash

**Chain Flash**: hit target plus up to 2 nearby enemies within **10** studs, **20 / 14 / 10** damage. Mana **26**. Cooldown **9.0 s**.

Presentation:

- Wind-up: both hands clap a compact arc at the primary target.
- Active: the primary target takes the first flash (**20**). A visible hop arc jumps to a second enemy within 10 studs (**14**), then a third (**10**) if one is in range.
- Hop arcs are jagged white-violet links, each lasting under 0.25 s, then returning to the VFX pool.
- If fewer than three valid targets exist, only the existing hops play. Presentation never invents a fourth target.
- Audio: one primary crack, then quieter hop ticks.

### Ultimate — Stormstride

**Stormstride**: **4.0 s**. Move speed ×**1.35**. Basic chains add **6** bonus lightning damage. Dodge cooldown ×**0.70**. Mana **50**. Cooldown **45 s**.

Presentation:

- Cast: a short self-centered white-violet ring, then a 4.0 s body aura of thin orbiting arcs.
- HUD: `activeStatuses` shows Stormstride. Dodge cooldown pip runs faster. A 4.0 s duration bar is required.
- Arc Cuts during Stormstride gain a brighter core so the +6 bonus hit is visible.
- Move speed ×1.35 reads as a longer stride and a light trail, still inside the player silhouette budget.
- Audio: a 4.0 s low electric bed, then a clean end tick. Mute-safe: the aura and HUD bar remain.
- Ultimate cannot be cast during stun or defeat.

### Lightning Dodge, Parry, and Block

Shared timings above. Lightning tint on the Dodge afterimage is white-violet. Parry ring and Block shield stay the shared gold-charcoal defensive language so defensive reads stay identical across powers.

## Frost starter kit

Fantasy: slow the fight and punish tells. Frost must not freeze bosses solid.

D01 authors Frost names, mana, cooldowns, damage, Chill rules, and the **0.30 s** Basic chain. D01 does **not** publish Frost Basic wind-up, active-window, or arc numbers. This brief does not invent those combat clocks.

| Action | Name | Mana | CD | Effect (rank 0) |
|---|---|---|---|---|
| Basic 1 / 2 / 3 | Rime Cuts | 0 | 0.30 s chain | 9 / 11 / 17 damage; each hit applies 1 Chill stack |
| Skill1 | Frost Bolt | 16 | 4.0 s | 26-stud bolt, 16 damage, +2 Chill |
| Skill2 | Rime Field | 24 | 9.0 s | 10-stud ground field for 4 s, 6 damage/s, +1 Chill/s while inside |
| Skill3 | Iceguard | 20 | 12.0 s | 4 s self ward: next hit damage ×0.50, attacker gains +2 Chill |
| Ultimate | Stillheart | 50 | 45 s | 16-stud nova, 30 damage, +3 Chill; non-bosses at 5 Chill freeze 1.25 s; bosses instead take 1.0 s slow (move ×0.60) and never freeze |

**Chill:** max **5** stacks, **4 s** duration, refresh on apply. Each stack: move speed **−6%**. At **5** stacks, non-boss enemies freeze **1.0 s**, then Chill clears. Bosses never freeze; at 5 stacks they slow as above and Chill drops to **2**.

### Chill readability

Chill is a status, not a second player attack.

Visual:

- Each stack adds one ice-white rime plate on the enemy’s shoulders or shield rim. Five plates is the freeze threshold.
- Plates are geometric (hex or shard), so stack count reads without relying on blue-versus-white hue.
- Duration refresh: plates pulse once, then the 4 s clock continues. Intensity does not hide the count.
- Non-boss freeze at 5 stacks: the enemy locks in a rime shell for **1.0 s**, then the shell cracks and Chill clears.
- `Stillheart` freeze on a non-boss already at 5 Chill lasts **1.25 s**.
- Boss at 5 stacks: no freeze shell. A slow band appears at the feet for the authored slow, Chill drops to 2 plates. `HollowSentinel` never freezes.

Audio:

- Soft ice tick on each stack apply.
- A clearer crack when a non-boss freezes.
- Boss 5-stack slow uses a dull grind, never the freeze crack.

HUD: enemy Chill count is readable as pips beside that enemy’s health. Color is support.

### Basic combo — Rime Cuts

Three-hit combo. Mana **0**. Earliest next Basic is **0.30 s** from accept. Damage **9 / 11 / 17**. Each hit applies **1** Chill stack.

Presentation:

- Hit 1: short rime swipe, one new Chill plate if the hit connects.
- Hit 2: reverse swipe, second plate on a connect.
- Hit 3: heavier rime burst, third plate on a connect, heavier audio.
- Misses apply no Chill. The swipe still plays.
- Rime Cuts must look slower and more deliberate than Arc Cuts. The 0.30 s chain is the feel identity.

D01 does not restate a Frost combo-reset window. This brief does not invent one.

### Skill1 — Frost Bolt

**Frost Bolt**: 26-stud bolt, 16 damage, **+2** Chill. Mana **16**. Cooldown **4.0 s**.

Presentation:

- Wind-up: both hands form a compact ice shard aimed along `aim`.
- Active: a readable bolt travels up to 26 studs. The bolt is a solid shard with a short ice trail, large enough to track on mobile.
- Hit: 16 damage plus two Chill plates.
- Audio: a cold whistle during travel, then a shard hit.
- Frost Bolt is a player projectile. `CantorBolt` is a hostile pale-gold mote. The two projectiles never share silhouette: Frost Bolt is a crystalline shard; CantorBolt is a round choir-mote with a gold rim.

### Skill2 — Rime Field

**Rime Field**: 10-stud ground field for **4 s**, **6** damage/s, **+1** Chill/s while inside. Mana **24**. Cooldown **9.0 s**.

Presentation:

- Placement: a 10-stud ice-white circle at the aim point, with a hexagonal inner lattice so the field reads as a shape.
- Lifetime: **4 s**. A timed rim thins as the field expires.
- Tick: each 1 s, enemies inside hitch slightly and gain one Chill plate.
- The field is player-owned ground. It uses ice-white lattice, never hostile pale gold. It must not look like `CantorHymn` or `WardenSlam`.
- Reduced-effects mode keeps the 10-stud outline and the lattice. Particles may thin.
- Audio: a low frost bed for 4 s, plus a tick on each Chill apply.

### Skill3 — Iceguard

**Iceguard**: **4 s** self ward. Next hit damage ×**0.50**. Attacker gains **+2** Chill. Mana **20**. Cooldown **12.0 s**.

Presentation:

- Cast: a close ice shell snaps around the player. `activeStatuses` shows Iceguard. A 4.0 s duration bar is required.
- Next hit: the shell cracks, health drops by the reduced amount, the attacker gains two Chill plates.
- If no hit arrives in 4 s, the shell fades with a quiet ice tick.
- Iceguard is a self ward. It is not Block and not Parry. The shell is ice-white and body-hugging. Block remains the frontal charcoal-gold shield plane.
- Audio: a glass-like ward onset, then a crack on the absorbed hit.

### Ultimate — Stillheart

**Stillheart**: 16-stud nova, 30 damage, **+3** Chill. Non-bosses at 5 Chill freeze **1.25 s**. Bosses instead take **1.0 s** slow (move ×**0.60**) and never freeze. Mana **50**. Cooldown **45 s**.

Presentation:

- Wind-up: the player plants, a 16-stud ice ring grows from the feet.
- Active: one nova pulse fills the ring. Survivors gain three Chill plates.
- Non-boss at 5 Chill after the nova: freeze shell for **1.25 s**.
- Boss at 5 Chill: slow band, move ×0.60 for **1.0 s**, Chill drops to 2. No freeze shell.
- Audio: a deep still tone, then ice shatter on frozen non-bosses.
- Ultimate cannot be cast during stun or defeat.

### Frost Dodge, Parry, and Block

Shared timings above. Frost tint on the Dodge afterimage is ice-white. Parry ring and Block shield stay the shared defensive language.

## AshCantor — ranged caster

Original ranged caster. Former choir-climber. Fights from **18–28** studs. Preferred range **22** studs. Punishes players who only chase. No gore.

Floor 1 equivalent values used by presentation: max health **45**, XP **16**, Gold credit **25**. Later floors use D01 scaling. Tell wind-ups do **not** shrink with floor.

`archetypeId` is `AshCantor`. `isBoss` is false.

### Silhouette

- Tall, narrow charcoal climber. Longer than a HollowStalker, lighter than a VaultWarden.
- Hollow chest cavity is smaller and dimmer than a Stalker’s hunt-glow.
- Hands are the read: long fingers, empty palms until a cast begins.
- A cracked choir-collar sits at the neck. It is costume, not a tell.
- Placeholder look: original ASCEND silhouette. No copied caster from other games.

Idle: weight centered, hands low, facing the player at preferred range. The dim chest light is **not** a tell.

Movement: keeps **18–28** studs when it can. Strafes along cover edges. Does not jump. If the player stays in melee for **2 s**, Cantor prefers `CantorRetreat`.

### Casting posture and projectile readability

Every attack publishes `CombatTell` with `sourceId`, `tellId`, `duration`, and `startedAt` (server time). Tells must be readable with audio muted. Color plus pose plus shape.

| tellId | Wind-up | Attack | Damage | Counterplay | Shape + silhouette + motion + audio |
|---|---|---|---|---|---|
| `CantorBolt` | **0.70 s**. Hands gather a pale gold mote. | Slow bolt, 28 studs | 14 | Strafe, Dodge, or close distance | Pose: both hands cup forward, torso squares to the target. Shape: a round mote grows between the palms, then a slow bolt with a visible head and a short tail. Motion: mote grows through the 0.70 s; the bolt travels slowly enough to strafe. Audio: a thin choirless inhale, then a dry mote release. |
| `CantorHymn` | **1.00 s**. Both arms rise, ring on the floor. | 8-stud circle at player feet after **0.35 s** | 20 | Leave the ring; Parry does not work on the delayed circle | Pose: both arms rise overhead, collar lifts. Shape: an 8-stud ring appears at the **player’s feet**, with a timed inner ring. Motion: arms stay raised through the 1.00 s; after the tell ends the circle holds **0.35 s**, then detonates. Audio: a hollow rising hymn with no lyric, then a dull floor burst. |
| `CantorRetreat` | **0.40 s**. No damage. | Backstep 10 studs if player is within 10 | 0 | Chase or use a ranged skill | Pose: shoulders turn, weight shifts back. Shape: no damage ring or mote. Motion: 10-stud backstep. Audio: a short cloth-and-ash scrape. HUD may show the retreat tell so the chase window is obvious. |

Cantor never uses Hymn twice in a row.

`CantorBolt` readability rules:

- The bolt is slow and large enough to see on a phone.
- Cover may break the bolt line. Cover may not hide the casting pose.
- The mote is pale gold with a dark outline. Shape is a sphere. Player Frost Bolt is a shard.

`CantorHymn` readability rules:

- The ring sits at the player’s feet, not at the Cantor’s feet.
- Parry is the wrong answer. Leaving the ring is the answer. Presentation must not flash a Parry-success cue if the player Parries the hymn.
- The **0.35 s** hold after the tell ends is part of the read. The inner ring keeps closing during that hold.
- Floor 2 pews, Floor 3 bridges, and Floor 4 galleries must leave the hymn ring visible.

### Stagger

Successful Parry staggers `AshCantor` for **0.80 s** when the Parry is valid. Cantor is not a Warden.

- Pose: arms drop, collar falls, knees buckle.
- Motion: a short hitch, then a held stagger idle.
- HUD: enemy health remains visible.

`CantorHymn` delayed circle is not a Parry target. A Parry during the hymn does not cancel the circle.

### Death

- Fade and ash burst. Hands go dark. Choir-collar cracks and dims.
- Body does not ragdoll into gore.
- Health bar leaves the living-enemy list when `EnemySnapshot` drops that `enemyId`.

## VaultWarden — heavy guardian

Original heavy guardian. Armored husk. Slow, readable, high commitment. Tests patience and Block. No gore.

Floor 1 equivalent values: max health **140**, move speed **9**, XP **28**, Gold credit **25**. Elite Gold **100** stays reserved for later elite variants. Tell wind-ups do **not** shrink with floor.

`archetypeId` is `VaultWarden`. `isBoss` is false.

### Silhouette

- Broad, heavy charcoal plate. Largest regular enemy. Shorter than `HollowSentinel`, wider than `AshCantor`.
- One arm carries a slab shield. The other carries a blunt vault-maul.
- Hollow chest is almost closed by plate. A thin slit of cold light remains, dimmer than a Stalker hunt-glow.
- Feet plant wide. Move speed **9** reads as a heavy stride, slower than HollowStalker **14** and player default **16**.
- Placeholder look: original ASCEND silhouette. No copied guardian from other games.

Idle: shield low, maul grounded, weight even. The chest slit is **not** a tell.

### Heavy guard and slam posture

| tellId | Wind-up | Attack | Damage | Counterplay | Shape + silhouette + motion + audio |
|---|---|---|---|---|---|
| `WardenSlam` | **0.95 s**. Weapon lifts, gold circle grows to 10 studs. | Ground slam | 24 | Leave the circle; Block reduces but does not negate | Pose: maul rises overhead, shield drops to the hip, knees bend. Shape: gold circle grows from the Warden’s feet to **10** studs through the 0.95 s. Motion: maul holds high until the circle finishes growing, then the slam. Audio: heavy stone lift, then a floor boom. |
| `WardenSweep` | **0.75 s**. Wide stance, horizontal glow. | 140° sweep, 9 studs | 18 | Dodge through or Parry | Pose: wide stance, maul draws across the body, shield opens. Shape: 140° floor fan in front of the Warden, growing through the 0.75 s. Motion: maul travels through the fan on the active sweep. Audio: a wide metal scrape, then a short cut. |
| `WardenGuard` | **0.50 s**. Shield up, no damage. | Frontal damage taken ×0.40 for 1.20 s | 0 | Flank or wait; do not dump Ultimate into Guard | Pose: shield snaps to a full frontal cover, maul tucks. Shape: a rectangular shield plane, not a damage circle. Motion: shield stays up for **1.20 s** after the 0.50 s raise. Audio: a heavy shield lock. HUD may show Guard so the flank window is obvious. |

The 10-stud slam circle must fit on Floor 3 bridges and the Floor 4 well. D02 asks for walkable width of at least 16 studs on those bridges.

### Parry negates damage and does not stagger Wardens

Warden cannot be staggered by Parry. A successful Parry still negates that hit and restores **8** mana.

This is the read the presentation must make obvious:

| Outcome | Stagger-eligible (`HollowStalker`, `AshCantor`) | `VaultWarden` |
|---|---|---|
| Parry success | Hit negated, **0.80 s** stagger pose, +8 mana | Hit negated, **no** stagger pose, Warden stays planted, +8 mana, shield or maul sparks |
| Parry fail | Player recover **0.35 s**, no i-frames | Same player recover |
| Block versus slam | Frontal damage ×0.50 | Same; slam is reduced, not negated |

Visual distinction:

- On Warden Parry success, the player ring still snaps shut and mana still ticks. Those two cues confirm the negate.
- The Warden does **not** fold, drop weapons, or enter the stagger idle used by Stalkers.
- A short spark on the shield or maul shows the blow was caught. The Warden’s feet stay planted.
- After a successful Parry, the Warden may immediately start `WardenGuard` or another tell if its AI chooses. The player must not wait for a stagger punish that will not come.
- Mute-safe: planted feet plus missing stagger pose plus mana tick.

`WardenSweep` remains Parry-legal if the player is facing. `WardenSlam` is a leave-the-circle or Block read. Block reduces slam damage and does not negate it.

### Death

- Plate cracks, chest slit goes out, fade and ash burst. Shield and maul fall as inert props, then fade.
- No gore.
- Health bar leaves the living-enemy list when `EnemySnapshot` drops that `enemyId`.

## HollowSentinel pointer

`HollowSentinel` look, three-phase escalation, and exact D01 `tellId`s stay in the D02 Slice 0 visual brief. Floor 5 arena language stays in [MILESTONE_1_FLOOR_VARIATIONS.md](MILESTONE_1_FLOOR_VARIATIONS.md). This brief adds only the three-power interaction notes:

- Lightning `Static Needle` interrupt does not hitch the boss.
- Frost Chill never freezes the boss. At 5 stacks the boss slows and Chill drops to 2.
- `Stillheart` on the boss uses the **1.0 s** slow (move ×**0.60**), never the **1.25 s** freeze.
- Boss tells remain readable at reduced effects. Glyphs use shape plus a timed ring.

## Floor 2–5 telegraph readability

D02 Floor variations already name the rooms. This brief adds the combat-read requirements those rooms must support once Lightning, Frost, `AshCantor`, and `VaultWarden` are present.

| Floor | Name | Presentation must keep readable |
|---|---|---|
| 1 | Cinder Landing | Slice 0 Stalker tells; all three powers’ Basics and defensives |
| 2 | Muted Nave | `CantorBolt` travel, `CantorHymn` ring at player feet, Stalker tells in the aisle |
| 3 | Reliquary Span | Two Cantor hymns, `WardenSlam` 10-stud circle, `WardenGuard` shield plane, `WardenSweep` 140° fan |
| 4 | Hollow Choir | Mixed tells from well and galleries; Chill pips; Lightning hop arcs |
| 5 | Sentinel Well | Boss phase tells; Frost boss-slow; Lightning no-interrupt on boss |

Between floors: **4 s** cleared banner, then the next arena. No merchant. No permanent checkpoint.

Cover never fully hides a tell pose. Lighting keeps hostile pale-gold shapes visible. Player Lightning, Frost, and Flame stay body-attached or player-owned ground, distinct from enemy tells.

## Non-Color-Only Accessibility & Readability

Timing cues cannot rely on color alone. Every damaging tell and every player skill uses **shape + silhouette + motion + audio**. Color is allowed as support. This section covers Lightning, Frost, Flame, and all enemy tells for colorblind players and for mobile screens.

### Telegraph stack

For each damaging `tellId`:

1. **Silhouette / pose** — the body changes before damage.
2. **Shape** — fan, line, ring, circle, mote, or shield plane, matching the authored arc and reach.
3. **Ground decal** — the shape sits on the floor when the attack occupies space the player must leave or respect.
4. **Motion** — the shape grows or the body commits across the published `duration`.
5. **Audio** — a distinct onset. Mute must still leave 1–4 intact.
6. **HUD** — active tell: which enemy, which `tellId`, remaining wind-up, from `CombatTell.startedAt` and `duration` plus server time.

`CombatTell.duration` is the wind-up the HUD counts down. Presentation clocks follow `startedAt`, not a client guess.

Recover, Guard, and Retreat tells use pose and a missing damage shape so the player can tell “safe to punish or flank” from “about to hit”.

### Distinct shapes by source

| Source | Primary shapes | Must not look like |
|---|---|---|
| Flame player | Cone, ring, ember lane, delayed ember circle with square-cut rim | Hostile pale-gold fans and rings |
| Lightning player | Angular cut, dashed travel line, thin needle line, hop arcs | `StalkerLunge` solid gold line |
| Frost player | Shard bolt, hexagonal field lattice, body shell, nova ring | `CantorBolt` round mote; `CantorHymn` gold ring |
| `HollowStalker` | 90° fan; crouch + straight lunge line | Player dashes |
| `AshCantor` | Growing palm mote + slow bolt; overhead arms + ring at **player** feet | Frost Bolt; Rime Field |
| `VaultWarden` | Growing 10-stud slam circle; 140° sweep fan; rectangular Guard plane | Pyre Ring; Iceguard shell |
| `HollowSentinel` | 120° cleave fan; 14-stud pulse ring; delayed glyph circle; 18-stud rush lane | Player ultimates |

### Distinct silhouettes

| Actor | Silhouette read at a glance |
|---|---|
| Player | Human climber, power VFX attached to hands, feet, or a short aura |
| `HollowStalker` | Tall charcoal hunter, open hollow chest glow |
| `AshCantor` | Tall narrow caster, long hands, choir-collar |
| `VaultWarden` | Broad plated guardian, slab shield + maul |
| `HollowSentinel` | Tallest and broadest, ceremonial bar, vertical chest slit |

On a phone in landscape, these five silhouettes must remain separable at Floor 4 mix distance.

### Motion rhythms

| Read | Rhythm |
|---|---|
| `StalkerSwipe` | Lean back 0.55 s, then a fast fan swipe |
| `StalkerLunge` | Crouch 0.80 s while the line draws, then a 0.28 s rush |
| `CantorBolt` | Hands cup 0.70 s, then a **slow** bolt |
| `CantorHymn` | Arms rise 1.00 s, circle holds 0.35 s, then burst |
| `WardenSlam` | Maul high 0.95 s while the circle grows, then boom |
| `WardenSweep` | Wide stance 0.75 s, then a heavy horizontal cut |
| `WardenGuard` | Shield up 0.50 s, hold 1.20 s, no damage shape |
| Arc Cuts | Fast 0.24 s chain, short 7-stud cuts |
| Rime Cuts | Slower 0.30 s chain, Chill plates accumulate |
| Ember Cuts | Slice 0 0.28 s chain, wider third hit |

Faster player chains never reuse enemy wind-up rhythms. A 0.24 s Arc Cut must not look like a 0.55 s swipe.

### Audio cues

Each damaging tell has a distinct onset. Player skills have distinct onsets. Mute-safe visuals remain mandatory.

| Cue family | Examples |
|---|---|
| Stalker | Hollow scrape; low inhale + dry rush; spent exhale |
| Cantor | Thin inhale + mote release; hollow hymn + floor burst; backstep scrape |
| Warden | Stone lift + boom; wide scrape; shield lock |
| Flame | Ember tick; hearth rush; verdict strike |
| Lightning | Dry snap; thin crack; hop ticks; Stormstride bed |
| Frost | Ice tick; shard whistle; field bed; freeze crack; boss slow grind |
| Defense | Parry confirm; Parry fail; Block flash; 0-mana break |

Do not use red-versus-green as the only success/fail pair. Parry success versus Warden uses planted feet, not a green flash.

### Colorblind and contrast rules

- Hostile tell shapes are pale gold on charcoal, with a dark outline.
- Player Flame is warmer and body-attached.
- Player Lightning is white-violet and angular.
- Player Frost is ice-white and geometric.
- Chill stack count is plates and pips, not a blue meter alone.
- Contrast must hold on charcoal / purple / gold.
- Reduced-effects mode keeps shapes, poses, pips, and timings.

### Mobile screen rules

- Tell shapes stay large enough to read on a phone in landscape.
- `CantorBolt` heads stay visible against nave and choir floors.
- `CantorHymn` rings stay visible under the player’s feet even when the camera is close.
- Chill pips sit beside enemy health, inside the safe area.
- HUD health, mana, and cooldowns stay inside the safe area. The text tell timer stays hidden; tells read from pose and floor shape.
- No timing cue may exist only as a color change on a tiny icon.
- Lightning hop arcs and Frost bolts must remain visible when three enemies overlap on Floor 4.

### ActionRejected feedback

Rejected combat actions send rate-limited `ActionRejected` with `actionId`, `ActionRejectReason`, and `requestId` only when the client supplied a valid one. D01 C02: at most **4** `ActionRejected` events per second per player. Drop extras. Combat action accept limit stays **8/s**.

Show a short, non-spammy local reason. Do not queue a backlog of toasts.

| Reason | Player-facing read |
|---|---|
| `Invalid` | The action could not be read. No swing. |
| `Unavailable` | That skill is locked. |
| `Conflict` | Another action is already occupying the body. |
| `Duplicate` | Repeat request ignored. |
| `Cooldown` | The matching HUD cooldown is still running. |
| `InsufficientMana` | Mana bar flashes; the action does not start. |
| `Dead` | No combat actions. Defeat presentation owns the screen. |
| `WrongPhase` | Sanctuary, Defeat, Cleared, Conquest, or another non-combat phase. |
| `RateLimited` | Too many actions. No extra hits. |

`ChoosePower` and `StartRun` failures use `RequestRejected` with `{ request: "ChoosePower" | "StartRun", reason }` (D01 C12). They must not overload `ActionRejected.actionId`.

### Mobile and controller ergonomics

Keyboard, touch, and controller must all be able to Basic, Dodge, Parry, Block, Skill1, Skill2, Skill3, and Ultimate on the chosen power.

| Action | Keyboard (proposal) | Controller (proposal) | Touch (proposal) |
|---|---|---|---|
| Basic | Mouse / key | Face button | Large right-side tap |
| Dodge | Key + move vector | Shoulder or face + stick | Dedicated button; aim from move stick, facing if near zero |
| Parry | Tap | Tap, not hold | Distinct tap target, not shared with Block |
| Block | Hold | Hold | Hold on a separate target; release on lift |
| Skill1 | Key | Face button | Separate tap |
| Skill2 | Key | Face button | Separate tap |
| Skill3 | Key | Face button | Separate tap |
| Ultimate | Key | Chord or dedicated | Separate tap, harder to fat-finger |

Rules:

- Parry and Block are never the same control.
- Hold-to-block must work if the thumb stays down.
- Dodge aim uses the move vector; a near-zero stick still Dodges along server facing.
- Touch targets stay large enough for a phone in landscape.
- Controller camera must keep the active tell shape on screen during a lunge, bolt, or rush.
- Skill2 / Skill3 / Ultimate on touch must not sit on top of Parry or Block.

Input bindings in this table are proposals for U01, not approved remaps.

## Performance-Conscious Roblox Asset & Budget

Targets below stay inside D02’s Slice 0 Roblox mobile asset/VFX performance budgets. They are **D03 proposals**. They are not measured Studio results. Mobile and low-end devices own the budget. PC may use the high column. Reduced-effects mode uses the low column even on PC.

D02 Floor 1 caps remain the ceiling unless a later measured device pass raises them:

| Budget | Sanctuary | Combat arena (Floors 1–5) | Notes |
|---|---|---|---|
| BaseParts (approx.) | ≤ 180 | ≤ 280 | Greybox first. Floor 2–5 reuse charcoal modules. |
| MeshParts | ≤ 24 | ≤ 40 | Prefer reusable modules. |
| Triangle count, visible | ≤ 25k | ≤ 45k | Count the arena plus living enemies plus the player. |
| Unique textures | ≤ 8 | ≤ 12 | Shared charcoal / gold / purple atlas. |
| Dynamic lights with shadows | 0–1 | 1 | Arena shadows off on mobile. |
| Dynamic lights without shadows | ≤ 3 | ≤ 4 | Chest glows may be neon parts or unshadowed lights. |
| ParticleEmitters alive at once | ≤ 6 | ≤ 12 | Includes Burn, Chill plates as parts, Stormstride aura. |
| Beams / Trails | ≤ 2 | ≤ 4 | Lunge, bolt, Volt Dash, Static Needle: pick parts or beams, stay ≤ 4. |
| Client-only VFX pool size | 8 | 16 | Precreate; do not Instance.new during a combo. |

Floor 4 is the densest regular fight: 2 HollowStalker + 2 AshCantor + 1 VaultWarden. Stay inside the arena column. If Chill plates, hymn rings, and hop arcs would exceed emitter or beam caps, convert Chill plates and tell shapes to cheap parts first.

### Character and enemy budgets

| Asset | Triangles | Notes |
|---|---|---|
| Player | ≤ 4k | Power VFX are particles and short parts, not extra body meshes. |
| HollowStalker | ≤ 3.5k | D02 cap. |
| AshCantor | ≤ 3.5k | Hands and collar stay in the same budget as Stalker. |
| VaultWarden | ≤ 5k | Shield and maul included. Still one readable silhouette. |
| HollowSentinel | ≤ 8k | D02 cap. |
| Keeper marker | ≤ 1.5k | Non-combat. |

### VFX rules

- Tell shapes are cheap parts, decals, or beams with a lifetime tied to `CombatTell.duration`.
- Hit sparks last under 0.25 s and return to the pool.
- Burn uses one emitter per burning enemy, rate-limited.
- Chill uses plates and pips first. Freeze shell is one pooled mesh or part group, disabled in reduced-effects except for a static rime decal plus the freeze pose.
- Rime Field keeps the 10-stud outline in reduced-effects.
- Stormstride aura thins to a HUD bar plus a short trail in reduced-effects.
- Death ash or ice-dust is one pooled burst.
- No full-screen distortion. No persistent lightning or frost on the whole arena.

### Audio rules

- One tell onset per `tellId`, one hit confirm per power, one player-hurt, one death, one Sanctuary bed.
- Pool Sound instances. Do not spawn a new Sound per Basic hit without reuse.
- 3D tell audio helps. Mute-safe visuals remain mandatory.

### Client presentation rules

- Clients display `StateChanged`, `RunChanged`, `CombatTell`, and `ActionRejected` only. `RequestRejected` follows D01 C12 when that path is present.
- VFX never apply damage, grant XP, or decide a clear.
- If a snapshot is missed, D01 C13 `RequestSnapshot` recovery applies. The client still must not invent state.

## Slice 0 Combat-Feel Rulings Addendum

These four rulings were recorded by Grok Bot on Issue #7 in answer to Claude’s G01 PR 1 questions at commit `76bea1b` ([design answers](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8115576018), answering [G01 checkpoint](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8115526364)). They are G01 / U01 reference for Slice 0 feel. They do **not** edit [API_CONTRACTS.md](API_CONTRACTS.md), D01 balance tables, or C16.

1. **Dodge, Parry, and Block may cancel an attack in progress.** Basic and Cinder Sweep wait for the current attack to finish. Defensive cancels keep combat responsive. Presentation: a cancel drops the swing VFX immediately and plays the defensive pose.
2. **Disallow starting attacks during an active dodge dash.** This prevents stacking dodge i-frames with attack damage. Presentation: Basic and skills reject with `Conflict` while `isDodging` is true. The dash afterimage stays a defensive read.
3. **Parry requires frontal facing** (same frontal arc as Block) so Parry matches the Lunge row (“Parry if facing”). Presentation: the Parry ring sits in the frontal guard arc. A rear hit during the window is a fail or a miss of the Parry, not a success. Positioning matters in multi-enemy waves.
4. **Keep the approved C16 8/s rate cap on Block releases.** A release over the cap can be refused and Block can stay up. Flag tap-block feel as a Studio playtest check. Do not change contracts pre-playtest. If tap-blocking causes a stuck-block feel in testing, propose a contract amendment then.

These rulings apply to Flame in Slice 0 and to Lightning and Frost when those kits ship. Volt Dash is a skill, not Dodge; ruling 2 names the dodge dash.

Playtest rows for these rulings live in [MILESTONE_1_PLAYTEST_MATRIX.md](MILESTONE_1_PLAYTEST_MATRIX.md) and should also be run on Slice 0 when G01 combat is integrated.

## Out of scope

- Changing any D01 number, `tellId`, XP/Gold total, or contract
- Editing D02 documents, TASKS.md, A01 decisions, or Luau
- Shop, cosmetics, Soul Shards, Ascension Crystals
- Live DataStores, purchases, co-op
- Hollow Guardian, 25-floor realm, skill trees, gear
- New damaging hazards

Playtest steps live in [MILESTONE_1_PLAYTEST_MATRIX.md](MILESTONE_1_PLAYTEST_MATRIX.md). Floor 2–5 rooms live in [MILESTONE_1_FLOOR_VARIATIONS.md](MILESTONE_1_FLOOR_VARIATIONS.md).

## Known limitations

- Proposal only. No Studio playtest has been run for this brief.
- Greybox art and audio are placeholders until original assets exist.
- Lightning and Frost Basic wind-up / active-window / arc numbers are unpublished in D01. This brief does not invent them.
- Combo-reset windows for Arc Cuts and Rime Cuts are unpublished in D01. This brief does not invent them.
- Input bindings in the ergonomics table are proposals for U01, not approved remaps.
- Performance numbers are target budgets, not measured frame times.
- The four combat-feel rulings are Grok Bot design answers on Issue #7. Joshua may override them. They are not contract edits.
- D01 C12, C13, and C16 presentation paths depend on the matching handlers. C16 types and the server field check are on `main` at `33337be`; Block press/release wiring is still a later integration step.
