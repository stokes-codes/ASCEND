# Milestone 1 — five-floor playtest and acceptance matrix (D03 proposal)

Status: **D03 proposal**. Not approved. Not implemented. **No Roblox Studio playtest has been run. No Luau test has been run for this matrix. No Rojo build has been run for this matrix.**

This matrix turns [MILESTONE_1_FIVE_FLOOR.md](MILESTONE_1_FIVE_FLOOR.md) into reproducible five-floor checks. It does not change D01 numbers, `tellId` values, rewards, or [API_CONTRACTS.md](API_CONTRACTS.md). Presentation reads come from [MILESTONE_1_VISUAL_AND_TELEGRAPH_BRIEF.md](MILESTONE_1_VISUAL_AND_TELEGRAPH_BRIEF.md), [SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md](SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md), and [MILESTONE_1_FLOOR_VARIATIONS.md](MILESTONE_1_FLOOR_VARIATIONS.md). Slice 0 checks stay in [SLICE_0_PLAYTEST_MATRIX.md](SLICE_0_PLAYTEST_MATRIX.md).

Static reading of docs is not a playtest. A filled Observed Result cell requires a real Studio session, the tested commit SHA, the device, and the date. Until then every Observed Result stays **Not run**.

Slice 0 remains the feel gate. Milestone 1 content expansion still waits on Slice 0 acceptance, or on Joshua explicitly waiving it. This matrix does not mark A02 unblocked.

## How to use this matrix

1. Use a disposable Baseplate. Do not publish. Do not run live DataStore tests.
2. Record the commit SHA under test before Play.
3. Run **Planned checks** in order unless a row says it can stand alone.
4. Write Observed Result only after the check actually ran. If it did not run, leave **Not run**.
5. Never copy a Planned pass criterion into Observed Result.
6. Repeat power-kit rows once per starter: Flame, Lightning, and Frost. Session lock means one power per Play session.

Placeholders for a future run:

| Field | Value for this proposal |
|---|---|
| Branch | |
| Commit | |
| Device | |
| Date | |
| Tester | |
| Studio playtest | **Not run** |
| Luau / Rojo checks | **Not run** |

## Result columns

Every check uses the same four result fields:

- **Observed Result** — `Not run` until a real session fills it with Pass, Fail, or Blocked plus a short note.
- **Commit** — blank until a real session records the SHA.
- **Date** — blank until a real session records the date.
- **Device** — blank until a real session records PC, touch, or controller.

Do not invent Pass.

## Shared setup (planned)

These steps are the common start. They are not claimed as run.

1. `rojo serve`, connect Rojo to a disposable Baseplate, Play.
2. Confirm ASCEND ready lines still appear if A01 boot is present on the tested branch.
3. Confirm Sanctuary spawn. Confirm `ServiceTypes` is absent on the client.
4. Choose one starter (`Flame`, `Lightning`, or `Frost`) if the session has no starter. Confirm a second `ChoosePower` is rejected.
5. `StartRun` with `modeId = "Solo"`. Confirm Floor 1.

Milestone 1 accepted actions: `Basic`, `Dodge`, `Parry`, `Block`, `Skill1`, `Skill2`, `Skill3`, `Ultimate`.

Player baseline at start: level 1, max health 100, max mana 100, mana regen 8 per second starting 0.60 s after the last mana spend. Milestone 1 scaling: max health 100 + 8 × (level − 1), max mana 100 + 4 × (level − 1). Basic damage scale × (1 + 0.03 × (level − 1)). Skill damage scale × (1 + 0.04 × (level − 1)). No gear stats.

Shared defensives: Dodge 10 mana / 1.10 s; Parry 0 mana / 1.40 s; Block 8 mana/s drain.

---

## 1. Session lock and three starter powers

Prototype starter is session-scoped. Choose once per session. Death and Sanctuary respawn keep the chosen power. Rejoin resets the choice until persistence exists.

### 1.1 Choose Flame, Lightning, or Frost

**Planned steps**

1. Join a fresh Play session. Confirm `powerId` may be nil.
2. Choose Flame. Confirm HUD shows Flame. Start Solo, then return via death or clear as available.
3. Repeat on new Play sessions for Lightning and for Frost.
4. After a power is chosen, send `ChoosePower` again with the same or a different power.

**Pass criteria**

- `ChoosePower` accepts `Flame`, `Lightning`, or `Frost` when none is chosen.
- A second `ChoosePower` is rejected.
- Unknown `powerId` is rejected.
- `StartRun` without a chosen power fails.
- The player cannot change power mid-session.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| PW-LOCK-01 | Not run | | | |

### 1.2 Session power survives death

**Planned steps**

1. Choose Lightning. Start Solo. Die on Floor 1.
2. After Sanctuary return, confirm Lightning is still selected.
3. Repeat with Frost on a new session.
4. Stop Play, start Play again. Confirm selection is required again.

**Pass criteria**

- Death and Sanctuary respawn keep the chosen power.
- Full health and mana restore on Sanctuary arrival.
- A new Play session or rejoin clears the choice.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| PW-DEATH-01 | Not run | | | |

---

## 2. Full skill kits, mana, cooldowns, and combat-feel parity

Run section 2 once per power. Record the power in the Observed Result note when a real session fills the cell. Until then the cell stays **Not run**.

D01 does not publish Lightning or Frost Basic wind-up / active-window / arc numbers, and does not restate Arc Cuts or Rime Cuts combo-reset windows. Those rows check authored chain spacing, reach, damage, mana, and cooldown only.

### 2.1 Flame full kit

**Planned steps**

1. Choose Flame. Enter Floor 1.
2. Land Ember Cuts 1 / 2 / 3. Confirm 0.28 s chain, damage 10 / 12 / 18, hit 3 is the 80° burst.
3. Cast Cinder Sweep, Hearthstep, Pyre Ring, and Ashen Verdict as mana and cooldowns allow.
4. Recast each skill immediately, then after its cooldown.

**Pass criteria**

- Ember Cuts: mana 0, 0.28 s chain, 10 / 12 / 18 damage.
- Cinder Sweep: mana 22, cooldown 5.0 s, 70° cone, 16 studs, 22 damage, Burn 4/s for 3 s.
- Hearthstep: mana 18, cooldown 7.0 s, 10-stud forward burst, 14 damage, 3 s burning trail (6/s).
- Pyre Ring: mana 28, cooldown 10.0 s, 12-stud ring, 26 damage, knockback 6 studs.
- Ashen Verdict: mana 50, cooldown 45 s, 18-stud circle, 1.0 s delay tell, 55 damage, Burn 6/s for 4 s.
- Immediate recast rejects as `Cooldown`. Insufficient mana rejects as `InsufficientMana`.
- Burn intensity does not stack. Reapply refreshes duration.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| KIT-FLAME-01 | Not run | | | |

### 2.2 Lightning full kit

**Planned steps**

1. Choose Lightning. Enter Floor 1.
2. Land Arc Cuts 1 / 2 / 3. Confirm 0.24 s chain, 7-stud reach, damage 9 / 11 / 16, mana 0.
3. Cast Volt Dash through a HollowStalker. Confirm 16-stud dash, 12 damage, 0.12 s i-frames.
4. Cast Static Needle at 20+ studs. Confirm 28-stud line, 18 damage, 0.25 s interrupt on the non-boss.
5. Cast Chain Flash with two nearby Stalkers if the wave allows. Confirm 20 / 14 / 10 and the 10-stud hop range.
6. Cast Stormstride. Confirm 4.0 s, move ×1.35, Basic +6, Dodge cooldown ×0.70.

**Pass criteria**

- Arc Cuts: mana 0, 0.24 s chain, 9 / 11 / 16 damage, 7 studs.
- Volt Dash: mana 16, cooldown 4.5 s, 16-stud dash, 12 damage, 0.12 s i-frames. Volt Dash is not Dodge.
- Static Needle: mana 14, cooldown 3.5 s, 28-stud line, 18 damage, 0.25 s interrupt on non-boss.
- Chain Flash: mana 26, cooldown 9.0 s, up to 2 nearby enemies within 10 studs, 20 / 14 / 10 damage.
- Stormstride: mana 50, cooldown 45 s, 4.0 s buff as authored.
- Immediate recast rejects as `Cooldown`. Dodge remains usable on its own 1.10 s cooldown except while Stormstride scales it by ×0.70.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| KIT-LIGHT-01 | Not run | | | |

### 2.3 Frost full kit

**Planned steps**

1. Choose Frost. Enter Floor 1.
2. Land Rime Cuts. Confirm 0.30 s chain, damage 9 / 11 / 17, each connect applies 1 Chill.
3. Cast Frost Bolt. Confirm 26-stud bolt, 16 damage, +2 Chill.
4. Place Rime Field. Confirm 10-stud field, 4 s, 6 damage/s, +1 Chill/s while inside.
5. Cast Iceguard and take the next hit. Confirm 4 s ward, next hit ×0.50, attacker +2 Chill.
6. Build Chill toward 5 on a HollowStalker. Confirm freeze 1.0 s at 5 stacks, then Chill clears.
7. Cast Stillheart. Confirm 16-stud nova, 30 damage, +3 Chill; non-boss at 5 Chill freezes 1.25 s.

**Pass criteria**

- Rime Cuts: mana 0, 0.30 s chain, 9 / 11 / 17 damage, +1 Chill per connect.
- Frost Bolt: mana 16, cooldown 4.0 s, 26 studs, 16 damage, +2 Chill.
- Rime Field: mana 24, cooldown 9.0 s, 10-stud field, 4 s, 6/s, +1 Chill/s inside.
- Iceguard: mana 20, cooldown 12.0 s, 4 s self ward, next hit ×0.50, attacker +2 Chill.
- Stillheart: mana 50, cooldown 45 s, 16-stud nova, 30 damage, +3 Chill, non-boss freeze 1.25 s at 5 Chill.
- Chill: max 5 stacks, 4 s duration, refresh on apply, −6% move per stack.
- Immediate recast rejects as `Cooldown`.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| KIT-FROST-01 | Not run | | | |

### 2.4 Shared Dodge, Parry, Block parity

**Planned steps**

1. On each power, Dodge with a move vector and with a near-zero stick.
2. Parry a frontal `StalkerSwipe`. Confirm success and fail cases from Slice 0.
3. Hold Block through a frontal swipe. Release. Drain to 0 mana.

**Pass criteria**

- Dodge: 12 studs over 0.28 s, i-frames 0.22 s starting 0.04 s after accept, mana 10, cooldown 1.10 s. Facing fallback uses server-side `HumanoidRootPart` look vector below `1e-3`.
- Parry: 0.18 s window plus latency grace capped at 0.10 s from server-side ping only. Success +8 mana. Fail recover 0.35 s. Cooldown 1.40 s. Failed Parry does not refund cooldown. Successful Parry does not reset skill cooldowns.
- Block: frontal ×0.50, move ×0.45, drain 8/s, ends on release, death, stun, 0 mana, or another accepted action.
- Defensive numbers match across Flame, Lightning, and Frost.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| KIT-DEF-01 | Not run | | | |

### 2.5 Mana economy and cooldown HUD

**Planned steps**

1. On each power, spend mana with skills until Dodge or a skill rejects.
2. Wait 0.60 s after the last spend. Confirm regen 8/s.
3. Confirm HUD cooldowns use `ActionId` keys and absolute `workspace:GetServerTimeNow()` timestamps.
4. Confirm Ultimate cannot be cast during stun or defeat.

**Pass criteria**

- Mana costs match the D01 tables for the chosen power.
- Regen starts 0.60 s after the last mana spend.
- Cooldown HUD matches server timestamps.
- `InsufficientMana` and `Cooldown` appear as short `ActionRejected` reasons.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| KIT-MANA-01 | Not run | | | |

### 2.6 Combat-feel parity across powers

**Planned steps**

1. Clear Floor 1 once with Flame, once with Lightning, once with Frost, each on its own session.
2. Note whether tells, Dodge, and Parry remain necessary on Lightning and Frost.
3. Confirm Lightning Volt Dash does not replace Dodge. Confirm Frost freeze does not skip Warden or boss tells on later floors.

**Pass criteria**

- All three powers can clear Floor 1 without a purchase.
- Power identity shows up in Basic and skills. Dodge and Parry stay shared.
- If players never Parry on Lightning, record that Volt Dash i-frames may be too generous. Do not retune in this matrix.
- If Frost freeze trivializes later Wardens, record it. Bosses and Warden Guard must keep Frost honest.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| KIT-PARITY-01 | Not run | | | |

### 2.7 Slice 0 combat-feel rulings

These rows check the four Grok Bot G01 rulings from Issue #7 (`76bea1b` Q&A). They do not change contracts.

**Planned steps**

1. Start Basic or Cinder Sweep. During the swing, press Dodge, then on later swings Parry and Block. Confirm the defensive action cancels the attack.
2. During a swing, press Basic or Cinder Sweep again. Confirm the second attack waits for the current attack to finish.
3. Dodge, and during the 0.28 s dash try Basic or a skill. Confirm the attack does not start.
4. Face away from a HollowStalker and Parry a swipe. Confirm Parry requires frontal facing, same frontal arc as Block.
5. Face the Stalker and Parry. Confirm success still works.
6. Tap Block rapidly so press and release both count toward 8/s. Confirm the approved C16 cap still applies. Note any stuck-block feel. Do not treat a feel note as a contract change.

**Pass criteria**

- Dodge, Parry, and Block may cancel an attack in progress. Basic and Cinder Sweep wait for the current attack to finish.
- Attacks do not start during an active dodge dash.
- Parry requires frontal facing, matching “Parry if facing” on `StalkerLunge`.
- C16 8/s cap still applies to Block releases. Tap-block feel is recorded as a playtest note.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| KIT-FEEL-01 | Not run | | | |

---

## 3. Floors 1–5 progression and pacing

Between floors: **4 s** cleared banner, then the next arena. No merchant. No permanent checkpoint. Encounter IDs are server-issued and copied into `RunChanged.encounterId`.

Tell wind-ups do **not** shrink with floor, except HollowSentinel phase 3 as authored.

### 3.1 Floor 1 — Cinder Landing

**Planned steps**

1. Start Solo. Confirm Floor 1, encounter with four HollowStalkers in two waves.
2. Clear Floor 1. Confirm the 4 s banner, then Floor 2.

**Pass criteria**

- Floor 1 teaching job: combo, dodge, parry, tells.
- Four HollowStalkers. Two spawn immediately. Two spawn when the first pair is dead or after 8 seconds, whichever comes first.
- Floor 1 HollowStalker health 60. Swipe / Lunge 12 / 18. Tells: `StalkerSwipe` 0.55 s, `StalkerLunge` 0.80 s, `StalkerRecover` 0.45 s.
- Clear grants 48 XP and 40 Gold once.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| FL-F1-01 | Not run | | | |

### 3.2 Floor 2 — Muted Nave

**Planned steps**

1. Enter Floor 2. Confirm 3 HollowStalker + 1 AshCantor.
2. Watch `CantorBolt`, `CantorHymn`, and `CantorRetreat`.
3. Clear Floor 2.

**Pass criteria**

- Teaching job: close the caster; do not tunnel the pursuers.
- AshCantor preferred range 22 studs, fights from 18–28 studs.
- Floor 2 scaled values: HollowStalker health 67, swipe 13, lunge 19, XP 13. AshCantor health 50, bolt 15, hymn 22, XP 18.
- `CantorBolt` 0.70 s, `CantorHymn` 1.00 s then 0.35 s hold, `CantorRetreat` 0.40 s. Wind-ups match Floor 1 equivalent clocks.
- Cantor never uses Hymn twice in a row. Parry does not work on the delayed hymn circle.
- Clear grants 57 XP and 55 Gold once.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| FL-F2-01 | Not run | | | |

### 3.3 Floor 3 — Reliquary Span

**Planned steps**

1. Enter Floor 3. Confirm 2 AshCantor + 1 VaultWarden.
2. Watch `WardenSlam`, `WardenSweep`, and `WardenGuard`.
3. Parry a Warden hit while facing. Confirm damage negate, +8 mana, and **no** Warden stagger.
4. Clear Floor 3.

**Pass criteria**

- Teaching job: Guard windows, delayed hymns, spacing.
- Floor 3 scaled values: AshCantor health 56, bolt 16, hymn 23, XP 19. VaultWarden health 174, slam 28, sweep 21, XP 34.
- `WardenSlam` 0.95 s, 10-stud circle, Block reduces and does not negate.
- `WardenSweep` 0.75 s, 140° sweep, 9 studs.
- `WardenGuard` 0.50 s, frontal damage taken ×0.40 for 1.20 s.
- Warden cannot be staggered by Parry. Successful Parry still negates that hit and restores mana.
- Clear grants 72 XP and 75 Gold once.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| FL-F3-01 | Not run | | | |

### 3.4 Floor 4 — Hollow Choir

**Planned steps**

1. Enter Floor 4. Confirm 2 HollowStalker + 2 AshCantor + 1 VaultWarden.
2. Fight without tunneling one target. Note hymn, slam, and Stalker tells overlapping.
3. Clear Floor 4.

**Pass criteria**

- Teaching job: mixed pressure, target priority.
- Floor 4 scaled values: HollowStalker health 82, swipe 15, lunge 22, XP 16. AshCantor health 61, bolt 17, hymn 25, XP 21. VaultWarden health 190, slam 30, sweep 22, XP 36.
- Tell clocks stay at authored wind-ups.
- Clear grants 110 XP and 95 Gold once.
- Arena readability: hymn rings, slam circles, and enemy silhouettes stay visible from well and galleries.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| FL-F4-01 | Not run | | | |

### 3.5 Floor 5 — Sentinel Well and HollowSentinel

**Planned steps**

1. Enter Floor 5. Confirm HollowSentinel, arena 90×90, four pillars, boss bar.
2. Fight phase 1 tells: `SentinelCleave` 0.80 s, `SentinelPulse` 1.10 s, `SentinelRecover` 0.90 s.
3. Cross 66% health. Confirm 1.50 s invulnerable kneel, phase pip, `SentinelGlyph` 1.20 s with 0.50 s delay, recover 0.65 s.
4. Cross 33% health. Confirm `SentinelRush` 0.70 s, cleave wind-up 0.60 s, 1.10 s overcommit recover after Rush.
5. Defeat the boss. Confirm `Conquest`, 120 XP, 100 Gold, Sanctuary return, **no** permanent checkpoint.
6. Start a new Solo run. Confirm Floor 1, not Floor 5.

**Pass criteria**

- Max health 900 authored. Do not apply `enemyHealth(5)` or `enemyXp(5)` to the boss.
- `RunChanged.boss` carries `name = "HollowSentinel"`. `isBoss = true`.
- Three phases at 100%–66%, 66%–33%, 33%–0%.
- Lightning Static Needle does not interrupt the boss. Frost never freezes the boss; 5 Chill slows and drops Chill to 2. Stillheart on the boss uses 1.0 s slow (move ×0.60).
- Victory grants authored 120 XP and 100 Gold. No permanent checkpoint.
- Defeat returns to Sanctuary with no Floor 5 rewards.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| FL-F5-01 | Not run | | | |

### 3.6 Floor 2–5 arena readability

**Planned steps**

1. On Floor 2, confirm pews do not hide `CantorHymn` or Cantor casting posture.
2. On Floor 3, confirm the 10-stud slam circle fits on the dais and bridges, and two Cantors stay distinguishable by position.
3. On Floor 4, confirm gallery Cantors and well Wardens stay readable together.
4. On Floor 5, confirm glyphs use shape plus a timed ring, and rush lanes between pillars stay open.

**Pass criteria**

- Cover may break a bolt line. Cover may not swallow an AshCantor or VaultWarden silhouette.
- Hostile tells stay readable with audio muted.
- D02 layout sizes other than Floor 1 80×60 and Floor 5 90×90 are presentation proposals. Record Blocked if the tested branch still uses a different greybox, and note the size. Do not invent a pass.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| FL-READ-01 | Not run | | | |

### 3.7 Death on Floor N keeps earlier rewards

**Planned steps**

1. Clear Floors 1–3. Note XP and Gold.
2. Die on Floor 4.
3. Confirm Sanctuary return, earlier grants stay, Floor 4 grants 0, next StartRun begins at Floor 1.

**Pass criteria**

- Phase `Defeat`, 2.0 s, Sanctuary respawn, full health and mana.
- Current floor rewards lost. Earlier cleared floors this run stay.
- Permanent level / Gold kept on the in-memory profile.
- Session power kept. No purchase prompt.
- Disconnect is not a defeat and grants nothing for the unfinished encounter.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| FL-DEATH-01 | Not run | | | |

---

## 4. Progression and economy verification

A full five-floor clear, first time, grants **407 XP** and **365 Gold**. 407 XP reaches **level 6** with **42 XP** into that level (level 6 starts at 365 cumulative XP). Gold credits are not floor-scaled. Kills do not drip Gold during the fight.

Grant path: Tower calls `GrantEncounterRewards(player, transactionId, xp, gold)`. Adapter calls `GrantExperience` then `GrantGold` with the same `transactionId`.

### 4.1 Per-floor grants and running totals

**Planned steps**

1. Start a fresh profile at level 1, 0 XP, 0 Gold.
2. Clear Floor 1. Confirm +48 XP, +40 Gold, level 2 with 8 XP into the level.
3. Clear Floor 2. Confirm +57 XP, +55 Gold. Running XP 105.
4. Clear Floor 3. Confirm +72 XP, +75 Gold. Running XP 177.
5. Clear Floor 4. Confirm +110 XP, +95 Gold. Running XP 287.
6. Clear Floor 5. Confirm +120 XP, +100 Gold. Running XP 407, Gold 365, level 6, xp 42, xpToNextLevel 135.

**Pass criteria**

- Floor grants match the D01 totals exactly.
- XP and Gold increment only on clear, once per floor.
- Clients never send amounts.
- HUD level, XP, xpToNextLevel, and Gold match the profile snapshot.
- After Floor 5, max health 140 and max mana 120 if level scaling is live (100 + 8×5, 100 + 4×5).

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| ECO-TOTAL-01 | Not run | | | |

### 4.2 Idempotent GrantEncounterRewards

**Planned steps**

1. After a successful floor clear, replay the completion path if a debug retry exists.
2. Confirm XP and Gold totals do not double.
3. Confirm a second `CompleteFloor` for that transaction returns `Duplicate` and does not advance twice.

**Pass criteria**

- Replaying the clear transaction does not grant twice.
- Duplicate detection is scoped by player, encounter transaction ID, and grant kind so XP cannot suppress Gold.
- `Duplicate` is treated as success for the retrying adapter.
- Floor advances only after both grants succeed or are known to have succeeded.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| ECO-DEDUPE-01 | Not run | | | |

### 4.3 Partial-grant retry

**Planned steps**

1. If a debug fault can fail Gold after XP succeeds, trigger that fault on a floor clear.
2. Confirm Tower does not advance.
3. Confirm the adapter retries only the missing operation immediately, up to 3 times.
4. Retry `CompleteFloor` for the same `transactionId` and confirm only missing work runs.

**Pass criteria**

- Partial failure retries only missing work.
- Adapter returns `ok = true` only when both grants are done or already done.
- If no fault injection exists on the tested branch, record Blocked, not Pass.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| ECO-PARTIAL-01 | Not run | | | |

### 4.4 No rewards on Defeat or leave

**Planned steps**

1. Clear Floor 1. Die on Floor 2. Confirm Floor 2 grants 0 XP and 0 Gold. Floor 1 grants stay.
2. Start a new run, enter a floor, disconnect during the fight. Rejoin. Confirm no rewards for the unfinished encounter.
3. Confirm disconnect does not count as a recorded defeat reward skip exploit.

**Pass criteria**

- Defeat does not start a grant for the current floor.
- Player leave cancels further retries. Unfinished encounter is not granted after leave.
- Disconnects must not count as defeat and must not grant rewards.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| ECO-NONE-01 | Not run | | | |

### 4.5 Earnable progression, no paid randomized rewards

**Planned steps**

1. Play a full clear and a death without any purchase UI.
2. Confirm Milestone 1 has no shop.
3. Confirm no paid revive, no loot box, no random paid drop, no Robux prompt on Defeat or Conquest.

**Pass criteria**

- All three powers can clear without a purchase.
- Gold accumulates. Spending waits for a later milestone.
- No paid randomness, wagering, or purchase prompts at defeat.
- Soul Shards and Ascension Crystals stay out of this prototype.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| ECO-FAIR-01 | Not run | | | |

---

## 5. HUD and snapshot recovery

U01 displays snapshots only. Clients never author health, damage, XP, Gold, tells, or encounter IDs.

Required readable data: health, max health, mana, max mana, level, XP, xpToNextLevel, Gold, chosen power, cooldowns by ActionId, `isDodging`, `isParrying`, `isBlocking`, `isStunned`, `activeStatuses`, floor, phase, encounterId, enemy list, boss bar when phase is `Boss`, active CombatTell, local ActionRejected reason.

### 5.1 StateChanged across a five-floor run

**Planned steps**

1. Join. Confirm a full `StateChanged` snapshot. `powerId` may be nil.
2. Choose a power. Confirm `powerId` matches.
3. Spend mana, take damage, Dodge, Parry, Block, cast skills. Confirm flags, cooldowns, and `activeStatuses` (Burn on enemies is enemy-side; Stormstride, Iceguard, and Chill belong on the matching snapshots).
4. Confirm stale revisions are ignored.

**Pass criteria**

- Server pushes `StateChanged` on join and again after successful `ChoosePower` or `StartRun`.
- Version starts at 1. Revision increases per stream per player session.
- Client does not invent missing combat state.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-STATE-01 | Not run | | | |

### 5.2 RunChanged, floors, and boss bar

**Planned steps**

1. Start Solo. Confirm `RunChanged` with floor 1, phase `Combat`, `encounterId`, and enemies.
2. Clear into Floor 2, 3, and 4. Confirm floor number and enemy lists update.
3. Enter Floor 5. Confirm phase `Boss` and the HollowSentinel boss bar.
4. Win. Confirm `Conquest`. On a later death, confirm `Defeat`.

**Pass criteria**

- `RunChanged.enemies` carries `EnemySnapshot` rows.
- Boss bar appears when phase is `Boss`.
- Terminal phases `Cleared`, `Defeat`, and `Conquest` clear combat HUD chrome and show a short result, then Sanctuary.
- Slice 0 `Cleared` uses the approved 5-second countdown and Skip. `Defeat` has no victory countdown.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-RUN-01 | Not run | | | |

### 5.3 EnemySnapshot in multi-enemy fights

**Planned steps**

1. On Floor 2, confirm `archetypeId` values `HollowStalker` and `AshCantor`.
2. On Floor 3, confirm `AshCantor` and `VaultWarden`.
3. On Floor 4, confirm all three archetypes in one living list.
4. On Floor 5, confirm `HollowSentinel` with `isBoss = true`.
5. Damage an enemy and confirm health drops from the snapshot.

**Pass criteria**

- HUD enemy health comes from `EnemySnapshot`: `enemyId`, `archetypeId`, health, maxHealth, `isBoss`.
- Dead enemies leave the living list.
- Scaled max health matches the D01 formulas for that floor.
- Clients never send health as authority.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-ENEMY-01 | Not run | | | |

### 5.4 CombatTell across archetypes and boss phases

**Planned steps**

1. On Floor 1, confirm `StalkerSwipe`, `StalkerLunge`, `StalkerRecover`.
2. On Floor 2, confirm `CantorBolt`, `CantorHymn`, `CantorRetreat`.
3. On Floor 3, confirm `WardenSlam`, `WardenSweep`, `WardenGuard`.
4. On Floor 5, confirm phase 1–3 Sentinel `tellId`s, including `SentinelGlyph` and `SentinelRush`.
5. Confirm remaining time uses `startedAt` and `duration` plus server time.
6. Mute audio and confirm tells still read.

**Pass criteria**

- Active tell is readable without Output: which enemy, which `tellId`, remaining wind-up.
- Clients never send tell start as authority.
- Reduced-effects mode keeps tell shapes and timing.
- Multi-enemy fights can show the tell that matters; HUD text does not hide the floor shape.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-TELL-01 | Not run | | | |

### 5.5 ActionRejected

**Planned steps**

1. Trigger `Cooldown`, `InsufficientMana`, `Unavailable` if a skill is locked on the tested branch, `Dead`, `WrongPhase`, `RateLimited`, `Invalid`, and `Conflict` if each can be produced.
2. Supply a valid `requestId` and confirm it echoes.
3. Supply an invalid `requestId` and confirm `Invalid` with no echo.
4. Flood rejections and confirm the HUD does not spam.

**Pass criteria**

- Payload is `actionId`, `ActionRejectReason`, and optional `requestId`.
- Rejection delivery is rate-limited. D01 C02: at most 4 events per second; extras drop.
- Invalid `requestId` is not echoed.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-AREJ-01 | Not run | | | |

### 5.6 RequestRejected

**Planned steps**

1. Send `ChoosePower` with an unknown power if a debug client exists.
2. Send `ChoosePower` a second time after a power is chosen.
3. Send `StartRun` with no power chosen.
4. Send `StartRun` during an active run.

**Pass criteria**

- D01 C12: failure is explicit, preferably `RequestRejected` with `{ request: "ChoosePower" | "StartRun", reason }`.
- Reasons used as needed: `Invalid`, `Conflict`, `Unavailable`, `WrongPhase`, `RateLimited`.
- Combat `ActionRejected.actionId` is not overloaded with fake combat actions.
- If `RequestRejected` is not yet implemented on the tested branch, record Blocked and note whether failure was silent. Do not mark Pass on a silent failure.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-RREJ-01 | Not run | | | |

### 5.7 RequestSnapshot recovery in multi-enemy and boss fights

**Planned steps**

1. Join with listeners connected. Confirm the push snapshot arrives.
2. If a debug tool can drop a snapshot during Floor 4 or Floor 5, drop it.
3. After 3 seconds with listeners but no snapshot, send `RequestSnapshot` if that D01 C13 remote exists.
4. Confirm the server re-pushes full `StateChanged` and, if a run exists, `RunChanged` including enemies and boss.
5. Spam `RequestSnapshot` and confirm the rate limit.

**Pass criteria**

- Push remains primary.
- D01 C13: `RequestSnapshot` is client → server, empty or version-only.
- Server rate-limits to 1 request per 2 seconds per player.
- Client-supplied health, XP, or floor rejected.
- If `RequestSnapshot` is not yet implemented, record Blocked.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| HUD-SNAP-01 | Not run | | | |

---

## 6. Mobile, touch, and controller ergonomics

PC playtest is required. Touch and controller smoke pass are required before A02 close. These rows stay **Not run** until that pass happens. Repeat across all 3 powers and all 5 floors where the row says so.

### 6.1 Hold-to-block and tap-block feel

**Planned steps**

1. On touch, hold Block through a swipe, then lift to release.
2. On controller, hold Block, then release.
3. Tap Block quickly so press and release both enter the 8/s cap. Note stuck-block feel.
4. Repeat on Flame, Lightning, and Frost.

**Pass criteria**

- Hold-to-block works on touch and controller.
- Release drops Block when the release is accepted under the C16 8/s cap.
- Parry and Block are separate controls.
- 0-mana break still drops Block if the finger or button stays down.
- Tap-block feel notes are recorded. Contracts stay unchanged unless Joshua later amends C16.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-BLOCK-01 | Not run | | | |

### 6.2 Parry tap and frontal facing

**Planned steps**

1. On touch, tap Parry into a frontal `StalkerSwipe`.
2. Repeat on controller.
3. Repeat facing away. Confirm frontal facing is required.
4. On Floor 3, Parry a VaultWarden while facing. Confirm negate without stagger.

**Pass criteria**

- Parry is a tap, not a hold.
- Frontal facing matches Block’s frontal arc.
- Warden Parry success is readable: mana tick, no stagger pose.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-PARRY-01 | Not run | | | |

### 6.3 Dodge aim and no attack during dash

**Planned steps**

1. On touch and controller, Dodge with the move stick held sideways, then at rest.
2. During the dash, tap Basic. Confirm the attack does not start.
3. Repeat on all three powers.

**Pass criteria**

- Dodge uses the move vector in `aim`. Near-zero still dashes along server facing, 12 studs.
- Attacks do not start during an active dodge dash.
- i-frames can still avoid a telegraphed hit.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-DODGE-01 | Not run | | | |

### 6.4 Full kits on touch and controller

**Planned steps**

1. On touch, cast Basic, Skill1, Skill2, Skill3, and Ultimate for the chosen power.
2. Repeat on controller.
3. Repeat for Flame, Lightning, and Frost on separate sessions.
4. Confirm Ultimate is harder to fat-finger than Basic.

**Pass criteria**

- Keyboard, touch, and controller can all reach the full kit.
- Skill buttons do not sit on Parry or Block.
- Lightning Volt Dash, Frost Bolt, and Flame cones remain aimable on stick and touch.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-KIT-01 | Not run | | | |

### 6.5 HUD readability on mobile across five floors

**Planned steps**

1. On a phone-sized viewport or device, clear or at least enter Floors 1–5.
2. Confirm health, mana, cooldowns, world enemy health, and Chill pips stay on screen. The text tell timer stays hidden; tells read from pose and floor shape.
3. Confirm contrast holds on charcoal / purple / gold.
4. Mute audio. Confirm Lightning, Frost, Flame, Cantor, Warden, and Sentinel tells still read by shape and pose.
5. Enable reduced effects if the setting exists. Confirm tell shapes and timing stay.
6. Confirm ActionRejected text does not cover world tell shapes.

**Pass criteria**

- Timing cues cannot rely on color alone.
- HUD remains readable during Floor 4 mixed pressure and Floor 5 boss phases.
- Death, clear, and Conquest returns are obvious.
- No purchase UI appears on death, clear, or conquest.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-HUD-01 | Not run | | | |

### 6.6 Five-floor device smoke

**Planned steps**

1. On a second input device if available, start Solo with each power on separate sessions.
2. Reach at least Floor 2 on touch and on controller.
3. Confirm Basic, Dodge, Parry, Block, and skills remain reachable after floor transitions.

**Pass criteria**

- Touch and controller can start a run, fight, and survive a floor transition.
- Feel notes belong to Joshua. This row records whether the actions were reachable and readable.

| ID | Observed Result | Commit | Date | Device |
|---|---|---|---|---|
| UX-SMOKE-01 | Not run | | | |

---

## 7. Milestone 1 functional checklist crosswalk

These Milestone 1 acceptance lines remain the gate. This matrix maps them to IDs. None are claimed passed. A02 remains the integrated Studio playtest owned by Astra.

| Milestone 1 functional line | Matrix IDs | Observed Result | Commit | Date |
|---|---|---|---|---|
| Slice 0 feel gate already passed, or Joshua explicitly waives it | Slice 0 matrix feel gate | Not run | | |
| All three powers can clear Floor 1 without a purchase | KIT-PARITY-01, ECO-FAIR-01, FL-F1-01 | Not run | | |
| Each power’s Basic, three skills, and Ultimate function and spend mana / cooldowns on the server | KIT-FLAME-01, KIT-LIGHT-01, KIT-FROST-01, KIT-MANA-01 | Not run | | |
| Three archetypes appear with readable tells | FL-F2-01, FL-F3-01, FL-F4-01, HUD-TELL-01 | Not run | | |
| Floors 1–5 can be completed solo | FL-F1-01 through FL-F5-01 | Not run | | |
| HollowSentinel uses three phases and grants no permanent checkpoint | FL-F5-01 | Not run | | |
| Death on Floor N keeps earlier floor rewards and returns to Sanctuary | FL-DEATH-01, ECO-NONE-01 | Not run | | |
| Duplicate floor completion grants once | ECO-DEDUPE-01 | Not run | | |
| HUD shows health, mana, XP, Gold, cooldowns, enemies, tells, and boss bar | HUD-STATE-01, HUD-RUN-01, HUD-ENEMY-01, HUD-TELL-01 | Not run | | |
| PC playtest required; touch and controller smoke pass required before A02 close | UX-SMOKE-01, UX-KIT-01, UX-HUD-01 | Not run | | |
| No live DataStore, no purchases, no client-authored rewards | ECO-FAIR-01, ECO-TOTAL-01 | Not run | | |
| Full clear grants 407 XP and 365 Gold; 407 XP reaches level 6 | ECO-TOTAL-01 | Not run | | |
| Combat-feel rulings from Issue #7 (`76bea1b` Q&A) | KIT-FEEL-01, UX-BLOCK-01, UX-PARRY-01, UX-DODGE-01 | Not run | | |

## 8. Feel notes (Joshua)

These rows stay **Not run** until Joshua records a Milestone 1 feel pass. They do not replace the Slice 0 feel gate.

| Feel item | Observed Result | Commit | Date |
|---|---|---|---|
| I can tell Flame, Lightning, and Frost apart in Basic and skills. | Not run | | |
| Lightning mobility does not make Dodge and Parry unnecessary. | Not run | | |
| Frost control slows the fight without freezing the boss or skipping Warden tells. | Not run | | |
| I can read AshCantor bolts and hymns while Stalkers pressure me. | Not run | | |
| I understand that Parry stops Warden damage and does not stagger the Warden. | Not run | | |
| Floor 5 phase changes are readable, and victory does not pretend to be a checkpoint. | Not run | | |
| I want to climb the five floors again with a different starter. | Not run | | |

## Known limitations

- Every Observed Result in this file is **Not run**.
- No Luau combat tests were run for these rows as part of this D03 proposal.
- No Rojo build and no Roblox Studio playtest were run for this matrix.
- D01 C12 `RequestRejected`, C13 `RequestSnapshot`, C18 `OnEncounterCleared`, and C22 `CharacterAutoLoads` may still be unimplemented on a given branch. Those rows should be Blocked, not guessed.
- C16 `released` types and the server field check are on `main` at `33337be`. Block press/release wiring may still be unimplemented. Those rows should be Blocked until handlers exist.
- Lightning and Frost Basic wind-up tables are unpublished in D01. Kit rows check authored chain, reach, damage, mana, and cooldown only.
- Floor 2 and Floor 4 wave splits in the D02 floor brief are presentation proposals. Enemy counts and rewards stay as D01 authored them.
- Persistence is out of scope. Starter choice is session-scoped.
- This matrix does not mark Slice 0, G01, B01, U01, or A02 complete.
