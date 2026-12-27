# Future attack library: higher floors

Status: **idea backlog**. Not approved for building. Not implemented.

Joshua asked on 27 Dec 2026 to keep these ideas for later floors. The source is this [hub post](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133044294). Nothing here changes Floor 1, Milestone 1, tuning or contracts. [GAME_DESIGN.md](GAME_DESIGN.md) remains the long-term design source of truth.

An idea leaves this list only when Joshua picks it for a floor. It then needs numbers, a `tellId` and a design review.

## Rules for every attack

- It has a readable wind-up, with a sound cue where that helps.
- The server owns the timing: wind-up, active window, cooldown and recovery.
- The player always has an answer. Tells that overlap never remove every safe option.
- Difficulty comes from combining attacks the player has already learned, from enemy roles, and from shorter windows that stay readable.
- No unavoidable damage and no pay-to-win.

## Attacks

### Melee

| # | Attack | What it does | Player's answer |
|---|---|---|---|
| 1 | Crescent Swipe | Broad arc | Dodge behind the enemy |
| 2 | Twin Claw | Two staggered swipes | Save the dodge for the second |
| 3 | Ember Lunge | Straight charged dash | Sidestep |
| 4 | Groundbreaker | Circular slam | Leave the marked area |
| 5 | Hook Sweep | Low, wide sweep | Retreat, or a timed jump where supported |
| 6 | Guard Breaker | Slow, heavy overhead | Dodge instead of blocking |
| 7 | Counterstance | Visibly readies a counter | Bait it and punish the recovery |
| 8 | Crosscut | Two crossing slashes | Move to the safe side |

### Ranged and magic

| # | Attack | What it does | Player's answer |
|---|---|---|---|
| 9 | Ash Bolt | Aimed projectile | Strafe |
| 10 | Fan Volley | Spreading shots | Move into a gap |
| 11 | Rune Mortar | Delayed target circle | Leave the marker |
| 12 | Frost Lance | Narrow piercing line | Sidestep |
| 13 | Spark Chain | Visible linked zones | Move apart in multiplayer |
| 14 | Orb Guardians | Orbiting projectiles | Time the openings |
| 15 | Seeking Wisp | Slow, tracking magic | Dodge late |
| 16 | Prism Beam | Rotating ray | Follow the safe arc |

### Arena and control

The source describes these mostly by effect. Where it names no answer, the cell says "Open".

| # | Attack | What it does | Player's answer |
|---|---|---|---|
| 17 | Cinder Trail | Marked temporary area behind a dash | Open |
| 18 | Ring of Embers | Expanding ring with a deliberate gap | Use the gap |
| 19 | Rune Grid | Alternating lit tiles | Open |
| 20 | Gravity Well | Brief pull | Take the escape route |
| 21 | Frost Patch | Visible slowing ground | Open |
| 22 | Shadow Gates | Marked portals that emit projectiles | Open |
| 23 | Crumbling Platforms | Clearly marked, temporary changes to the safe zones | Open |
| 24 | Sanctuary Seal | Temporary protected zone during an attack | Reach the zone |

### Elites and teams

| # | Attack | What it does | Player's answer |
|---|---|---|---|
| 25 | Shield Anchor | An exposed ward protects the enemy | Destroy the ward or flank |
| 26 | Rally Cry | Strengthens allies | Go for the caster first |
| 27 | Mirror Shade | Decoys | Find the real enemy by its clear tell |
| 28 | Blink Strike | Teleports to a marked destination | Open |
| 29 | Pincer Charge | Two enemies charge with offset timing | Use the safe lane |
| 30 | Healing Sigil | Clearly marked healing source | Interrupt or destroy it |
| 31 | Armor Fracture | Armor opens after a heavy attack | Punish the opening |
| 32 | Elemental Shift | Visible change of attack pattern, never immune to a starter power | Open |

### Boss signatures

| # | Attack | What it does | Player's answer |
|---|---|---|---|
| 33 | Eclipse Pulse | Wave across the whole arena | Stand in the visible safe zone |
| 34 | Shattered Crown | Rune symbols fall in a fixed order | Use the safe gaps |
| 35 | Echo Sequence | Repeats an attack shown earlier, after a pause | Open |
| 36 | Tower Judgment | Several stages of safe zones | Follow the zones, then use the final recovery window |

## Boss themes

Proposed, not final canon.

| Floor | Theme | Attacks | Tests |
|---|---|---|---|
| 25 | The Ember Warden | Crescent Swipe, Ember Lunge, Groundbreaker, Ring of Embers | Dodge and punish |
| 50 | The Mirror Regent | Mirror Shade, Blink Strike, Prism Beam, Echo Sequence | Observation |
| 75 | The Hollow Architect | Rune Grid, Shadow Gates, Gravity Well, Crumbling Platforms | Positioning |
| 100 | The Forsaken Sovereign | Phase 1 melee, phase 2 arena control, phase 3 Eclipse Pulse and Tower Judgment with clear safe windows | Not named |

Later sets of 50 floors bring combinations and variants instead of only more health. The Floor 5 test boss stays separate from these bosses.

## Open points

1. **Boss names.** [GAME_DESIGN.md](GAME_DESIGN.md) already names Hollow Guardian (1–25), Infernal King (26–50), Soul Collector (51–75) and Fallen Monarch (76–100). Joshua decides which names stay. Until then the names there hold.
2. **Shorter windows.** The [Slice 0 brief](SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md) says wind-ups do not shrink with the floor, except HollowSentinel phase 3. Shorter windows on higher floors need a decision first.
3. **Missing answers.** Every "Open" cell needs one before that attack is designed further.
4. **Colors.** Frost Lance, Spark Chain and Frost Patch must not look like the player's own Frost and Lightning. See the [Milestone 1 brief](MILESTONE_1_VISUAL_AND_TELEGRAPH_BRIEF.md).
