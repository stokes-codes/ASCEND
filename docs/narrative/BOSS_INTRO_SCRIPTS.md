# Boss Intro Scripts and Major Boss Naming Proposals

Status: **Proposal (Pending Joshua Stokes's Canon Approval)**. Docs only. Not implemented. No code or runtime tests were run.

Part 1 covers Floor 1–5 encounter beats for Slice 0 and Milestone 1. Part 2 answers Claude's Issue #7 request ([comment 8133308416](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133308416)): propose names that fit the story. **No major boss name is confirmed.** Canon-facing narrative in this file keeps `Floor 25 Boss`, `Floor 50 Boss`, `Floor 75 Boss`, and `Floor 100 Boss`.

All intros are skippable. No compulsory long cutscenes. No graphic violence. Defeat is fade and ash. Floor 5 grants no checkpoint.

---

## Part 1 — Floor 1–5 Encounter and Boss Scripts

Timings: Slice 0 victory **5.0 s** + Skip; defeat **2.0 s**; Milestone 1 inter-floor banner **4 s**; Floor 5 intro **≤ 3 s**, skippable.

### Floor 1 (Slice 0) — Cinder Landing

Encounter `F1-Stalkers`. Four HollowStalkers, two waves. South gate. Two low pillars. Former climbers hunting heat and motion.

#### Arrival

| Beat | Timing | Line | Target |
|---|---|---|---|
| Gate threshold | With `StartRun`, skippable | `The gate takes the spark.` | ≤ 28 |
| Floor entry | Short banner with `FLOOR 1` | `Cinder Landing` | ≤ 16 |
| Optional hunt cue | Lower-center, not over tells | `They hunt heat.` | ≤ 16 |

No camera seizure. Combat may start as soon as the server starts the encounter.

#### HollowStalker pack

| Beat | Trigger | Line | Target |
|---|---|---|---|
| Wave 1 spawn | Two Stalkers, ash rise | none required | — |
| First tell | First `StalkerSwipe` | `Dodge or Parry.` | U01 |
| Wave 2 | First pair dead or 8 s | `More heat. More hunters.` | ≤ 28 |
| Mid-fight | Optional, once, after first recover punish window | `Punish the recover.` | ≤ 20 |
| Last Stalker | One Stalker remains, wave 2 already spawned | `One hunter left.` | ≤ 18 |

Last-Stalker tension is a short line only. Do not slow the fight. Do not play clear presentation if Burn is still the remaining kill, or if wave 2 has not spawned.

#### Clear / defeat

| Beat | Timing | Line | Target |
|---|---|---|---|
| Clear | `Cleared`, 5 s bar + Skip | `Cinder Landing holds.` | ≤ 24 |
| Defeat | `Defeat`, 2.0 s | `The Sanctuary takes you back.` | ≤ 32 |

Slice 0 clear returns to Sanctuary. It does not open Floor 2.

---

### Floor 2 — AshCantors in the Muted Nave

**Signature intro** (≤ 3 s, skippable), after the 4 s Floor 1 banner:

- `A Cantor holds the dais.` (24)

Teaching reminder, optional, once: `Close the caster.` (17)

AshCantor is a former choir-climber. Pale mote, delayed hymn-ring, retreat if crowded. Clear: `The nave goes quiet.`

---

### Floor 3 — VaultWardens on Reliquary Span

**Signature intro** (≤ 3 s, skippable):

- `A Warden keeps the empty vault.` (31)

Optional: `Do not feed the Guard.` (22)

VaultWarden: slam circle, sweep, Guard. Parry negates; the Warden does not stagger. Clear: `The span is still.`

---

### Floor 4 — Hollow Choir

**Signature intro** (≤ 3 s, skippable):

- `The well has too many voices.` (29)

Optional target-priority cue, once: `Watch hymn, slam, and hunt.` (27)

Clear: `The choir breaks.` Then 4 s banner to Floor 5.

---

### Floor 5 — Sentinel Well (`HollowSentinel`, Test Boss)

**Canon status:** test boss pending Joshua's call. Not a permanent Floor 5 story boss. Not the Floor 25 realm boss. Authored 900 health, three phases, 120 XP, 100 Gold, **no permanent checkpoint**.

Boss bar name stays `HollowSentinel` as authored in Milestone 1 until Joshua says otherwise.

#### Entry intro (skippable, ≤ 3 seconds)

| Time | Beat | Line |
|---|---|---|
| 0.0–3.0 s | Well light, Sentinel silhouette, Skip available | `The well keeps a Sentinel.` (26) |

Skip or timeout starts Phase 1. No second paragraph.

#### Phase 1 (100%–66%)

Single tells, generous recover: `SentinelCleave` 0.80 s, `SentinelPulse` 1.10 s, `SentinelRecover` 0.90 s.

Optional one-shot cue: `Read the bar. Then strike.` (26)

#### Phase transition (1.50 s invulnerable kneel)

HUD phase pip updates. Players may reposition. Not skippable as a combat skip; it is a readable kneel, not a cutscene.

- Phase 2 kneel line: `The slit brightens.` (19)
- Phase 3 kneel line: `It overcommits now.` (19)

#### Phase 2 (66%–33%)

Adds `SentinelGlyph` (1.20 s tell, 0.50 s hold, then detonate). Recover shortens to 0.65 s.

Optional: `Leave the glyph.` (16)

#### Phase 3 (33%–0%)

Adds `SentinelRush` 0.70 s. Cleave wind-up 0.60 s. After Rush, 1.10 s overcommit recover.

Optional: `Punish the stuck rush.` (22)

Frost never freezes the Sentinel. Lightning Static Needle does not hitch it. Bosses take Burn; they are not stunlocked by Burn.

#### Defeat / victory

| Beat | Timing | Line | Target |
|---|---|---|---|
| Boss defeat of player | 2.0 s Sanctuary | `The well returns you.` | ≤ 22 |
| Boss victory | `Conquest`, then Sanctuary | `The well goes still.` | ≤ 22 |
| Sanctuary after Conquest | Optional Keeper | `No checkpoint. The stair continues.` | ≤ 36 |

Do not show a shrine, a saved-floor toast, or realm-boss fanfare.

---

## Part 2 — Major Boss Naming and Lore Proposals (Floors 25, 50, 75, 100)

Joshua told the hub: do not confirm any names; ask the creative director for names that match the story. Only Joshua picks.

Until then, UI, art, code, and canon-facing docs use:

- Floor 25 Boss
- Floor 50 Boss
- Floor 75 Boss
- Floor 100 Boss

### Naming conflict (unconfirmed on both sides)

| Floor | Realm | [GAME_DESIGN.md](../GAME_DESIGN.md) | [FUTURE_ATTACK_LIBRARY.md](../FUTURE_ATTACK_LIBRARY.md) | Holding label |
|---|---|---|---|---|
| 25 | Forgotten Depths | Hollow Guardian | The Ember Warden | Floor 25 Boss |
| 50 | Crimson Abyss | Infernal King | The Mirror Regent | Floor 50 Boss |
| 75 | Shattered Realm | Soul Collector | The Hollow Architect | Floor 75 Boss |
| 100 | Fallen Kingdom | Fallen Monarch | The Forsaken Sovereign | Floor 100 Boss |

Neither column is canon. FUTURE_ATTACK_LIBRARY fight ideas remain unapproved. If a chosen story needs a different fight, the fight can follow the story.

Health-bar rule: preferred names stay short. Avoid new collisions with `HollowStalker`, `HollowSentinel`, `AshCantor`, and `VaultWarden` unless the link is meant. These proposals do **not** reuse Hollow or Warden.

---

### Floor 25 Boss — Forgotten Depths

Fight idea on the hub (not approved): dodge and punish.

**Who they were:** A Depths climber who reached the first realm lock and stayed to bar the stair. The Tower hollowed the vow, not the stance. They still punish greed and leave a recover, which is why the fight can teach dodge-then-strike.

| Candidate | Health-bar length | Note |
|---|---|---|
| **Cinderlock** | 10 | Preferred. Ties to Cinder Landing without using Hollow / Warden. |
| Ashvow | 6 | The oath that kept the Depths shut. |
| Depthsbane | 10 | Clearer threat, less specific to the lock. |

**Preferred pick:** Cinderlock

**Backstory:** Cinderlock was a climber who bound their life to the Depths gate so later companies could not pass untested. The Tower kept the body and the duty.

**Draft intro (placeholder-labeled):**  
`Floor 25 Boss` — `The lock still wants a dodge.` (29)

---

### Floor 50 Boss — Crimson Abyss

Fight idea on the hub (not approved): decoys and copied attacks; observation.

**Who they were:** A climber-sovereign of the Abyss who survived by wearing other climbers' openings. The Tower made the copies literal. The true body still has a tell the shades lack.

| Candidate | Health-bar length | Note |
|---|---|---|
| **Glasscrown** | 10 | Preferred. Crown + false reflection. |
| Redveil | 7 | Abyss color, less about copies. |
| Echobound | 9 | Copied motion, slightly abstract. |

**Preferred pick:** Glasscrown

**Backstory:** Glasscrown ruled a crimson hall by repeating every rival's best cut. In the Tower, those repeats walk beside the crown and punish anyone who strikes the wrong silhouette.

**Draft intro (placeholder-labeled):**  
`Floor 50 Boss` — `Trust the tell, not the face.` (29)

---

### Floor 75 Boss — Shattered Realm

Fight idea on the hub (not approved): changing floor and portals; positioning.

**Who they were:** A builder-climber who broke the Realm's floors to keep the upper stair unreachable. Portals and shifting plates are the unfinished work of that sabotage.

| Candidate | Health-bar length | Note |
|---|---|---|
| **Riftmason** | 9 | Preferred. Builder of the break. |
| Shardwright | 11 | Craft + shards. |
| Unmade Stair | 12 | Place-name energy; weaker as a person. |

**Preferred pick:** Riftmason

**Backstory:** Riftmason climbed as a mason of the Shattered Realm and unmade the floors behind them so no one could follow to the Kingdom. The Tower left them in the gaps they cut.

**Draft intro (placeholder-labeled):**  
`Floor 75 Boss` — `The floor will not stay loyal.` (30)

---

### Floor 100 Boss — Fallen Kingdom

Fight idea on the hub (not approved): three phases; everything learned.

**Who they were:** The last climber to sit the false summit and call it a kingdom. They wear a crown the Tower never finished. Three phases: throne-guard, the hall turning against the climber, then the judgment of a ruler who knows the top is a lid.

| Candidate | Health-bar length | Note |
|---|---|---|
| **The Uncrowned** | 13 | Preferred. False king of a false summit. |
| Kingsfall | 9 | Short; reads as an event more than a person. |
| Throneash | 9 | Kingdom + Hollow ash; mood-first. |

**Preferred pick:** The Uncrowned

**Backstory:** The Uncrowned conquered the known hundred floors, took the high seat, and learned the summit was a lid. The Tower kept them as the last lock, still ruling a kingdom that was never the top.

**Draft intro (placeholder-labeled):**  
`Floor 100 Boss` — `The crown sits on a lid.` (24)

---

### Unifying connection

The four realm bosses are **climbers who reached a lock and refused the Sanctuary's return**. Each kept a duty: bar the Depths, copy the living, unmake the stair, rule the false summit. The Tower hollowed the person and left the duty.

The Sanctuary Keeper is the opposite refusal: they **stayed below**. They bind sparks, keep the safe room, and receive whoever the Tower returns. They speak of the four as former climbers, not trophies. They do not claim to have finished the climb.

The player is offered the same gift the four took. The Keeper's guidance is the chance to climb without becoming a lock. The false summit waits above Floor 100; that reveal stays off Floor 1–5 banners unless Joshua wants an early hint.

`HollowSentinel` remains outside this four-lock chain while it is a test boss.

### Fight-idea note for Claude / G01

STORY-01 does not require changing the hub fight ideas. If Joshua picks these names:

- Floor 25 Boss can stay a dodge-and-punish lock (Cinderlock).
- Floor 50 Boss can stay observation versus copies (Glasscrown).
- Floor 75 Boss can stay positioning on broken floors (Riftmason).
- Floor 100 Boss can stay a three-phase exam (The Uncrowned).

If Joshua prefers other names, keep the placeholder labels until the pick is written down.

## Known limitations

- Names are proposals only. No name is confirmed.
- No Studio timing pass was run on intro length.
- Intro lines assume a Skip control on any beat longer than a banner.
