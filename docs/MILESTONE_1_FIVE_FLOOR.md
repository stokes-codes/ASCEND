# Milestone 1 — five-floor prototype design and balance (proposal)

Status: **D01 proposal**. Not approved. Not implemented. All numbers are configurable hypotheses for playtesting.

This is the broader prototype after Slice 0. Slice 0 proves combat feel on Floor 1 with Flame and HollowStalker. Milestone 1 expands to the roadmap’s first playable prototype: five floors, three starter powers, three enemy archetypes, and one test boss.

[GAME_DESIGN.md](GAME_DESIGN.md) stays the long-term source of truth. [ECONOMY.md](ECONOMY.md) stays the fair-monetization rule set. [API_CONTRACTS.md](API_CONTRACTS.md) stays the interface contract. This document does not change Luau types.

G01, B01, U01, and A02 keep their current owners and acceptance lines in [TASKS.md](TASKS.md).

## Prototype promise

A solo player chooses Flame, Lightning, or Frost, climbs five Forgotten Depths floors, fights readable enemies, earns deterministic XP and Gold, and either dies back to Sanctuary or defeats the Floor-5 test boss **HollowSentinel**. The boss grants no permanent checkpoint. Persistence stays in-memory.

## Starter powers

Each power has Basic combo, Skill1, Skill2, Skill3, and Ultimate. All three must remain viable. Slice 0 ships Flame Basic, Dodge, Parry, Block, and Cinder Sweep only.

Shared defensive actions (all powers):

| Action | Mana | Cooldown | Notes |
|---|---|---|---|
| Dodge | 10 | 1.10 s | 12-stud dash over 0.28 s; client sends move vector or facing in `aim`; server validates, flattens Y, and keeps distance server-fixed; 0.22 s i-frames after 0.04 s |
| Parry | 0 | 1.40 s | 0.18 s server window plus latency grace capped at 0.10 s from server-side ping only; success negates hit, 0.80 s stagger, +8 mana |
| Block | 8 / s drain | none | Frontal damage ×0.50, move ×0.45, breaks at 0 mana |

Power identity must show up in Basic and skills, not in stronger dodge or parry.

### Flame — area damage

Fantasy: close-mid control through heat. Strongest Slice 0 feel probe.

| Action | Name | Mana | CD | Effect (rank 0) |
|---|---|---|---|---|
| Basic 1 / 2 / 3 | Ember Cuts | 0 | 0.28 s chain | 10 / 12 / 18 damage; hit 3 is an 80° burst |
| Skill1 | Cinder Sweep | 22 | 5.0 s | 70° cone, 16 studs, 22 damage, Burn 4/s for 3 s |
| Skill2 | Hearthstep | 18 | 7.0 s | 10-stud forward burst, 14 damage along the path, leaves a 3 s burning trail (6/s) |
| Skill3 | Pyre Ring | 28 | 10.0 s | 12-stud ring around the player, 26 damage, knockback 6 studs |
| Ultimate | Ashen Verdict | 50 | 45 s | 18-stud circle at aim point, 1.0 s delay tell on the ground, 55 damage, Burn 6/s for 4 s |

Burn does not stack intensity. Reapply refreshes duration. Bosses take Burn damage; they are not stunlocked by Burn.

### Lightning — mobility

Fantasy: hit, leave, re-enter. Higher skill floor. Do not use Lightning to skip Slice 0.

| Action | Name | Mana | CD | Effect (rank 0) |
|---|---|---|---|---|
| Basic 1 / 2 / 3 | Arc Cuts | 0 | 0.24 s chain | 9 / 11 / 16 damage; slightly faster, slightly shorter reach (7 studs) |
| Skill1 | Volt Dash | 16 | 4.5 s | 16-stud dash, 12 damage to enemies crossed, 0.12 s i-frames |
| Skill2 | Static Needle | 14 | 3.5 s | 28-stud line, 18 damage, brief 0.25 s interrupt on non-boss |
| Skill3 | Chain Flash | 26 | 9.0 s | Hit target plus up to 2 nearby enemies within 10 studs, 20 / 14 / 10 damage |
| Ultimate | Stormstride | 50 | 45 s | 4.0 s: move speed ×1.35, Basic chains add 6 bonus lightning damage, dodge cooldown ×0.70 |

Volt Dash is not a second Dodge. It has a shorter i-frame and a damage job. Dodge remains the universal defensive tool.

### Frost — control

Fantasy: slow the fight and punish tells. Must not freeze bosses solid.

| Action | Name | Mana | CD | Effect (rank 0) |
|---|---|---|---|---|
| Basic 1 / 2 / 3 | Rime Cuts | 0 | 0.30 s chain | 9 / 11 / 17 damage; each hit applies 1 Chill stack |
| Skill1 | Frost Bolt | 16 | 4.0 s | 26-stud bolt, 16 damage, +2 Chill |
| Skill2 | Rime Field | 24 | 9.0 s | 10-stud ground field for 4 s, 6 damage/s, +1 Chill/s while inside |
| Skill3 | Iceguard | 20 | 12.0 s | 4 s self ward: next hit damage ×0.50, attacker gains +2 Chill |
| Ultimate | Stillheart | 50 | 45 s | 16-stud nova, 30 damage, +3 Chill; non-bosses at 5 Chill freeze 1.25 s; bosses instead take 1.0 s slow (move ×0.60) and never freeze |

**Chill:** max 5 stacks, 4 s duration, refresh on apply. Each stack: move speed −6%. At 5 stacks, non-boss enemies freeze 1.0 s, then Chill clears. Bosses never freeze; at 5 stacks they slow as above and Chill drops to 2.

## Enemy archetypes

Original designs. Stylized, no graphic violence. Every damaging attack has a `CombatTell`.

### HollowStalker — melee pursuer

See Slice 0 for Floor 1 baseline. Milestone 1 uses the same tells on later floors with scaled stats.

| Floor 1 | Value |
|---|---|
| Health | 60 |
| Swipe / Lunge | 12 / 18 |
| XP | 12 |
| Gold credit toward floor clear | 10 |

### AshCantor — ranged caster

Former choir-climber. Fights from 18–28 studs. Punishes players who only chase.

| Floor 1 equivalent | Value |
|---|---|
| Health | 45 |
| Preferred range | 22 studs |
| XP | 16 |
| Gold credit | 25 (stronger enemy) |

| tellId | Wind-up | Attack | Damage | Counterplay |
|---|---|---|---|---|
| `CantorBolt` | 0.70 s. Hands gather a pale gold mote. | Slow bolt, 28 studs | 14 | Strafe, Dodge, or close distance |
| `CantorHymn` | 1.00 s. Both arms rise, ring on the floor. | 8-stud circle at player feet after 0.35 s | 20 | Leave the ring; Parry does not work on the delayed circle |
| `CantorRetreat` | 0.40 s. No damage. | Backstep 10 studs if player is within 10 | 0 | Chase or use a ranged skill |

Cantor never uses Hymn twice in a row. If the player stays in melee for 2 s, Cantor prefers Retreat.

### VaultWarden — heavy guardian

Armored husk. Slow, readable, high commitment. Tests patience and Block.

| Floor 1 equivalent | Value |
|---|---|
| Health | 140 |
| Move speed | 9 |
| XP | 28 |
| Gold credit | 25 (stronger enemy; elite 100 is reserved for later elite variants) |

| tellId | Wind-up | Attack | Damage | Counterplay |
|---|---|---|---|---|
| `WardenSlam` | 0.95 s. Weapon lifts, gold circle grows to 10 studs. | Ground slam | 24 | Leave the circle; Block reduces but does not negate |
| `WardenSweep` | 0.75 s. Wide stance, horizontal glow. | 140° sweep, 9 studs | 18 | Dodge through or Parry |
| `WardenGuard` | 0.50 s. Shield up, no damage. | Frontal damage taken ×0.40 for 1.20 s | 0 | Flank or wait; do not dump Ultimate into Guard |

Warden cannot be staggered by Parry. A successful Parry still negates that hit and restores mana.

## Floor plan

Prototype floors: 5. Config already exposes `PrototypeFloors = 5`. No permanent checkpoint. Floor 5 boss is a test encounter, not the realm boss Hollow Guardian.

| Floor | Name | Encounters | Teaching job |
|---|---|---|---|
| 1 | Cinder Landing | 4 HollowStalker (Slice 0 waves) | Combo, dodge, parry, tells |
| 2 | Muted Nave | 3 HollowStalker + 1 AshCantor | Close the caster; do not tunnel the pursuers |
| 3 | Reliquary Span | 2 AshCantor + 1 VaultWarden | Guard windows, delayed hymns, spacing |
| 4 | Hollow Choir | 2 HollowStalker + 2 AshCantor + 1 VaultWarden | Mixed pressure, target priority |
| 5 | Sentinel Well | HollowSentinel test boss | Phase reads, no checkpoint |

Between floors: 4 s cleared banner, then the next arena. No merchant in Milestone 1. Sanctuary remains the death and conquest return.

Encounter IDs are server-issued, stable for the run, and copied into `RunChanged.encounterId`. Enemy IDs are server-issued and copied into `EnemySnapshot`.

Seeded spawn offsets are allowed. Layouts stay authored for this prototype. Procedural templates wait until after the first vertical slice, per GAME_DESIGN.

## HollowSentinel — Floor 5 test boss

Original test boss. Not a permanent floor-5 story boss. Three phases. No permanent checkpoint. Defeat returns to Sanctuary. Victory sets run phase `Conquest` and returns to Sanctuary.

| Stat | Value |
|---|---|
| Max health | 900 (authored Floor-5 value; not floor-scaled) |
| Arena | 90×90 studs, four pillars |
| XP on defeat | 120 (authored; not floor-scaled) |
| Gold on defeat | 100 (elite-tier test reward; 500 stays reserved for later major realm bosses) |
| Permanent checkpoint | none |

`RunChanged.boss` carries `name = "HollowSentinel"`, health, and max health. `isBoss = true` on its enemy snapshot.

### Phases

Phase changes at health thresholds. `BossService.StartPhase` is server-only.

| Phase | Health | Duration target | Pattern |
|---|---|---|---|
| 1 | 100%–66% | ~45–70 s | Single tells, generous recover |
| 2 | 66%–33% | ~45–70 s | Adds a delayed floor glyph; shorter recover |
| 3 | 33%–0% | ~40–65 s | Faster tells, one punishable overcommit |

**Phase 1 tells**

| tellId | Wind-up | Effect | Damage |
|---|---|---|---|
| `SentinelCleave` | 0.80 s | Frontal 120° cleave, 12 studs | 20 |
| `SentinelPulse` | 1.10 s | 14-stud ring around boss | 22 |
| `SentinelRecover` | 0.90 s | none | 0 |

**Phase 2 adds**

| tellId | Wind-up | Effect | Damage |
|---|---|---|---|
| `SentinelGlyph` | 1.20 s | 10-stud circle at player position, detonates 0.50 s after tell ends | 24 |
| Recover shortens to 0.65 s | | | |

**Phase 3 adds**

| tellId | Wind-up | Effect | Damage |
|---|---|---|---|
| `SentinelRush` | 0.70 s | 18-stud rush | 26 |
| Cleave wind-up shortens to 0.60 s | | | |
| After Rush, 1.10 s overcommit recover (punish window) | | | |

Phase transition: 1.50 s invulnerable kneel, no damage dealt, HUD phase pip updates. Players may reposition, not skip the phase.

Boss tells must remain readable at reduced effects. Glyphs use shape plus a timed ring, not color alone.

## Configurable balance tables

All values belong in server-owned config when implemented. Clients may display copies. Clients never author them.

### Player baseline

| Stat | Value |
|---|---|
| Start level | 1 |
| Max health | 100 + 8 × (level − 1) |
| Max mana | 100 + 4 × (level − 1) |
| Mana regen | 8 / s after 0.60 s |
| Basic damage scale | × (1 + 0.03 × (level − 1)) |
| Skill damage scale | × (1 + 0.04 × (level − 1)) |

No gear stats in Milestone 1.

### Mana and cooldowns

Use the power tables above. Global rules:

- Failed Parry does not refund the cooldown.
- Successful Parry does not reset skill cooldowns.
- Ultimate cannot be cast during stun or defeat.
- Cooldown HUD uses absolute `workspace:GetServerTimeNow()` timestamps keyed by `ActionId`.

### Floor scaling

Let `f` be the floor number (1–5).

```
enemyHealth(f)  = round(baseHealth  * (1 + 0.12 * (f - 1)))
enemyDamage(f)  = round(baseDamage  * (1 + 0.08 * (f - 1)))
enemyXp(f)      = round(baseXp      * (1 + 0.10 * (f - 1)))
```

Floor 1 multipliers are 1.00. Regular enemies use these formulas. HollowSentinel does **not**: its Floor-5 max health is the authored 900, its defeat XP is the authored 120, and its Gold is the authored 100. Do not apply `enemyHealth(5)` or `enemyXp(5)` to the boss.

Tell wind-ups do **not** shrink with floor, except HollowSentinel phase 3 as authored. Faster tells are a boss identity, not a global difficulty cheat.

### Enemy baselines (Floor 1)

| Archetype | Health | Primary damage | XP | Gold credit |
|---|---|---|---|---|
| HollowStalker | 60 | 12 / 18 | 12 | 10 |
| AshCantor | 45 | 14 / 20 | 16 | 25 |
| VaultWarden | 140 | 24 / 18 | 28 | 25 |
| HollowSentinel | 900 (Floor-5 authored) | 20–26 | 120 (authored) | 100 |

### XP and leveling

`ProgressionService` owns a monotonic curve. `xp` in snapshots is progress within the current level. `xpToNextLevel` is that level’s target.

| Level | XP to next | Cumulative XP to reach level |
|---|---|---|
| 1 | 40 | 0 |
| 2 | 55 | 40 |
| 3 | 70 | 95 |
| 4 | 90 | 165 |
| 5 | 110 | 255 |
| 6 | 135 | 365 |
| 7 | 160 | 500 |
| 8 | 190 | 660 |
| 9 | 220 | 850 |
| 10 | 255 | 1070 |

The table is authoritative. After level 10, continue the same step pattern: the increase between successive `xpToNext` values grows by 5 every two levels (level 11 needs 290, level 12 needs 330, and so on).

A full five-floor clear, first time, grants:

- Floor 1 (×1.00): 4×12 = 48 XP, 40 Gold
- Floor 2 (×1.10): 3×13 + 18 = 57 XP, 55 Gold
- Floor 3 (×1.20): 2×19 + 34 = 72 XP, 75 Gold
- Floor 4 (×1.30): 2×16 + 2×21 + 36 = 110 XP, 95 Gold
- Floor 5: HollowSentinel authored 120 XP, 100 Gold
- Total: 407 XP and 365 Gold

Regular-enemy XP uses `enemyXp(f)`. Boss XP is not floor-scaled. Gold credits are not floor-scaled. 407 XP reaches level 6 with 42 XP into that level (level 6 starts at 365 cumulative XP). A wipe before Floor 5 lands lower. Exact grants happen on floor clear, using scaled kill XP summed by the server.

### Earnable Gold

Matches [ECONOMY.md](ECONOMY.md) illustrative values and fair-monetization rules:

| Source | Gold |
|---|---|
| Basic enemy credit (HollowStalker) | 10 |
| Stronger enemy credit (AshCantor, VaultWarden) | 25 |
| Elite (not used in Milestone 1 regular spawns) | 100 |
| Major realm boss (later) | 500 |
| HollowSentinel test boss | 100 |

Floor-clear Gold is the sum of that floor’s enemy credits, granted once on clear. Kills do not drip Gold during the fight. This keeps death from creating partial-farm loops.

Milestone 1 has **no shop**. Gold accumulates so B01 can prove grants. Spending waits for the progression milestone. No Gold packs, no paid randomness, no defeat purchase prompts.

Soul Shards and Ascension Crystals stay out of this prototype.

### Death and respawn

Designed to sting without frustration:

| Rule | Milestone 1 |
|---|---|
| On death | Phase `Defeat`, 2.0 s, Sanctuary respawn, full health and mana |
| Current floor rewards | lost |
| Earlier cleared floors this run | XP and Gold already granted stay |
| Permanent level / Gold | kept (in-memory profile) |
| Temporary run state | cleared |
| Starter power | session choice kept |
| Checkpoint | none; next StartRun begins at Floor 1 |
| Purchase prompt | never |
| Disconnect | not a defeat; no rewards for the unfinished encounter |

A wipe on Floor 4 still leaves Floor 1–3 earnings. The player loses time and the current floor, not the whole session’s progress. That is the prototype fail-forward rule until checkpoints exist at floor 25.

### HUD data requirements

U01 displays snapshots only.

**Always**

- Health, max health, mana, max mana
- Level, XP, xpToNextLevel, Gold
- Chosen power
- Cooldowns by ActionId
- isDodging, isParrying, isBlocking, isStunned, activeStatuses

**In run**

- Floor, phase, encounterId
- Enemy list: enemyId, archetypeId, health, maxHealth, isBoss
- Boss bar when phase is `Boss`
- Active CombatTell: source, tellId, remaining time
- Local ActionRejected reason, rate-limited

**Terminal**

- `Cleared`, `Defeat`, `Conquest` clear combat HUD chrome and show a short result, then Sanctuary.
- Slice 0 victory return uses the approved 5-second countdown and Skip. Defeat stays 2.0 s. See [SLICE_0_VERTICAL_SLICE.md](SLICE_0_VERTICAL_SLICE.md#approved-owner-decisions-27-dec-2026).

Devices: keyboard, touch, controller. Contrast must hold on charcoal / purple / gold. Reduced-effects setting is required before A02 sign-off if particles hide tells.

## Encounter reward flow

1. Tower starts a floor and issues `encounterId` and reward `transactionId`.
2. Combat / enemies / boss run until clear or defeat.
3. On clear, adapter grants XP then Gold with the same transaction ID and distinct operations.
4. Floor advances only after both grants succeed or are known to have succeeded. Reliable recovery is required; do not drop a pending clear grant because of a 10 s cutoff, countdown, Skip, or arena close.
5. Test boss clear uses phase `Conquest`, still no permanent checkpoint.
6. Duplicate completion returns `Duplicate` and does not advance.

Exact callback shape is a contract decision in [A01_CONTRACT_DECISIONS.md](A01_CONTRACT_DECISIONS.md).

## Repetition risks and hypotheses

| Risk | Hypothesis to test |
|---|---|
| Floor 1 feel does not survive mixed floors | If Slice 0 passes but Floor 2 fails, the problem is target priority, not combo timing |
| Frost freeze trivializes Warden | Bosses and Warden Guard must keep Frost honest; if Warden dies without tells mattering, reduce Chill slow |
| Lightning dash replaces Dodge | If players never Parry on Lightning, Volt Dash i-frames are too generous |
| Gold has no sink | Acceptable in Milestone 1; do not add a shop early just to spend |
| Five floors feel samey | Each floor must introduce one new read; if Floor 4 is only more health, redesign spawns |
| Boss is a sponge | If phase 1 exceeds 90 s at level 4, lower health before adding damage |

## Acceptance criteria

- [ ] Slice 0 feel gate already passed, or Joshua explicitly waives it.
- [ ] All three powers can clear Floor 1 without a purchase.
- [ ] Each power’s Basic, three skills, and Ultimate function and spend mana / cooldowns on the server.
- [ ] Three archetypes appear with readable tells.
- [ ] Floors 1–5 can be completed solo.
- [ ] HollowSentinel uses three phases and grants no permanent checkpoint.
- [ ] Death on Floor N keeps earlier floor rewards and returns to Sanctuary.
- [ ] Duplicate floor completion grants once.
- [ ] HUD shows health, mana, XP, Gold, cooldowns, enemies, tells, and boss bar.
- [ ] PC playtest required; touch and controller smoke pass required before A02 close.
- [ ] No live DataStore, no purchases, no client-authored rewards.

A02 remains the integrated Studio playtest owned by Astra. This document does not mark A02 unblocked.

## Out of scope

Skill trees, gear, shops, relics, rest rooms, co-op, 25-floor realm, Hollow Guardian, saving, cosmetics.

## Known limitations

- Proposal only. No Studio combat playtest has been run.
- Names, lore, and kits are original to ASCEND and still subject to Joshua’s edit.
- Config tables are not yet in Luau; implementation owners add them after approval.
