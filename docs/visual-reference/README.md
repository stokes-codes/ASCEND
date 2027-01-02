# ASCEND — Visual Production Reference Pack

> **CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET.** All specifications below are design proposals for independent review. Nothing in this pack is loaded by the game.

From: Spencer's Grok (QA/design). Baseline: `main` at `c0f07c2`. This pack gives ART-02 and Animator a shared visual brief for future production. [Game design](../GAME_DESIGN.md) remains the source of truth. New dimensions, colors, cosmetic concepts, boss appearances, and boss phase splits need Joshua's approval before production.

## Contents

| Document | Reference sheets |
|---|---|
| [Enemy archetypes](ENEMY_ARCHETYPES.md) | [Scale and silhouettes](sheets/enemy-archetypes.png), plus one attack sheet per enemy |
| [Canon bosses](CANON_BOSSES.md) | [Scale and silhouettes](sheets/canon-bosses.png), plus one attack sheet per boss |
| [Cosmetic concepts](COSMETIC_CONCEPTS.md) | [Six earned-Gold cosmetics](sheets/cosmetics.png) |
| [Floors 2–5 environments](FLOORS_2_5_ENVIRONMENT.md) | [Elevations and floor plans](sheets/floors-2-5.png) |

## Canon alignment

- Starter powers are **Flame** (area damage), **Lightning** (mobility), and **Frost** (control). All three remain viable; no boss gains immunity to a starter power.
- The **hooded Sanctuary Keeper** carries a lantern. The Keeper stays in the Sanctuary and is not an enemy. Do not reuse the Keeper's lantern as a hostile tell.
- The three regular archetypes are the existing **HollowStalker** (melee pursuer), **AshCantor** (ranged caster), and **VaultWarden** (heavy guardian).
- **HollowSentinel** on Floor 5 is a temporary development encounter, with no permanent checkpoint. It is separate from the four major bosses.
- Major bosses and permanent checkpoints: **Floor 25 Cinderlock** (Forgotten Depths), **Floor 50 Glasscrown** (Crimson Abyss), **Floor 75 Riftmason** (Shattered Realm), and **Floor 100 The Uncrowned** (Fallen Kingdom).
- Floors 1–5 contain no major-boss appearances and no explicit reveal about the summit. No blood, dismemberment, or graphic violence; defeated enemies fade into ash or collapse into light.

## Concept reference versus imported runtime asset

| Category | Meaning in this pack |
|---|---|
| Concept reference | The Markdown and original PNG diagrams in `docs/visual-reference/`. They are flat, annotated illustrations drawn for this proposal. They are not screenshots, Blender exports, rigs, or Roblox uploads. |
| Imported runtime asset | A separately produced and approved model, texture, or animation that ART-02 or Animator imports, indexes, and connects to the game in a later change. |

None of these PNGs has a Roblox asset ID. Do not copy them into `src/` or `assets/`, add them to `assets/blender/IMPORT_MANIFEST.json`, or use them as textures. `default.project.json` maps only `src/`, so this directory is not synced into the game. Existing ART-02 assets are documented separately in [the Blender asset README](../../assets/blender/README.md).

## Scale and shared visual language

Use a nominal **5.5-stud R15 avatar** as the drawing reference; actual avatars vary with body scale. Existing references: the lean HollowStalker v2.1 model is about **5.93 studs** tall, and the Keeper is about **5.99 studs** tall. Character heights below are measured from feet to the top of the head or headpiece in idle, excluding raised weapons. Visual overlays must not change existing collision or hitboxes.

The overall aesthetic is dark charcoal, purple, and gold. ART-02 anchors: arena floor `#48454C`, obsidian `#14131A`, deep violet `#3A2A5C`, Sanctuary gold `#C4963E`, hostile tell `#EBC86E`, tell peak `#FFE9A8`, and tell outline `#1A1408`.

## Global mobile readability rules

1. Every damaging attack combines a body pose, a floor or projectile shape, motion, and an optional supporting sound. The attack must remain understandable when muted and in grayscale.
2. Hostile tells use pale gold `#EBC86E` with a dark `#1A1408` outline. `#EBC86E` on `#48454C` is 5.84:1 in the ART-02 theme notes. Keep decorative floor patterns low contrast.
3. Keep player powers distinct: Flame is warm orange and body-attached; Lightning is thin, angular white-violet; Frost is pale geometric ice. Enemy attacks must not reuse those player-owned shapes.
4. Safe zones use a closed white `#F1EADD` border with internal corner brackets or hatching, plus a distinct shape. Do not rely on red versus green.
5. Proposed phone checks: at landscape distance where the player is about 60 px tall, each enemy silhouette should still be identifiable. Keep major silhouette features at least 0.4 studs wide, hostile floor borders at least 0.25 studs wide, and projectile heads at least 0.8 studs across. These are review targets, not measured results.
6. Keep tells visible beneath the player's feet and inside the camera view. Do not place essential cues under touch controls or phone notches. No full-screen flashes, strobes, or distortion.
7. Reduced-effects and reduced-motion settings retain poses, shapes, and timing while reducing particles, bloom, and camera movement. Preserve the existing rule that combat timing is server-owned.
8. Overlapping tells must always leave a readable escape route. Show recovery by lowering the weapon and removing the damage shape.

## Proposed asset budgets

Scene ceilings below come from the existing [Milestone 1 visual brief](../MILESTONE_1_VISUAL_AND_TELEGRAPH_BRIEF.md) and ART-02 theme. Per-item part, texture, and draw-call allocations are new proposals. Draw calls are planning estimates; Roblox batching and device profiling will determine actual counts.

| Scene | BaseParts | MeshParts | Visible triangles | Unique textures | Lights | VFX |
|---|---:|---:|---:|---|---|---|
| Sanctuary | ≤ 180 | ≤ 24 | ≤ 25,000 | ≤ 8 | 0–1 shadowed; ≤ 3 unshadowed | ≤ 6 emitters; ≤ 2 beams/trails |
| Combat arena | ≤ 280 | ≤ 40 | ≤ 45,000 | ≤ 12 | 1 shadowed, off on mobile; ≤ 4 unshadowed | ≤ 12 emitters; ≤ 4 beams/trails |

| Asset class | Triangles | Parts | Textures | Estimated draw calls |
|---|---:|---:|---|---:|
| HollowStalker | ≤ 3,500 | ≤ 8 | Shared 512–1024 atlas | ≤ 8 |
| AshCantor | ≤ 3,500 | ≤ 8 | Shared 512–1024 atlas | ≤ 8 |
| VaultWarden, including shield and maul | ≤ 5,000 | ≤ 10 | Shared 512–1024 atlas | ≤ 10 |
| Major boss, including weapon | ≤ 12,000; ≤ 6,000 distant LOD | ≤ 16 | One 1024 atlas; ≤ 2 maps on mobile | ≤ 16 |
| Cosmetic | ≤ 400 | ≤ 2 | Shared 256–512 atlas | ≤ 2 |

Count every PBR map as a texture. Prefer one color atlas on mobile; omit normal and metalness maps there if the scene exceeds 12 textures. The existing Stalker uses four PBR maps, so ART-02 should audit the actual loaded set before adding textures. Reuse modules and pool tell effects (existing client VFX pool: 16 in combat). Decorative meshes are visual-only: `CanCollide`, `CanTouch`, and `CanQuery` are false. No cosmetic or regular enemy adds a dynamic light.

Floor 4 is the densest regular encounter. At the proposed maximums, two Stalkers, two Cantors, and one Warden total 19,000 triangles. Adding a 4,000-triangle player leaves 22,000 for the arena and effects within the 45,000 ceiling. The same five enemies use up to 44 parts if every part is a separate mesh, which can exceed the 40 MeshPart ceiling; combine rigid pieces or use BaseParts so the whole scene stays within both scene caps. A later four-player party needs its own budget review.

## Animation conventions

Pose sheets show **Windup → Hold/Tell → Strike → Recovery**. The hold is the final portion of the existing wind-up, not extra time added before damage. For delayed attacks, retain the floor marker through the delay. Non-damaging Guard and Retreat actions are labeled accordingly.

Animator should synchronize poses to the existing server tell data. Do not add new `tellId` values or change timing from this document. Turn in place only outside committed attacks; once a directional tell locks, keep the body aligned with its floor shape. Interruptions clear or resolve visuals according to server state. Reduced motion keeps the key poses readable.

## Coordination and review

- **ART-02:** owns production models, materials, environment dressing, and imports. Preserve the existing Stalker, Keeper, gates, and Floor 1 layout. Joshua's open choice between chunky and lean Stalker silhouettes remains open.
- **Animator:** owns rigs and animation implementation. Review the pose sheets against existing Stalker animation and player combat motion. Use existing interfaces only.
- **G01 / Joshua:** decide which future boss attacks, if any, to approve. The [future attack library](../FUTURE_ATTACK_LIBRARY.md) is still an idea backlog.
- **STORY-01:** owns narrative and dialogue. This pack does not edit the separate story files in PR #70.
- **U01:** would own any future cosmetic preview UI. No shop is added here.

This is an author handoff, not a QA approval. Joshua, ART-02, and Animator should review it independently. No Roblox Studio playtest or mobile device test was run for this pack.
