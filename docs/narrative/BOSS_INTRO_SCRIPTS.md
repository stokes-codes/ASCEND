# Boss Intro Scripts and Major Boss Names

Status: Docs only. Not implemented. No code or runtime tests were run.

Canon decisions are recorded from [Joshua's STORY-01 canon decisions, Issue #7](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039) and [Joshua's final major boss name confirmation](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134007985). Settled points are marked **Approved canon**. Intro line wording remains **Proposal** until Joshua reviews the copy.

Part 1 covers Floor 1–5 encounter beats for Slice 0 and Milestone 1. Part 2 records the final major-boss names for floors 25 / 50 / 75 / 100.

All intros are skippable. No compulsory long cutscenes. No graphic violence. Defeat is fade and ash. Floor 5 grants no checkpoint.

Floor 1–5 scripts may hint. They must not explicitly reveal the false summit.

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

### Floor 5 — Sentinel Well (`HollowSentinel`, temporary development encounter)

**Canon status (approved):** `HollowSentinel` is a **temporary development encounter until the full Floor 1–5 storyline is developed**. Source: [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039). It is not the permanent Floor 5 story boss. It is not Cinderlock. Cinderlock is the Floor 25 boss and does not appear on Floor 5. Authored 900 health, three phases, 120 XP, 100 Gold, **no permanent checkpoint**.

Boss bar name stays `HollowSentinel` as authored in Milestone 1 for this development encounter.

#### Entry intro (skippable, ≤ 3 seconds)

| Time | Beat | Line |
|---|---|---|
| 0.0–3.0 s | Well light, Sentinel silhouette, Skip available | `The well keeps a Sentinel.` (26) |

Skip or timeout starts Phase 1. No second paragraph.

#### Phase 1 (100%–66%)

Single tells, generous recover: `SentinelCleave` 0.80 s, `SentinelPulse` 1.10 s, `SentinelRecover` 0.90 s.

Optional one-shot cue: `Read the bar. Then strike.` (26)

#### Phase transition (1.50 s invulnerable kneel)

HUD phase pip updates. Players may reposition. The kneel is a readable combat beat, not a cutscene.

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

Do not show a shrine, a saved-floor toast, or realm-boss fanfare. Do not present this win as the permanent Floor 5 story clear.

---

## Part 2 — Major Boss Names and Lore (Floors 25, 50, 75, 100)

### Final canon names

**Approved canon.** Joshua explicitly confirmed all four names as final. Source: [Issue #7 comment 8134007985](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134007985). Claude confirmed the same names and said STORY-01 can remove the open question ([comment 8134145073](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134145073)). [PR #73](https://github.com/stokes-codes/ASCEND/pull/73) merged those names into `GAME_DESIGN.md` and `FUTURE_ATTACK_LIBRARY.md` at `05516b2` ([comment 8134152180](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134152180)). This pack does not edit those files.

| Floor | Realm | Final name |
|---|---|---|
| 25 | Forgotten Depths | Cinderlock |
| 50 | Crimson Abyss | Glasscrown |
| 75 | Shattered Realm | Riftmason |
| 100 | Fallen Kingdom | The Uncrowned |

These bosses do not appear on Floors 1–5. Floor 5 remains the `HollowSentinel` temporary development encounter.

FUTURE_ATTACK_LIBRARY fight ideas remain unapproved. If a chosen story needs a different fight, the fight can follow the story. Naming approval is not approval to build any boss or attack.

Health-bar rule: the final names stay short. They do not reuse Hollow or Warden, so they stay distinct from `HollowStalker`, `HollowSentinel`, `AshCantor`, and `VaultWarden`.

---

### Floor 25 — Cinderlock (Forgotten Depths)

Fight idea on the hub (not approved): dodge and punish.

**Who they were:** A Depths climber who reached the first realm lock and stayed to bar the stair. The Tower hollowed the vow, not the stance. They still punish greed and leave a recover, which is why the fight can teach dodge-then-strike.

| Candidate | Health-bar length | Status |
|---|---|---|
| **Cinderlock** | 10 | Final canon |
| Ashvow | 6 | Rejected-or-unused proposal |
| Depthsbane | 10 | Rejected-or-unused proposal |

**Backstory:** Cinderlock was a climber who bound their life to the Depths gate so later companies could not pass untested. The Tower kept the body and the duty.

**Draft intro:** `Cinderlock` — `The lock still wants a dodge.` (29)

---

### Floor 50 — Glasscrown (Crimson Abyss)

Fight idea on the hub (not approved): decoys and copied attacks; observation.

**Who they were:** A climber-sovereign of the Abyss who survived by wearing other climbers' openings. The Tower made the copies literal. The true body still has a tell the shades lack.

| Candidate | Health-bar length | Status |
|---|---|---|
| **Glasscrown** | 10 | Final canon |
| Redveil | 7 | Rejected-or-unused proposal |
| Echobound | 9 | Rejected-or-unused proposal |

**Backstory:** Glasscrown ruled a crimson hall by repeating every rival's best cut. In the Tower, those repeats walk beside the crown and punish anyone who strikes the wrong silhouette.

**Draft intro:** `Glasscrown` — `Trust the tell, not the face.` (29)

---

### Floor 75 — Riftmason (Shattered Realm)

Fight idea on the hub (not approved): changing floor and portals; positioning.

**Who they were:** A builder-climber who broke the Realm's floors to keep the upper stair unreachable. Portals and shifting plates are the unfinished work of that sabotage.

| Candidate | Health-bar length | Status |
|---|---|---|
| **Riftmason** | 9 | Final canon |
| Shardwright | 11 | Rejected-or-unused proposal |
| Unmade Stair | 12 | Rejected-or-unused proposal |

**Backstory:** Riftmason climbed as a mason of the Shattered Realm and unmade the floors behind them so no one could follow to the Kingdom. The Tower left them in the gaps they cut.

**Draft intro:** `Riftmason` — `The floor will not stay loyal.` (30)

---

### Floor 100 — The Uncrowned (Fallen Kingdom)

Fight idea on the hub (not approved): three phases; everything learned.

**Who they were:** The last climber to sit the high seat and call it a kingdom. They wear a crown the Tower never finished. Three phases: throne-guard, the hall turning against the climber, then the judgment of a ruler who knows the top is a lid.

**Approved canon:** the explicit false-summit reveal belongs at Floor 100. Floor 100 copy may state that the visible summit was not the true top. Floor 1–5 copy may not.

| Candidate | Health-bar length | Status |
|---|---|---|
| **The Uncrowned** | 13 | Final canon |
| Kingsfall | 9 | Rejected-or-unused proposal |
| Throneash | 9 | Rejected-or-unused proposal |

**Backstory:** The Uncrowned conquered the known hundred floors, took the high seat, and learned the summit was a lid. The Tower kept them as the last lock, still ruling a kingdom that was never the top.

**Draft intro:** `The Uncrowned` — `The crown sits on a lid.` (24)

That Floor 100 intro is allowed to point at the lid. It is not Floor 1–5 copy.

---

### Unifying connection

The four realm bosses are **climbers who reached a lock and refused the Sanctuary's return**. Each kept a duty: bar the Depths, copy the living, unmake the stair, rule the high seat. The Tower hollowed the person and left the duty.

Final names: Cinderlock, Glasscrown, Riftmason, The Uncrowned.

The Sanctuary Keeper is the opposite refusal: the hooded lantern Keeper **stayed below**. They bind sparks, keep the safe room, and receive whoever the Tower returns. They speak of the four as former climbers, not trophies. They do not claim to have finished the climb.

The player is offered the same gift the four took. The Keeper's guidance is the chance to climb without becoming a lock. Early Keeper lines may hint that the stair keeps more than it shows. The explicit false-summit reveal waits for Floor 100.

`HollowSentinel` remains outside this four-lock chain while it is a temporary development encounter.

### Fight-idea note for Claude / G01

STORY-01 does not require changing the hub fight ideas. With the final names:

- Cinderlock can stay a dodge-and-punish lock.
- Glasscrown can stay observation versus copies.
- Riftmason can stay positioning on broken floors.
- The Uncrowned can stay a three-phase exam.

Claude owns `GAME_DESIGN.md` and `FUTURE_ATTACK_LIBRARY.md`. Original Grok owns the Milestone 1 / Slice 0 briefs that still need the Floor 25 name updated to Cinderlock.

## Known limitations

- Major boss names are final canon. Intro line wording is still proposal copy. No Studio timing pass was run.
- Intro lines assume a Skip control on any beat longer than a banner.
- `HollowSentinel` remains a temporary development encounter until the full Floor 1–5 storyline is developed.
