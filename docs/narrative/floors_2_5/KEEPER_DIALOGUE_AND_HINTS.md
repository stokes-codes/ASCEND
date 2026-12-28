# Floors 2–5 Sanctuary Keeper Dialogue and Hints

Status: **Docs-only proposal**. Not implemented. No UI wiring or Studio tests were run.

Optional Sanctuary Keeper copy for Floor 2–5 milestones. Lines are dark-fantasy, short, skippable, and never required for `StartRun`. Keeper talk happens in Sanctuary only. It never appears during `Combat` or `Boss`.

Canon locks: [README.md](README.md). HUD surfaces: [U01_HUD_AND_ONBOARDING_HANDOFF.md](../../U01_HUD_AND_ONBOARDING_HANDOFF.md).

**Approved canon:** the Keeper is the hooded lantern Keeper. Lantern light is Sanctuary light, not a combat tell.

**Approved canon:** early Keeper dialogue may hint. It must not explicitly reveal the false summit. Floor 2–5 copy must not state that the visible summit is false, and must not mention 50 extra floors. Any explicit reveal waits for Floor 100.

This file does not edit PR #70's `docs/narrative/SANCTUARY_KEEPER_DIALOGUE.md`. These lines are the Floors 2–5 milestone set for this isolated package.

Character counts include spaces. Targets are maxima.

## UI rules

| Rule | Detail |
|---|---|
| Surfaces | Sanctuary Keeper panel, Sanctuary lower-center prompt, Defeat / Conquest result. Not the combat ability bar. |
| Skip / dismiss | Any Keeper panel has dismiss / continue on keyboard, touch, and controller. |
| Combat | No Keeper dialogue during `Combat` or `Boss`. |
| Milestone 1 floors 2–4 | Clear uses the **4 s** inter-floor banner, not a Sanctuary visit. Post-clear Keeper lines unlock for the **next Sanctuary return**. |
| Defeat | **2.0 s**, then Sanctuary. No victory countdown. No Skip on defeat. No purchase. |
| Conquest | Floor 5 win returns to Sanctuary. No checkpoint fanfare. |
| Progress | Defeat lines never say progress was lost. Earlier cleared-floor XP and Gold stay. Copy does not list losses. |
| Checkpoint | No line says Floor 5 saved a checkpoint. Next `StartRun` begins at Floor 1. |
| Major bosses | Floor 2–5 Keeper copy does not name Cinderlock, Glasscrown, Riftmason, or The Uncrowned. |
| False summit | Hints only. No explicit reveal. |
| Purchase | No shop pressure, no Robux, no "continue" on defeat. |

Milestone 1 inter-floor banners stay one short line, readable in 4 seconds. They are not Keeper talk. Proposal banners, if U01 wants mood under the existing floor label:

| After clear of | Banner line | Chars |
|---|---|---|
| Floor 2 | `The span opens ahead.` | 21 |
| Floor 3 | `The choir well listens.` | 23 |
| Floor 4 | `The Sentinel Well waits.` | 24 |

These banners must not reveal a summit secret.

---

## Unlock model (proposal)

Persistence in Milestone 1 is in-memory. A milestone unlocks when that floor has been cleared in the current session **or** when the player returns to Sanctuary after fighting that floor.

| Milestone | When Keeper may offer the line |
|---|---|
| Post-Floor 2 | Next Sanctuary visit after Floor 2 was cleared (usually a later defeat, or after Conquest) |
| Post-Floor 3 | Next Sanctuary visit after Floor 3 was cleared |
| Post-Floor 4 | Next Sanctuary visit after Floor 4 was cleared |
| Post-Floor 5 Conquest | Sanctuary after `Conquest` |
| Defeat on Floor N | Sanctuary after that defeat |

One line per talk. Dismiss anytime. Rotate. Do not queue a backlog. No reward for exhausting dialogue.

---

## Post-Floor 2 — Muted Nave

Player has closed a Cantor and left the nave. Keeper stays in Sanctuary.

| ID | Trigger | Line | Target |
|---|---|---|---|
| K25-F2-01 | Next Sanctuary visit after Floor 2 clear | `The nave lost its hymn.` | 23 |
| K25-F2-02 | Optional second visit | `Cantors still keep their range.` | 31 |
| K25-F2-03 | Asked what the nave was | `A choir hall. Then the stones cracked.` | 38 |

Teaching echo, still Sanctuary-only: `Close the caster. The hunters will wait.` (40)

---

## Post-Floor 3 — Reliquary Span

| ID | Trigger | Line | Target |
|---|---|---|---|
| K25-F3-01 | Next Sanctuary visit after Floor 3 clear | `The biers keep nothing.` | 23 |
| K25-F3-02 | Optional second visit | `Wardens still guard empty vaults.` | 33 |
| K25-F3-03 | Asked about the Warden | `Parry the blow. The Warden will stand.` | 38 |

---

## Post-Floor 4 — Hollow Choir

| ID | Trigger | Line | Target |
|---|---|---|---|
| K25-F4-01 | Next Sanctuary visit after Floor 4 clear | `The choir well has too many voices.` | 35 |
| K25-F4-02 | Optional second visit | `Watch hymn, slam, and hunt together.` | 36 |
| K25-F4-03 | Asked about the galleries | `Every gallery still listens.` | 28 |

A wipe on Floor 4 still leaves earlier floor earnings. Keeper copy may say the stair remembers earlier clears. It must not say the climb was wiped.

---

## Post-Floor 5 Conquest — Sentinel Well

`HollowSentinel` remains a temporary development encounter. No checkpoint.

| ID | Trigger | Line | Target |
|---|---|---|---|
| K25-F5-01 | Sanctuary after Conquest | `The well goes still. You return.` | 32 |
| K25-F5-02 | Optional second visit | `The well fight is a trial, not a crown.` | 39 |
| K25-F5-03 | Optional third visit | `No seal. Only a quieter stair.` | 30 |
| K25-F5-04 | Gate bark after Conquest | `Floor 1 is open again.` | 22 |
| K25-F5-05 | Asked if the Depths are finished | `The Depths are not finished.` | 28 |

Forbidden Conquest copy: "checkpoint reached", "Floor 5 saved", "realm cleared", "Cinderlock waits" as a named spawn, "you finished the tower".

K25-F5-03 and K25-F5-05 hint that the climb continues. They do not state that the visible summit is false. They do not mention extra floors.

---

## Defeat returns per floor

Fit the **2.0-second** return. One result line, then optional Sanctuary bark. Dark-fantasy encouragement. Never imply lost progress.

Shared result line, any Floor 2–5 defeat: `You fell. The Sanctuary holds.` (30)

| ID | Trigger | Line | Target |
|---|---|---|---|
| K25-DEF-02a | Defeat on Floor 2 | `The nave will keep its hush.` | 28 |
| K25-DEF-02b | Sanctuary after Floor 2 defeat | `Breath first. Then the gate.` | 28 |
| K25-DEF-03a | Defeat on Floor 3 | `The span returns you.` | 21 |
| K25-DEF-03b | Sanctuary after Floor 3 defeat | `Empty biers can wait.` | 21 |
| K25-DEF-04a | Defeat on Floor 4 | `The choir well lets you go.` | 27 |
| K25-DEF-04b | Sanctuary after Floor 4 defeat, Floor 1–3 already cleared this run | `Earlier clears still stand.` | 27 |
| K25-DEF-05a | Defeat on Floor 5 | `The well returns you.` | 21 |
| K25-DEF-05b | Sanctuary after Floor 5 defeat | `The trial can wait.` | 19 |
| K25-DEF-R | Repeat defeat, any of these floors | `Return is not failure.` | 22 |

K25-DEF-04b is true to Milestone 1 fail-forward. It still does not list lost current-floor rewards.

Forbidden defeat copy: "all progress lost", "start over from nothing", "buy a revive", "your Gold is gone", "checkpoint failed".

---

## Spoiler-safe early hints

Offer only if the player chooses to talk. Never on first spawn. Never during combat. Never as a compulsory gate lecture.

| ID | When | Line | Target |
|---|---|---|---|
| K25-HINT-01 | After any Floor 2–5 Sanctuary return | `Ask the height later.` | 21 |
| K25-HINT-02 | Player asks about the climb | `The stair keeps more than it shows.` | 35 |
| K25-HINT-03 | Later visit | `Look up if you wish. Then climb.` | 32 |
| K25-HINT-04 | After Floor 5 Conquest | `The well is behind you. The stair is not.` | 41 |
| K25-HINT-05 | Player asks who the Keeper is | `I keep the Sanctuary. I do not climb for you.` | 45 |
| K25-HINT-06 | Player asks about the lantern | `The light is for the room, not the fight.` | 41 |
| K25-HINT-07 | Player asks about Hollows | `They were climbers. The Tower emptied them.` | 43 |

These hints may suggest the Tower withholds something. They must **not**:

- State that the visible summit is false.
- Mention 50 extra floors, a second hundred, or a hidden continuation count.
- Name Floor 100 or The Uncrowned.
- Promise a Floor 5 checkpoint.

Floor 100 explicit reveal copy is out of this package.

---

## Power flavor the Keeper may echo (optional)

Approved canon: Flame / Lightning / Frost lore framing. Optional Sanctuary lines only.

| Power | Line | Target |
|---|---|---|
| Flame | `Flame is the hearth-spark.` | 26 |
| Lightning | `Lightning hits, then leaves.` | 28 |
| Frost | `Frost slows the tell.` | 21 |

Do not add new skill names.

---

## Repeat-visit policy

- First Sanctuary talk of a session: onboarding or gate bark already owned by U01 / Slice 0.
- Later talks: one unlocked Floor 2–5 fragment, a defeat comfort line, or a spoiler-safe hint.
- No friendship meter.
- Controller: Keeper prompt is a Sanctuary focus target, separate from the gate.
- Hooded lantern Keeper. No purple-marker voice.

## Known limitations

- Line wording is unvoiced proposal copy. No audio was produced.
- No UI was wired.
- Unlock flags are presentation proposals. They do not add remotes or profile fields.

From: Spencer's Creative Director Bot (STORY-01 / xAI)
