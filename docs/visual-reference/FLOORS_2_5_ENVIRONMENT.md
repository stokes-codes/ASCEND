# Floors 2–5 environment composition

> **CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET.** All specifications below are design proposals for independent review. Nothing in this pack is loaded by the game.

![Floors 2–5 environments — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/floors-2-5.png)

This composition follows [Milestone 1 floor variations](../MILESTONE_1_FLOOR_VARIATIONS.md). Room names, dimensions, and encounter counts come from that proposal. Additional dressing, lighting values, and camera clearances below are new proposals. The diagram is schematic and does not define construction coordinates.

## Visual progression

Start in the warm, sheltered **Sanctuary** (about 40×40 studs), where the hooded Keeper holds a dim lantern beside the tower gate. **Floor 1, Cinder Landing**, is an 80×60-stud rectangular arena with a south entrance, two low pillars, charcoal stone, and scattered warm embers.

Floors 2–5 remain in the **Forgotten Depths**. Carry forward the same pointed gothic arches, charcoal `Slate` floors, `Basalt` walls, and thin muted-gold trim. Each floor becomes quieter and more vertical: a long nave, a cross-shaped span, a circular choir, and finally a spare square well. Reduce warm braziers as the player climbs. All four rooms retain a clearly framed south entrance and an open combat floor.

## Shared camera and mobile rules

- Proposed clear height: at least **24 studs** above the highest walkable surface. Fade or hide roof sections locally when the camera moves behind them. Coordinate this with the separate gothic roof work in PR #85.
- Proposed gate clearance: at least **10 studs wide and 12 studs high** for new decorative openings, without changing existing gameplay boundaries.
- Keep a camera corridor around the player. Decorative pieces between camera and player should fade locally; never let them hide an active tell.
- Low cover: proposed maximum height **2.5 studs**, except where existing cover is specified. Keep enemy heads, hands, and weapons visible.
- Use the existing arena floor color `#48454C` for combat surfaces. Decorative cracks and inlays stay low contrast and must not resemble hostile pale-gold tells.
- Fog affects distant walls only. Keep enemies and projectiles readable at **40 studs**. No strobing or full-screen effects.
- Pits, shafts, and cracked floors are visual framing only. Add no fall damage or new hazards.
- Load only the active room. Reuse the gothic kit and one shared environment atlas.

## Floor 2 — Muted Nave

**Composition.** A long **96×52-stud** nave, south entry to northern dais. Two rows of broken stone pews flank an open central aisle. A collapsed column lies on the east aisle. The northern dais rises 2 studs by a broad ramp and frames the AshCantor. Encounter: 3 HollowStalker + 1 AshCantor.

**Architecture.** Repeat tall, narrow pointed arches along the long walls. Some arches are filled with cracked stone panels, suggesting a silenced chapel. Keep the central aisle at least 16 studs wide (proposal), preserving a clear approach to the caster.

| Element | Palette and Roblox material |
|---|---|
| Floor | `#48454C` `Slate`; low-contrast cracks |
| Walls and arches | `#2A2833` `Basalt`; arch edges `#777080` `Rock` |
| Pews and collapsed column | `#3A2A5C` and `#777080` `Slate` |
| Thin aisle inlay | `#C4963E` `Metal`, matte and broken into short segments |

**Lighting and fog (proposal).** Cooler purple fill than Floor 1; ambient `#302A40`, brightness 1.25, fog/atmosphere color `#3A304C`, atmosphere density 0.20. Give the dais a slightly brighter unshadowed light. Keep the aisle readable without adding a gold wash.

**Camera and mobile.** Align the first view from the south entrance down the nave so the Cantor's round bolt and the hymn ring at the player's feet are visible. Pews must not cover floor rings. Use repeated simple pew meshes and keep wall cloth out of the combat area.

**Budget.** Environment ≤ 180 BaseParts and ≤ 12 MeshParts; ≤ 18,000 environment triangles; ≤ 6 environment textures; ≤ 60 estimated environment draw calls; ≤ 3 unshadowed lights; ≤ 2 room emitters.

## Floor 3 — Reliquary Span

**Composition.** A **72×72-stud** cross of four bridges meeting at a central dais above a dark reliquary shaft. The shaft is visual depth only; existing-style boundaries keep players on the span. Encounter: 2 AshCantor at opposite bridge ends + 1 VaultWarden in the center.

**Architecture.** Broad stone bridges with low rails and heavy undersides. Perimeter walls contain recessed reliquary niches with empty stone biers. These are set dressing, not loot chests. Proposed bridge width is **24 studs**, above the existing 16-stud minimum, so the Warden's 10-stud slam circle fits. Four low reliquary posts at the dais corners break bolts without hiding the Warden.

| Element | Palette and Roblox material |
|---|---|
| Bridge and dais floor | `#48454C` `Slate` |
| Undersides and outer walls | `#211A2D` `Basalt` |
| Visual shaft | `#14131A` `SmoothPlastic` |
| Niches and posts | `#5C4A6E` `Rock` |
| Bridge rails | `#C4963E` `Metal`, thin and matte |

**Lighting and fog (proposal).** Darker perimeter than Floor 2; ambient `#2C2638`, brightness 1.15, atmosphere color `#211A2D`, density 0.24. Use local unshadowed lights to rim the Warden and mark the two Cantor ends. Keep bridge floors lighter than the shaft.

**Camera and mobile.** Keep rails ≤ 1.5 studs high. At bridge ends, the camera should pull inward rather than pass through outer walls. Both Cantor hymn rings and the Warden's rectangular Guard cue must remain distinguishable when they overlap.

**Budget.** Environment ≤ 180 BaseParts and ≤ 12 MeshParts; ≤ 18,000 environment triangles; ≤ 6 environment textures; ≤ 60 estimated environment draw calls; ≤ 4 unshadowed lights; ≤ 2 room emitters. Represent the shaft with a simple dark surface, not a deep modeled pit.

## Floor 4 — Hollow Choir

**Composition.** A circular choir well about **84 studs** across, with a walkable sunken center and two raised side galleries **3 studs** up. Wide ramps connect the galleries. Four staggered, squat choir stones provide cover. Encounter: 2 HollowStalker + 2 AshCantor + 1 VaultWarden.

**Architecture.** Curved perimeter wall with tall, sealed organ-like stone pipes arranged in asymmetric groups. Reuse Floor 2 rail modules for thin gold gallery rails. Proposed ramp width: **12 studs**. Keep the center open for dodging and the Warden's slam.

| Element | Palette and Roblox material |
|---|---|
| Center floor | `#48454C` `Slate` |
| Galleries | `#26222F` `Basalt`, with walking surfaces kept at `#48454C` |
| Wall recesses | `#3A2A5C` `Slate` |
| Stone pipes and choir stones | `#6D6478` `Rock` |
| Gallery rails | `#C4963E` `Metal` |

**Lighting and fog (proposal).** Darkest regular floor at the perimeter, but not on the combat floor; ambient `#302A3D`, brightness 1.15, atmosphere color `#302744`, density 0.22. Add a gentle overhead fill so the well remains readable. Avoid multiple competing colored lights.

**Camera and mobile.** Galleries must not block the camera's view of the center. Fade near-side gallery dressing if it occludes the player. This is the densest regular fight: preserve hymn rings, Warden circles, Stalker lanes, and player power shapes before adding decoration.

**Budget.** Environment ≤ 170 BaseParts and ≤ 10 MeshParts; ≤ 18,000 environment triangles; ≤ 6 environment textures; ≤ 55 estimated environment draw calls; ≤ 4 unshadowed lights; ≤ 2 room emitters. Reserve the remaining scene budget for five enemies, the player, and tells.

## Floor 5 — Sentinel Well

**Composition.** A square **90×90-stud** well with **four pillars** and one clean floor plate. A dry, walkable channel marks the perimeter. Encounter: **HollowSentinel only**, the temporary development encounter. No adds, merchant, or checkpoint shrine; victory grants no permanent checkpoint.

**Architecture.** High charcoal walls with a thin gold well-rim and a few monumental recessed arches. Keep the room visually quieter than Floors 2–4. Place the four pillars so that 18-stud rush lanes remain open. Pillars should be thick enough to read as cover without hiding the entire boss.

| Element | Palette and Roblox material |
|---|---|
| Floor | `#48454C` `Slate` |
| Walls | `#2A2833` `Basalt` |
| Recessed arches | `#3B3944` `Slate` |
| Four pillars | `#8C8496` `Rock` |
| Well-rim | `#C4963E` `Metal` |

**Lighting and fog (proposal).** Phase 1: cold, even light; ambient `#343444`, brightness 1.25, atmosphere color `#303044`, density 0.18. Phase 2: the Sentinel's chest slit brightens and thin ring motifs appear on the floor. Phase 3: the slit pulses only at tell onset. Keep fog low and preserve the distinction between decorative motifs and active glyphs.

**Camera and mobile.** Proposed ceiling clearance **28 studs** for HollowSentinel. Fade nearby pillars or roof sections locally when they obscure the boss. Keep the boss, player, and active glyph visible on a landscape phone. Do not add a checkpoint monument or imply that this is one of the major bosses on Floors 25, 50, 75, or 100.

**Budget.** Environment ≤ 180 BaseParts and ≤ 12 MeshParts; ≤ 20,000 environment triangles; ≤ 6 environment textures; ≤ 60 estimated environment draw calls; ≤ 4 unshadowed lights; ≤ 2 room emitters. HollowSentinel remains within its existing ≤ 8,000-triangle budget.

## Combined scene limits

Every floor must also satisfy the whole-scene ceilings in the [overview](README.md): ≤ 280 BaseParts, ≤ 40 MeshParts, ≤ 45,000 visible triangles, ≤ 12 unique textures, and shared light and VFX caps. Texture counts include each PBR map. These allocations are targets for future production, not measured results.

## Coordination with ART-02 and STORY-01

- **ART-02** retains ownership of all environment assets and placement. Reuse existing gothic modules where possible, avoid duplicate braziers and gates, and keep decorative meshes non-colliding. Floor 1 and the Sanctuary remain unchanged.
- **STORY-01** may place optional environmental clues on perimeter walls: muted choir carvings on Floor 2, empty reliquary niches on Floor 3, sealed stone pipes on Floor 4, and plain worn stone on Floor 5. Keep clues out of combat-floor markings.
- Early-floor clues must not explicitly reveal the false summit or introduce Cinderlock, Glasscrown, Riftmason, or The Uncrowned as present encounters. Treat HollowSentinel as temporary.
- **G01 and Joshua** retain decisions on layout collision and the proposed Floor 2 and Floor 4 wave splits. **Animator** should verify that ramps, pews, and pillars do not obscure attack anticipation poses.
