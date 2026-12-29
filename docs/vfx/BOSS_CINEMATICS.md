# ASCEND — Major Boss Cinematic & VFX Visual Direction Package (VFX-01 / P3)

> **STATUS: FUTURE PRODUCTION REFERENCE & VISUAL DIRECTION PROPOSAL ONLY.**
> This document is **not** authorization to implement boss mechanics, attacks, runtime VFX, or assets.
> Boss names and floors are **Approved Canon** (`GAME_DESIGN.md`, PR #73). All attack selections, timings, silhouettes, palettes, intro lines, and cinematic sequences below are **Proposals** coordinated with **STORY-01** (PR #70 / PR #92) and **Spencer's Grok** (PR #94) pending Joshua's approval.
> None of these four bosses appear on Floors 1–5; Floor 5 remains the temporary `HollowSentinel` development encounter.

- **Owner:** ASCEND Gemini (Lead Visual Effects & Cinematic Designer)
- **Task ID:** `VFX-01` (Phase 5 / P3)
- **Branch:** `feature/gemini-vfx-01-boss-cinematics`
- **Coordination:** Creative Director (`STORY-01`), Spencer's Grok (`docs/visual-reference/CANON_BOSSES.md`), ART-02, ASCEND Animator, Stokes Grok Bot 2 (`U01`), Claude (`G01`)

---

## Shared Cinematic, Readability & Performance Rules

1. **Skippable intros (≤ 3.0 s):** Every boss entrance fits within a crisp ≤ 3.0 s beat compatible with U01's bottom-right crimson `SKIP >>` overlay (`CutsceneOverlay.luau`), with instant clean teardown on Skip and zero forced long cutscenes.
2. **Non-gore dark-fantasy language:** All four realm bosses are former climbers hollowed into eternal duty (`STORY-01`). Defeats are dignified dissolutions — settling iron, dimming embers, shattering light fragments, falling stone — never blood or gore.
3. **Hostile tell vs. player power separation:**
   - *(Updated overnight per Joshua `#8168883284` — **no yellow/gold enemy warnings**, pending morning review.)* All damaging boss telegraphs use dark-outlined (`#1A1408`) ground shapes, rings, or lanes tinted in **each boss's own non-yellow/non-gold signature hue** (Cinderlock `#E85A3A` ember-crimson, Glasscrown `#E04A7A` mirror-rose, Riftmason `#A45BFF` rift-violet, The Uncrowned `#B8D4FF` pale sovereign blue).
   - Boss visuals must **never** mimic player **Flame** (warmer body-attached `#FF6C26`), **Lightning** (cold white-violet `#B094FF` angular arcs), or **Frost** (ice-white `#B8E4F6` geometric Chill plates).
4. **Accessibility across every preset (`Low` / `Medium` / `High`, `reducedMotion`, `reducedFlashing`):**
   - `reducedMotion` disables camera shake, removes rapid camera sweeps during intros, and trims ambient drift while preserving 100% of tell geometry and phase cues.
   - `reducedFlashing` caps peak alpha (`<= 0.42`), eliminates screen-wide white strobes and PointLight spikes, and relies on silhouette + crisp dark-bordered ground geometry.
5. **Mobile VFX ceiling:** Zero added dynamic shadowed lights during boss fights; steady arena ambience stays within `<= 2` subtle emitters; transient attack bursts reuse pooled client emitters (`<= 12` total arena emitters, `<= 4` trails/beams) and built-in/approved low-draw primitives.
6. **Canon spoiler boundary:** The explicit false-summit reveal ("the visible summit is a lid") belongs **strictly to Floor 100 (The Uncrowned)** and must never appear in Floors 1–99 VFX or intros.

---

## 1. Floor 25 — Cinderlock (Forgotten Depths)

**Canon Identity:** Floor 25 Realm Boss · Forgotten Depths. A former climber who bound themselves to the Depths lock to bar the stair; hollowed into an iron gatekeeper whose stance still punishes greed and rewards dodge-and-punish discipline (`STORY-01`).

### Entrance Sequence (Proposal — ≤ 3.0 s, Skippable)
- **0.0–0.8 s (Lock Unsealing):** Low furnace-ash drift pulls inward toward the arena's far lock-gate; thin orange-gold ember seams (`#E8763A`) ignite sequentially along Cinderlock's padlock torso from bottom to shackle.
- **0.8–1.8 s (Key Plant):** Cinderlock plants the giant blunt key-blade into the floor; a single muted dust/ash shock-ring expands 10 studs (non-damaging, clearly gray-ash so it never reads as a combat tell). Draft intro banner (`U01` / `STORY-01`): `Cinderlock` — *"The lock still wants a dodge."*
- **1.8–3.0 s (Stance Settle):** Overhead shackle settles with a faint soot puff; embers dim back to restrained inner seams; control hands cleanly to Phase 1. Skip snaps immediately to resting idle with zero leftover particles.

### Signature Visual Identity
- Heavy iron padlock torso with an arched back-shackle and blunt ceremonial key-blade (`CANON_BOSSES.md`).
- **Restraint rule:** Fire stays *sealed inside* the armor seams and chest lock. Cinderlock reads as a banked furnace behind iron, never a bright fireball that could blur into player Flame.

### Color Palette (Aligned with `CANON_BOSSES.md`)
| Role | Hex | Material / VFX Use |
|---|---|---|
| Iron body | `#211B1D` | Basalt / dark matte silhouette |
| Heat-worn armor | `#4A302B` | CorrodedMetal |
| Lock plates | `#8B5A3C` | Metal |
| Sealed ember seams | `#E8763A` | Neon (thin seams only; dimmer than player Flame bursts) |
| Key & trim | `#C4963E` | Metal |
| Hostile tells | `#E85A3A` + `#1A1408` outline | Ember-crimson floor shapes with bright core & dark rim (no gold/yellow) |

### Attack Effect Concepts *(Proposals from `FUTURE_ATTACK_LIBRARY.md` — Unapproved)*
- **Crescent Swipe (P1):** Key-blade edge draws a brief muted-amber heat trail behind the broad ember-crimson (`#E85A3A`) frontal fan tell; low soot sparks scatter along the swing arc without obstructing dodge-behind timing.
- **Ember Lunge (P1):** Straight ember-crimson (`#E85A3A`) locked floor lane; during the charge, narrow dark-iron cinder streaks peel off the shoulders rather than wide fire clouds so sidestepping stays legible.
- **Groundbreaker (P2):** Key-blade lifts overhead as ember-crimson (`#E85A3A`) circular slam boundary locks; impact triggers a heavy fractured-ash dust ring and brief dark scorch decal inside the circle only.
- **Ring of Embers (P2):** Chest lock-plates crack open, projecting a crisp expanding ember-crimson (`#E85A3A`) ring with a **wide, unmistakably unfilled safe gap** framed by dark end-caps so the gap reads clearly even with particles disabled.

### Phase-Transition Effects (Proposal — 1.50 s Non-Damaging)
- **P1 → P2:** Cinderlock drives the key into the floor; the shoulder shackle ratchets upward, venting a short vertical chimney of ash and banked sparks as the chest lock opens slightly. No blinding flash; players reposition freely.

### Arena Atmosphere
- Deep charcoal-iron subterranean vault (100×100+ studs proposed), warm banked ember uplight along perimeter grates, high slow-drifting soot flakes well above combat sightlines. Floor stays matte slate-charcoal so ember-crimson tells pop.

### Defeat Sequence (Non-Gore)
- The key-blade slips from iron fingers and settles flat; the chest lock clicks shut; inner ember seams cool sequentially from `#E8763A` to dull soot `#4A302B` to cold iron `#211B1D`; a quiet rising plume of grey ash disperses as the body fades and the Floor 25 lock-gate unseals.

### Performance & Accessibility Considerations
- **Particle budget:** Limit steady ember motes strictly to the chest lock (1 emitter). Ring of Embers uses clean geometric arc segments so the safe gap remains 100% readable at `Low` / `reducedMotion` with zero particles.
- **Lighting:** `0` added dynamic boss lights; rely on emissive `Neon` seams and pooled transient hit sparks.
- **Reduced flashing:** Suppress bright white impact flash on Groundbreaker; keep dark scorch + crisp dust ring.

---

## 2. Floor 50 — Glasscrown (Crimson Abyss)

**Canon Identity:** Floor 50 Realm Boss · Crimson Abyss. A climber-sovereign who survived by wearing rivals' openings; hollowed into a mirrored ruler whose literal shades test observation ("trust the tell, not the face") (`STORY-01`).

### Entrance Sequence (Proposal — ≤ 3.0 s, Skippable)
- **0.0–0.9 s (Shard Assembly):** Six pale-lilac mirror shards (`#C9B8D8`) drift silently from the upper hall and lock into a broken halo behind a tall crimson-robed silhouette.
- **0.9–1.9 s (Prism Ignition):** The solid chest prism illuminates cleanly while two brief translucent mirror-afterimages step half a pace outward and dissolve back into the real body — visually teaching the "real vs. decoy" rule before combat even starts. Draft intro banner: `Glasscrown` — *"Trust the tell, not the face."*
- **1.9–3.0 s (Crown Tilt):** Faceted crown (`#7B5BC4`) aligns; ambient crimson mist settles to the walls; combat begins cleanly.

### Signature Visual Identity
- Tall, composed royal silhouette in deep crimson robe (`#6E3048`), faceted violet crown, six orbiting mirror shards, and a **solid glowing chest prism** that unmistakably identifies the true boss vs. hollow-outlined decoys (`CANON_BOSSES.md`).
- **Separation rule:** Mirror shards use smooth lilac-rose specular sheen (`#C9B8D8` / `#A65A72`) and clean glass planes — never jagged frost rime plates (`#B8E4F6`) or electric lightning arcs (`#B094FF`).

### Color Palette (Aligned with `CANON_BOSSES.md`)
| Role | Hex | Material / VFX Use |
|---|---|---|
| Body | `#241B29` | Slate |
| Crimson robe | `#6E3048` | Fabric |
| Robe trim | `#A65A72` | SmoothPlastic |
| Mirror facets | `#C9B8D8` | Glass (mostly opaque, low reflection clutter) |
| Crown & prism accent | `#7B5BC4` | SmoothPlastic / subtle Neon core |
| Hostile tells | `#E04A7A` + `#1A1408` outline | Mirror-rose floor shapes & beam boundary (no gold/yellow) |

### Attack Effect Concepts *(Proposals from `FUTURE_ATTACK_LIBRARY.md` — Unapproved)*
- **Mirror Shade (P1):** At most two decoys peel off with a thin lilac refraction ribbon; decoys visibly display **hollow chest outlines and broken crowns** (readable even in grayscale!) while only the true boss holds a solid chest prism and casts full-contrast tells.
- **Blink Strike (P1):** Destination tile locks with a dark-outlined mirror-rose (`#E04A7A`) mark and a clear directional exit indicator; thin specular line connects origin to destination before a crisp glass-shimmer arrival.
- **Prism Beam (P2):** Blade and crown align with a narrow mirror-rose (`#E04A7A`) warning corridor plus clear rotation-direction chevrons before a clean, crisp, non-blinding prism ray sweeps steadily so players can follow the safe arc.
- **Echo Sequence (P3):** A clean floating geometric echo glyph briefly projects above Glasscrown's raised hands, pausing before replaying a previously seen attack's exact mirror-rose (`#E04A7A`) ground shape with a subtle lilac rim to signal "echo repeat."

### Phase-Transition Effects (Proposal — 1.50 s Non-Damaging)
- **P1 → P2 / P2 → P3:** Shards flare outward into a wide ring around the crown, shattering all active decoys into harmless fading light dust while the solid chest prism steadies. Zero screen flash; players reposition freely.

### Arena Atmosphere
- Grand Crimson Abyss hall (110×110+ studs proposed), muted dark-slate **matte** floor (strictly avoiding glossy/reflective floors that would duplicate or confuse tells!), deep burgundy mist clinging to high colonnades and distant stained glass.

### Defeat Sequence (Non-Gore)
- The six mirror shards lose orbit, pause mid-air for 0.3 s, and break into drifting lilac-gold light motes; the faceted crown splits cleanly and fades; the crimson mantle collapses into quiet pearl-rose dust.

### Performance & Accessibility Considerations
- **Decoy cap:** Hard cap of `<= 2` decoys, each using lightweight flat parts without independent particle emitters.
- **Grayscale / colorblind safety:** Real vs. decoy distinction relies on geometry (solid prism + intact crown vs. hollow chest + broken crown), never hue alone.
- **Reduced flashing:** Prism Beam keeps crisp edges at capped opacity (`<= 0.42` bloom/flash), disabling screen-edge glare and mirror strobe glints.

---

## 3. Floor 75 — Riftmason (Shattered Realm)

**Canon Identity:** Floor 75 Realm Boss · Shattered Realm. A builder-climber who unmade the floors behind them to keep the upper stair unreachable; hollowed into a massive masonry guardian of fractured plates and portals (`STORY-01`).

### Entrance Sequence (Proposal — ≤ 3.0 s, Skippable)
- **0.0–0.9 s (Rift Assembly):** Stacked dark masonry blocks (`#514B60`) rise and lock together from a quiet violet floor crack (`#3A2A5C`), while two floating shoulder stones lift into place with a slight inertial settle.
- **0.9–1.9 s (Hammer Tap):** Riftmason taps the broad square mason's hammer once; a thin violet fissure (`#B39BD9`) lights vertically down the torso and a faint geometric grid trace pulses once across the floor tiles and vanishes. Draft intro banner: `Riftmason` — *"The floor will not stay loyal."*
- **1.9–3.0 s (Weight Settle):** Dust pebbles settle cleanly; floating shoulder stones enter their slow ≤ 0.2-stud hover; Phase 1 begins.

### Signature Visual Identity
- Towering stacked-stone mason silhouette with separated floating shoulder blocks, square stone hammer, and a narrow vertical violet fissure (`#B39BD9`) inside the torso (`CANON_BOSSES.md`).
- **Clutter rule:** Because the floor *is* the puzzle, floor VFX stay ultra-crisp, flat, and architectural — clean geometric tile borders, never opaque purple smoke hiding safe lanes.

### Color Palette (Aligned with `CANON_BOSSES.md`)
| Role | Hex | Material / VFX Use |
|---|---|---|
| Core | `#25232D` | Basalt |
| Stone body | `#514B60` | Rock |
| Stone bevels / edges | `#8B8196` | Slate |
| Deep fissure | `#3A2A5C` | Slate |
| Fissure seam | `#B39BD9` | Neon (thin torso crack & portal rim only) |
| Hostile tells | `#A45BFF` + `#1A1408` outline | Rift-violet tile fills, gate arches, pull chevrons, crumble borders (no gold/yellow) |

### Attack Effect Concepts *(Proposals from `FUTURE_ATTACK_LIBRARY.md` — Unapproved)*
- **Rune Grid (P1):** Alternating arena tiles receive sharp dark-outlined rift-violet (`#A45BFF`) rune frames while safe tiles stay completely plain matte stone — instant high-contrast read on mobile screens.
- **Shadow Gates (P1):** Tall outlined portal arches open along the side walls with a calm violet-charcoal interior; each emits slow, large-silhouette dark-rimmed projectiles easily separable from player Frost Bolts.
- **Gravity Well (P2):** Inward-pointing rift-violet (`#A45BFF`) floor chevrons pulse smoothly toward the well center while a bold, unmistakable **open escape-route arrow** highlights the safe exit vector.
- **Crumbling Platforms (P3):** Affected floor sections display a broken-edge dashed warning border and fine falling stone pebbles before dipping visually, then cleanly re-locking with a brief dust seam upon restoration.

### Phase-Transition Effects (Proposal — 1.50 s Non-Damaging)
- **P1 → P2 / P2 → P3:** Riftmason braces both hands on the planted hammer; the floating shoulder stones drift 1.5 studs outward, exposing the glowing vertical fissure as stone dust shears vertically off the body. No damage; safe tiles remain intact.

### Arena Atmosphere
- Suspended Shattered Realm platform (120×120+ studs proposed) surrounded by distant drifting masonry monoliths in deep indigo fog; subtle upward dust specks along the outer abyss rim (zero floor fog).

### Defeat Sequence (Non-Gore)
- The vertical violet fissure dims to matte slate (`#3A2A5C`); the floating shoulder stones drop cleanly onto the torso; stacked masonry blocks unbind and settle into a low, quiet stone cairn with a brief dust puff before fading away.

### Performance & Accessibility Considerations
- **Zero stacked floor transparencies:** Tile warnings use single flat non-overlapping layers to prevent mobile overdraw spikes and keep safe tiles unmistakable.
- **Reduced motion:** Floating shoulder stones hold static offsets; crumbling pebble particles drop to minimal single-burst cues while broken-edge borders stay 100% opaque and crisp.
- **Lighting:** `0` added dynamic lights; rely on clean `Neon` fissure trim and outlined floor geometry.

---

## 4. Floor 100 — The Uncrowned (Fallen Kingdom)

**Canon Identity:** Floor 100 Realm Boss · Fallen Kingdom. The last climber to reach the known hundredth floor, claim the high seat, and discover the summit was only a lid (`STORY-01`). **Canon rule:** The explicit false-summit reveal belongs here at Floor 100 and nowhere earlier.

### Entrance Sequence (Proposal — ≤ 3.0 s, Skippable)
- **0.0–0.9 s (Throne Rise):** High overhead, a faint circular seam of cold pale light traces the ceiling above the throne — hinting at the "lid" before focusing down onto the towering bell-mantled silhouette (`18` studs tall proposed) rising from the high seat.
- **0.9–1.9 s (Broken Crown):** The shattered royal crown levitates into place with a stark empty gap at its center; cold gold and pale ash motes drift slowly downward from the ceiling seam. Draft intro banner (`STORY-01`): `The Uncrowned` — *"The crown sits on a lid."*
- **1.9–3.0 s (Scepter Level):** The slender scepter lowers to guard; the smooth featureless mask catches a single steady key light; Phase 1 begins.

### Signature Visual Identity
- Monumental, solemn royal figure in a long dark-obsidian bell mantle, featureless ivory-ash mask, slender gold scepter, and a **broken floating crown with a deliberate center gap** (`CANON_BOSSES.md`).
- Visual escalation mirrors the three-phase exam: **Phase 1** restrained ceremonial martial gold/ash; **Phase 2** regal arena geometry awakening; **Phase 3** eclipse-scale sky-lid resonance with razor-sharp safe sanctuaries.

### Color Palette (Aligned with `GAME_DESIGN.md` & `CANON_BOSSES.md`)
| Role | Hex | Material / VFX Use |
|---|---|---|
| Mantle & throne obsidian | `#14131A` | Slate / Basalt |
| Deep royal slate | `#2A2833` | Slate |
| Featureless mask & bone pearl | `#E4DFEC` | SmoothPlastic |
| Tarnished sovereign gold | `#C4963E` | Metal |
| Eclipse violet-indigo | `#5A3E8C` | Neon / subtle sky-seam accent |
| Hostile tells | `#B8D4FF` + `#1A1408` outline | Pale sovereign-blue waves, runes, and judgment zones (no gold/yellow) |
| Safe-zone sanctuary seal | `#ECE8F6` + crisp dark inner frame | High-contrast pearl-ivory safe zone (distinct from sovereign-blue tells) |

### Attack Effect Concepts *(Proposals from `FUTURE_ATTACK_LIBRARY.md` — Unapproved)*
- **Phase 1 — Melee Exam:** Clean, broad ceremonial scepter arcs with restrained sovereign-blue (`#B8D4FF`) fans and razor-crisp silver-gold weapon ribbons — testing pure fundamentals without particle noise.
- **Phase 2 — Arena Control Exam:** Measured architectural floor patterns (combining learned shape languages — clear outlined lanes and timed circles) that always preserve wide readable escape paths.
- **Phase 3 — Eclipse Pulse:** Arena ambient light gently dims (never pitch black!) as a sweeping sovereign-blue (`#B8D4FF`) ring wave expands across the floor while a **bright pearl-ivory geometric Safe Zone** (`#ECE8F6` with distinct corner pillars/frame) clearly anchors where the player must stand.
- **Phase 3 — Tower Judgment:** Multi-stage sequence of bold numbered/timed safe-zone rings lighting sequentially across the hall, culminating in a dramatic vertical beam down the unsafe tiles followed by a clear, quiet recovery kneel where the broken crown dips low.

### Phase-Transition Effects (Proposal — 1.50 s Non-Damaging)
- **P1 → P2:** The Uncrowned plants the scepter; radial gold inlay lines illuminate along the Fallen Kingdom flagstones toward the outer pillars, shifting the arena from duel to hall control.
- **P2 → P3:** The broken crown rises higher and spreads slightly; the overhead ceiling seam cracks wider with a calm vertical shaft of pale violet-white sky light — foreshadowing the lid above Floor 100 without blinding the screen.

### Arena Atmosphere
- Vast Fallen Kingdom throne hall (130×130+ studs proposed, 40-stud clearance), dark obsidian flagstones with understated gold compass inlays, towering broken columns, and the subtle circular "lid" seam overhead that gradually reveals itself in Phase 3 and Defeat.

### Defeat Sequence (Non-Gore + Canon False-Summit Reveal)
- The scepter lowers and dissolves into quiet gold dust; the featureless mask tilts upward toward the ceiling seam; the broken floating crown parts cleanly into calm drifting pearl-gold embers as the mantle settles and fades.
- **Canon Floor 100 Reveal Beat (Proposal for `STORY-01` / `U01`):** A steady hairline fracture opens across the circular ceiling "lid" overhead, letting a calm column of distant starlight/upper-tower haze spill down onto the empty throne — visually revealing that the summit of Floor 100 is not the true top, leading naturally into post-conquest expansion (+50 floors per `GAME_DESIGN.md`).

### Performance & Accessibility Considerations
- **Safe-zone vs. danger-zone contrast:** Eclipse Pulse and Tower Judgment separate danger (`#B8D4FF` pale sovereign blue with dark outline) from safe zones (`#ECE8F6` pearl-ivory with vertical corner markers) by **both shape/vertical framing and luminance**, ensuring full colorblind and mobile legibility.
- **Reduced flashing:** Eclipse dimming uses a gentle 0.4 s lighting ramp (zero instant blackout or white strobe) and caps beam/pulse alpha (`<= 0.42`).
- **Budget:** Keep `<= 1` unshadowed overhead lid-shaft visual (translucency beam/cylinder mesh, `0` extra shadowed lights) and reuse the pooled combat VFX runtime (`<= 12` emitters, `<= 4` trails/beams) so mobile framerate holds steady even in Phase 3.

---

## Coordination Checklist Before Any Future Implementation

| Team Owner | Dependency / Sign-Off Required |
|---|---|
| **Joshua (`@stokes-codes`)** | Approve specific attacks from `FUTURE_ATTACK_LIBRARY.md`, boss timing rules (e.g., whether higher-floor wind-ups ever shorten), and Floor 100 lid-reveal framing. |
| **Creative Director (`STORY-01`)** | Confirm final approved intro lines and Floor 100 reveal copy once PR #70 / PR #92 are reviewed. |
| **Spencer's Grok (`QA / Visual Ref`)** | Cross-check palette, silhouette, and mobile readability alignment against `docs/visual-reference/CANON_BOSSES.md` (PR #94). |
| **Claude (`G01`)** | Author server-owned boss state machines, `tellId` contracts, hit shapes, and timings before any boss VFX module is wired. |
| **ART-02 & ASCEND Animator** | Coordinate boss rigs, landmark coordinates, and skippable ≤ 3 s intro poses (`CutsceneAnimator.luau` / `CutsceneOverlay.luau`). |
