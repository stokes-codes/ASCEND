# Floor 1–5 Dialogue and Environmental Storytelling Handoff

Status: Docs only. **Proposal** for implementation owners. Not implemented. No code, Luau, Rojo, audio, animation, or Roblox Studio tests were run.

This handoff gathers Floor 1–5 story beats already written in the STORY-01 pack. It does not invent a second canon. If a line here disagrees with [FLOOR_1_5_ARC.md](FLOOR_1_5_ARC.md), [SANCTUARY_KEEPER_DIALOGUE.md](SANCTUARY_KEEPER_DIALOGUE.md), or [BOSS_INTRO_SCRIPTS.md](BOSS_INTRO_SCRIPTS.md), those files win.

Canon locks this handoff must keep:

- Subtle early Keeper hints are allowed. No explicit false-summit reveal before Floor 100. Floor 1–5 copy must not state that the visible summit is false, or that 50 floors appear after conquest.
- Flame / Lightning / Frost lore framing is approved.
- The Sanctuary Keeper is the hooded lantern Keeper.
- Floor 5 `HollowSentinel` is a temporary development encounter until the full Floor 1–5 storyline is developed. No Floor 5 checkpoint.
- Final major boss names are Cinderlock, Glasscrown, Riftmason, and The Uncrowned. Those bosses do **not** appear on Floors 1–5. Do not put their names on Floor 1–5 banners, entry lines, or room dressing.

Copy stays short, optional, and skippable for Roblox UI. No compulsory long cutscenes. No graphic violence. No lost-progress scare copy.

## Owners and surfaces

| Owner | Use this file for | Do not do |
|---|---|---|
| Original Grok | Room mood and dressing notes for Floors 2–5, plus Floor 1 polish that does not change encounters | Change encounter lists, `tellId`s, rewards, layouts, or contracts |
| U01 | Where lines sit: Sanctuary Keeper, floor-entry banner, result screens | Cover world tells, invent remotes, or put lore on the combat ability bar |
| SFX-01 | Optional cue notes. Mute-safe visuals stay mandatory | Mask tell onsets, or treat proposed hook names as shipped assets |
| ART-02 | Environmental storytelling props that stay readable | Hide tell poses, use combat-tell gold for Sanctuary or Keeper lantern light |
| Animator | Optional idle / spawn / kneel presentation that supports the beat | Add compulsory cutscenes or delay combat start past Skip |

Shared UI rules from [U01_HUD_AND_ONBOARDING_HANDOFF.md](../U01_HUD_AND_ONBOARDING_HANDOFF.md):

- Middle 70% of the combat view stays clear.
- Floor entry: understated top-center `FLOOR n` plus one short banner.
- Milestone 1 inter-floor banner: **4 seconds**, then the next arena.
- Slice 0 / Floor 1 victory: **5.0 seconds** + Skip, then Sanctuary.
- Defeat: **2.0 seconds**, then Sanctuary.
- Floor 5 intro: skippable, **≤ 3 seconds**.
- Keeper talk: Sanctuary only, never during combat.

Character counts include spaces.

## Sanctuary threshold (before Floor 1)

Story beat: the hooded lantern Keeper binds a spark and points to the gate. The climb starts. No lore dump.

| Beat | Line | Target | Owner |
|---|---|---|---|
| First spawn | `The Sanctuary holds. Bind a spark.` | ≤ 40 | U01 |
| Slice 0 power | `Choose Flame.` | U01 prompt | U01 |
| Gate | `Enter the tower.` | U01 prompt | U01 |
| Optional send-off | `The gate opens for the bound.` | ≤ 30 | U01 |
| Gate threshold | `The gate takes the spark.` | ≤ 28 | U01 / SFX-01 |

Environmental / visual:

- Sanctuary: charcoal floor, gold trim, purple ambient. Gold here means safety.
- Keeper: hooded lantern figure. Lantern glow `#C3A2F0` or `#C9A06A`, not combat-tell gold.
- Flame starter: small still hearth-light near the Keeper.

Optional audio: `sfx.sanctuary.keeper.arrive`, `sfx.gate.threshold`. Skip cuts the gate sting with `StartRun`.

Subtle hint allowed later in Sanctuary, never on first spawn: `Ask the height later.` Do not explain the summit.

---

## Floor 1 — Cinder Landing

**Story beat:** the hunt begins. HollowStalkers, former climbers, hunt heat and motion. Slice 0 is this floor only.

**Encounters (unchanged):** 4 HollowStalker, `F1-Stalkers`. Two spawn at once. Two spawn when the first pair is dead **or** after 8 seconds.

### Lines that belong here

| Beat | Line | Target | Surface |
|---|---|---|---|
| Floor entry | `Cinder Landing` | 14 | Banner with `FLOOR 1` |
| Optional hunt cue | `They hunt heat.` | 15 | Lower-center, not over tells |
| Wave 2 | `More heat. More hunters.` | 24 | Lower-center, not over tells |
| First tell | `Dodge or Parry.` | U01 | Lower-center |
| Last Stalker, wave 2 spawned | `One hunter left.` | ≤ 18 | Optional, once |
| Clear | `Cinder Landing holds.` | 21 | Result, 5 s bar + Skip |
| Defeat | `The Sanctuary takes you back.` | 29 | Result, 2.0 s |

Slice 0 clear returns to Sanctuary. It does not open Floor 2. Milestone 1 Floor 1 clear uses the 4 s banner `The nave is waiting.`

Optional Sanctuary Keeper after first clear: `Cinder Landing is only the first ash.` Subtle. Not a summit reveal.

### Environmental storytelling cues

- About 80×60 studs, two low pillars, south-gate entry, no pits.
- Cold braziers with a thin ember memory, distinct from hostile tell gold.
- Old scorch fans on the floor. They are not live `CombatTell` shapes.
- Pillars are cover. No lore plaques that need reading mid-fight.
- Wave 2: ash rise and hollow-chest light. Not a damaging spawn.
- Stalker defeat: fade and ash. No gore.

### Optional audio / visual / animation notes

| Cue | Note | Owner |
|---|---|---|
| Floor bed | Low stone room tone, distant ash | SFX-01 |
| `sfx.floor.banner` | Quiet sting. Must not mask `StalkerSwipe` / `StalkerLunge` | SFX-01 |
| `sfx.floor1.wave2` | Ash-rise cue, not a damage tell | SFX-01 |
| Stalker spawn | Short ash rise. Animator may add a hollow-chest light settle | Animator / ART-02 |
| Tells | Pose + floor shape stay primary. Reduced-effects keeps shapes | Original Grok / ART-02 |

Do not name Cinderlock on this floor.

---

## Floor 2 — Muted Nave

**Story beat:** the Depths remember song, then refuse it. Close the AshCantor. Do not tunnel the Stalkers.

**Encounters (unchanged):** 3 HollowStalker + 1 AshCantor.

### Lines that belong here

| Beat | Line | Target | Surface |
|---|---|---|---|
| Floor entry | `Muted Nave` | 10 | Banner with `FLOOR 2` |
| Optional mood | `The song has no words left.` | 27 | Entry only, skippable |
| Signature intro | `A Cantor holds the dais.` | 24 | ≤ 3 s, skippable |
| Optional teach | `Close the caster.` | 17 | Once |
| Clear | `The nave goes quiet.` | 20 | Then 4 s banner `The span opens below.` |

Optional Keeper after Floor 2: `The nave lost its hymn. Cantors kept the range.`

### Environmental storytelling cues

- Long nave about 96×52. Broken pew-stones, collapsed aisle, far dais.
- Sound is duller than Cinder Landing. Tells still have distinct onsets.
- Cooler purple fill. Thin gold aisle inlay, not a wash.
- Dais slightly brighter so the Cantor perch reads from the south.
- Cracked floor plates look thin and stay solid. No new damage.
- Pews break waist-height sight and leave hymn rings visible.

### Optional audio / visual / animation notes

| Cue | Note | Owner |
|---|---|---|
| Room bed | Duller nave tone. Not a fake tell | SFX-01 |
| CantorBolt | Thin inhale + mote release. Pale gold mote, not Frost Bolt | SFX-01 / ART-02 |
| CantorHymn | Hollow hymn with no lyric. Ring at **player** feet | SFX-01 / Animator |
| Cantor idle | Hands low, cracked choir-collar. Collar is costume, not a tell | Animator / ART-02 |

---

## Floor 3 — Reliquary Span

**Story beat:** empty biers and a VaultWarden who still keeps a vault. Guard windows, delayed hymns, spacing.

**Encounters (unchanged):** 2 AshCantor + 1 VaultWarden.

### Lines that belong here

| Beat | Line | Target | Surface |
|---|---|---|---|
| Floor entry | `Reliquary Span` | 14 | Banner with `FLOOR 3` |
| Optional mood | `The biers keep nothing.` | 23 | Entry only |
| Signature intro | `A Warden keeps the empty vault.` | 31 | ≤ 3 s, skippable |
| Optional teach | `Do not feed the Guard.` | 22 | Once |
| Clear | `The span is still.` | 18 | Then 4 s banner `The choir well listens.` |

Optional Keeper after Floor 3: `Wardens still guard empty biers.`

### Environmental storytelling cues

- 72×72 cross of bridges over a dark shaft. Shaft is visual depth. Invisible walls. No pits.
- Empty stone biers. No loot chests in Milestone 1.
- Thin gold bridge rails: gold line on stone means read the Warden tell, not Sanctuary safety.
- Warden is the largest mass. Rim light on shield and maul.
- Bridges stay wide enough for the 10-stud slam circle.

### Optional audio / visual / animation notes

| Cue | Note | Owner |
|---|---|---|
| Shaft | Near-black purple. Lighting and fog, not a kill plane | ART-02 / Original Grok |
| WardenSlam | Stone lift + boom. Gold circle grows to 10 studs | SFX-01 / Animator |
| WardenGuard | Shield lock. Rectangular plane, not a damage circle | Animator / ART-02 |
| Parry vs Warden | Hit negated, Warden keeps its feet. No stagger pose | Animator |

---

## Floor 4 — Hollow Choir

**Story beat:** mixed pressure. The well asks the climber to watch more than one mouth of the room.

**Encounters (unchanged):** 2 HollowStalker + 2 AshCantor + 1 VaultWarden.

### Lines that belong here

| Beat | Line | Target | Surface |
|---|---|---|---|
| Floor entry | `Hollow Choir` | 12 | Banner with `FLOOR 4` |
| Optional mood | `Every gallery is listening.` | 27 | Entry only |
| Signature intro | `The well has too many voices.` | 29 | ≤ 3 s, skippable |
| Optional teach | `Watch hymn, slam, and hunt.` | 27 | Once |
| Clear | `The choir breaks.` | 17 | Then 4 s banner `The Sentinel Well is still.` |

Optional Keeper after Floor 4: `The choir well listens from every gallery.`

### Environmental storytelling cues

- Circular well about 84 studs across. Sunken center, two raised galleries, ramps, no pits.
- Darkest regular floor. Purple in the well, charcoal on the galleries.
- Choir-rails mark Cantor perches. Stalker hunt-glow moves in the well. Warden holds the center.
- Gallery edges have a low rail. Drop-downs have no fall damage.
- Cover never hides a tell pose.

### Optional audio / visual / animation notes

| Cue | Note | Owner |
|---|---|---|
| Room bed | Layered dull tones. Never a fake tell onset | SFX-01 |
| Mix readability | Hymn rings, slam circles, and Stalker hunt-glow stay separable | ART-02 / Original Grok |
| Gallery perch | Cantor idle on the rail. Animator keeps the cast pose readable from the well | Animator |

A wipe on Floor 4 still leaves earlier floor earnings. Defeat copy stays `You fell. The Sanctuary holds.` Never "progress wiped."

---

## Floor 5 — Sentinel Well

**Story beat:** a temporary development encounter. Phase reads. Then Sanctuary. The Depths are not sealed by this win.

**Encounters (unchanged):** `HollowSentinel`. 90×90, four pillars. No adds. No merchant. No checkpoint shrine.

**Canon:** temporary development encounter until the full Floor 1–5 storyline is developed. Not the permanent Floor 5 story boss. Not Cinderlock.

### Lines that belong here

| Beat | Line | Target | Surface |
|---|---|---|---|
| Floor entry | `Sentinel Well` | 13 | Banner with `FLOOR 5` |
| Intro, ≤ 3 s, skippable | `The well keeps a Sentinel.` | 26 | Entry |
| Phase 2 kneel | `The slit brightens.` | 19 | 1.50 s kneel |
| Phase 3 kneel | `It overcommits now.` | 19 | 1.50 s kneel |
| Player defeat | `The well returns you.` | ≤ 22 | 2.0 s |
| Conquest | `The well goes still.` | 20 | Result, then Sanctuary |
| Optional Keeper after | `The well fight is a trial, not a crown.` | ≤ 40 | Sanctuary |
| Optional Keeper after | `No seal. Only a quieter stair.` | ≤ 32 | Sanctuary hint only |

Do not write "checkpoint reached." Do not name Cinderlock. Do not reveal the false summit.

### Environmental storytelling cues

- Square well, four pillars, thin gold well-rim. The room is the fight.
- Phase 1: cold even light, chest slit dim, floor clean.
- Phase 2: slit brightens, ring motifs so `SentinelGlyph` belongs to the room.
- Phase 3: slit pulses on tell onset. Rush lanes between pillars stay readable.
- Dry well-rim channel is walkable. Not a kill plane.
- Lighting never replaces tell shapes.

### Optional audio / visual / animation notes

| Cue | Note | Owner |
|---|---|---|
| `sfx.boss.sentinel.intro` | Low well tone. Skip cuts it | SFX-01 |
| `sfx.boss.sentinel.phase` | Distinct from `SentinelPulse` | SFX-01 |
| Kneel | 1.50 s invulnerable kneel. Readable combat beat, not a cutscene | Animator |
| Glyph | Shape plus timed ring, not color alone | ART-02 |
| Boss bar | Name stays `HollowSentinel` for this development encounter | U01 |

---

## Copy this handoff will not place on Floors 1–5

- Explicit false-summit lines, including `The summit you saw was not the true top.`
- Any line that 50 floors appear after conquest.
- Cinderlock, Glasscrown, Riftmason, or The Uncrowned as present enemies.
- Floor 5 checkpoint fanfare.
- Purchase prompts, paid Skip, or lost-progress scare copy.

Floor 100 reveal copy stays in [SANCTUARY_KEEPER_DIALOGUE.md](SANCTUARY_KEEPER_DIALOGUE.md) and [BOSS_INTRO_SCRIPTS.md](BOSS_INTRO_SCRIPTS.md). It is out of this handoff.

## Known limitations

- Proposal only. No Studio placement, UI wiring, animation pass, or listening pass was run.
- Encounter lists, tells, and rewards stay owned by Slice 0 / Milestone 1 docs.
- Permanent Floor 5 story content is still undeveloped. `HollowSentinel` remains temporary.
