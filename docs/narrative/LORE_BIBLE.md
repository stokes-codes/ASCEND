# Lore Bible — ASCEND: The Forsaken Tower

Status: Docs only. Not implemented. No code or runtime tests were run.

Canon decisions are recorded from [Joshua's STORY-01 canon decisions, Issue #7](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039). Settled points are marked **Approved canon**. Anything still undecided stays marked **Proposal**.

This bible expands the Story paragraph in [GAME_DESIGN.md](../GAME_DESIGN.md). It does not override that file. Claude owns [GAME_DESIGN.md](../GAME_DESIGN.md) and [FUTURE_ATTACK_LIBRARY.md](../FUTURE_ATTACK_LIBRARY.md). [PR #73](https://github.com/stokes-codes/ASCEND/pull/73) merged the final major boss names into those files. This pack does not edit them.

## The Forsaken Tower

The Tower stands where maps stop agreeing. Climbers call it Forsaken because every company that entered left fewer names behind.

It is a climb that **gives**. Those who cross the Sanctuary gate receive a supernatural power and a road upward. The gift is real. The cost is quieter: the Tower keeps what it takes.

### Why climbers enter

Climbers come for strength, for gold pulled from cleared floors, and for the rumor of a summit. Some come because the Sanctuary is the last safe room they trust. The Keeper does not sell the climb. The gate opens when a starter power is bound.

### One hundred floors, four realms

The known Tower holds **100 floors**. Major bosses and, later, permanent checkpoints sit every **25** floors. Resting rooms are planned around floors 10 and 20 of each realm. Milestone 1 only walks the first five Forgotten Depths floors and does not grant those checkpoints.

| Floors | Realm | Realm boss (final canon) |
|---|---|---|
| 1–25 | Forgotten Depths | Cinderlock |
| 26–50 | Crimson Abyss | Glasscrown |
| 51–75 | Shattered Realm | Riftmason |
| 76–100 | Fallen Kingdom | The Uncrowned |

**Approved canon:** these four names are final. Source: [Issue #7 comment 8134007985](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134007985). They do not appear on Floors 1–5. See [BOSS_INTRO_SCRIPTS.md](BOSS_INTRO_SCRIPTS.md).

Future realms add new mechanics, not only more health. Seeded procedural rooms wait until after the first vertical slice.

### The false summit

**Approved canon** for player-facing reveal timing: [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039).

Internal mythos, for writers only: climbers who stare up from the Sanctuary see an end. That end is a false summit. Conquest of the known Tower does not finish the climb. **50 new floors** emerge after a full conquest. The apparent top is a lid, not a roof.

Player-facing rules:

- Early Keeper dialogue may offer **subtle hints**.
- Floor 1–5 copy may hint. It must not state that the visible summit is false.
- Floor 1–5 copy must not state that 50 floors appear after conquest.
- Any **explicit** reveal belongs at **Floor 100**.

Do not put the false-summit statement or the +50 rule on a Floor 1–5 banner, result line, or early Keeper bark.

## The Sanctuary and the Keeper

### Sanctuary

The Sanctuary is the safe haven at the Tower's base: charcoal floor, gold trim, purple ambient light, spawn pad, Keeper, tower gate. No combat. No damage. Full restore on arrival. Death and conquest both return here. The room is a pause after a climb that went wrong or a climb that held, not a trophy hall.

Slice 0 greybox is about 40×40 studs. Gold in this room means safety. It is not an attack tell.

### The Keeper

**Approved canon:** the Sanctuary Keeper is the **hooded lantern Keeper**, not the purple marker. Source: [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039). Visual reference: hooded Sanctuary Keeper v1 in [assets/blender/README.md](../../assets/blender/README.md). This pack does not edit assets.

The Keeper guides newcomers. They do not fight. They do not take a cut of Gold. They bind a starter spark, point to the gate, and receive whoever the Tower returns. The lantern lights the room. It is not a combat tell. Lantern glow stays off combat-tell gold (`#C3A2F0` or `#C9A06A`).

Do not write lines that require a visible face, a spoken gender, or a combat pose. The hood and lantern are enough.

Why the Keeper stays:

- New climbers arrive unbound. Someone must offer the first spark without forcing a long rite.
- The Tower returns the fallen and the victorious to the same room. Someone must make that return feel like a continuation, not a wipe.
- Lore is optional. The Keeper answers if spoken to. Silence is allowed.

The Keeper knows more than they spend in one visit. They will not dump the Hollows, the realm locks, or an explicit false-summit reveal on a first spawn. Early talks may hint.

## The Hollows

The Hollows are **former climbers claimed by the Tower**. They keep a climber's outline and lose the person. Defeat is a fade and ash (or ice-dust), never gore. Hollow chest-light is hunt-light or a cold slit, not a soul on display.

### HollowStalker — melee pursuer

Former climbers who still hunt **heat and motion**. Tall charcoal husks. Open hollow chest glow. They swipe and lunge. Floor 1, Cinder Landing, is their landing: four Stalkers, two waves. They teach combo, dodge, parry, and tells.

### AshCantor — ranged caster

Former **choir-climbers**. They keep distance, throw pale motes, and write delayed hymn-rings on the floor. The Muted Nave still remembers a song with the words burned out. Cantors punish players who only chase Stalkers.

### VaultWarden — heavy guardian

Armored husks that still **keep a vault**. Slow, plated, shield and maul. They stand on Reliquary Span among empty stone biers. A Warden's Guard is patience, not a stagger puzzle. Parry can negate a hit; the Warden keeps its feet.

### HollowSentinel — Floor 5 temporary development encounter

**Approved canon:** `HollowSentinel` stays a **temporary development encounter** until the full Floor 1–5 storyline is developed. Source: [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039).

It is the Milestone 1 Floor 5 fight in Sentinel Well. It is not the permanent Floor 5 story boss and not Cinderlock. Cinderlock is the Floor 25 realm boss and does not appear on Floor 5. Three phases. No permanent checkpoint. Victory is Conquest, then Sanctuary. Next `StartRun` begins at Floor 1.

## Power and Flame lore

**Approved canon:** Flame / Lightning / Frost lore framing. Source: [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039).

The Tower grants powers to entrants. The Sanctuary is where a climber **binds** one starter path. The choice is session-scoped until persistence exists. Death does not strip it.

All starter powers must remain viable. Later candidate powers (Shadow, Gravity, Light, Crimson, Time, Void, and original additions) stay unnamed in Floor 1–5 copy.

### Flame — Slice 0 starter spark

Flame is the first spark: a small, still hearth-light near the Keeper, not a combat wash. It is close-mid heat, readable hits, and honest spacing against Stalkers. Slice 0 ships Flame only. Skill names already in design: Ember Cuts, Cinder Sweep, and later Hearthstep, Pyre Ring, Ashen Verdict.

Lore line (approved canon): *The Tower answers heat first. Flame is the spark that still remembers a hearth.*

### Lightning — Milestone 1 mobility

Lightning is a thin, still white-violet filament in a stone cradle. Fantasy: hit, leave, re-enter. It must not skip Slice 0's feel gate.

Lore line (approved canon): *Lightning is the Tower's permission to leave a killing place and arrive in the next.*

### Frost — Milestone 1 control

Frost is a still rime bloom on a low plinth. Fantasy: slow the fight and punish tells. Bosses never freeze solid.

Lore line (approved canon): *Frost is the Tower's quiet: a climb that refuses to hurry, and refuses to let a tell finish unread.*

## World rules

1. The server owns combat, currency, inventory, rewards, checkpoints, and unlocks. Narrative never awards those.
2. Progression is achievable without purchases. No paid chance, no wagering, no defeat purchase prompts.
3. Victory countdown and Skip are not paid features.
4. Disconnect is not defeat.
5. Temporary run relics, when they exist later, are lost; permanent progress stays.
6. Checkpoints, when they exist later, sit on major-boss floors. Milestone 1 has **none**. Floor 5 clear is not a checkpoint.
7. Gold pays for deterministic goods later. Soul Shards and Ascension Crystals stay out of the prototype.
8. Optional dialogue never blocks `StartRun`, Skip, or Sanctuary control.

## Tone and voice guide

### Atmosphere

Dark charcoal, purple, and gold. Ash, stone, muted choir, empty biers, a well that listens. Beauty is cold. Hope is a small hearth in a safe room, and a hooded lantern beside it.

### Roblox-appropriate boundaries

- No graphic violence, blood, dismemberment, or torture.
- Hollows fade to ash. Players "fall" and return. No corpse spectacle.
- No sexual content. No real-world hate. No copy of other games' lore or names.
- Fear comes from silence, pursuit, and readable tells.

### Brevity rules

| Surface | Target |
|---|---|
| Onboarding prompt | ≤ 24 characters when possible; one line |
| Keeper bark | ≤ 48 characters |
| Floor banner (4 s) | ≤ 42 characters |
| Victory / defeat result line | ≤ 56 characters |
| Boss intro (≤ 3 s, skippable) | ≤ 48 characters |
| Optional lore fragment | ≤ 90 characters; player-requested |

If a line needs a second sentence, it belongs in optional Keeper talk, not on a combat HUD.

### Optional and fragmented storytelling

- No compulsory long cutscenes.
- Every intro beat is skippable.
- Environmental cues never hide a tell pose or floor shape.
- Players who ignore the Keeper can still clear Floor 1.
- Repeat visits rotate short barks. They do not unlock power.
- Early fragments may hint. Explicit false-summit copy waits for Floor 100.

### Words to prefer / avoid

Prefer: climb, spark, gate, Sanctuary, lantern, Hollow, ash, well, nave, span, choir, return.

Avoid on player-facing UI: "you lost everything", "progress wiped", "continue for Robux", "Floor 5 checkpoint", graphic injury.

Avoid on Floor 1–5 and early Keeper copy: stating that the visible summit is false; stating that 50 floors appear after conquest.

## Related files

- Floor 1–5 application: [FLOOR_1_5_ARC.md](FLOOR_1_5_ARC.md)
- Keeper lines: [SANCTUARY_KEEPER_DIALOGUE.md](SANCTUARY_KEEPER_DIALOGUE.md)
- Encounter and boss scripts: [BOSS_INTRO_SCRIPTS.md](BOSS_INTRO_SCRIPTS.md)
- Floor 1–5 handoff: [FLOOR_1_5_HANDOFF.md](FLOOR_1_5_HANDOFF.md)
- Index: [STORYLINE.md](../STORYLINE.md)
