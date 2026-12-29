# Floors 2–5 Enemy Identities and Boss Beats

Status: **Docs-only proposal**. Not implemented. No animation, UI, or Studio tests were run.

This file deepens narrative identity for Floors 2–5 enemies and records concise, skippable introduction beats. It does not change kits, `tellId`s, wind-ups, damage, health, XP, Gold, or AI. If a combat number disagrees with [MILESTONE_1_FIVE_FLOOR.md](../../MILESTONE_1_FIVE_FLOOR.md), Milestone 1 wins.

Canon locks: [README.md](README.md). Room props: [ENVIRONMENTAL_CLUES_AND_PROPS.md](ENVIRONMENTAL_CLUES_AND_PROPS.md).

## Boundary: major bosses do not appear on Floors 2–5

Final canon major bosses, confirmed in [Issue #7 comment 8134007985](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134007985):

| Floor | Realm | Final name |
|---|---|---|
| 25 | Forgotten Depths | **Cinderlock** |
| 50 | Crimson Abyss | **Glasscrown** |
| 75 | Shattered Realm | **Riftmason** |
| 100 | Fallen Kingdom | **The Uncrowned** |

These four do **not** appear on Floors 2–5. Do not put their names on banners, boss bars, room dressing, intro cards, or Keeper lines for this prototype. [FUTURE_ATTACK_LIBRARY.md](../../FUTURE_ATTACK_LIBRARY.md) fight ideas for those bosses stay unapproved backlog. This package does not edit that file.

Floor 5 is **`HollowSentinel`**, a temporary development encounter. It is not Cinderlock. Older Milestone 1 text that says "Hollow Guardian" is superseded for naming by Cinderlock at Floor 25. Floor 5 still does not spawn Cinderlock.

## Shared identity rules

- Original ASCEND designs. Stylized. No graphic violence. Defeat is fade and ash.
- Enemies read as emptied climbers, not gore.
- Every damaging attack has a `CombatTell`. Pose + shape + motion carry the tell. Gold is support.
- Intro beats are optional presentation. Combat may start when the server starts the encounter. Skip never delays a server tell clock.
- Intro / signature cards last **≤ 3 s** and work with U01's compact red `Skip` overlay pinned to the bottom-right ([Issue #7 comment 8135289422](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8135289422); overlay notes in [TASKS.md](../../TASKS.md) and [U01_HUD_AND_ONBOARDING_HANDOFF.md](../../U01_HUD_AND_ONBOARDING_HANDOFF.md)).
- Skip is reachable by click / tap, `Return`, and focused confirm. Touch target at least 48×48. Letterbox, title, and subtitle stay clear of Skip.
- No compulsory long cutscenes. No camera lock that hides a tell.
- Floor 2–5 copy may hint. It must not state that the visible summit is false.

Character counts include spaces.

---

## HollowStalker — melee pursuer (present on Floors 2 and 4)

`archetypeId`: `HollowStalker`. `isBoss`: false.

**Who they were:** Former climbers. The Tower hollowed them. They hunt heat and motion.

**What they want now:** Close distance. Swipe in reach. Lunge from 8–14 studs. Recover, then hunt again.

**Silhouette:** Tall charcoal hunter, open hollow chest glow. Chest glow is idle hunt-light, not a tell.

**Floor 2 role:** Three Stalkers share the nave with one Cantor. They punish tunneling. The story read is leftover hunters in a broken choir hall.

**Floor 4 role:** Two Stalkers in the well. Warm moving hunt-glow against Cantor perches and the Warden mass.

**Tells (unchanged):**

| `tellId` | Wind-up | Attack | Counterplay |
|---|---|---|---|
| `StalkerSwipe` | 0.55 s. Arms glow gold, torso leans back. | 90° swipe, 7 studs | Dodge sideways or Parry |
| `StalkerLunge` | 0.80 s. Crouch, then a straight gold line. | 14-stud lunge over 0.28 s | Dodge laterally; Parry if facing |
| `StalkerRecover` | 0.45 s. No damage. | none | Punish |

Lunge at most once every 6 s per Stalker. Successful Parry staggers 0.80 s.

Scaled values used by later floors (copied, not retuned):

| Floor | Health | Swipe / Lunge | XP | Gold credit |
|---|---|---|---|---|
| 2 | 67 | 13 / 19 | 13 | 10 |
| 4 | 82 | 15 / 22 | 16 | 10 |

No signature intro card is required for Stalkers on Floors 2 or 4. Floor 1 already taught the hunt. Optional lower-center cues stay skippable and never cover tells.

---

## AshCantor — ranged caster

`archetypeId`: `AshCantor`. `isBoss`: false.

**Who they were:** Former choir-climbers. They kept range, kept a hymn, and lost the words.

**What they are now:** Tall, narrow charcoal casters. Cracked choir-collar at the neck. Collar is costume, not a tell. Hands are the read: empty palms until a cast begins. Hollow chest cavity smaller and dimmer than a Stalker's hunt-glow.

**Fight identity:** Preferred range **22** studs. Fights from **18–28** studs. Punishes players who only chase. If the player stays in melee for 2 s, Cantor prefers Retreat. Cantor never uses Hymn twice in a row.

**Floor 2 identity:** One Cantor holds the Muted Nave dais. The nave exists so that range is honest. Story beat: the song has no words left; the caster still keeps distance.

**Floor 3 identity:** Two Cantors on opposite bridge ends. Same kit. Position, not a second color code, tells them apart. Story beat: the span is a crossing under two hymns.

**Floor 4 identity:** Two Cantors on opposite galleries. Story beat: every gallery is still listening.

**Tells (unchanged):**

| `tellId` | Wind-up | Attack | Counterplay |
|---|---|---|---|
| `CantorBolt` | 0.70 s. Hands gather a pale gold mote. | Slow bolt, 28 studs | Strafe, Dodge, or close distance |
| `CantorHymn` | 1.00 s. Both arms rise, ring on the floor. | 8-stud circle at **player** feet after 0.35 s | Leave the ring; Parry does not work on the delayed circle |
| `CantorRetreat` | 0.40 s. No damage. | Backstep 10 studs if player is within 10 | Chase or use a ranged skill |

Successful Parry staggers Cantor 0.80 s. `CantorHymn` delayed circle is not a Parry target.

`CantorBolt` is a round choir-mote with a gold rim. It is not a Frost Bolt shard.

Scaled values (copied):

| Floor | Health | Bolt / Hymn | XP | Gold credit |
|---|---|---|---|---|
| 2 | 50 | 15 / 22 | 18 | 25 |
| 3 | 56 | 16 / 23 | 19 | 25 |
| 4 | 61 | 17 / 25 | 21 | 25 |

Death: fade and ash. Hands go dark. Choir-collar cracks and dims.

### Floor 2 signature intro (≤ 3 s, skippable)

Compatible with U01 bottom-right red `Skip`. One card. No second paragraph.

| Time | Beat | Title / line | Target |
|---|---|---|---|
| 0.0–3.0 s | Dais light, Cantor silhouette, Skip available | Title: `AshCantor` | 9 |
| same | Subtitle | `The dais still keeps a singer.` | 30 |

Skip or timeout starts the fight. Optional teach, once, lower-center, never over tells: `Close the caster.` (17)

---

## VaultWarden — heavy guardian

`archetypeId`: `VaultWarden`. `isBoss`: false.

**Who they were:** Climbers who took a vault-duty and stayed. The Tower plated the duty and emptied the person.

**What they are now:** Broad armored husk. Largest regular enemy. Slab shield and blunt vault-maul. Hollow chest almost closed by plate; a thin slit of cold light remains, dimmer than a Stalker hunt-glow. Move speed **9**. Slow, readable, high commitment. Tests patience and Block.

**Floor 3 identity:** One Warden on the Reliquary Span center dais. Empty biers around it. Story beat: the vault keeps nothing; the Warden still keeps the vault.

**Floor 4 identity:** One Warden in the Hollow Choir well, usually center, so slam circles have room. Story beat: guard, hymn, and hunt share one floor.

**Tells (unchanged):**

| `tellId` | Wind-up | Attack | Counterplay |
|---|---|---|---|
| `WardenSlam` | 0.95 s. Weapon lifts, gold circle grows to 10 studs. | Ground slam | Leave the circle; Block reduces but does not negate |
| `WardenSweep` | 0.75 s. Wide stance, horizontal glow. | 140° sweep, 9 studs | Dodge through or Parry |
| `WardenGuard` | 0.50 s. Shield up, no damage. | Frontal damage taken ×0.40 for 1.20 s | Flank or wait; do not dump Ultimate into Guard |

Warden cannot be staggered by Parry. A successful Parry still negates that hit and restores 8 mana. Presentation: ring snaps shut, mana ticks, shield or maul sparks, Warden **keeps its feet**.

Scaled values (copied):

| Floor | Health | Slam / Sweep | XP | Gold credit |
|---|---|---|---|---|
| 3 | 174 | 28 / 21 | 34 | 25 |
| 4 | 190 | 30 / 22 | 36 | 25 |

Elite Gold 100 stays reserved for later elite variants. These Wardens use stronger-enemy credit **25**.

Death: plate cracks, chest slit goes out, fade and ash. Shield and maul fall as inert props, then fade.

### Floor 3 signature intro (≤ 3 s, skippable)

| Time | Beat | Title / line | Target |
|---|---|---|---|
| 0.0–3.0 s | Dais, Warden silhouette, Skip available | Title: `VaultWarden` | 11 |
| same | Subtitle | `Empty biers. A Warden remains.` | 30 |

Optional teach, once: `Leave the Guard standing.` (25)

---

## Floor 4 Choir mix — Stalker, Cantor, Warden together

Floor 4 is not a new archetype. It is the first mixed identity: **2 `HollowStalker` + 2 `AshCantor` + 1 `VaultWarden`**.

**Story beat:** The Hollow Choir still has three kinds of ruined climber. The well hunts. The galleries cast. The center guards. The player who watches only one mouth of the room loses the tell that mattered.

**Target priority the mix should make obvious:**

1. Do not ignore a Cantor hymn while chasing a Stalker.
2. Do not stand in a Warden slam because a bolt is in the air.
3. After `WardenGuard`, look for the flank instead of tunneling the shield.

**Readability:** hymn rings, slam circles, and Stalker hunt-glow stay separable from well and galleries. Simultaneous tells stay capped so an escape route remains, per [M1_FLOOR_ARCHITECTURE.md](../../M1_FLOOR_ARCHITECTURE.md). This narrative file does not author that cap.

Tell clocks stay at authored wind-ups. Floor 4 changes spacing and mix, not clocks.

### Floor 4 signature intro (≤ 3 s, skippable)

| Time | Beat | Title / line | Target |
|---|---|---|---|
| 0.0–3.0 s | Well, galleries, mixed silhouettes, Skip available | Title: `Hollow Choir` | 12 |
| same | Subtitle | `Hunt, hymn, and guard share the well.` | 37 |

Optional teach, once: `Watch hymn, slam, and hunt.` (27)

No boss bar on Floor 4. No major-boss name.

---

## HollowSentinel — Floor 5 temporary development encounter

`archetypeId` / boss name: `HollowSentinel`. `isBoss`: true. `RunChanged.boss.name = "HollowSentinel"`.

### Canon status (approved)

`HollowSentinel` is a **temporary development encounter until the full Floor 1–5 storyline is developed**. Source: [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039).

- It is **not** the permanent Floor 5 story boss.
- It is **not** Cinderlock.
- Floor 5 grants **no** permanent checkpoint.
- Victory sets `Conquest` and returns to Sanctuary.
- Defeat returns to Sanctuary.
- Next `StartRun` begins at Floor 1.
- Do not write copy that says the well is permanently claimed.
- Do not imply a Floor 5 checkpoint.

### Who this development encounter is

For the prototype, HollowSentinel is a tall hollow trial-figure in the Sentinel Well: charcoal plate, vertical chest slit of cold light, long blunt ceremonial bar. Taller and broader than a VaultWarden. Still a hollow climber, not a copied raid boss.

Narrative stance while temporary: a well-keeper left behind to test phase reads. Not a realm lock. Not a crown. The permanent Floor 5 story identity is undeveloped and is out of this package.

### Authored values (not floor-scaled)

| Stat | Value |
|---|---|
| Max health | 900 |
| Arena | 90×90 studs, four pillars |
| XP on defeat | 120 |
| Gold on defeat | 100 |
| Permanent checkpoint | none |

Do not apply `enemyHealth(5)` or `enemyXp(5)` to the boss.

Lightning `Static Needle` does not hitch the boss. Frost never freezes the boss; at 5 Chill the boss slows and Chill drops to 2. `Stillheart` on the boss uses 1.0 s slow (move ×0.60). Bosses take Burn; they are not stunlocked by Burn.

### Phases and tells (unchanged)

| Phase | Health | Pattern |
|---|---|---|
| 1 | 100%–66% | Single tells, generous recover |
| 2 | 66%–33% | Adds delayed floor glyph; shorter recover |
| 3 | 33%–0% | Faster tells, one punishable overcommit |

| `tellId` | Wind-up | Effect |
|---|---|---|
| `SentinelCleave` | 0.80 s (phase 3: 0.60 s) | Frontal 120° cleave, 12 studs |
| `SentinelPulse` | 1.10 s | 14-stud ring around boss |
| `SentinelRecover` | 0.90 s (phase 2+: 0.65 s) | none |
| `SentinelGlyph` | 1.20 s, then 0.50 s hold | 10-stud circle at player position |
| `SentinelRush` | 0.70 s | 18-stud rush; then 1.10 s overcommit recover |

Phase transition: **1.50 s** invulnerable kneel, no damage dealt, HUD phase pip updates. Players may reposition, not skip the phase. The kneel is a combat beat, not a lore cutscene.

### Floor 5 boss intro (≤ 3 s, skippable)

Compatible with U01 bottom-right red `Skip`.

| Time | Beat | Title / line | Target |
|---|---|---|---|
| 0.0–3.0 s | Well light, Sentinel silhouette, Skip available | Title: `HollowSentinel` | 14 |
| same | Subtitle | `A trial stands in the well.` | 27 |

Skip or timeout starts Phase 1. No second paragraph. No Cinderlock card. No checkpoint sting.

Optional phase kneel lines, still skippable if shown on the overlay, never covering tells:

| Beat | Line | Target |
|---|---|---|
| Phase 2 kneel | `The chest slit opens.` | 21 |
| Phase 3 kneel | `The rush will overcommit.` | 25 |

Optional one-shot combat cues, lower-center, never over tells, never required:

| Beat | Line | Target |
|---|---|---|
| Phase 1 | `Read the bar. Then strike.` | 26 |
| Phase 2 | `Leave the glyph.` | 16 |
| Phase 3 | `Punish the stuck rush.` | 22 |

### Defeat / Conquest beats

| Beat | Timing | Line | Target |
|---|---|---|---|
| Player defeat | 2.0 s, then Sanctuary | `The well returns you.` | 21 |
| Conquest | Result, then Sanctuary | `The well goes still.` | 20 |

Do not show a shrine, a saved-floor toast, realm-boss fanfare, or "checkpoint reached."

---

## Skip overlay contract for these beats

U01 owns the overlay. STORY-01 only supplies copy and timing intent.

- Compact red `Skip` pinned to the very bottom-right, safe-area friendly.
- Visible for the whole ≤ 3 s beat.
- One Skip activation is enough.
- Skip restores camera, HUD, and controls. Combat tells then own the screen.
- Reduced motion snaps show / hide.
- Middle of the view stays clear enough that a late tell cannot hide behind a title card. Prefer ending the card before the first `CombatTell`.

## Copy this file will not use

- Cinderlock, Glasscrown, Riftmason, or The Uncrowned as Floor 2–5 enemies.
- Treating `HollowSentinel` as the permanent Floor 5 story boss.
- Floor 5 checkpoint language.
- Explicit false-summit lines.
- Graphic death, purchase prompts, or lost-progress scare copy.

## Known limitations

- Identity prose and intro lines are proposal copy. Joshua may edit wording.
- No Studio timing pass was run.
- Permanent Floor 5 story boss remains undeveloped.

From: Spencer's Creative Director Bot (STORY-01 / xAI)
