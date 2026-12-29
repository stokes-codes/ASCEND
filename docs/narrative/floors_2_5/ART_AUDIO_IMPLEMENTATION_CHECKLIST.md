# Floors 2–5 Narrative-to-Art/Audio Implementation Checklist

Status: **Docs-only proposal**. Not implemented. No art import, animation pass, UI wiring, listening pass, or Roblox Studio tests were run.

This checklist maps Floors 2–5 story beats, props, animations, UI surfaces, and audio cues to owners. It does not change combat, contracts, or the Floor 1 audio baseline.

Canon locks: [README.md](README.md). Props: [ENVIRONMENTAL_CLUES_AND_PROPS.md](ENVIRONMENTAL_CLUES_AND_PROPS.md). Identities and intros: [ENEMY_IDENTITIES_AND_BOSS_BEATS.md](ENEMY_IDENTITIES_AND_BOSS_BEATS.md). Keeper copy: [KEEPER_DIALOGUE_AND_HINTS.md](KEEPER_DIALOGUE_AND_HINTS.md).

## Shared rules for every owner

- Never hide combat tells. Cover may break a bolt line. Cover may not swallow a silhouette or a floor shape.
- Never use combat-tell gold for safe / Sanctuary / Keeper / lore props. Hostile tells keep pale gold **shape**, pose, and motion.
- Invisible walls where a shaft is visual depth. **No pits.** No fall damage.
- Intro beats ≤ 3 s, skippable, U01 bottom-right red `Skip`.
- Keeper talk in Sanctuary only. Hooded lantern Keeper. Lantern glow `#C3A2F0` or `#C9A06A`.
- `HollowSentinel` stays a temporary development encounter. No Floor 5 checkpoint shrine.
- Cinderlock, Glasscrown, Riftmason, and The Uncrowned do not appear on Floors 2–5.
- No explicit false-summit reveal. No mention of 50 extra floors.
- Mute-safe: every damaging tell still reads from pose + shape if audio is off.
- Reduced-effects keeps tell shapes, poses, and timings.
- No paid assets. No unauthorized uploads. No claims of playback without actual listening.

ProSoundEffects remains the current **Floor 1 baseline** in `src/client/Audio/Cues.luau`. This checklist does not replace those IDs.

---

## ART-02 — rooms, props, lighting, silhouettes

ART-02 owns production dressing. Collision, spawn, and greybox contracts stay with Tower / Claude. Decorative dressing stays non-colliding unless it is authored cover.

### Floor 2 — Muted Nave

- [ ] Long nave about 96×52, south entry, far dais, 2-stud walkable rise.
- [ ] Broken pew-stones, waist-high, hymn rings still visible.
- [ ] Collapsed east column / aisle slab as LOS break that does not hide the Cantor cast pose.
- [ ] Cracked choir stones, empty dais lectern, split song-board, cold censer hooks.
- [ ] Thin dull aisle inlay. Not a tell fan, ring, or lane. Not Sanctuary gold wash.
- [ ] Cracked floor plates look thin and stay solid. No pit. No new damage.
- [ ] Cooler purple fill. Dais slightly brighter. No fog that hides `CantorBolt`.
- [ ] Cantor perch readable from the south entry.

### Floor 3 — Reliquary Span

- [ ] 72×72 cross of bridges and center dais. Shaft is visual depth. Invisible walls. No pits.
- [ ] Empty stone biers, open niche doors, overturned offering bowls. No loot chests.
- [ ] Low reliquary posts break bolts without hiding the Warden.
- [ ] Bridge walkable width at least 16 studs so the 10-stud slam circle fits.
- [ ] Rim light on Warden shield and maul. Two Cantors distinguishable by position.
- [ ] Incomplete dais inlay must not look like `WardenSlam` or `CantorHymn`.
- [ ] Thin bridge rails, if gold, stay architectural trim, not tell gold.

### Floor 4 — Hollow Choir

- [ ] Circular well about 84 studs, sunken center, two galleries 3 studs up, wide ramps.
- [ ] Low gallery rails. Drop-downs have no fall damage. No pits.
- [ ] Four squat choir stones, staggered. No AFK corner.
- [ ] Dull choir-rails mark Cantor perches. Stalker hunt-glow moves in the well. Warden holds center.
- [ ] Darkest regular floor. Floor still light enough for hymn rings and slam circles.
- [ ] Mute choir mouths / empty niches. No loot.

### Floor 5 — Sentinel Well

- [ ] 90×90 well, four pillars, south entry. No adds. No merchant.
- [ ] **No checkpoint shrine**, save crystal, crown, or Cinderlock seal.
- [ ] Thin well-rim and dry grate stay walkable. Not a kill plane.
- [ ] 18-stud rush lanes stay open between pillars.
- [ ] Phase 1 cold even light, slit dim, floor clean.
- [ ] Phase 2 slit brightens; ring motifs do not replace `SentinelGlyph` shape + timed ring.
- [ ] Phase 3 slit pulses on tell onset. Rush lanes stay readable.
- [ ] Unlit vigil bowls. No Sanctuary gold flame.

### Shared ART-02 checks

- [ ] Keeper lantern never uses combat-tell gold.
- [ ] Lore props never reuse growing tell shapes.
- [ ] Stay inside D02 / D03 mobile budgets. Reuse charcoal modules.
- [ ] No major-boss statues or nameplates on Floors 2–5.

---

## ASCEND Animator — poses that support the beat

Animator owns procedural presentation. Combat timing stays server-owned. Intros never delay the first tell past Skip.

### Enemies

- [ ] `AshCantor` idle: hands low, cracked choir-collar, dim chest. Collar is not a tell.
- [ ] `CantorBolt`: hands cup 0.70 s, mote grows, slow bolt.
- [ ] `CantorHymn`: both arms rise 1.00 s, ring at **player** feet, 0.35 s hold.
- [ ] `CantorRetreat`: 0.40 s backstep, no damage shape.
- [ ] Cantor stagger 0.80 s on successful Parry.
- [ ] `VaultWarden` idle: shield low, maul grounded, wide plant, speed 9.
- [ ] `WardenSlam`: maul high 0.95 s while the 10-stud circle grows.
- [ ] `WardenSweep`: wide stance 0.75 s, 140° fan.
- [ ] `WardenGuard`: shield up 0.50 s, hold 1.20 s, rectangular plane, no damage shape.
- [ ] Warden Parry success: hit negated, **no** stagger pose, feet stay planted.
- [ ] Floor 4 mix: Stalker hunt, Cantor gallery cast, and Warden center poses stay separable.
- [ ] `HollowStalker` tells unchanged: `StalkerSwipe` 0.55 s, `StalkerLunge` 0.80 s, `StalkerRecover` 0.45 s.

### HollowSentinel (temporary)

- [ ] Intro silhouette readable inside ≤ 3 s. Skip cuts the beat.
- [ ] Phase 1: `SentinelCleave` 0.80 s, `SentinelPulse` 1.10 s, `SentinelRecover` 0.90 s.
- [ ] Phase kneel 1.50 s invulnerable. Combat beat, not a lore cutscene.
- [ ] Phase 2: `SentinelGlyph` 1.20 s + 0.50 s hold. Recover 0.65 s.
- [ ] Phase 3: `SentinelRush` 0.70 s, cleave 0.60 s, 1.10 s overcommit recover.
- [ ] Frost never freezes the boss. Static Needle does not hitch it.

### Keeper and intros

- [ ] Optional hooded lantern Keeper idle in Sanctuary. No combat pose.
- [ ] Signature / boss intro cards end on Skip or at 3 s. Restore camera and controls.
- [ ] Reduced motion snaps intro show / hide.
- [ ] No compulsory long cutscene on Floors 2–5.

---

## U01 — UI surfaces

U01 displays snapshots only. This checklist does not add remotes.

- [ ] Middle 70% of combat view stays clear. Lore never sits on the ability bar.
- [ ] Floor entry: understated top-center `FLOOR n` plus floor name.
- [ ] Floors 2–4 clear: **4 s** banner, then the next arena. Proposed mood lines in [KEEPER_DIALOGUE_AND_HINTS.md](KEEPER_DIALOGUE_AND_HINTS.md).
- [ ] Defeat: **2.0 s**, then Sanctuary. No victory countdown. No purchase. No lost-progress line.
- [ ] Floor 5 `Conquest`: result, then Sanctuary. No checkpoint toast.
- [ ] Signature / boss intros use the cutscene overlay: compact red `Skip` bottom-right, 48×48 minimum, safe-area padding.
- [ ] Skip reachable by click / tap, `Return`, and focused confirm. One activation is enough.
- [ ] Letterbox, title, and subtitle stay clear of Skip on desktop and mobile.
- [ ] Keeper panel in Sanctuary only. Dismiss on keyboard, touch, and controller.
- [ ] Boss bar on Floor 5 shows `HollowSentinel`.
- [ ] Optional teach lines sit lower-center, never over world tells.
- [ ] Character-count targets in the Keeper and intro files are respected.
- [ ] No line states that the visible summit is false. No 50-floor mention.

Floor name banners (proposal):

| Floor | Banner | Chars |
|---|---|---|
| 2 | `Muted Nave` | 10 |
| 3 | `Reliquary Span` | 14 |
| 4 | `Hollow Choir` | 12 |
| 5 | `Sentinel Well` | 13 |

---

## SFX-01 — cues, beds, mix

SFX-01 owns cue coverage and provenance. This package supplies intent only. No listening pass is claimed here.

### Baseline

- [ ] Keep ProSoundEffects as the current Floor 1 baseline.
- [ ] Do not swap Floor 1 IDs as part of this narrative package.
- [ ] No paid assets. No unauthorized uploads.
- [ ] Missing or unloadable IDs skip playback. They never throw. Combat continues.

### Floor 2–5 beds (proposal)

| Floor | Bed intent | Must not |
|---|---|---|
| 2 Muted Nave | Duller nave tone, thick air | Fake a `CantorBolt` or `CantorHymn` onset |
| 3 Reliquary Span | Darker span, distant shaft air | Sound like a pit fall or a slam tell |
| 4 Hollow Choir | Layered dull tones | Mask hymn, slam, or Stalker onsets |
| 5 Sentinel Well | Low well tone | Replace `SentinelPulse` or glyph ticks |

### Tell onsets (must stay distinct)

| Family | Onsets |
|---|---|
| Stalker | Hollow scrape; low inhale + dry rush; spent exhale |
| Cantor | Thin inhale + mote release; hollow hymn with no lyric + floor burst; backstep scrape |
| Warden | Stone lift + boom; wide scrape; shield lock |
| Sentinel | Heavy stone scrape; low bell with rising edge; choirless hollow tick; rush lane |

- [ ] 3D tell audio is optional. Mute-safe visuals stay mandatory.
- [ ] Intro stingers, if any, cut on Skip and never mask the first tell.
- [ ] Sanctuary Keeper chime, if added later, is Sanctuary-only and quieter than combat tells.
- [ ] Victory / defeat stingers stay distinct from tell onsets.

---

## Original Grok — room mood and readability review

Original Grok may use this package as a visual / design reference. Independent QA stays independent. This checklist is not a self-review.

- [ ] Each Floor 2–5 room introduces one new read, matching Milestone 1 teaching jobs.
- [ ] Floor 2: approach to the Cantor stays open.
- [ ] Floor 3: readable Guard window survives overlapping hymns.
- [ ] Floor 4: simultaneous tells stay readable; escape route remains.
- [ ] Floor 5: phase reads stay honest; no checkpoint dressing.
- [ ] Cover never fully hides a tell pose.
- [ ] Safe props never use combat-tell gold.
- [ ] Invisible walls / no pits hold on Span, Choir, and Well.
- [ ] Numbers, `tellId`s, and rewards still match Milestone 1 after any dressing pass.

---

## Proposal-only: Optional Future ElevenLabs Voice-Line Candidate Table

**Proposal only. Not approved. Not generated. Not uploaded.**

Coordinated with SFX-01. This table is a candidate list for a later owner decision. It is not a production order.

Hard constraints:

- **ProSoundEffects remains the current Floor 1 baseline.**
- **No paid assets or unauthorized uploads are included** in this package.
- Any custom ElevenLabs audio requires **Joshua's approval** plus **upload and moderation on Roblox Creator Hub under the game's owner/group account**.
- No voice line may play during live combat tells.
- Keeper lines stay Sanctuary-only, optional, and skippable.
- Boss / signature intros stay ≤ 3 s and skippable with the bottom-right red `Skip` overlay.
- Mute-safe text remains mandatory even if voice is later approved.
- Floor 2–5 voice copy must not state that the visible summit is false, and must not mention 50 extra floors.
- `HollowSentinel` lines must not present a permanent Floor 5 story boss or a checkpoint.

### Sanctuary Keeper candidates

| ID | Speaker | Line | Target | Surface |
|---|---|---|---|---|
| VO-K-F2-01 | Sanctuary Keeper | `The nave lost its hymn.` | 23 | Sanctuary, post-Floor 2 |
| VO-K-F2-02 | Sanctuary Keeper | `Cantors still keep their range.` | 31 | Sanctuary, post-Floor 2 |
| VO-K-F3-01 | Sanctuary Keeper | `The biers keep nothing.` | 23 | Sanctuary, post-Floor 3 |
| VO-K-F3-02 | Sanctuary Keeper | `Wardens still guard empty vaults.` | 33 | Sanctuary, post-Floor 3 |
| VO-K-F4-01 | Sanctuary Keeper | `The choir well has too many voices.` | 35 | Sanctuary, post-Floor 4 |
| VO-K-F4-02 | Sanctuary Keeper | `Earlier clears still stand.` | 27 | Sanctuary, Floor 4 defeat |
| VO-K-F5-01 | Sanctuary Keeper | `The well fight is a trial, not a crown.` | 39 | Sanctuary, post-Conquest |
| VO-K-F5-02 | Sanctuary Keeper | `No seal. Only a quieter stair.` | 30 | Sanctuary, post-Conquest |
| VO-K-HINT-01 | Sanctuary Keeper | `Ask the height later.` | 21 | Sanctuary hint |
| VO-K-HINT-02 | Sanctuary Keeper | `The stair keeps more than it shows.` | 35 | Sanctuary hint |
| VO-K-DEF-01 | Sanctuary Keeper | `You fell. The Sanctuary holds.` | 30 | Defeat return |

### Concise boss / signature intro candidates

| ID | Speaker | Line | Target | Beat |
|---|---|---|---|---|
| VO-B-F2-01 | Title card | `The dais still keeps a singer.` | 30 | Floor 2 ≤ 3 s intro |
| VO-B-F3-01 | Title card | `Empty biers. A Warden remains.` | 30 | Floor 3 ≤ 3 s intro |
| VO-B-F4-01 | Title card | `Hunt, hymn, and guard share the well.` | 37 | Floor 4 ≤ 3 s intro |
| VO-B-F5-01 | Title card | `A trial stands in the well.` | 27 | Floor 5 ≤ 3 s intro |
| VO-B-F5-02 | Title card | `The chest slit opens.` | 21 | Phase 2 kneel, optional |
| VO-B-F5-03 | Title card | `The rush will overcommit.` | 25 | Phase 3 kneel, optional |

Voice, if ever approved, uses original ASCEND direction. No copied proprietary performances. No graphic screams.

Until Joshua approves generation, upload, and moderation, these rows stay text proposals. SFX-01 continues with licensed or original non-voice cues only.

---

## Out of scope

- Editing `src/`, `tests/`, `assets/`, contracts, or Claude design files
- Replacing Floor 1 ProSoundEffects IDs
- Generating, purchasing, or uploading ElevenLabs audio
- Claiming Studio, listening, or animation results

## Known limitations

- Checklist rows are unrun. Observed results stay empty until a real owner pass.
- ElevenLabs table is proposal-only and blocked on Joshua's approval plus Creator Hub upload and moderation.

From: Spencer's Creative Director Bot (STORY-01 / xAI)
