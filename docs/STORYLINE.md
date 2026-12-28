# STORY-01 — Master Narrative Index and Creative Direction

Status: Docs only. Not implemented. No code, Luau, Rojo, or Roblox Studio tests were run for this pack.

Canon decisions below are recorded from [Joshua's STORY-01 canon decisions, Issue #7](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039). Settled points are marked **Approved canon**. Anything still undecided stays marked **Proposal**.

This file is the STORY-01 index. It does **not** change [GAME_DESIGN.md](GAME_DESIGN.md), [API_CONTRACTS.md](API_CONTRACTS.md), combat numbers, floor layouts, HUD contracts, or any existing design document. Claude is assigned to reconcile [GAME_DESIGN.md](GAME_DESIGN.md) and [FUTURE_ATTACK_LIBRARY.md](FUTURE_ATTACK_LIBRARY.md) with STORY-01. This pack does not edit those files.

## Purpose

Give ASCEND: The Forsaken Tower a usable narrative layer for Slice 0 and Milestone 1: mythos, Floor 1–5 arc, Sanctuary Keeper lines, and boss intro scripts. All player-facing copy is dark-fantasy, atmospheric, punchy, optional, and skippable. No compulsory long cutscenes. No graphic violence. No copy that implies lost progress or a Floor 5 checkpoint.

## Deliverables

| File | Role |
|---|---|
| [narrative/LORE_BIBLE.md](narrative/LORE_BIBLE.md) | Tower mythos, Sanctuary and Keeper, the Hollows, power lore, tone and voice |
| [narrative/FLOOR_1_5_ARC.md](narrative/FLOOR_1_5_ARC.md) | Forgotten Depths Floor 1–5 arc, banners, environmental cues, power and shop flavor |
| [narrative/SANCTUARY_KEEPER_DIALOGUE.md](narrative/SANCTUARY_KEEPER_DIALOGUE.md) | Keeper lines with trigger, UI surface, timing, and character-count targets |
| [narrative/BOSS_INTRO_SCRIPTS.md](narrative/BOSS_INTRO_SCRIPTS.md) | Floor 1–5 encounter scripts and major-boss working names for floors 25 / 50 / 75 / 100 |

## Creative direction (short)

- The Tower grants powers to those who enter. Former climbers became the Hollows.
- **Approved canon:** early Keeper dialogue may hint that the climb is stranger than it looks. Player-facing copy does not explicitly reveal the false summit until Floor 100. Early lines must not state that the visible summit is false, or that 50 floors appear after conquest.
- **Approved canon:** the Sanctuary Keeper is the hooded lantern Keeper.
- **Approved canon:** Flame / Lightning / Frost lore framing.
- The Keeper guides newcomers from the Sanctuary. Dialogue is optional. Onboarding prompts stay one line.
- Story arrives as fragments: gate lines, floor banners, room dressing, and short Keeper replies. Combat tells stay the primary read.
- Slice 0 Floor 1 clear uses the approved **5-second** skippable Sanctuary return. Defeat uses the **2.0-second** Sanctuary return. Milestone 1 inter-floor banners last **4 seconds**.
- **Approved canon:** Floor 5 `HollowSentinel` is a temporary development encounter until the full Floor 1–5 storyline is developed. It is not the permanent Floor 5 story boss. Floor 5 grants no checkpoint.
- Recorded working names for major bosses: Floor 25 **Cinderlock**, Floor 50 **Glasscrown**, Floor 75 **Riftmason**, Floor 100 **The Uncrowned**. Final-name confirmation remains the open ambiguity below.

## Timing and UI constraints this pack respects

| Beat | Timing | Narrative rule |
|---|---|---|
| Slice 0 / Floor 1 victory | 5.0 s countdown + Skip, then Sanctuary | One short result line. Skip stays available. No lore dump. |
| Defeat | 2.0 s, then Sanctuary | One short return line. Never imply lost progress. No purchase prompt. |
| Milestone 1 inter-floor | 4 s cleared banner, then next arena | One banner line. No merchant. No checkpoint shrine. |
| Floor 5 development-encounter intro | Skippable, ≤ 3 s | One line. Combat starts after, or immediately on Skip. |
| Onboarding | Lower-center, one line | Align with [U01_HUD_AND_ONBOARDING_HANDOFF.md](U01_HUD_AND_ONBOARDING_HANDOFF.md). Never cover world tells. |

## Canon decisions and remaining ambiguity

Decision source: [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039). `@stokes-codes` recorded the approvals. These approvals do not authorize new gameplay contracts, implementation of every attack, or merging this PR without its normal review gate.

### Resolved

| # | Decision | Status | Record |
|---|---|---|---|
| 1 | **False summit.** Subtle early hints through Keeper dialogue. No explicit reveal until Floor 100. Early Keeper lines and Floor 1–5 copy may hint. They must not state that the visible summit is false, or that 50 floors appear after conquest. | **Resolved — Approved canon** | [comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039) |
| 2 | **Flame / Lightning / Frost lore framing.** | **Resolved — Approved canon** | [comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039) |
| 3 | **Sanctuary Keeper visual.** Hooded lantern Keeper, not the purple marker. | **Resolved — Approved canon** | [comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039) |
| 4 | **Floor 5 `HollowSentinel`.** Temporary development encounter until the full Floor 1–5 storyline is developed. Not the permanent Floor 5 story boss. No Floor 5 checkpoint. | **Resolved — Approved canon** | [comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039) |
| 5 | **Major boss names, working record.** The decision comment interprets "yes to everything else" as approval of Cinderlock, Glasscrown, Riftmason, and The Uncrowned. STORY-01 docs use those four as recorded working names. Alternate candidates stay rejected-or-unused proposals. [GAME_DESIGN.md](GAME_DESIGN.md) and [FUTURE_ATTACK_LIBRARY.md](FUTURE_ATTACK_LIBRARY.md) still carry older names until Claude reconciles them. | **Working names recorded; final confirmation still open** | [comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039) |

### Remaining ambiguity for Joshua Stokes

Confirm that Cinderlock, Glasscrown, Riftmason, and The Uncrowned are the final major boss names.

The Issue #7 comment records those four names by interpreting "yes to everything else" as approval. STORY-01 uses them as working names until Joshua confirms they are final.

## Integration notes

These notes are proposals for other owners. They do not reassign work or edit their files.

### Original Grok — Floors 2–5

Use [narrative/FLOOR_1_5_ARC.md](narrative/FLOOR_1_5_ARC.md) for room mood, 4-second banner lines, and optional environmental fragments on Muted Nave, Reliquary Span, Hollow Choir, and Sentinel Well. Do not change encounter lists, `tellId` values, rewards, or D02 layout rules. Hazard framing stays visual. No new damage sources. Floor 1–5 copy may hint; it must not explicitly reveal the false summit.

### Stokes Grok Bot 2 — U01 UI placement

Place Keeper and banner copy on existing surfaces only:

- Sanctuary onboarding: lower-center one-liners already named in the U01 handoff (`Choose Flame`, `Enter the tower`, and later `Choose a starter power`).
- Keeper talk: Sanctuary only, optional, skippable, never during combat. Keeper visual is the hooded lantern Keeper.
- Floor entry: understated top-center floor label plus a short banner that does not cover tells.
- Victory: existing Cleared / Conquest result, 5-second bar, Skip. One Keeper or result line.
- Defeat: existing 2.0 s return. One short line. No lost-progress scare copy.

Do not invent remotes, state fields, or a parallel Skip path. Middle 70% of the combat view stays clear.

### SFX-01 — optional audio cue hooks

Audio is optional support. Mute-safe visuals stay mandatory. Proposed hook names only; no files are added here. These hooks remain **Proposal**.

| Hook | When | Note |
|---|---|---|
| `sfx.sanctuary.keeper.arrive` | First Sanctuary spawn | Soft lantern tone. Not a combat tell. |
| `sfx.gate.threshold` | Tower Gate `StartRun` | Short stone open. Skippable with the run start. |
| `sfx.floor.banner` | Floor entry / 4 s inter-floor banner | Quiet sting. Must not mask tell onsets. |
| `sfx.floor1.wave2` | Second HollowStalker pair | Ash-rise cue, not a damage tell. |
| `sfx.boss.sentinel.intro` | Floor 5 entry, ≤ 3 s | Low well tone. Skip cuts it. Temporary development encounter. |
| `sfx.boss.sentinel.phase` | 1.50 s phase kneel | Distinct from `SentinelPulse`. |
| `sfx.return.victory` | Cleared / Conquest | Calm Sanctuary return. |
| `sfx.return.defeat` | Defeat | Short, not punishing. |

Keeper lantern glow stays off combat-tell gold (`#C3A2F0` or `#C9A06A` per the Blender notes).

## What this pack does not do

- No Luau, Bootstrap, contract, TASKS, GAME_DESIGN, FUTURE_ATTACK_LIBRARY, or asset edits.
- No claim that any line is implemented or playtested.
- No Floor 5 checkpoint, paid Skip, or defeat purchase copy.
- No explicit false-summit reveal in Floor 1–5 or early Keeper copy.
- No merge authorization. This PR stays draft pending review.

## Known limitations

- Docs only. No Studio playtest, UI mock, or voice pass was run.
- Shop flavor refers to the read-only Slice 0 mock catalog. Milestone 1 still has no shop. Shop lines remain **Proposal**.
- Major boss names are recorded working names. Final confirmation is the remaining ambiguity above.
- Floor 1–5 story beyond the current prototype, including a permanent Floor 5 encounter, is still undeveloped.
