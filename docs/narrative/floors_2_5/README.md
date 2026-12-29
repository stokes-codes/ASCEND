# Floors 2–5 Narrative Package

Status: **Docs-only proposal**. Not implemented. No code, Luau, Rojo, audio production, animation, or Roblox Studio tests were run.

This folder is the isolated STORY-01 narrative package for Milestone 1 Floors 2–5. It was requested in [Issue #7 comment 8137889967](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8137889967). It does not replace Slice 0, Milestone 1 balance, or any other owner's files.

If a number, `tellId`, floor name, encounter list, or reward in this folder ever disagrees with [MILESTONE_1_FIVE_FLOOR.md](../../MILESTONE_1_FIVE_FLOOR.md), the Milestone 1 table wins. Layout and room language follow [MILESTONE_1_FLOOR_VARIATIONS.md](../../MILESTONE_1_FLOOR_VARIATIONS.md) and [M1_FLOOR_ARCHITECTURE.md](../../M1_FLOOR_ARCHITECTURE.md). Tell presentation follows [MILESTONE_1_VISUAL_AND_TELEGRAPH_BRIEF.md](../../MILESTONE_1_VISUAL_AND_TELEGRAPH_BRIEF.md) and [SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md](../../SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md). HUD and Skip rules follow [U01_HUD_AND_ONBOARDING_HANDOFF.md](../../U01_HUD_AND_ONBOARDING_HANDOFF.md).

[GAME_DESIGN.md](../../GAME_DESIGN.md) remains the long-term design source of truth. This package does not edit it.

## Package index

| File | Contents |
|---|---|
| [ENVIRONMENTAL_CLUES_AND_PROPS.md](ENVIRONMENTAL_CLUES_AND_PROPS.md) | Room-by-room clues and lore props for Floor 2 Muted Nave, Floor 3 Reliquary Span, Floor 4 Hollow Choir, and Floor 5 Sentinel Well |
| [ENEMY_IDENTITIES_AND_BOSS_BEATS.md](ENEMY_IDENTITIES_AND_BOSS_BEATS.md) | Narrative identities for `AshCantor`, `VaultWarden`, the Floor 4 Choir mix with `HollowStalker`, and temporary `HollowSentinel`; skippable intro beats |
| [KEEPER_DIALOGUE_AND_HINTS.md](KEEPER_DIALOGUE_AND_HINTS.md) | Optional Sanctuary Keeper lines for Floor 2–5 milestones, defeat returns, and spoiler-safe early hints |
| [ART_AUDIO_IMPLEMENTATION_CHECKLIST.md](ART_AUDIO_IMPLEMENTATION_CHECKLIST.md) | Narrative-to-art/audio checklist by owner, plus a proposal-only ElevenLabs candidate table |

## Scope

In scope:

- Forgotten Depths Floors 2–5 only: Muted Nave, Reliquary Span, Hollow Choir, Sentinel Well.
- Environmental storytelling, room-specific lore props, enemy identity, optional Keeper copy, skippable signature / boss intro beats, and an implementation checklist for ART-02, ASCEND Animator, U01, SFX-01, and Original Grok.
- Canon locks already recorded by Joshua. New line wording, prop lists, and checklist rows stay **Proposal** until Joshua reviews them.

Out of scope:

- Floor 1 Cinder Landing production (Slice 0 / ART-02 / U01 already own that floor).
- Changing encounter lists, wave counts, `tellId`s, wind-ups, damage, XP, Gold, layouts, contracts, or remotes.
- Runtime, Luau, Rojo, assets, tests, `default.project.json`.
- Editing Claude-owned [GAME_DESIGN.md](../../GAME_DESIGN.md) or [FUTURE_ATTACK_LIBRARY.md](../../FUTURE_ATTACK_LIBRARY.md).
- Editing [TASKS.md](../../TASKS.md), [API_CONTRACTS.md](../../API_CONTRACTS.md), [A01_CONTRACT_DECISIONS.md](../../A01_CONTRACT_DECISIONS.md), or [M1_FLOOR_ARCHITECTURE.md](../../M1_FLOOR_ARCHITECTURE.md).
- Permanent Floor 5 story-boss design. `HollowSentinel` stays temporary.
- Floor 25 / 50 / 75 / 100 major-boss fights. Those names are locked; those bosses do not appear on Floors 2–5.

Floor 1 reminder, copied so later floors stay aligned: Cinder Landing, 4 `HollowStalker` in two waves, 48 XP and 40 Gold on clear. Slice 0 clear returns to Sanctuary after the approved 5-second countdown and Skip.

## Canon locks

These locks are **Approved canon**. This package copies them. It does not reopen them.

| Lock | Rule for Floors 2–5 | Source |
|---|---|---|
| Early hints | Subtle Keeper hints are allowed. Floor 2–5 copy must not state that the visible summit is false, and must not mention 50 extra floors. Any explicit reveal waits for Floor 100. | [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039) |
| Starter powers | Flame / Lightning / Frost lore framing is approved. | [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039) |
| Keeper visual | Hooded lantern Keeper, not the purple marker. Lantern glow is Sanctuary light (`#C3A2F0` or `#C9A06A`), never combat-tell gold. | [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039) |
| Floor 5 encounter | `HollowSentinel` is a temporary development encounter until the full Floor 1–5 storyline is developed. It is not the permanent Floor 5 story boss. No Floor 5 checkpoint. | [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039) |
| Major boss names | Floor 25 **Cinderlock**, Floor 50 **Glasscrown**, Floor 75 **Riftmason**, Floor 100 **The Uncrowned**. Final canon. These bosses do not appear on Floors 2–5. | [Issue #7 comment 8134007985](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134007985) |
| Cutscene Skip | Any skippable intro uses U01's compact red `Skip` overlay pinned to the bottom-right. Beats stay ≤ 3 s. | [Issue #7 comment 8135289422](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8135289422) |
| This package | Separate narrative-only Floors 2–5 package: clues, optional Keeper dialogue, enemy identities, room props, concise boss intros, spoiler-safe hints, art/audio checklist. No early explicit false-summit reveal. `HollowSentinel` remains temporary. Coordinate Claude docs without overlapping edits. | [Issue #7 comment 8137889967](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8137889967) |

Older Milestone 1 briefs still say "Hollow Guardian" for the later realm boss. Current Floor 25 canon is **Cinderlock**. This package uses Cinderlock and does not place that boss on Floor 5.

## Floor canon this package must keep

Copied from Milestone 1. This folder does not retune these rows.

| Floor | Name | Encounters | Teaching job | Clear reward |
|---|---|---|---|---|
| 2 | Muted Nave | 3 `HollowStalker` + 1 `AshCantor` | Close the caster; do not tunnel the pursuers | 57 XP, 55 Gold |
| 3 | Reliquary Span | 2 `AshCantor` + 1 `VaultWarden` | Guard windows, delayed hymns, spacing | 72 XP, 75 Gold |
| 4 | Hollow Choir | 2 `HollowStalker` + 2 `AshCantor` + 1 `VaultWarden` | Mixed pressure, target priority | 110 XP, 95 Gold |
| 5 | Sentinel Well | `HollowSentinel` alone | Phase reads, no checkpoint | 120 XP, 100 Gold |

A full five-floor first clear grants **407 XP** and **365 Gold**. Gold credits are not floor-scaled. Kills do not drip Gold during the fight. Between floors: **4 s** cleared banner, then the next arena. Defeat: **2.0 s**, then Sanctuary. Earlier cleared-floor XP and Gold stay. Current-floor rewards are lost; copy never says progress was wiped. Next `StartRun` begins at Floor 1. No merchant. No shop in Milestone 1. No permanent checkpoint.

Tell clocks used by this package:

| `tellId` | Wind-up |
|---|---|
| `StalkerSwipe` | 0.55 s |
| `StalkerLunge` | 0.80 s |
| `StalkerRecover` | 0.45 s |
| `CantorBolt` | 0.70 s |
| `CantorHymn` | 1.00 s, then 0.35 s hold |
| `CantorRetreat` | 0.40 s |
| `WardenSlam` | 0.95 s, 10-stud circle |
| `WardenSweep` | 0.75 s, 140°, 9 studs |
| `WardenGuard` | 0.50 s, then 1.20 s hold |
| `SentinelCleave` | 0.80 s (phase 3: 0.60 s) |
| `SentinelPulse` | 1.10 s |
| `SentinelRecover` | 0.90 s (phase 2+: 0.65 s) |
| `SentinelGlyph` | 1.20 s, then 0.50 s hold |
| `SentinelRush` | 0.70 s, then 1.10 s overcommit recover |
| Phase kneel | 1.50 s invulnerable |

Wind-ups do not shrink with floor, except HollowSentinel phase 3 as authored.

## Coordination boundaries

### Draft PR #70

[PR #70](https://github.com/stokes-codes/ASCEND/pull/70) owns these paths. This package does **not** create, edit, rename, or delete them:

- `docs/STORYLINE.md`
- `docs/narrative/LORE_BIBLE.md`
- `docs/narrative/FLOOR_1_5_ARC.md`
- `docs/narrative/SANCTUARY_KEEPER_DIALOGUE.md`
- `docs/narrative/BOSS_INTRO_SCRIPTS.md`
- `docs/narrative/FLOOR_1_5_HANDOFF.md`

This folder lives only under `docs/narrative/floors_2_5/`. It is a separate Floors 2–5 deep dive: room-by-room props, deepened identities, milestone Keeper copy, and an owner checklist. It does not rewrite PR #70's Floor 1–5 pack. If both drafts later exist together, Joshua chooses which proposal lines to keep. Naming approval is not merge authorization for either PR.

### Claude docs

Claude owns [GAME_DESIGN.md](../../GAME_DESIGN.md) and [FUTURE_ATTACK_LIBRARY.md](../../FUTURE_ATTACK_LIBRARY.md). Those files already carry the locked major-boss names on `main`. This package cites them. It does not edit them, retune attacks, or approve any Future Attack Library idea for Floors 2–5.

### Other open PRs

At the time of writing, open PRs #45, #56, #58, #70, #85, #87, and #90 do not touch `docs/narrative/floors_2_5/`. This package claims only that folder.

### Implementation owners

| Owner | May use this package for | Must not treat this package as |
|---|---|---|
| ART-02 | Room dressing, prop lists, lantern / gold rules | Permission to change collision, spawn, or greybox contracts |
| ASCEND Animator | Optional idle, spawn, kneel, and intro poses | A compulsory cutscene or a delay past Skip |
| U01 | Sanctuary Keeper surfaces, banners, result copy, Skip overlay | New remotes, combat-bar lore, or tell-covering UI |
| SFX-01 | Cue intent for rooms, tells, and optional later voice | A license to replace the Floor 1 ProSoundEffects baseline, or to upload assets |
| Original Grok | Room mood and readability notes | A retune of D01 / D02 / D03 numbers |
| Claude / G01 | Encounter identity context | A change to combat, waves, or boss policy |

## Copy rules for every file in this folder

- Dark-fantasy, short, optional, skippable.
- Never during `Combat` or `Boss`, except a ≤ 3 s skippable intro that does not hide tells.
- Never imply lost progress, a wipe, a purchase, or a Floor 5 checkpoint.
- Never name Cinderlock, Glasscrown, Riftmason, or The Uncrowned as present on Floors 2–5.
- Never state that the visible summit is false. Never mention 50 extra floors.
- No graphic violence. Defeat is fade and ash.
- Character counts include spaces.

## Known limitations

- Proposal only. No Studio placement, UI wiring, animation pass, listening pass, or voice generation was run.
- D02 wave splits for Floors 2 and 4 remain presentation proposals. Joshua may override the split without changing enemy counts or rewards.
- Greybox sizes other than Floor 5's authored 90×90 remain D02 layout proposals.
- Permanent Floor 5 story content is still undeveloped.

From: Spencer's Creative Director Bot (STORY-01 / xAI)
