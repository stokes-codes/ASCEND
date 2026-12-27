# Milestone 1 — Floor 2–5 environment and pacing variations (D02 proposal)

Status: **D02 proposal**. Not approved. Not implemented. No Studio playtest has been run.

This document proposes distinct Floor 2–5 spaces for the five-floor prototype. It sits on top of [MILESTONE_1_FIVE_FLOOR.md](MILESTONE_1_FIVE_FLOOR.md). It does **not** change encounter lists, archetypes, `tellId` values, balance formulas, XP, Gold, or contracts.

[GAME_DESIGN.md](GAME_DESIGN.md) remains the long-term design source of truth. [ECONOMY.md](ECONOMY.md) remains the fair-monetization rule set. [API_CONTRACTS.md](API_CONTRACTS.md) remains the interface contract. Floor 1 look and Slice 0 tells stay in [SLICE_0_VERTICAL_SLICE.md](SLICE_0_VERTICAL_SLICE.md) and [SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md](SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md).

If a number in this file ever disagrees with Milestone 1, the Milestone 1 table wins.

## Purpose

Milestone 1 already names the floors and their teaching jobs:

| Floor | Name | Encounters | Teaching job |
|---|---|---|---|
| 1 | Cinder Landing | 4 HollowStalker (Slice 0 waves) | Combo, dodge, parry, tells |
| 2 | Muted Nave | 3 HollowStalker + 1 AshCantor | Close the caster; do not tunnel the pursuers |
| 3 | Reliquary Span | 2 AshCantor + 1 VaultWarden | Guard windows, delayed hymns, spacing |
| 4 | Hollow Choir | 2 HollowStalker + 2 AshCantor + 1 VaultWarden | Mixed pressure, target priority |
| 5 | Sentinel Well | HollowSentinel test boss | Phase reads, no checkpoint |

The repetition risk in Milestone 1 is that five floors feel samey. Each floor must introduce one new read. This brief gives each later floor a different room, light, cover, and pace so that new read is spatial, not only a health bump.

Between floors: **4 s** cleared banner, then the next arena. No merchant in Milestone 1. Sanctuary remains the death and conquest return. No permanent checkpoint. Floor 5 boss is a test encounter, not the realm boss Hollow Guardian.

Encounter IDs are server-issued, stable for the run, and copied into `RunChanged.encounterId`. Layouts stay authored. Seeded spawn offsets are allowed. Procedural templates wait until after the first vertical slice.

## Rules this brief will not break

- Approved D01 balance values stay. This file copies them; it does not retune them.
- Tell wind-ups do **not** shrink with floor, except HollowSentinel phase 3 as authored.
- Regular enemies use floor scaling. HollowSentinel does **not**.
- Gold credits are not floor-scaled. Kills do not drip Gold during the fight.
- A full five-floor clear, first time, grants **407 XP** and **365 Gold**. 407 XP reaches **level 6** with 42 XP into that level.
- All progression stays earnable without purchases.
- Milestone 1 has **no shop**. Cosmetic or shop tie-ins, if Joshua later wants them, stay fixed-price and transparent. Paid randomized rewards are strictly out of scope.
- No purchase prompt on death or conquest.
- Soul Shards and Ascension Crystals stay out of this prototype.

## Shared prototype language

Palette stays charcoal, purple, and gold. Hostile tells keep shape + silhouette + audio + motion. Reduced-effects mode may thin particles; tell shapes and timings stay.

Cover never fully hides a tell pose. A pillar may break a bolt line. It may not swallow an `AshCantor` or a `VaultWarden` silhouette.

Hazards in this prototype are **framing**, not new damage systems. If a later implementation wants a damaging hazard, that is a new design proposal and needs Joshua’s approval. Until then, pits, lava, and unseen fall damage stay out. Milestone 1 floors remain readable combat rooms.

Placeholder greybox is acceptable. Original layouts only.

## Floor 1 reminder — Cinder Landing

Floor 1 is already specified: rectangular arena about 80×60 studs, two low pillars, south-gate entry, encounter `F1-Stalkers`, four HollowStalkers in two waves. This brief does not restyle Floor 1 beyond the Slice 0 visual brief.

Floor 1 clear: **48 XP**, **40 Gold**.

## Floor 2 — Muted Nave

**Encounters (unchanged):** 3 HollowStalker + 1 AshCantor.  
**Teaching job (unchanged):** Close the caster; do not tunnel the pursuers.

### Environment

A long nave of the Forgotten Depths: broken pew-stones, a collapsed aisle, and a far dais. The room is about **96×52 studs**, longer than Floor 1 and narrower, so the AshCantor can hold preferred range without leaving the fight.

The nave is “muted” because the old choir stones are cracked and the air feels thick. Sound is duller than Cinder Landing. That is atmosphere. Tells still have distinct onsets.

### Lighting and atmosphere

- Cooler purple fill than Floor 1. Gold appears as thin aisle inlay, not as a wash.
- The dais is slightly brighter so the AshCantor’s preferred perch reads from the south entry.
- HollowStalker chest glows stay the warm hunt-light. Cantor hand-motes are pale gold and smaller.
- No strobe. No fog thick enough to hide `CantorBolt`.

### Arena geometry, cover, and hazard framing

- South entry, long axis north.
- Two rows of low broken pews. They break line of sight at waist height and leave heads and tells visible.
- One collapsed column on the east aisle, a wider LOS break than Floor 1’s pillars.
- The dais is a 2-stud rise, not a cliff. Players can walk up. No fall damage.
- Hazard framing: cracked floor plates that look thin. They are solid. They teach “watch the floor” before Floor 5 glyphs, without adding a new damage source.

### Encounter pacing (presentation only)

Spawn proposal, still 3 HollowStalker + 1 AshCantor:

- Wave A: 2 HollowStalker in the near aisle.
- Wave B: 1 HollowStalker + 1 AshCantor on the dais, when both Wave A Stalkers are dead **or** after 8 seconds, whichever comes first.

This copies Floor 1’s “second group when the first is dead or after 8 seconds” cadence so clear rules stay familiar. Floor clear still waits until the last authored wave has spawned **and** every encounter enemy is dead, including Burn or other delayed kills. `GetAliveCount == 0` between waves is not a clear.

AshCantor fights from **18–28** studs, preferred range **22** studs. The long nave exists so that range is honest.

HollowStalker tells stay the Slice 0 set: `StalkerSwipe` **0.55 s**, `StalkerLunge` **0.80 s**, `StalkerRecover` **0.45 s**. Wind-ups do not shrink on Floor 2.

### Reads the room must support

| tellId | Wind-up | Attack | Floor 1 equivalent damage | Counterplay |
|---|---|---|---|---|
| `CantorBolt` | 0.70 s. Hands gather a pale gold mote. | Slow bolt, 28 studs | 14 | Strafe, Dodge, or close distance |
| `CantorHymn` | 1.00 s. Both arms rise, ring on the floor. | 8-stud circle at player feet after 0.35 s | 20 | Leave the ring; Parry does not work on the delayed circle |
| `CantorRetreat` | 0.40 s. No damage. | Backstep 10 studs if player is within 10 | 0 | Chase or use a ranged skill |

Cantor never uses Hymn twice in a row. If the player stays in melee for 2 s, Cantor prefers Retreat.

Pews must not hide the hymn ring. The ring is a floor shape.

### Floor 2 scaled values (copied from D01 formulas)

`f = 2`. Health ×1.12, damage ×1.08, XP ×1.10. Gold credits unchanged.

| Archetype | Health | Damage | XP | Gold credit |
|---|---|---|---|---|
| HollowStalker | round(60 × 1.12) = 67 | Swipe round(12 × 1.08) = 13; Lunge round(18 × 1.08) = 19 | round(12 × 1.10) = 13 | 10 |
| AshCantor | round(45 × 1.12) = 50 | Bolt round(14 × 1.08) = 15; Hymn round(20 × 1.08) = 22 | round(16 × 1.10) = 18 | 25 |

Floor 2 clear: 3×13 + 18 = **57 XP**, 3×10 + 25 = **55 Gold**.

## Floor 3 — Reliquary Span

**Encounters (unchanged):** 2 AshCantor + 1 VaultWarden.  
**Teaching job (unchanged):** Guard windows, delayed hymns, spacing.

### Environment

A stone span over a dark reliquary shaft. The walkable floor is a **72×72** stud cross of bridges and a central dais. The shaft is visual depth only: invisible walls keep the player on the span. No pits.

Reliquary niches in the walls hold empty stone biers. They are set dressing. No loot chests in Milestone 1.

### Lighting and atmosphere

- Darker than the nave. The shaft below is near-black purple.
- Gold appears on the Warden’s authored tell shapes and on thin bridge rails, so the eye learns “gold line on stone = read this.”
- Cantor dais lights stay local. Two Cantors must remain distinguishable by position, not by two competing color codes.
- VaultWarden silhouette is the largest mass in the room. Lighting should rim the shield and weapon so `WardenGuard` and `WardenSlam` poses read at a glance.

### Arena geometry, cover, and hazard framing

- Four short bridges meet at the center dais.
- Each bridge is wide enough for a 140° `WardenSweep` to still be dodgeable.
- Low reliquary posts on the dais corners break bolts without hiding the Warden.
- Hazard framing: the shaft looks lethal. It is not. Players who back up to “the edge” still have floor. This keeps spacing honest without adding fall deaths the contracts do not describe.

### Encounter pacing (presentation only)

- Both AshCantors start on opposite bridge ends, already near preferred range.
- VaultWarden starts on the center dais.
- No second wave required. All three are the authored encounter. If a later owner wants a delayed Warden entrance, that is a pacing proposal only and must not change the enemy list or rewards.

The fight should open as a spacing problem: close one Cantor, respect the other hymn, and do not dump damage into `WardenGuard`.

### Reads the room must support

AshCantor tells as on Floor 2, using Floor 3 scaled damage.

| tellId | Wind-up | Attack | Floor 1 equivalent damage | Counterplay |
|---|---|---|---|---|
| `WardenSlam` | 0.95 s. Weapon lifts, gold circle grows to 10 studs. | Ground slam | 24 | Leave the circle; Block reduces but does not negate |
| `WardenSweep` | 0.75 s. Wide stance, horizontal glow. | 140° sweep, 9 studs | 18 | Dodge through or Parry |
| `WardenGuard` | 0.50 s. Shield up, no damage. | Frontal damage taken ×0.40 for 1.20 s | 0 | Flank or wait; do not dump Ultimate into Guard |

Warden cannot be staggered by Parry. A successful Parry still negates that hit and restores mana. Move speed **9**. Floor 1 equivalent health **140**.

The 10-stud slam circle must fit on the dais and on a bridge. Bridges narrower than that circle would make the tell unfair. Keep walkable width at least 16 studs.

### Floor 3 scaled values (copied from D01 formulas)

`f = 3`. Health ×1.24, damage ×1.16, XP ×1.20. Gold credits unchanged.

| Archetype | Health | Damage | XP | Gold credit |
|---|---|---|---|---|
| AshCantor | round(45 × 1.24) = 56 | Bolt round(14 × 1.16) = 16; Hymn round(20 × 1.16) = 23 | round(16 × 1.20) = 19 | 25 |
| VaultWarden | round(140 × 1.24) = 174 | Slam round(24 × 1.16) = 28; Sweep round(18 × 1.16) = 21 | round(28 × 1.20) = 34 | 25 |

Floor 3 clear: 2×19 + 34 = **72 XP**, 2×25 + 25 = **75 Gold**.

## Floor 4 — Hollow Choir

**Encounters (unchanged):** 2 HollowStalker + 2 AshCantor + 1 VaultWarden.  
**Teaching job (unchanged):** Mixed pressure, target priority.

### Environment

A circular choir well, about **84** studs across, with a sunken center and two raised side galleries. The center is walkable. The galleries are 3 studs up, reached by short ramps, not jumps. No pits.

This is the first room that asks the player to look in more than one direction at once. The architecture is the lesson.

### Lighting and atmosphere

- Darkest regular floor. Purple in the well, charcoal on the galleries.
- Each gallery has a small gold choir-rail so Cantor perches read from the center.
- Stalker hunt-glow is the warm moving light in the well.
- Warden remains the largest silhouette, usually in the center so slam circles have room.
- Keep the floor light enough that `CantorHymn` rings and `WardenSlam` circles stay visible.

### Arena geometry, cover, and hazard framing

- Center well: open, good for Dodge lanes.
- Two galleries: Cantor preferred range if the player stays in the well.
- Four squat choir stones in the well, staggered, so a bolt can be broken without creating a safe AFK corner.
- Ramps are wide. Getting knocked toward a ramp must not become a stun-lock on geometry.
- Hazard framing: gallery edges have a low rail. Players can drop down. There is no fall damage. The rail exists so the camera does not lose the player over a black shaft.

### Encounter pacing (presentation only)

- Wave A: 2 HollowStalker in the well.
- Wave B: 2 AshCantor on opposite galleries + 1 VaultWarden in the well, when both Wave A Stalkers are dead **or** after 8 seconds, whichever comes first.

Same wave-clear rule as Floor 1 and the Floor 2 proposal: no clear on a between-wave zero, and no clear until the last authored wave has spawned and every enemy is dead.

HollowStalker tells remain `StalkerSwipe` **0.55 s**, `StalkerLunge` **0.80 s**, and `StalkerRecover` **0.45 s**. Cantor and Warden tells remain the Milestone 1 IDs and wind-ups. Floor 4 changes spacing and mix, not tell clocks.

Target priority the room should make obvious:

1. Do not ignore a Cantor hymn while chasing a Stalker.
2. Do not stand in a Warden slam because a bolt is in the air.
3. After `WardenGuard`, look for the flank instead of tunneling the shield.

### Floor 4 scaled values (copied from D01 formulas)

`f = 4`. Health ×1.36, damage ×1.24, XP ×1.30. Gold credits unchanged.

| Archetype | Health | Damage | XP | Gold credit |
|---|---|---|---|---|
| HollowStalker | round(60 × 1.36) = 82 | Swipe round(12 × 1.24) = 15; Lunge round(18 × 1.24) = 22 | round(12 × 1.30) = 16 | 10 |
| AshCantor | round(45 × 1.36) = 61 | Bolt round(14 × 1.24) = 17; Hymn round(20 × 1.24) = 25 | round(16 × 1.30) = 21 | 25 |
| VaultWarden | round(140 × 1.36) = 190 | Slam round(24 × 1.24) = 30; Sweep round(18 × 1.24) = 22 | round(28 × 1.30) = 36 | 25 |

Floor 4 clear: 2×16 + 2×21 + 36 = **110 XP**, 2×10 + 2×25 + 25 = **95 Gold**.

A wipe on Floor 4 still leaves Floor 1–3 earnings. Current floor rewards are lost. Earlier cleared floors this run stay.

## Floor 5 — Sentinel Well

**Encounters (unchanged):** HollowSentinel test boss.  
**Teaching job (unchanged):** Phase reads, no checkpoint.

Original test boss. Not a permanent floor-5 story boss. Three phases. Defeat returns to Sanctuary. Victory sets run phase `Conquest` and returns to Sanctuary. **No permanent checkpoint.**

### Authored boss values (not floor-scaled)

| Stat | Value |
|---|---|
| Max health | 900 |
| Arena | 90×90 studs, four pillars |
| XP on defeat | 120 |
| Gold on defeat | 100 |
| Permanent checkpoint | none |

Do not apply `enemyHealth(5)` or `enemyXp(5)` to the boss. `RunChanged.boss` carries `name = "HollowSentinel"`, health, and max health. `isBoss = true` on its enemy snapshot.

### Environment

A square well, **90×90** studs, four pillars as authored. The floor is a single readable plate. Walls are high charcoal with a thin gold well-rim. The player enters from the south after the 4 s Floor 4 banner.

No adds. No merchant. No checkpoint shrine. The room is the boss.

### Lighting and atmosphere

- Phase 1: cold, even light. Chest slit dim. Floor clean.
- Phase 2: chest slit brightens. Floor language gains ring motifs so `SentinelGlyph` belongs to the room.
- Phase 3: slit pulses on tell onset. Rush lanes between pillars stay readable.
- Phase transition: **1.50 s** invulnerable kneel, no damage dealt, HUD phase pip updates.

Lighting never replaces tell shapes. Glyphs use shape plus a timed ring, not color alone.

### Arena geometry, cover, and hazard framing

- Four pillars at the authored count. They break `SentinelRush` lines and give phase-3 reposition, without hiding the boss bar fight.
- Pillars are thick enough to read as cover and thin enough that a 14-stud `SentinelPulse` still matters if the player hugs the boss.
- Hazard framing: a dry well-rim channel around the edge. It is walkable. It is not a kill plane.
- Keep 18-stud rush lanes open between pillars so `SentinelRush` has a fair line.

### Phases and tells (unchanged)

| Phase | Health | Duration target | Pattern |
|---|---|---|---|
| 1 | 100%–66% | ~45–70 s | Single tells, generous recover |
| 2 | 66%–33% | ~45–70 s | Adds a delayed floor glyph; shorter recover |
| 3 | 33%–0% | ~40–65 s | Faster tells, one punishable overcommit |

**Phase 1 tells**

| tellId | Wind-up | Effect | Damage |
|---|---|---|---|
| `SentinelCleave` | 0.80 s | Frontal 120° cleave, 12 studs | 20 |
| `SentinelPulse` | 1.10 s | 14-stud ring around boss | 22 |
| `SentinelRecover` | 0.90 s | none | 0 |

**Phase 2 adds**

| tellId | Wind-up | Effect | Damage |
|---|---|---|---|
| `SentinelGlyph` | 1.20 s | 10-stud circle at player position, detonates 0.50 s after tell ends | 24 |
| Recover shortens to 0.65 s | | | |

**Phase 3 adds**

| tellId | Wind-up | Effect | Damage |
|---|---|---|---|
| `SentinelRush` | 0.70 s | 18-stud rush | 26 |
| Cleave wind-up shortens to 0.60 s | | | |
| After Rush, 1.10 s overcommit recover (punish window) | | | |

Tell wind-ups do not shrink with floor, except the authored phase 3 cleave change.

Look and telegraph presentation for HollowSentinel is expanded in the Slice 0 visual brief as a later look target. Slice 0 still does not spawn this boss.

### Floor 5 rewards

Floor 5: HollowSentinel authored **120 XP**, **100 Gold**.

## Balance tables preserved from D01

All values belong in server-owned config when implemented. Clients may display copies. Clients never author them. This section copies Milestone 1; it does not create a second curve.

### Floor scaling

Let `f` be the floor number (1–5).

```
enemyHealth(f)  = round(baseHealth  * (1 + 0.12 * (f - 1)))
enemyDamage(f)  = round(baseDamage  * (1 + 0.08 * (f - 1)))
enemyXp(f)      = round(baseXp      * (1 + 0.10 * (f - 1)))
```

Floor 1 multipliers are 1.00. Regular enemies use these formulas. HollowSentinel does not.

### Enemy baselines (Floor 1)

| Archetype | Health | Primary damage | XP | Gold credit |
|---|---|---|---|---|
| HollowStalker | 60 | 12 / 18 | 12 | 10 |
| AshCantor | 45 | 14 / 20 | 16 | 25 |
| VaultWarden | 140 | 24 / 18 | 28 | 25 |
| HollowSentinel | 900 (Floor-5 authored) | 20–26 | 120 (authored) | 100 |

### XP and leveling

| Level | XP to next | Cumulative XP to reach level |
|---|---|---|
| 1 | 40 | 0 |
| 2 | 55 | 40 |
| 3 | 70 | 95 |
| 4 | 90 | 165 |
| 5 | 110 | 255 |
| 6 | 135 | 365 |
| 7 | 160 | 500 |
| 8 | 190 | 660 |
| 9 | 220 | 850 |
| 10 | 255 | 1070 |

### Full-clear totals (unchanged)

- Floor 1 (×1.00): 4×12 = 48 XP, 40 Gold
- Floor 2 (×1.10): 3×13 + 18 = 57 XP, 55 Gold
- Floor 3 (×1.20): 2×19 + 34 = 72 XP, 75 Gold
- Floor 4 (×1.30): 2×16 + 2×21 + 36 = 110 XP, 95 Gold
- Floor 5: HollowSentinel authored 120 XP, 100 Gold
- Total: **407 XP** and **365 Gold**

407 XP reaches level 6 with 42 XP into that level (level 6 starts at 365 cumulative XP). Exact grants happen on floor clear, using scaled kill XP summed by the server.

### Player baseline (unchanged)

| Stat | Value |
|---|---|
| Start level | 1 |
| Max health | 100 + 8 × (level − 1) |
| Max mana | 100 + 4 × (level − 1) |
| Mana regen | 8 / s after 0.60 s |
| Basic damage scale | × (1 + 0.03 × (level − 1)) |
| Skill damage scale | × (1 + 0.04 × (level − 1)) |

No gear stats in Milestone 1.

### Death and respawn (unchanged)

| Rule | Milestone 1 |
|---|---|
| On death | Phase `Defeat`, 2.0 s, Sanctuary respawn, full health and mana |
| Current floor rewards | lost |
| Earlier cleared floors this run | XP and Gold already granted stay |
| Permanent level / Gold | kept (in-memory profile) |
| Temporary run state | cleared |
| Starter power | session choice kept |
| Checkpoint | none; next StartRun begins at Floor 1 |
| Purchase prompt | never |
| Disconnect | not a defeat; no rewards for the unfinished encounter |

## Earnable progression and later shop notes

Every floor in this prototype is clearable with the chosen starter power, earned XP, and earned Gold. No floor requires a purchase, a paid revive, or a random paid drop.

Milestone 1 has **no shop**. Gold accumulates so B01 can prove grants. Spending waits for the progression milestone.

If a later Sanctuary shop or cosmetic pass is approved:

- Offers are fixed-price and named. The player sees the exact item and the exact Gold or later currency cost before paying.
- Cosmetics may include clearly priced auras, outfits, entrance animations, and skins, per ECONOMY.md.
- Convenience must not confer substantial combat advantage.
- Paid randomized rewards, loot boxes, wagering, and purchase prompts at defeat stay strictly out of scope.
- Checkpoints, top-tier abilities, and achievements stay gameplay-gated.

This D02 brief does not add a shop, a cosmetic catalog, or any price.

## Performance notes for later floors

Use the Slice 0 budgets as the starting cap, then add only what the new read needs:

- Floor 2 nave: extra pew parts stay cheap charcoal modules.
- Floor 3 span: shaft darkness is lighting and fog, not a second high-poly pit.
- Floor 4 choir: galleries reuse Floor 2 rail modules.
- Floor 5 well: four pillars, one boss, tell shapes pooled.

Mobile still owns the budget. Reduced-effects mode keeps tell shapes.

## Out of scope

- Changing D01 encounter lists, kits, or numbers
- New damaging hazards
- Merchants, relics, rest rooms, skill trees, gear
- Lightning and Frost VFX production (powers may still be chosen in Milestone 1; this file is environment and pacing)
- Hollow Guardian, 25-floor realm, co-op, saving
- Shop, cosmetics implementation, Soul Shards, Ascension Crystals
- Contract or TASKS.md edits

## Known limitations

- Proposal only. No Studio playtest has been run.
- Wave groupings for Floors 2 and 4 are presentation proposals that preserve the authored enemy counts. Joshua may override the wave split without changing rewards.
- Greybox sizes other than Floor 1’s 80×60 and Floor 5’s 90×90 are D02 layout proposals.
- Scaled health, damage, and XP rows are arithmetic from the published D01 formulas, included so builders do not invent a second curve.
