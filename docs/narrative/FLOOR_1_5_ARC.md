# Tower and Floor 1–5 Narrative Arc — Forgotten Depths

Status: Docs only. Not implemented. No code or runtime tests were run.

Canon decisions are recorded from [Joshua's STORY-01 canon decisions, Issue #7](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039). Settled points are marked **Approved canon**. Floor dressing, banners, and shop flavor that have not been separately approved stay **Proposal**.

This arc sits on [SLICE_0_VERTICAL_SLICE.md](../SLICE_0_VERTICAL_SLICE.md), [MILESTONE_1_FIVE_FLOOR.md](../MILESTONE_1_FIVE_FLOOR.md), and [MILESTONE_1_FLOOR_VARIATIONS.md](../MILESTONE_1_FLOOR_VARIATIONS.md). Encounter lists, teaching jobs, rewards, and layouts stay as those files state. If a number disagrees, Milestone 1 wins.

Slice 0 is Floor 1 only: clear returns to Sanctuary after the **5-second** skippable victory beat. Milestone 1 continues Floors 2–5. Between Milestone 1 floors: **4-second** cleared banner, then the next arena. Defeat: **2.0 seconds**, then Sanctuary. Floor 5 grants **no** permanent checkpoint.

Major realm bosses are not on these five floors. **Approved canon:** the Floor 25 Depths boss is **Cinderlock**. Source: [Issue #7 comment 8134007985](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8134007985). Cinderlock does not appear on Floors 1–5. Implementation handoff: [FLOOR_1_5_HANDOFF.md](FLOOR_1_5_HANDOFF.md).

**Approved canon:** Floor 1–5 copy may hint. It must not explicitly reveal the false summit, and it must not state that 50 floors appear after conquest. That reveal belongs at Floor 100.

## Overall 5-floor arc

The Forgotten Depths are the Tower's first throat. Heat still clings to the stone. Climbers who failed here did not vanish cleanly; they hollowed.

Rising stakes:

1. **Cinder Landing** — the hunt begins. Motion and heat draw Stalkers.
2. **Muted Nave** — the Depths remember song, then refuse it. A Cantor holds range.
3. **Reliquary Span** — empty biers and a Warden who still keeps a vault.
4. **Hollow Choir** — the well asks the climber to watch more than one mouth of the room.
5. **Sentinel Well** — a temporary development encounter. Phase reads. Then Sanctuary. The Depths are not sealed by this win.

The player fantasy is ascent under pressure, then a clean return. Story never claims the climb is finished at Floor 5.

## Floor 1 — Cinder Landing

**Encounters:** 4 HollowStalker, encounter `F1-Stalkers`. Two spawn at once. Two spawn when the first pair is dead **or** after 8 seconds.  
**Teaching job:** combo, dodge, parry, tells.  
**Space:** about 80×60 studs, two low pillars, south-gate entry, no pits.  
**Slice 0 rewards on clear:** 48 XP, 40 Gold. Death: 0 / 0.

HollowStalkers are former climbers hunting heat and motion. No boss. No loot chests.

### Extra Slice 0 polish (proposal)

**Tower Gate threshold.** After Flame (Slice 0) or a Milestone 1 starter is bound, the gate is the next step. Optional one-line beat, skippable with `StartRun`:

- Banner / gate line: `The gate takes the spark.` (25)

No camera lock. No rite longer than the existing enter prompt.

**Floor-entry banner.** Understated, with the existing `FLOOR 1` label. Does not cover tells.

- `Cinder Landing` (14)
- Optional second beat, still inside a short entry, not a cutscene: `They hunt heat.` (15)

**Environmental storytelling cues** (dressing only):

- Cold braziers with a thin ember memory, distinct from hostile tell gold.
- Scorch fans on the floor that are old fights, not live `CombatTell` shapes.
- Two low pillars: cover, not lore plaques that need reading mid-fight.
- South gate behind the player: the way back is the Sanctuary return, not a door they must open.

**Wave 2.** Ash rise and hollow-chest light. Not a damaging spawn.

- Optional sting line, lower-center, never over tells: `More heat. More hunters.` (24)

**Clear / victory micro-beat.** Phase `Cleared`. Combat chrome clears. Existing 5-second bar and Skip. Slice 0 has no Floor 2.

- Result support line: `Cinder Landing holds.` (21)
- Do not play a clear banner in the gap between waves.

**Defeat micro-beat.** Phase `Defeat`. 2.0 s return. No victory countdown.

- `The Sanctuary takes you back.` (29)
- Never: lost progress, wipe, or purchase.

## Floor 2 — Muted Nave

**Encounters:** 3 HollowStalker + 1 AshCantor.  
**Teaching job:** close the caster; do not tunnel the pursuers.  
**Space:** long nave about 96×52, broken pew-stones, collapsed aisle, far dais. Sound is duller. Tells still have distinct onsets.

AshCantors are former choir-climbers. The nave is muted because the choir stones cracked and the air feels thick.

**Entry banner (with Floor 2 label):** `Muted Nave` (10)  
**Mood fragment (optional, entry only):** `The song has no words left.` (27)

**Environmental cues:**

- Cracked choir stones along the aisle.
- Pale gold inlay, thin, not a wash.
- Dais slightly brighter so the Cantor perch reads from the south.
- Cracked floor plates that look thin and stay solid: watch the floor, no new damage.

**Clear beat:** `The nave goes quiet.` (20) then 4 s banner toward Floor 3.

## Floor 3 — Reliquary Span

**Encounters:** 2 AshCantor + 1 VaultWarden.  
**Teaching job:** Guard windows, delayed hymns, spacing.  
**Space:** 72×72 cross of bridges over a dark shaft. Shaft is visual depth. Invisible walls. No pits. Empty stone biers. No loot chests in Milestone 1.

**Entry banner:** `Reliquary Span` (14)  
**Mood fragment:** `The biers keep nothing.` (23)

**Environmental cues:**

- Empty niches: climbers were laid here; the vault did not keep them.
- Thin gold bridge rails: gold line on stone means read the Warden's tell, not Sanctuary safety.
- Warden silhouette is the largest mass. Rim light on shield and maul.

**Clear beat:** `The span is still.` (18) then 4 s banner toward Floor 4.

## Floor 4 — Hollow Choir

**Encounters:** 2 HollowStalker + 2 AshCantor + 1 VaultWarden.  
**Teaching job:** mixed pressure, target priority.  
**Space:** circular well about 84 studs across, sunken center, two raised galleries, ramps, no pits.

**Entry banner:** `Hollow Choir` (12)  
**Mood fragment:** `Every gallery is listening.` (27)

**Acoustic / environmental tension** (presentation only):

- Darkest regular floor. Purple in the well, charcoal on the galleries.
- Choir-rails mark Cantor perches. Stalker hunt-glow moves in the well. Warden holds the center.
- Optional audio bed: layered dull tones, never a fake tell onset. Mute-safe: galleries, silhouettes, and floor shapes still teach target priority.
- Low gallery rails; drop-downs have no fall damage.

**Clear beat:** `The choir breaks.` (17) then 4 s banner toward Floor 5.

## Floor 5 — Sentinel Well

**Encounters:** `HollowSentinel` temporary development encounter.
**Teaching job:** phase reads, no checkpoint.  
**Space:** 90×90, four pillars, south entry after the Floor 4 banner. No adds. No merchant. No checkpoint shrine.

**Canon status (approved):** `HollowSentinel` is a **temporary development encounter until the full Floor 1–5 storyline is developed**. Source: [Issue #7 comment 8133739039](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8133739039). It is not the permanent Floor 5 story boss. It is not Cinderlock. Cinderlock waits at Floor 25 and does not appear here. Victory sets `Conquest` and returns to Sanctuary. Defeat returns to Sanctuary. Next `StartRun` begins at Floor 1. Do not write copy that says the well is permanently claimed. Do not imply a Floor 5 checkpoint.

**Entry banner:** `Sentinel Well` (13)  
**Intro:** skippable, ≤ 3 s. See [BOSS_INTRO_SCRIPTS.md](BOSS_INTRO_SCRIPTS.md).

**Conquest beat:** `The well goes still.` (20)  
Then the existing Conquest return. No checkpoint fanfare.

## 4-second inter-floor banner lines (Milestone 1)

One line. Readable in 4 seconds. Then the next arena. Slice 0 Floor 1 clear does **not** use these; it uses the 5-second Sanctuary return.

| After clear of | Banner line | Chars |
|---|---|---|
| Floor 1 | `The nave is waiting.` | 20 |
| Floor 2 | `The span opens below.` | 21 |
| Floor 3 | `The choir well listens.` | 23 |
| Floor 4 | `The Sentinel Well is still.` | 27 |

Optional subtitle under the banner, still inside 4 s: the next floor name only.

These banners may set mood. They must not reveal the false summit.

## Power flavor (optional presentation)

**Approved canon:** Flame / Lightning / Frost lore framing. Card flavor below is optional presentation copy and remains **Proposal**. Existing UI may keep shorter mechanical lines (`Area damage. Sweep and burn.`).

| Power | Card flavor (proposal) | Chars | Lore (approved canon) |
|---|---|---|---|
| Flame | `Hearth-spark. Sweep and burn.` | 29 | Slice 0 starter. Heat the Stalkers hunt. |
| Lightning | `Hit. Leave. Strike again.` | 25 | Milestone 1 mobility. |
| Frost | `Slow the tell. Then punish.` | 27 | Milestone 1 control. Bosses never freeze. |

Skill-name whispers (optional Keeper, Milestone 1 only): Cinder Sweep, Hearthstep, Pyre Ring, Ashen Verdict; Volt Dash, Static Needle, Chain Flash, Stormstride; Frost Bolt, Rime Field, Iceguard, Stillheart. Do not add new skill names.

## Slice 0 shop flavor (read-only catalog)

Status: **Proposal**. Milestone 1 has **no shop**. Slice 0 shop UI is a mock catalog in `src/client/UI/Slice0Shop.luau`. Offers stay fixed, priced in earned Gold, nothing random. Flavor below is proposal copy for a later Sanctuary shop. It does not open purchases.

| Offer id | Name | Flavor proposal | Chars |
|---|---|---|---|
| `cinder-cache` | Cinder Cache | `Fixed goods for the next landing.` | 33 |
| `keeper-reliquary` | Keeper Reliquary | `Choose one gift. Both stay visible.` | 35 |
| `depths-strongbox` | Depths Strongbox | `Rations and wrap. Contents stay listed.` | 39 |
| `obsidian-cloak` | Obsidian Cloak | `Sanctuary wear. No combat change.` | 33 |
| `brushed-gold-trim` | Brushed Gold Trim | `Gold trim for the quiet room.` | 29 |
| `hollow-ember-aura` | Hollow Ember Aura | `Cosmetic ember. No damage, no ward.` | 35 |

Buy Coins stays a concept mockup: coin packs are not for sale. Shop does not open in combat. No defeat shop prompt.

## Copy that this arc will not use

- Treating `HollowSentinel` as the permanent Floor 5 story boss.
- "Checkpoint reached" on Floor 5.
- "You lost your climb" on defeat.
- Explicit false-summit spoilers on Floors 1–5 banners, including any line that the visible summit is false or that 50 floors appear after conquest.
