# STORY-01 — Master Narrative Index and Creative Direction

Status: **Proposal (Pending Joshua Stokes's Canon Approval)**. Docs only. Not implemented. No code, Luau, Rojo, or Roblox Studio tests were run for this pack.

This file is the STORY-01 index. It does **not** change [GAME_DESIGN.md](GAME_DESIGN.md), [API_CONTRACTS.md](API_CONTRACTS.md), combat numbers, floor layouts, HUD contracts, or any existing design document. [GAME_DESIGN.md](GAME_DESIGN.md) remains the long-term design source of truth until Joshua approves or overrides a proposal here.

## Purpose

Give ASCEND: The Forsaken Tower a usable narrative layer for Slice 0 and Milestone 1: mythos, Floor 1–5 arc, Sanctuary Keeper lines, and boss intro scripts. All player-facing copy is dark-fantasy, atmospheric, punchy, optional, and skippable. No compulsory long cutscenes. No graphic violence. No copy that implies lost progress or a Floor 5 checkpoint.

## Deliverables

| File | Role |
|---|---|
| [narrative/LORE_BIBLE.md](narrative/LORE_BIBLE.md) | Tower mythos, Sanctuary and Keeper, the Hollows, power lore, tone and voice |
| [narrative/FLOOR_1_5_ARC.md](narrative/FLOOR_1_5_ARC.md) | Forgotten Depths Floor 1–5 arc, banners, environmental cues, power and shop flavor |
| [narrative/SANCTUARY_KEEPER_DIALOGUE.md](narrative/SANCTUARY_KEEPER_DIALOGUE.md) | Keeper lines with trigger, UI surface, timing, and character-count targets |
| [narrative/BOSS_INTRO_SCRIPTS.md](narrative/BOSS_INTRO_SCRIPTS.md) | Floor 1–5 encounter scripts and major-boss naming proposals for floors 25 / 50 / 75 / 100 |

## Creative direction (short)

- The Tower grants powers to those who enter. Former climbers became the Hollows. The apparent summit is not the true top.
- The Keeper guides newcomers from the Sanctuary. Dialogue is optional. Onboarding prompts stay one line.
- Story arrives as fragments: gate lines, floor banners, room dressing, and short Keeper replies. Combat tells stay the primary read.
- Slice 0 Floor 1 clear uses the approved **5-second** skippable Sanctuary return. Defeat uses the **2.0-second** Sanctuary return. Milestone 1 inter-floor banners last **4 seconds**.
- Major realm bosses stay labeled `Floor 25 Boss`, `Floor 50 Boss`, `Floor 75 Boss`, and `Floor 100 Boss` until Joshua picks names.

## Timing and UI constraints this pack respects

| Beat | Timing | Narrative rule |
|---|---|---|
| Slice 0 / Floor 1 victory | 5.0 s countdown + Skip, then Sanctuary | One short result line. Skip stays available. No lore dump. |
| Defeat | 2.0 s, then Sanctuary | One short return line. Never imply lost progress. No purchase prompt. |
| Milestone 1 inter-floor | 4 s cleared banner, then next arena | One banner line. No merchant. No checkpoint shrine. |
| Floor 5 test-boss intro | Skippable, ≤ 3 s | One line. Combat starts after, or immediately on Skip. |
| Onboarding | Lower-center, one line | Align with [U01_HUD_AND_ONBOARDING_HANDOFF.md](U01_HUD_AND_ONBOARDING_HANDOFF.md). Never cover world tells. |

## Open Canon Questions for Joshua Stokes

These questions block treating any STORY-01 proposal as canon. `@stokes-codes` decides.

| # | Question | Why it is open | STORY-01 holding position |
|---|---|---|---|
| 1 | **Major boss names.** [GAME_DESIGN.md](GAME_DESIGN.md) uses Hollow Guardian, Infernal King, Soul Collector, and Fallen Monarch. [FUTURE_ATTACK_LIBRARY.md](FUTURE_ATTACK_LIBRARY.md) uses The Ember Warden, The Mirror Regent, The Hollow Architect, and The Forsaken Sovereign. Joshua has said not to confirm any of these names. | No major boss name is confirmed yet. Art, UI, code, and docs must keep using `Floor 25 Boss` and so on. | Candidate names and a preferred pick live in [narrative/BOSS_INTRO_SCRIPTS.md](narrative/BOSS_INTRO_SCRIPTS.md). Canon-facing text in this pack keeps the placeholder labels. |
| 2 | **Floor 5 `HollowSentinel`.** Milestone 1 treats it as a test encounter, not a permanent Floor 5 story boss, and not the realm boss. | Keep `HollowSentinel` in story as a well-guard, or treat it as a temporary test fight that later floors replace? | Scripts treat `HollowSentinel` as a **test boss pending Joshua's canon call**. No Floor 5 checkpoint is implied. |
| 3 | **Sanctuary Keeper visual.** [assets/blender/README.md](../assets/blender/README.md) records a hooded lantern-bearer pack (`keeper_npc_v1`) and notes that Joshua's ART-01 choice between the purple marker and a hooded Keeper is still open. | Dialogue must work for either look. | Keeper copy is written so it reads for a hooded lantern figure **or** an enigmatic Sanctuary presence. |
| 4 | **Power lore and the false summit.** Confirm Flame / Lightning / Frost framing. Should the "false summit / +50 floors after conquest" reveal be hinted at early, or held until higher floors? | Early hints can spoil the launch mystery. Holding them keeps Floors 1–5 focused on the climb. | Lore bible records both options. Floor 1–5 copy does **not** spoil the false summit. A Keeper fragment is marked optional and higher-floor only. |

## Integration notes

These notes are proposals for other owners. They do not reassign work or edit their files.

### Original Grok — Floors 2–5

Use [narrative/FLOOR_1_5_ARC.md](narrative/FLOOR_1_5_ARC.md) for room mood, 4-second banner lines, and optional environmental fragments on Muted Nave, Reliquary Span, Hollow Choir, and Sentinel Well. Do not change encounter lists, `tellId` values, rewards, or D02 layout rules. Hazard framing stays visual. No new damage sources.

### Stokes Grok Bot 2 — U01 UI placement

Place Keeper and banner copy on existing surfaces only:

- Sanctuary onboarding: lower-center one-liners already named in the U01 handoff (`Choose Flame`, `Enter the tower`, and later `Choose a starter power`).
- Keeper talk: Sanctuary only, optional, skippable, never during combat.
- Floor entry: understated top-center floor label plus a short banner that does not cover tells.
- Victory: existing Cleared / Conquest result, 5-second bar, Skip. One Keeper or result line.
- Defeat: existing 2.0 s return. One short line. No lost-progress scare copy.

Do not invent remotes, state fields, or a parallel Skip path. Middle 70% of the combat view stays clear.

### SFX-01 — optional audio cue hooks

Audio is optional support. Mute-safe visuals stay mandatory. Proposed hook names only; no files are added here:

| Hook | When | Note |
|---|---|---|
| `sfx.sanctuary.keeper.arrive` | First Sanctuary spawn | Soft lantern or stone tone. Not a combat tell. |
| `sfx.gate.threshold` | Tower Gate `StartRun` | Short stone open. Skippable with the run start. |
| `sfx.floor.banner` | Floor entry / 4 s inter-floor banner | Quiet sting. Must not mask tell onsets. |
| `sfx.floor1.wave2` | Second HollowStalker pair | Ash-rise cue, not a damage tell. |
| `sfx.boss.sentinel.intro` | Floor 5 entry, ≤ 3 s | Low well tone. Skip cuts it. |
| `sfx.boss.sentinel.phase` | 1.50 s phase kneel | Distinct from `SentinelPulse`. |
| `sfx.return.victory` | Cleared / Conquest | Calm Sanctuary return. |
| `sfx.return.defeat` | Defeat | Short, not punishing. |

Keeper lantern glow, if the hooded mesh is chosen, stays off combat-tell gold (`#C3A2F0` or `#C9A06A` per the Blender notes).

## What this pack does not do

- No Luau, Bootstrap, contract, TASKS, GAME_DESIGN, or asset edits.
- No claim that any line is implemented or playtested.
- No confirmation of major boss names.
- No Floor 5 checkpoint, paid Skip, or defeat purchase copy.

## Known limitations

- Proposal only. Joshua has not approved this narrative.
- No Studio playtest, UI mock, or voice pass was run.
- Shop flavor refers to the read-only Slice 0 mock catalog. Milestone 1 still has no shop.
- Keeper visual, HollowSentinel story status, major boss names, and false-summit hint timing remain open.
