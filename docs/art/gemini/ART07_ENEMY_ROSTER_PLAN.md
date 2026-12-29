# ART-07 — Scalable Enemy Variety Roster Plan (Floors 6–100)

- **Owner:** ASCEND Gemini (Art / VFX & Animation Reference Poses)
- **Branch:** `feature/gemini-art07-roster-and-handoff` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Status:** **PROPOSAL — DOCS ONLY.** Zero combat mechanics, hitboxes, cooldowns, balance values, shared contracts, or production wiring changed. All proposed enemy archetypes, abilities, and encounter pairings require review by Joshua, STORY-01, Game Design, Claude (G01), ART-02, and Animator before implementation.
- **Canon & Safety Boundaries:**
  - Major canon bosses remain strictly locked: **Cinderlock** (F25, Forgotten Depths), **Glasscrown** (F50, Crimson Abyss), **Riftmason** (F75, Shattered Realm), **The Uncrowned** (F100, Fallen Kingdom).
  - **False-summit spoiler lock:** Zero player-facing mentions of the false summit or `+50` post-conquest floors anywhere before Floor 100.
  - **Non-graphic defeat rule:** All defeated Hollows fade to ash, soot, or cooling shards. No blood, dismemberment, or corpse spectacle.
  - **Per-enemy signature tell rule (updated overnight per Joshua `#8168883284`):** **No yellow/gold enemy warnings.** Every hostile attack uses pose + solid/dashed geometric floor shape + that archetype's own distinct hue with a bright core & dark contrast rim (matching `#132`: `Stalker` red `#E21E34`, `Cantor` violet `#9822FF`, `Warden` teal `#18D6B0`, `Sentinel` pale blue `#78A0FF`). Resting emissive distance checks against deprecated `#F5C542` are retained below as historical color-separation references.
  - **Zero mere recolors:** Every archetype carries a distinct silhouette profile (height, width, posture, weapon/prop outline, gait) rather than tint-swapping `HollowStalker`, `AshCantor`, or `VaultWarden`.

---

## 1. Ownership & Review Gates

| Discipline | Owner | Responsibility |
|---|---|---|
| Visual design, silhouettes, Blender generators, VFX & animation reference poses | **ASCEND Gemini** (`ART-07`) | Distinct rigs, budgets, manifests, pose guides |
| Animation implementation (`Motor6D` / `Weld` / keyframes) | **ASCEND Animator** | Playable idle, locomotion, attack, stagger & defeat clips |
| Combat mechanics, AI, powers, hitboxes, timings | **Claude** (`G01`) | Authoritative server encounters & tell windows |
| Lore continuity & naming review | **STORY-01** | Canon alignment, optional fragments, boss boundaries |
| Arena budgets & sightlines | **ART-02** | Room props, lighting caps, floor traversal clearance |
| Final approval (roster, powers, uploads, merges) | **Joshua Stokes** | Owner sign-off before any Creator Hub upload or wiring |

---

## 2. Encounter Cadence Alignment (Proposed)

Per owner direction (`#8164204195`):
- **Regular floors:** Mix 2–3 complementary archetypes (e.g., frontline + skirmisher or caster + support) rather than stacking identical `HollowStalker` packs.
- **Every 5 floors (F10, F15, F20):** Elite / miniboss encounter (F5 remains temporary `HollowSentinel` during Milestone 1).
- **Every 10 floors (F10, F20):** Special encounter modifier or landmark room paired with an elite.
- **Every 25 floors (F25, F50, F75, F100):** Major canon boss (takes precedence over elite/special cadence).

---

## 3. Forgotten Depths Roster — Floors 6–25 (14 Distinct Archetypes)

Region motif: deep ironwork, ash-stained cathedral slate, kiln grates, rusted chains, muted violet/ember-iron accents — building toward **Cinderlock (F25)** without naming or spoiling him early.

**Shared Budgets:** Regular `<= 3,500` tris / `<= 4` packed PBR maps (`256×256`–`512×512`). Elite `<= 4,500` tris / `<= 4` packed PBR maps. Untextured `Chest` + tell glow MeshParts stay pure white/resting hue for clean Roblox runtime recoloring.

### Batch 1 Priority (`feature/gemini-art07-batch1-enemies`)
Three sharply contrasting silhouettes prioritized first for owner review: **`CinderHound`** (mobile quadruped skirmisher), **`BrazierAcolyte`** (yoked twin-brazier support), and **`IroncladFlayer`** (chained twin-flail Floor 10 elite).

| # | Archetype | Category | Floors | Size (H × W / L) | Tri Cap | Resting Emissive (RGB dist from `#F5C542`) | Status |
|---:|---|---|---|---|---:|---|---|
| 1 | `SootCleaver` | Melee pursuer | 6–14 | `6.4 × 3.2` | 3,200 | `#B8491C` (`143.3`) | Concept |
| 2 | `KilnReaver` | Melee bruiser | 11–24 | `7.1 × 3.9` | 3,400 | `#B8491C` (`143.3`) | Concept |
| 3 | `AshBellCantor` | Ranged caster | 7–18 | `6.8 × 3.1` | 3,300 | `#8F62C8` (`195.3`) | Concept |
| 4 | `CinderScribe` | Ranged caster | 12–24 | `6.5 × 2.8` | 3,200 | `#4B7AA8` (`212.0`) | Concept |
| 5 | **`CinderHound`** | **Mobile skirmisher** | 6–12 | **`3.4 × 5.4 L`** | **3,100** | **`#B8491C` (`143.3`)** | **Batch 1 script** |
| 6 | `MothVesper` | Mobile skirmisher | 13–23 | `5.2 × 4.8 wing` | 3,300 | `#8F62C8` (`195.3`) | Concept |
| 7 | `GrateBulwark` | Shield guardian | 8–17 | `7.4 × 5.0` | 3,400 | `#4B7AA8` (`212.0`) | Concept |
| 8 | `RelicPhalanx` | Shield guardian | 14–24 | `7.6 × 5.2` | 3,450 | `#8F62C8` (`195.3`) | Concept |
| 9 | **`BrazierAcolyte`** | **Support** | 8–16 | **`6.8 × 4.6 yoke`** | **3,300** | **`#8F62C8` (`195.3`)** | **Batch 1 script** |
| 10 | `ChoirMender` | Support | 13–24 | `6.3 × 3.0` | 3,200 | `#4B7AA8` (`212.0`) | Concept |
| 11 | `SlagSower` | Area-control | 9–19 | `6.2 × 3.6` | 3,350 | `#B8491C` (`143.3`) | Concept |
| 12 | `CenserWarden` | Area-control | 14–24 | `7.3 × 4.2` | 3,450 | `#B8491C` (`143.3`) | Concept |
| 13 | **`IroncladFlayer`** | **Elite / Miniboss** | **10 (and 18)** | **`8.2 × 5.2`** | **4,500** | **`#B8491C` (`143.3`)** | **Batch 1 script** |
| 14 | `FurnacePrecentor` | Elite / Miniboss | **15 / 20** | `8.8 × 5.0` | 4,500 | `#8F62C8` (`195.3`) | Concept |

*(Resting `#A7B4C2` cold steel-slit option used on `VaultWarden`/`HollowSentinel` also stays well clear of `#F5C542` at RGB distance `150.9`.)*

---

### Detailed Archetype Sheets (Proposals Pending Review)

#### 1. `SootCleaver` — Melee Pursuer (F6–F14)
- **Silhouette & Materials:** Hunched foundry laborer with an oversized square soot-black butcher iron cleaver slung low on the right side, crooked iron neck collar, charred leather apron over matte slate ribs. Reuses modular riveted iron straps from `ART-06`.
- **Personality / Lore Tie:** Climber who scavenged ironwork from the lower kilns before hollowing; swings wide and heavy rather than darting.
- **Proposed Abilities *(unapproved)*:** *Cleaver Chop* (slow overhead line), *Backhand Drag* (wide short arc that kicks ash).
- **Readable Tells:** Blade drags flat sparking soot on ground, rises above right shoulder with `WeaponGlow` ember-red rim before chopping down.
- **Movement & Animation Reference Poses:**
  - *Idle:* Slouched forward 12°, right arm hanging past knee holding cleaver.
  - *Move:* Limping heavy stride, cleaver tip hovering 0.2 studs off floor.
  - *Attack:* Two-step twist wind-up → vertical/diagonal snap → heavy overshoot.
  - *Recovery:* Blade planted momentarily in stone; shoulder opens wide for punish.
  - *Stagger:* Rebounds backward off heel, cleaver drops to left.
  - *Defeat:* Kneels, iron cleaver dissolves into soot motes first, body follows.

#### 2. `KilnReaver` — Melee Bruiser (F11–F24)
- **Silhouette & Materials:** Broad V-shaped iron torso with twin shoulder chimney vents, heavy spiked iron gauntlets (no handheld blade), thick slag-encrusted boots.
- **Personality / Lore Tie:** Furnace tenders hardened by repeated ember burns into relentless close-range brawlers.
- **Proposed Abilities *(unapproved)*:** *Twin Furnace Slam* (short circular shockwave), *Shoulder Check* (telegraphed bull rush).
- **Readable Tells:** Chimney vents puff vertical dark soot before rush; gauntlets lock overhead inside a crisp dark-outlined circle before slam.
- **Movement & Animation Reference Poses:**
  - *Idle:* Prizefighter stance, elbows out, slow rhythmic steam puffs.
  - *Move:* Grounded stomping shuffle, minimal bobbing.
  - *Attack:* Hunch elbows wide → double-fist drive forward/down.
  - *Recovery:* Arms shake out low, vents exhale quiet ember wisps.
  - *Stagger:* Crossed arms knocked wide, chest grate exposed.
  - *Defeat:* Tips forward slightly, vents extinguish, collapses into cooling cinder.

#### 3. `AshBellCantor` — Ranged Caster (F7–F18)
- **Silhouette & Materials:** Distinct from `AshCantor` via an asymmetrical crooked **belfry iron stave** topped with a cracked hanging brass-iron bell (`1.5×` head height) and pleated ash-slate skirt.
- **Personality / Lore Tie:** Tower bell-ringers whose chime still pulses through the lower halls.
- **Proposed Abilities *(unapproved)*:** *Toll Pulse* (slow expanding ground ring with clear inner safe zone), *Chime Bolt* (single slow harmonic orb).
- **Readable Tells:** Lifts stave overhead and draws the striker back; bell clapper glows vivid violet before ringing out.
- **Movement & Animation Reference Poses:**
  - *Idle:* Upright, stave planted vertically, subtle sway of hanging bell.
  - *Move:* Measured gliding walk with stave angled diagonally behind.
  - *Attack:* Raise stave high, pause with tilted head → sharp downward strike.
  - *Recovery:* Bell swings free on chain, caster stabilizes grip with both hands.
  - *Stagger:* Drops bell against hip, muted recoil.
  - *Defeat:* Last quiet chime pose, stave tips over and dissolves to grey ash.

#### 4. `CinderScribe` — Ranged Caster (F12–F24)
- **Silhouette & Materials:** Thin vertical silhouette carrying a tall iron **caged tablet/ledger** across the back and floating stylus-dagger beside the right palm; pale parchment-stone mask with cold blue `#4B7AA8` runes.
- **Personality / Lore Tie:** Former tally-keepers recording every climber's ascent until the ink burned dry.
- **Proposed Abilities *(unapproved)*:** *Etched Sigil* (delayed rectangular ground rune), *Line Volley* (3 sequential thin bolts).
- **Readable Tells:** Stylus traces a visible frost-blue line in the air matching the floor sigil orientation before activating.
- **Movement & Animation Reference Poses:**
  - *Idle:* Erect posture, tablet tilted slightly open, hovering right hand.
  - *Move:* Smooth hovering drift just above floor (`0.2` studs visual bob).
  - *Attack:* Rapid horizontal glyph swipe → crisp palm snap toward target.
  - *Recovery:* Lowers hand to chest, tablet settles flush to spine.
  - *Stagger:* Tablet tilts askew, stylus drops momentarily.
  - *Defeat:* Tablet fractures into dust squares, figure fades downward.

#### 5. `CinderHound` — Mobile Skirmisher (F6–F12) — **BATCH 1**
- **Silhouette & Materials:** Low-slung quadruped (`3.4` tall × `5.4` long) built from arched blackened iron ribs, collared cinder-grate jaw, jagged dorsal spine fin, whip-tail spike, and matte charcoal flank plates. Totally non-humanoid read!
- **Personality / Lore Tie:** Pack hunters formed from swift scout remnants that circle behind distracted climbers.
- **Proposed Abilities *(unapproved)*:** *Pounce Snap* (fast lane lunge with lateral dodge window), *Flank Dart* (reposition dash leaving light ash scuffs).
- **Readable Tells:** Haunches compress low to the stone, dorsal fin flattens, `JawGlow` lights ember-crimson along a straight floor lane before pounce.
- **Movement & Animation Reference Poses:**
  - *Idle:* Prowling crouch, head sweeping left-right, slow chest grate pulse.
  - *Move:* Bounding low gallop, tail straight back as counterweight.
  - *Attack:* Coiled spring drop → jaw-first horizontal launch → skid turn.
  - *Recovery:* Front claws braced wide, panting shoulder heave.
  - *Stagger:* Rolls back onto haunches, snapping jaw downward.
  - *Defeat:* Curled tuck, dorsal ember cools to slate, fades to drifting ash.

#### 6. `MothVesper` — Mobile Skirmisher (F13–F23)
- **Silhouette & Materials:** Slender airborne-hovering figure (`~1.5` studs off floor) with wide tattered ash-cloth moth wings framed by thin blackened iron ribs and twin curved antennae.
- **Personality / Lore Tie:** Drawn endlessly to sanctuary hearths and player flame/lightning sparks.
- **Proposed Abilities *(unapproved)*:** *Ash Drift Dash* (diagonal strafe passing overhead), *Soot Dust Fan* (short ground cone dropped directly below).
- **Readable Tells:** Wings flare vertically flat showing violet-rimmed leading edges before diving forward.
- **Movement & Animation Reference Poses:**
  - *Idle:* Slow figure-eight wingbeat, tucked feet.
  - *Move:* Banking glide with angled torso.
  - *Attack:* High vertical flare → sweeping dive → sharp pull-up.
  - *Recovery:* Wingbeats slow, hovers low within melee reach for punish.
  - *Stagger:* Drops briefly to eye height, wings folded awkwardly inward.
  - *Defeat:* Wings curl inward, silent spiral fade into soot flakes.

#### 7. `GrateBulwark` — Shield Guardian (F8–F17)
- **Silhouette & Materials:** Squat wide silhouette (`7.4 × 5.0`) dominated by a curved **furnace-grate tower shield** bolted to the left forearm with vertical glowing iron bars (distinct from `VaultWarden`'s flat rectangular stone slab shield).
- **Personality / Lore Tie:** Gate-keepers of the deeper kiln shafts who brace narrow halls and block frontal rushes.
- **Proposed Abilities *(unapproved)*:** *Grate Brace* (directional front guard), *Vent Bash* (short frontal knockback cone).
- **Readable Tells:** Shield slams vertically into floor locking a solid dark-bordered front arc; horizontal bars flash cold teal prior to bash.
- **Movement & Animation Reference Poses:**
  - *Idle:* Rear foot braced wide, curved grate angled 25° across chest.
  - *Move:* Heavy piston march, shield held steady.
  - *Attack:* Slight step back → explosive straight-ahead shield shove.
  - *Recovery:* Shield drifts wide right exposing flank ribs.
  - *Stagger:* Shield forced outward to side, torso reels backward.
  - *Defeat:* Plants grate upright as final prop silhouette, body dissolves behind it.

#### 8. `RelicPhalanx` — Shield Guardian (F14–F24)
- **Silhouette & Materials:** Tall regal armored sentry bearing **twin interlocking chevron bucklers** and a long notched iron spear thrust over the shoulder; tarnished stone trim and muted violet `#8F62C8` visor slit.
- **Personality / Lore Tie:** Disciplined former honor-guard holding Forgotten Depths chokepoints.
- **Proposed Abilities *(unapproved)*:** *Spear Thrust* (long narrow line piercing through guard stance), *Cross-Guard Pivot* (turns cleanly to face flankers).
- **Readable Tells:** Bucklers snap shut with a metallic silhouette silhouette change while spear draws straight back along a narrow lane line.
- **Movement & Animation Reference Poses:**
  - *Idle:* Formal upright guard, spear diagonal across shoulder.
  - *Move:* Short disciplined heel-toe advance.
  - *Attack:* Bucklers lock → straight lunge thrust → crisp retraction.
  - *Recovery:* Spear tip dipped low left, chest seam exposed.
  - *Stagger:* Twin bucklers fly apart momentarily.
  - *Defeat:* Drops to one knee resting spear vertically, fades away cleanly.

#### 9. `BrazierAcolyte` — Support (F8–F16) — **BATCH 1**
- **Silhouette & Materials:** Tall stooped lantern-keeper silhouette (`6.8 × 4.6` yoke span) supporting an **arched horizontal iron shoulder yoke** with two heavy swinging iron braziers suspended on chains, capped by a barred lantern-cage hood.
- **Personality / Lore Tie:** Attendants who tended the Tower's dark corridors; their twin braziers link nearby Hollows with faint muted embers.
- **Proposed Abilities *(unapproved)*:** *Kindle Link* (tethers 1 nearby ally with a thin visible line granting brief stagger resistance — interruptible by hitting Acolyte), *Drop Ember Ward* (temporary floor hazard ring around feet).
- **Readable Tells:** Yoke tilts symmetrically as twin `BrazierGlow` cores flare vivid violet before tether or ground drop activates; tether line is visually unmistakable so players target the support first.
- **Movement & Animation Reference Poses:**
  - *Idle:* Slightly stooped forward under yoke weight, gentle brazier sway.
  - *Move:* Slow solemn cadence, twin braziers trailing behind shoulder line.
  - *Attack / Channel:* Arms grip yoke chains, kneels slightly, lifts shoulders high to flare braziers.
  - *Recovery:* Arms drop slack, braziers swing freely inward.
  - *Stagger:* Yoke pitches sharply left, interrupting tether immediately.
  - *Defeat:* Braziers touch floor, ember glow snuffs to cold soot, robe fades upward.

#### 10. `ChoirMender` — Support (F13–F24)
- **Silhouette & Materials:** Delicate tall robed figure with a **curved crescent harp/rib-frame** bolted over both shoulders and cold blue-violet `#4B7AA8` humming cords.
- **Personality / Lore Tie:** Last echo of the Choir; hums quiet chords that mend weakened armor seams on nearby enemies.
- **Proposed Abilities *(unapproved)*:** *Quiet Chord* (slow interruptible restoration pulse on 1 damaged ally), *Discordant Note* (weak pushback ring when rushed).
- **Readable Tells:** Raises both hands onto shoulder harp cords; thin cold-blue rimmed floor link connects mender to recipient throughout channel.
- **Movement & Animation Reference Poses:**
  - *Idle:* Upright, fingertips poised near lower harp frame.
  - *Move:* Quiet drifting walk, robe hem trailing smoothly.
  - *Attack / Channel:* Both hands sweep upward across frame, head tilted upward.
  - *Recovery:* Hands lower slowly to waist.
  - *Stagger:* Covers face with forearm, harp cords fall dim.
  - *Defeat:* Final plucked silhouette, cords vanish sequentially.

#### 11. `SlagSower` — Area-Control (F9–F19)
- **Silhouette & Materials:** Wide-hipped hunched bearer carrying an **iron foundry bucket/hopper backpack** dripping cooling slag lines and a short curved iron scoop shovel.
- **Personality / Lore Tie:** Spreads glowing kiln slag to deny safe footing and force players to reposition across arenas.
- **Proposed Abilities *(unapproved)*:** *Slag Arc* (lobs 1–2 slow lobbed slag globs creating short-lived ground hazard discs with crisp dark borders), *Scoop Sweep* (weak self-defense arc).
- **Readable Tells:** Shovel lifts visibly from hopper showing glowing ember-crimson clump; lob arc + landing circle lock clearly well before impact.
- **Movement & Animation Reference Poses:**
  - *Idle:* Balanced wide under heavy backpack load, shovel across waist.
  - *Move:* Swaying waddle compensating for hopper weight.
  - *Attack:* Dip shovel into back hopper → overhead arc fling.
  - *Recovery:* Shovel hangs forward empty, leans forward catching breath.
  - *Stagger:* Hopper tips slightly sideways, loses shovel balance.
  - *Defeat:* Drops forward onto empty shovel, hopper dims to matte iron.

#### 12. `CenserWarden` — Area-Control (F14–F24)
- **Silhouette & Materials:** Towering narrow censer-monk (`7.3 × 4.2`) wielding a massive **two-handed chained pendulum censer** with heavy flared ventilation crown.
- **Personality / Lore Tie:** Controls room tempo by forcing players inside or outside sweeping pendulum lanes.
- **Proposed Abilities *(unapproved)*:** *Pendulum Orbit* (telegraphed mid-range ring leaving inner melee safe pocket), *Floor Smoke Drop* (brief visual haze strictly below knee height — never hides tells!).
- **Readable Tells:** Chain lifts taut overhead displaying clear inner/outer safe gap rings on the floor before swinging out.
- **Movement & Animation Reference Poses:**
  - *Idle:* Two-handed vertical grip on short chain section, head slightly bowed.
  - *Move:* Purposeful slow stalk, heavy censer swaying low beside knees.
  - *Attack:* Overhead coiled spin → horizontal release sweep.
  - *Recovery:* Censer drags wide on slack chain, two-handed pull-back.
  - *Stagger:* Chain wraps torso slightly, staggers backward.
  - *Defeat:* Censer settles heavy onto slate, smoke dies out instantly.

#### 13. `IroncladFlayer` — Elite / Miniboss (F10 Special, F18 Repeat) — **BATCH 1**
- **Silhouette & Materials:** Massive broad executioner (`8.2 × 5.2` shoulder width) sporting **asymmetric split horned iron pauldrons**, a riveted kiln-grate chest cage, heavy plated boots, and **twin chained iron morningstar flails** (`LeftFlail`, `RightFlail`). Immediately dwarfs regular enemies while reading unmistakably different from `VaultWarden` and `HollowSentinel`.
- **Personality / Lore Tie:** Warden-tier brute guarding the deeper tenth-floor kiln vault; punishes passive standing with sweeping dual chains.
- **Proposed Abilities *(unapproved)*:** *Cross Flail Cleave* (wide twin-arc slam), *Chain Whirlwind* (telegraphed 360° mid-ring with brief dizzy recovery window), *Hook Yank* (straight line chain tug toward safe punish offset).
- **Readable Tells:** Both horned shoulders hunch inward as twin `FlailGlow` spiked heads lift clear of the floor and tint ember-crimson; safe gap or ring radius draws cleanly before spin begins.
- **Movement & Animation Reference Poses:**
  - *Idle:* Wide intimidating stance, twin flails hanging taut slightly behind knees.
  - *Move:* Heavy alternating stomp, shoulder horns bobbing slightly.
  - *Attack:* Arms flare T-wide or wind backward → snap cross/spin → heavy slam stop.
  - *Recovery:* Bent slightly forward, flail heads grounded motionless (`punish window`).
  - *Stagger:* Drops onto one wide knee brace, head snaps back.
  - *Defeat:* Flails drop to stone first, grate chest cools sequentially, tall frame fades to embers.

#### 14. `FurnacePrecentor` — Elite / Miniboss (F15 / F20)
- **Silhouette & Materials:** Tall ceremonial pipe-crowned elite (`8.8 × 5.0`) blending **3 curved organ-pipe back fins** with a double-ended iron crozier staff; dark basalt mantle with muted violet `#8F62C8` inner glow slits.
- **Personality / Lore Tie:** Final Forgotten Depths conductor bridging Floor 4 Hollow Choir motifs to the deep kiln approach before Cinderlock.
- **Proposed Abilities *(unapproved)*:** *Pipe Salvo* (3 sequential telegraphed line beams from back fins), *Choir Decree* (slow expanding concentric ring with clear safe gap + summons 2 brief soot motes / non-spawning hazard pulse).
- **Readable Tells:** Back organ pipes flare sequentially left-to-right matching firing order; crozier slams ground before concentric ring launches.
- **Movement & Animation Reference Poses:**
  - *Idle:* Tall rigid stance, crozier vertical beside right shoulder.
  - *Move:* Unhurried gliding procession.
  - *Attack:* Raises crozier high, back fins fan outward slightly → crisp downward beat.
  - *Recovery:* Crozier held low across thighs, pipe fins dim.
  - *Stagger:* Hunches slightly, crozier braces floor.
  - *Defeat:* Pipe vents release final quiet ash plume, tall mantle dissolves vertically.

---

### Suggested Floor 6–25 Encounter Pairings *(Proposal)*

| Floors | Theme / Encounter Mix | Notes |
|---|---|---|
| 6–7 | `SootCleaver` + `CinderHound` (pair) | Teaches mobile flanking vs heavy melee cleave |
| 8–9 | `GrateBulwark` + `AshBellCantor` / `BrazierAcolyte` | Priority target lesson (break tether or flank shield) |
| **10** | **Elite: `IroncladFlayer`** + `2× CinderHound` *(special vault room)* | First post-F5 elite cadence test |
| 11–14 | `KilnReaver` + `SlagSower` + `CinderScribe` | Area denial + bruiser chase |
| **15** | **Elite: `FurnacePrecentor`** + `GrateBulwark` | Telegraphed pipe order + shield positioning |
| 16–19 | `RelicPhalanx` + `MothVesper` + `ChoirMender` | Vertical dash + armor guard + interruptible support |
| **20** | **Elite: `FurnacePrecentor`** (alt arena) + `IroncladFlayer` *(rest room nearby)* | Pre-boss exam before Forgotten Depths finale |
| 21–24 | Mixed veteran squads (`CenserWarden`, `KilnReaver`, `MothVesper`, `CinderScribe`) | High mechanic variety without HP bloat |
| **25** | **Major Canon Boss: Cinderlock** | Permanent checkpoint unlock (no F25 spoilers earlier) |

---

## 4. Scalable Regional Roster Plan — Floors 26–100

Each realm adds **6–8 bespoke silhouettes** reusing only structural tooling (pivots, packed PBR helpers, untextured tell-slot conventions) — never recoloring Forgotten Depths assets.

### Floors 26–50 — Crimson Abyss (`Glasscrown`)
- **Visual Language:** Deep burgundy/plum robes (`#6E3048`), smooth specular lilac mirror facets (`#C9B8D8`), clean tall vertical silhouettes, cool crimson-rose stone.
- **Mechanic Identity:** Reflection, angles, decoy honesty (**true units ALWAYS hold a solid glowing chest prism; temporary shades/echoes show hollow outlines & broken crests**).
- **Planned Archetypes (7):** `MirrorDuelist` (melee decoy feint), `ShardLancer` (line refraction caster), `CrimsonVeil` (mobile blink skirmisher), `PrismAegis` (reflective-angle shielder), `EchoCantor` (support mirror-link), `PaneShatterer` (delayed floor-shard area control), `GlassTribune` (F35/F45 elite).

### Floors 51–75 — Shattered Realm (`Riftmason`)
- **Visual Language:** Floating matte obsidian masonry slabs, geometric stitched violet seams (`#7B5BC4`), angular floating segments with subtle vertical hover, cold pale slate trim.
- **Mechanic Identity:** Spatial framing, telegraphed lane splits, temporary safe-tile puzzles, pull/push displacement (always with clean floor borders).
- **Planned Archetypes (7):** `SeamCutter` (rift-line melee), `PlumblineCaster` (snapped geometric beams), `ShardStrider` (blink-step skirmisher), `KeystoneGuard` (movable pillar shielder), `MortarBinder` (support seam-shield), `RiftTiller` (temporary floor fracture zones), `SurveyorArchon` (F60/F70 elite).

### Floors 76–100 — Fallen Kingdom (`The Uncrowned`)
- **Visual Language:** Tarnished monumental iron/marble, torn royal banners, hollow crowns & broken regalia, dignified upright postures, solemn muted stone & pale cool-steel accents.
- **Mechanic Identity:** Disciplined royal choreography — synchronized multi-beat combos, duel spacing, readable honor-guard stances.
- **Planned Archetypes (7):** `OathbreakerKnight` (melee multi-beat), `DecreeHerald` (ranged banner-sigil caster), `CrownlessScout` (fast twin-dagger skirmisher), `ThroneWarden` (halberd + kite-shield guardian), `BannerSquire` (support cadence aura), `CenserSeneschal` (ceremonial ring control), `RegentHollow` (F85/F95 elite).
- **Strict Spoiler Lock:** Do **not** hint explicitly at the false summit or `+50` post-conquest floors on any archetype sheet, banner, or UI card before Floor 100.

---

## 5. Modular Reuse vs Distinct Silhouette Policy
- **Safe to reuse:** Pure-Python 256×256 procedural texture synthesis helpers, rivet/chain/trim micro-parts, `Chest` Neon slot convention, `_safe_gltf` exporter, AST validator checks, rig pivot math `(X, Z, -Y)`.
- **Never reuse blindly:** Full torso+head+weapon silhouettes across archetypes. Two enemies fighting in the same room must remain distinguishable from silhouette alone (black-on-white outline check at 30-stud camera distance).

---

## 6. Pending Owner Decisions Before Next Batch
1. Approve or trim **Batch 1 (`CinderHound`, `BrazierAcolyte`, `IroncladFlayer`)** for Blender 5.3.1 build check & visual review.
2. Confirm whether Batch 2 should prioritize `SootCleaver` + `AshBellCantor` + `GrateBulwark` + `SlagSower` (completing core F6–F12 mix).
3. Coordinate STORY-01 lore pass on Forgotten Depths names/roles and Claude/Game Design review on proposed abilities.
