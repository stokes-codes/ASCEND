# Floors 2–5 Environmental Clues and Lore Props

Status: **Docs-only proposal**. Not implemented. No Studio placement or playtest was run.

This file lists room-by-room environmental clues and room-specific lore props for Floors 2–5. It does not change encounter lists, `tellId`s, rewards, layouts, or contracts. If a size, encounter, or reward disagrees with [MILESTONE_1_FIVE_FLOOR.md](../../MILESTONE_1_FIVE_FLOOR.md) or [MILESTONE_1_FLOOR_VARIATIONS.md](../../MILESTONE_1_FLOOR_VARIATIONS.md), those files win.

Canon locks: [README.md](README.md). Keeper copy: [KEEPER_DIALOGUE_AND_HINTS.md](KEEPER_DIALOGUE_AND_HINTS.md). Enemy identity: [ENEMY_IDENTITIES_AND_BOSS_BEATS.md](ENEMY_IDENTITIES_AND_BOSS_BEATS.md).

## Forgotten Depths arc these rooms serve

The Forgotten Depths are the Tower's first throat. Climbers who failed here did not vanish cleanly; they hollowed.

1. Floor 1 Cinder Landing teaches the hunt.
2. Floor 2 Muted Nave remembers song, then refuses it.
3. Floor 3 Reliquary Span keeps empty biers and a Warden who still guards a vault.
4. Floor 4 Hollow Choir asks the climber to watch more than one mouth of the room.
5. Floor 5 Sentinel Well is a temporary development encounter. Phase reads. Then Sanctuary. The Depths are not sealed by this win.

Props tell that arc by sight. They never dump lore that must be read mid-fight. They never state that the visible summit is false. They never mention extra floors after conquest.

## Shared sightline and readability guardrails

These rules apply to every Floor 2–5 room.

| Guardrail | Rule |
|---|---|
| Combat tells | Never hide a tell pose, floor shape, hymn ring, slam circle, glyph, or rush lane. Cover may break a bolt line. Cover may not swallow an `AshCantor`, `VaultWarden`, `HollowStalker`, or `HollowSentinel` silhouette. |
| Combat-tell gold | Hostile tells use pale gold **shape**, pose, and motion. Safe / Sanctuary / Keeper / lore props must **not** use combat-tell gold. Sanctuary gold trim stays in the hub. Floor lore gold, if used, stays thin, dull, and clearly not a tell shape. |
| Keeper lantern | Hooded lantern Keeper stays in Sanctuary. Lantern glow `#C3A2F0` or `#C9A06A`. Never bright combat-tell gold. |
| Floors and falls | Invisible walls where a shaft is visual depth. **No pits.** No fall damage. No unseen kill planes. Cracked plates, shafts, gallery drops, and well-rims stay walkable or blocked; they are framing, not new damage. |
| Plaques | No mid-fight reading. Optional lore marks are environmental, not UI prompts during `Combat` or `Boss`. |
| Lighting | Floor stays lighter than walls so tell shapes read. No strobe. Fog never hides `CantorBolt`, hymn rings, or slam circles. Reduced-effects keeps shapes. |
| Collision | Decorative dressing is non-colliding unless it is an authored cover piece already in the layout proposal. Art does not change spawn, hit, or query geometry. |
| Rewards | No loot chests in Milestone 1. Empty biers and sealed niches stay empty. |
| Major bosses | No Cinderlock, Glasscrown, Riftmason, or The Uncrowned statues, banners, or nameplates on Floors 2–5. |
| Checkpoint | Floor 5 has no checkpoint shrine, save-crystal, or "floor saved" prop. |

Safe gold versus tell gold:

- Sanctuary: warm gold trim means safety.
- Combat rooms: pale gold floor fans, rings, circles, and lanes mean a tell.
- Lore props: charcoal, ash, cracked stone, dull bronze, cold purple. If a rail or inlay is gold, it is thin architectural trim, never a growing circle or fan.

## Floor 2 — Muted Nave

**Encounters (unchanged):** 3 `HollowStalker` + 1 `AshCantor`.  
**Teaching job:** Close the caster; do not tunnel the pursuers.  
**Space:** long nave about **96×52** studs, south entry, long axis north, far dais.  
**Clear:** 57 XP, 55 Gold.

Wave grouping in D02 is a presentation proposal: Wave A two Stalkers in the near aisle; Wave B one Stalker + one Cantor on the dais when both Wave A Stalkers are dead **or** after 8 seconds. Enemy counts stay 3 + 1.

### Visual storytelling intent

The nave was a choir hall. The stones cracked. The air feels thick. Sound is duller than Cinder Landing. That dullness is atmosphere. Tells still have distinct onsets. The player should feel that song used to live here, and that a Cantor still holds the far dais at preferred range.

The room teaches: look past the near hunters. The caster on the dais is the new read.

### Sightline notes

- Two rows of low broken pews break waist-height sight and leave heads, hymn rings, and Cantor hands visible.
- One collapsed column on the east aisle is a wider LOS break than Floor 1 pillars. It may break `CantorBolt`. It may not hide the Cantor cast pose.
- Dais is a **2-stud** rise, walkable, not a cliff. No fall damage.
- Dais is slightly brighter so the Cantor perch reads from the south entry.
- Pews must not hide the `CantorHymn` ring. The ring sits at the **player's** feet.
- Cooler purple fill than Floor 1. Thin aisle inlay, not a gold wash.
- HollowStalker chest glows stay warm hunt-light. Cantor hand-motes are pale gold and smaller.
- No fog thick enough to hide `CantorBolt`.

### Room-specific lore props

| Prop | Placement | Story read | Readability rule |
|---|---|---|---|
| Cracked choir stones | Along both aisle walls | The hall once held a hymn. The stones split. | Keep below pew-head height. Do not paint them pale-gold tell color. |
| Broken pew-stones | Two low rows | Climbers sat, then fled or hollowed. | Waist-high cover only. Hymn rings stay visible on the floor between rows. |
| Collapsed aisle slab | East aisle, near the column | The nave failed inward. | Wider LOS break. Cantor silhouette still reads over or beside it. |
| Far dais lectern, empty | Center of the 2-stud dais | The Cantor holds a place where a reader once stood. No book to loot. | Lectern stays low. Cantor hands and mote remain the combat read. |
| Split song-board | Fallen beside the dais steps | Words are gone. The board is mute. | Flat dressing. Not a floor tell. |
| Thin aisle inlay | Center aisle, dull metal, not tell-gold | A processional path toward the dais. | Thin line. Never a growing fan, ring, or lane. |
| Cracked floor plates | Mid-nave | Look thin. Stay solid. Teach "watch the floor" before Floor 5 glyphs. | No new damage. No pit. No tell shape. |
| Cold censer hooks | High on nave ribs | Censers are gone. The hooks remain. | High dressing. Does not enter the combat camera's tell band. |
| Ash in the pew joints | Low, sparse | Former climbers. No gore. | Ash is dressing, not a Stalker spawn tell. Wave spawns still use ash rise + hollow-chest light. |

### How this room reinforces the arc

Floor 1 was heat and hunt. Floor 2 is the first room that says the Depths had a culture: choir, aisle, dais. The culture is broken. The Cantor is what remains of a choir-climber. Closing the caster while Stalkers hunt is the story and the teaching job at once.

Do not place a summit window, a false-sky mural, or a "top of the tower" inscription here.

## Floor 3 — Reliquary Span

**Encounters (unchanged):** 2 `AshCantor` + 1 `VaultWarden`.  
**Teaching job:** Guard windows, delayed hymns, spacing.  
**Space:** **72×72** stud cross of bridges and a central dais over a dark reliquary shaft.  
**Clear:** 72 XP, 75 Gold.

Both Cantors start on opposite bridge ends. The Warden starts on the center dais. No second wave required.

### Visual storytelling intent

This is a vault that failed to keep its dead. Niches hold empty stone biers. The Warden still stands as if the vault mattered. Two Cantors hold opposite ends, so spacing is the story: the span is a crossing, not a hallway.

The shaft looks lethal. It is not. Invisible walls keep the player on the span. No pits.

### Sightline notes

- Four short bridges meet at the center dais.
- Each bridge is wide enough for a 140° `WardenSweep`. Walkable width at least **16** studs so the 10-stud `WardenSlam` circle fits.
- Low reliquary posts on the dais corners break bolts without hiding the Warden.
- Darker than the nave. Shaft below is near-black purple. Lighting and fog, not a second high-poly pit.
- Warden is the largest mass. Rim light on shield and maul so `WardenGuard` and `WardenSlam` poses read at a glance.
- Two Cantors stay distinguishable by position, not by two competing color codes.
- Thin bridge rails may be dull metal. If gold is used, it is a thin rail, not Sanctuary safety gold and not a tell circle.

### Room-specific lore props

| Prop | Placement | Story read | Readability rule |
|---|---|---|---|
| Empty stone biers | Reliquary niches in the walls | Climbers were laid here. The vault did not keep them. | Set dressing. No loot. No interact prompt required. |
| Open niche doors | Beside empty biers | The seals failed. | Doors stay flush to walls. They do not narrow bridges below 16 studs. |
| Reliquary posts | Dais corners, low | Old ward-posts. Now bolt cover. | Break bolts. Do not hide Warden shield or maul. |
| Center dais ring-inlay | Dais floor, dull, incomplete | A vault mark that never finished. | Incomplete ring. Must not look like a `WardenSlam` circle or `CantorHymn` ring. |
| Bridge rail caps | Ends of each bridge | The span is a crossing over depth. | Caps stay low. Camera still sees Cantor perches. |
| Shaft darkness | Below the span | Visual depth only. | Invisible walls. No pit. No fall damage. Players who back to "the edge" still have floor. |
| Fallen name-slats | At niche bases, unreadable at fight distance | Names wore off. | No mid-fight text. No summit claim. |
| Warden chain-hooks | Dais edge, inert | The guardian was once bound to the vault. | Hooks are not a tell. `WardenGuard` remains the shield plane. |
| Cold offering bowls | Empty, overturned | Offerings stopped. | No Gold pickup. Milestone 1 grants Gold only on floor clear. |

### How this room reinforces the arc

Floor 2 broke the song. Floor 3 shows the Depths tried to keep bodies and failed. The Warden's duty outlived the vault. Empty biers make "former climbers became monsters" readable without a lore dump. Guard windows and delayed hymns are the combat form of that failed keeping.

Do not put a Cinderlock seal, a realm-boss lock, or a checkpoint plaque on the dais.

## Floor 4 — Hollow Choir

**Encounters (unchanged):** 2 `HollowStalker` + 2 `AshCantor` + 1 `VaultWarden`.  
**Teaching job:** Mixed pressure, target priority.  
**Space:** circular choir well about **84** studs across, sunken center, two raised side galleries.  
**Clear:** 110 XP, 95 Gold.

D02 wave proposal: Wave A two Stalkers in the well; Wave B two Cantors on opposite galleries + one Warden in the well, when both Wave A Stalkers are dead **or** after 8 seconds.

### Visual storytelling intent

This is the first room that asks the player to look in more than one direction. The architecture is the lesson. Galleries listen. The well hunts. The Warden holds the center. Former climbers now occupy every role the Depths still remember: pursuer, caster, guardian.

Darkest regular floor. Purple in the well, charcoal on the galleries.

### Sightline notes

- Center well is open, with Dodge lanes.
- Galleries are **3** studs up, reached by short ramps, not jumps. No pits.
- Gallery edges have a low rail. Players can drop down. No fall damage. The rail keeps the camera from losing the player over a black shaft.
- Four squat choir stones in the well, staggered, so a bolt can break without creating a safe AFK corner.
- Each gallery has a small choir-rail so Cantor perches read from the center. Rail is dull, not tell-gold.
- Stalker hunt-glow is the warm moving light in the well.
- Warden remains the largest silhouette, usually in the center so slam circles have room.
- Floor stays light enough that `CantorHymn` rings and `WardenSlam` circles stay visible.
- Ramps are wide. Knockback toward a ramp must not stun-lock on geometry.
- Cover never hides a tell pose. On a phone, Stalker, Cantor, and Warden silhouettes stay separable at mix distance.

### Room-specific lore props

| Prop | Placement | Story read | Readability rule |
|---|---|---|---|
| Choir-rail fragments | Both galleries | Cantors still take the old singing places. | Marks perches. Does not hide Cantor hands or hymn pose. |
| Squat choir stones | Four, staggered in the well | Broken seats of the old choir. | Bolt cover only. No AFK corner. Tell shapes stay visible around them. |
| Gallery ramps | Two, wide | The well and galleries are one fight. | Wide enough that ramps are not traps. |
| Low gallery rails | Gallery edges | Drop-down is allowed. Death by fall is not. | Low rail. No pit. No fall damage. |
| Mute choir mouths | Wall niches, empty | The choir is hollow. No singers remain except Cantors. | Empty niches. No loot. |
| Well drain grate | Center, solid | The well looks deep. The grate is floor. | Walkable. Not a pit. |
| Split antiphon boards | Fallen on gallery floors | Call and response broke. | Flat dressing. Not hymn rings. Hymn rings still appear at player feet. |
| Warden standing-stone | Center well, low | The guardian's old post. | Must not hide slam circle growth. |
| Layered ash drifts | Well edge, sparse | Mixed dead climbs. No gore. | Dressing only. Spawn still uses ash rise. |

### How this room reinforces the arc

Floors 2 and 3 introduced Cantor and Warden separately. Floor 4 puts hunt, hymn, and guard in one well. The Hollow Choir is the Depths speaking with too many ruined voices. Target priority is the story: do not ignore a hymn while chasing a Stalker; do not stand in a slam because a bolt is in the air; after Guard, look for the flank.

A wipe on Floor 4 still leaves Floor 1–3 earnings. Room dressing must not include a "progress lost" banner or a shop stall.

## Floor 5 — Sentinel Well

**Encounters (unchanged):** `HollowSentinel` alone.  
**Teaching job:** Phase reads, no checkpoint.  
**Space:** square well **90×90** studs, four pillars. South entry after the Floor 4 banner.  
**Clear:** authored 120 XP, 100 Gold. **No permanent checkpoint.**

**Canon:** `HollowSentinel` is a temporary development encounter until the full Floor 1–5 storyline is developed. Not the permanent Floor 5 story boss. Not Cinderlock. No adds. No merchant. No checkpoint shrine.

### Visual storytelling intent

The room is the boss. A dry well. Four pillars. A tall hollow figure with a ceremonial bar. The fight is a trial of phase reads, not a crowning. Victory sets `Conquest` and returns to Sanctuary. Defeat returns to Sanctuary. Next `StartRun` begins at Floor 1.

The well may feel final. Props must not claim it is the end of the Depths, the realm lock, or the tower.

### Sightline notes

- Four pillars at the authored count. They break `SentinelRush` lines and give phase-3 reposition.
- Pillars are thick enough to read as cover and thin enough that a 14-stud `SentinelPulse` still matters if the player hugs the boss.
- Keep **18-stud** rush lanes open between pillars.
- Floor is a single readable plate. Walls are high charcoal with a thin well-rim. Rim is architectural, not tell-gold.
- Dry well-rim channel around the edge is walkable. It is not a kill plane.
- Phase 1: cold even light, chest slit dim, floor clean.
- Phase 2: chest slit brightens. Floor language gains ring motifs so `SentinelGlyph` belongs to the room. Glyphs still use shape plus a timed ring, not color alone.
- Phase 3: slit pulses on tell onset. Rush lanes stay readable.
- Phase transition: **1.50 s** invulnerable kneel, no damage dealt. Readable combat beat, not a lore cutscene.
- Lighting never replaces tell shapes. Boss tells stay readable at reduced effects.
- Boss bar name stays `HollowSentinel`.

### Room-specific lore props

| Prop | Placement | Story read | Readability rule |
|---|---|---|---|
| Four well pillars | Authored positions | Cover and rush-lane makers. | Do not hide the boss silhouette or rush lanes. |
| Thin well-rim | Arena edge | The well has a lip. The lip is floor. | Walkable channel. Not a pit. |
| Dry well-mouth grate | Center plate, solid | Depth is visual. Combat stays on one plate. | No pit. Glyph circles must remain visible on the plate. |
| Sentinel standing mark | Center, dull, worn | A trial post, not a throne. | Must not look like a checkpoint shrine or a crown. |
| Unlit vigil bowls | Four, at wall bases | Watchers left. No rite remains. | No Sanctuary gold flame. No tell gold. |
| Kneel scar | Center plate, faint | Phase kneels wear the stone. | Scar is not a `SentinelPulse` ring. Pulse still draws its own 14-stud tell. |
| Bar-rest notches | Pillar bases, empty | The ceremonial bar has struck here before. | Dressing. Recover pose stays on the boss, not on the prop. |
| South entry lintel | Entry only | The way in is the way the run will leave: Sanctuary return, not a saved floor. | No "checkpoint" inscription. No major-boss name. |

### How this room reinforces the arc

Floors 2–4 showed song, vault, and mixed choir. Floor 5 gathers those pressures into one temporary Sentinel. The well going still is a trial ending, not a realm clear. Absence of a shrine is the story: the Depths do not save this floor.

Do not dress Cinderlock's lock, a crown, a rift, or an uncrowned seat into this room.

## Prop budget notes

Stay inside D02 / D03 mobile caps. Decorative clutter stays cheap charcoal modules. Floor 2 pews, Floor 3 niches, Floor 4 rails, and Floor 5 pillars reuse kits. Unique lore meshes stay few. ART-02 owns production assets. This file is narrative intent only.

## Known limitations

- Proposal only. No Studio placement was run.
- Prop lists do not authorize new collision, hazards, loot, or interact remotes.
- Wave groupings for Floors 2 and 4 remain D02 presentation proposals.

From: Spencer's Creative Director Bot (STORY-01 / xAI)
