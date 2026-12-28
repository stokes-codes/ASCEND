# Sanctuary Keeper Dialogue

Status: Docs only. Not implemented. No code or runtime tests were run.

Canon decisions are recorded from [Joshua's STORY-01 canon decisions, Issue #7](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039). Settled points are marked **Approved canon**. Individual line wording remains **Proposal** until Joshua reviews the copy.

**Approved canon:** the Keeper is the hooded lantern Keeper, not the purple marker. Lines are optional, skippable, and short enough for Roblox UI.

**Approved canon:** early Keeper dialogue may hint. It must not explicitly reveal the false summit. It must not state that the visible summit is false, or that 50 floors appear after conquest. Any explicit reveal belongs at Floor 100.

**Approved canon:** final major boss names are Cinderlock, Glasscrown, Riftmason, and The Uncrowned. Source: [Issue #7 comment 8134007985](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134007985). Floor 1–5 Keeper lines do not name those bosses and do not imply they appear on these floors.

Authority: onboarding steps and timings follow [U01_HUD_AND_ONBOARDING_HANDOFF.md](../U01_HUD_AND_ONBOARDING_HANDOFF.md) and [SLICE_0_VERTICAL_SLICE.md](../SLICE_0_VERTICAL_SLICE.md). Victory return is **5.0 s** with Skip. Defeat return is **2.0 s**. Keeper talk never covers world tells and never appears as a combat requirement.

Character counts include spaces. Targets are maxima for the line, not a contract field.

## UI rules

| Rule | Detail |
|---|---|
| Surfaces | Sanctuary lower-center prompt, Sanctuary Keeper panel, Cleared / Defeat / Conquest result. Not the combat ability bar. |
| Skip | Any Keeper panel has a dismiss / continue control on keyboard, touch, and controller. |
| Combat | No Keeper dialogue during `Combat` or `Boss`. |
| Purchase | No shop pressure, no Robux, no "continue" on defeat. |
| Progress | Defeat lines never say progress was lost. Earlier cleared-floor XP and Gold stay in Milestone 1; Slice 0 failed Floor 1 grants nothing, and copy still does not scare. |
| Checkpoint | No line says Floor 5 saved a checkpoint. |
| Major bosses | Floor 1–5 Keeper copy does not name Cinderlock, Glasscrown, Riftmason, or The Uncrowned. |
| Visual | Hooded lantern Keeper. Lantern light is Sanctuary light, not a combat tell. |
| False summit | Early lines may hint. Explicit reveal waits for Floor 100. |

Existing U01 first-run prompts stay valid. Keeper lines may sit beside them; they do not replace `Choose Flame` or `Enter the tower` unless Joshua wants Keeper voice on those prompts.

---

## First Arrival and Onboarding

Aligned with U01 Slice 0 steps: spawn, choose Flame, enter Floor 1. Milestone 1 later allows Flame, Lightning, or Frost.

| ID | Trigger | UI surface / timing | Line | Target |
|---|---|---|---|---|
| K-ON-01 | First Sanctuary spawn, `powerId = nil` | Lower-center, with vitals. Skippable. | `The Sanctuary holds. Bind a spark.` | ≤ 40 |
| K-ON-02 | Slice 0, no power | Same moment as U01 `Choose Flame` | `Choose Flame.` | ≤ 16 (U01 prompt) |
| K-ON-02b | Optional Keeper echo after cards appear | Keeper panel, one line | `Flame is the first spark.` | ≤ 28 |
| K-ON-03 | Milestone 1, no power | U01-style prompt | `Choose a starter power.` | ≤ 24 |
| K-ON-04 | Flame chosen | After `StateChanged.powerId = "Flame"` | `Flame bound.` | ≤ 16 |
| K-ON-05 | Lightning chosen (Milestone 1) | Same | `Lightning bound.` | ≤ 20 |
| K-ON-06 | Frost chosen (Milestone 1) | Same | `Frost bound.` | ≤ 16 |
| K-ON-07 | Power bound, still in Sanctuary | Gate prompt, U01 `Enter the tower` | `Enter the tower.` | ≤ 16 |
| K-ON-08 | Optional Keeper send-off | Sanctuary, skippable, before or with gate | `The gate opens for the bound.` | ≤ 30 |
| K-ON-09 | `StartRun` with no power | Reject line already specified | `Choose a starter power first` | existing U01 |
| K-ON-10 | First Floor 1 `StalkerSwipe` | U01 lower-center, never over tells | `Dodge or Parry.` | ≤ 16 |
| K-ON-11 | First mana spend | Same | `Watch mana.` | ≤ 12 |
| K-ON-12 | Rejoin, power reset | Sanctuary cards again | `Bind a spark again.` | ≤ 20 |

No lore dump on first arrival. No compulsory Keeper conversation before the gate. No false-summit line on first spawn.

---

## Pre-Run / Tower Gate lines

Short rotating barks when the player is in Sanctuary with a power bound and no active run. One bark per approach. Dismiss on `StartRun`. Rotate; do not queue.

| ID | Line | Target |
|---|---|---|
| K-GATE-01 | `The gate remembers heat.` | ≤ 28 |
| K-GATE-02 | `Climb. I will keep the room.` | ≤ 30 |
| K-GATE-03 | `The Depths hunt motion.` | ≤ 26 |
| K-GATE-04 | `Return is not failure.` | ≤ 24 |
| K-GATE-05 | `Ash waits above.` | ≤ 18 |
| K-GATE-06 | `Take the spark. Take the stair.` | ≤ 32 |
| K-GATE-07 | `The Hollows were climbers.` | ≤ 28 |
| K-GATE-08 | `Go. The Sanctuary stays lit.` | ≤ 30 |
| K-GATE-11 | `The lantern stays. You climb.` | ≤ 30 |
| K-GATE-12 | `Ask the height later.` | ≤ 22 |

K-GATE-05 and K-GATE-12 are subtle hints. They do not name a false summit.

Milestone 1, after a Floor 5 Conquest, still no checkpoint:

| ID | Line | Target |
|---|---|---|
| K-GATE-09 | `The well is behind you. The stair is not.` | ≤ 42 |
| K-GATE-10 | `Floor 1 is open again.` | ≤ 24 |

K-GATE-09 hints that the climb continues. It does not say the visible summit is false, and it does not mention 50 new floors.

---

## Victory Return lines

Fit the **5-second** skippable return. One line on the result surface. Skip remains the primary control. Rewards are independent of countdown and Skip; copy must not say spoils vanish if the player Skips.

### Slice 0 — Floor 1 clear

| ID | Trigger | UI surface / timing | Line | Target |
|---|---|---|---|---|
| K-VIC-01 | `Cleared` on Floor 1 | Result, under `Floor Cleared`, during 5 s bar | `Cinder Landing holds.` | ≤ 24 |
| K-VIC-02 | Sanctuary arrival after clear | Sanctuary, optional, skippable | `You came back with the spark.` | ≤ 32 |
| K-VIC-03 | First Floor 1 clear | Sanctuary Keeper, optional | `The Landing knows your heat now.` | ≤ 34 |

### Milestone 1 — deeper floor clears

Floors 1–4 use the 4 s inter-floor banner, not a Sanctuary Keeper visit. Keeper victory lines apply when the run ends in Sanctuary: Slice 0 clear, or Floor 5 `Conquest`.

| ID | Trigger | UI surface / timing | Line | Target |
|---|---|---|---|---|
| K-VIC-04 | Floor 5 `Conquest` | Result during return beat | `The well goes still.` | ≤ 22 |
| K-VIC-05 | Sanctuary after Conquest | Sanctuary, optional | `No seal. Only a quieter stair.` | ≤ 32 |
| K-VIC-06 | Sanctuary after Conquest | Optional second visit | `The Depths are not finished.` | ≤ 30 |

Do not say a checkpoint unlocked. Do not explicitly reveal the false summit on these returns.

---

## Defeat Return lines

Fit the **2.0-second** return. One line. Dark-fantasy encouragement. Never imply lost progress. No victory countdown. No Skip. No purchase.

| ID | Trigger | UI surface / timing | Line | Target |
|---|---|---|---|---|
| K-DEF-01 | `Defeat` | Result, 2.0 s | `You fell. The Sanctuary holds.` | ≤ 32 |
| K-DEF-02 | Sanctuary respawn | Arrival, optional | `Breath first. Then the gate.` | ≤ 30 |
| K-DEF-03 | First death (U01 prompt exists) | Result or Sanctuary | `Returned to Sanctuary.` | ≤ 24 (U01) |
| K-DEF-04 | Repeat death | Sanctuary bark | `The Hollows keep hunting. So can you.` | ≤ 38 |
| K-DEF-05 | Death on Floor 1 | Sanctuary | `Cinder Landing will wait.` | ≤ 28 |
| K-DEF-06 | Death on Floors 2–4 | Sanctuary | `The stair remembers your earlier clears.` | ≤ 40 |
| K-DEF-07 | Death on Floor 5 | Sanctuary | `The well returns what it cannot keep.` | ≤ 38 |

K-DEF-06 is true to Milestone 1 fail-forward: earlier floor XP and Gold stay. It still does not list losses. Slice 0 may use K-DEF-05 instead, because Slice 0 has only Floor 1.

Forbidden defeat copy: "all progress lost", "start over from nothing", "buy a revive", "your Gold is gone".

---

## Floor 1–5 Progression and Optional Lore Fragments

For players who **choose** to speak to the Keeper again. One fragment per talk. Dismiss anytime. Never required for `StartRun`.

| ID | Unlock (proposal) | Line | Target |
|---|---|---|---|
| K-LORE-01 | After first Sanctuary talk | `Climbers enter. The Tower answers with power.` | ≤ 48 |
| K-LORE-02 | After seeing HollowStalkers | `Stalkers were climbers. They hunt heat now.` | ≤ 46 |
| K-LORE-03 | After Floor 1 clear | `Cinder Landing is only the first ash.` | ≤ 40 |
| K-LORE-04 | After Floor 2 (Milestone 1) | `The nave lost its hymn. Cantors kept the range.` | ≤ 50 |
| K-LORE-05 | After Floor 3 | `Wardens still guard empty biers.` | ≤ 34 |
| K-LORE-06 | After Floor 4 | `The choir well listens from every gallery.` | ≤ 44 |
| K-LORE-07 | After Floor 5 Conquest | `The well fight is a trial, not a crown.` | ≤ 40 |
| K-LORE-08 | Asked "Who are you?" | `I keep the Sanctuary. I do not climb for you.` | ≤ 48 |
| K-LORE-09 | Asked about the Keeper's lantern | `The light is for the room, not the fight.` | ≤ 44 |
| K-LORE-11 | Early hint, if the player asks about the climb | `The stair keeps more than it shows.` | ≤ 36 |
| K-LORE-12 | Early hint, later visit | `Look up if you wish. Then climb.` | ≤ 32 |

K-LORE-07 matches `HollowSentinel` as a temporary development encounter, not a permanent Floor 5 story boss.

K-LORE-11 and K-LORE-12 are **subtle early hints**. They do not state that the visible summit is false. They do not mention 50 floors after conquest.

### Floor 100 explicit reveal (not for Floors 1–5)

These lines are **not** offered in the Floor 1–5 prototype. They belong at Floor 100, after The Uncrowned, if Joshua later wants Keeper copy for that beat. Wording remains **Proposal**.

| ID | When | Line | Target |
|---|---|---|---|
| K-LORE-100a | Floor 100, explicit reveal | `The summit you saw was not the true top.` | ≤ 42 |
| K-LORE-100b | After full conquest | `The Tower opens fifty floors more.` | ≤ 35 |

## Repeat-visit policy

- First talk of a session: onboarding or gate bark.
- Later talks: one lore fragment the player has unlocked, a subtle hint, or a gate bark.
- No friendship meter. No reward for exhausting dialogue.
- Controller: Keeper prompt is a Sanctuary focus target, separate from the gate.
- Floor 100 reveal lines stay locked until that floor.

## Known limitations

- Line wording is unvoiced proposal copy. No audio was produced.
- No UI was wired. U01 owners decide final placement after Joshua's review.
- Keeper visual is approved as the hooded lantern Keeper. Mesh import is not part of this docs pack.
- Floor 1–5 placement of these lines is gathered in [FLOOR_1_5_HANDOFF.md](FLOOR_1_5_HANDOFF.md).
