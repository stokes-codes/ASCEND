# Earned-coin cosmetic concepts

> **CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET.** All specifications below are design proposals for independent review. Nothing in this pack is loaded by the game.

![Six cosmetic concepts — CONCEPT REFERENCE ONLY — NOT AN IMPORTED RUNTIME ASSET](sheets/cosmetics.png)

Six original concepts, all proposed for direct purchase with **earned Gold**, the game's existing earned currency. Each offer would show the exact item and a fixed Gold price. Prices remain unset until Joshua approves an economy pass. No random purchases, paid currency, limited-time pressure, or purchase prompts at defeat or victory. Milestone 1 has no shop; these concepts do not add one.

## Shared constraints

- **Zero combat advantage.** No changes to damage, defense, speed, stamina, mana, cooldowns, reach, rewards, visibility to enemies, or interaction range.
- **Zero silhouette or hitbox ambiguity.** Every item sits close to the nominal 5.5-stud R15 body, preserves the player's head, hands, and feet, and never resembles an enemy, the Keeper, a weapon, a shield, or a pickup. Server hitboxes remain unchanged.
- One cosmetic equipped at a time is proposed. Scale to the corresponding R15 body part; hide the item if the avatar lacks a compatible attachment.
- All items are visual-only and massless, with collision, touch, and queries disabled. They follow existing animation rigidly; no cloth simulation.
- No Neon, particles, trails, lights, audio, or floor markings. Nothing imitates Flame, Lightning, Frost, or hostile tells.
- Budget per item: ≤ 400 triangles, ≤ 2 parts, one shared 512×512 color atlas across all six items, ≤ 2 estimated draw calls. Hide cosmetic detail beyond 60 studs on mobile while retaining the base avatar.
- Attachment names below refer to standard R15 attachment locations; ART-02 should verify them on the target rigs. The sheet enlarges each item for detail.

| # | Concept and appearance | Palette | Material | Attachment | Size in studs (W × H × D) |
|---|---|---|---|---|---|
| 1 | **Pilgrim Stitch** — square cloth patch with a stitched triangular mountain motif | `#3A2A5C`, `#C4963E`, `#D8D0C2` | `Fabric` | `BodyFrontAttachment` | 0.8 × 0.8 × 0.05 |
| 2 | **Ashen Cuffs** — matching close-fitting wrist bands with muted vertical stitching | `#2D2B30`, `#8E86A0`, `#C4963E` | `Leather` | `LeftWristRigAttachment`, `RightWristRigAttachment` | 0.9 × 0.35 × 0.9 per cuff |
| 3 | **Keeper's Knot** — small double-loop waist knot inspired by the Sanctuary Keeper's robe tie; no lantern | `#5C4A6E`, `#A89F91`, `#3A2A5C` | `Fabric` | `WaistFrontAttachment` | 0.7 × 0.6 × 0.15 |
| 4 | **Quiet Bell Pin** — small, flat, silent bell-shaped pin | `#8B7355`, `#C4963E`, `#2A2833` | `Metal` | `BodyFrontAttachment`, offset 0.5 studs toward the right shoulder | 0.45 × 0.55 × 0.15 |
| 5 | **Stair Sigil** — flat oval back patch showing a simple ascending stair | `#26242A`, `#966EDC`, `#A89F91` | `Fabric` | `BodyBackAttachment` | 1.2 × 1.4 × 0.05 |
| 6 | **Hearthweave Hem** — short rear waist panel with a woven chevron pattern | `#3A2A5C`, `#6D5B78`, `#A89F91` | `Fabric` | `WaistBackAttachment` | 1.8 × 0.8 × 0.08 |

## Individual mobile and production checks

| Concept | Mobile readability | Individual budget |
|---|---|---|
| Pilgrim Stitch | Use three broad shapes; omit tiny stitches on mobile. Keep hands and power effects uncovered. | ≤ 100 triangles; 1 part; shared atlas; 1 draw call |
| Ashen Cuffs | Keep both hands fully visible. Cuffs must not cover the player's power effects. | ≤ 240 triangles; 2 parts; shared atlas; 2 draw calls |
| Keeper's Knot | Keep within the waist width. Do not add a glow that could be confused with the Keeper's lantern. | ≤ 300 triangles; 1 part; shared atlas; 1 draw call |
| Quiet Bell Pin | Matte metal, no shine bloom. It makes no sound and cannot signal a Parry or reward. | ≤ 200 triangles; 1 part; shared atlas; 1 draw call |
| Stair Sigil | Flat against the back; no raised frame. Check camera-facing view during dodges. | ≤ 100 triangles; 1 part; shared atlas; 1 draw call |
| Hearthweave Hem | End above mid-thigh and keep within hip width so legs and floor tells remain visible. | ≤ 200 triangles; 1 part; shared atlas; 1 draw call |

ART-02 would create any future meshes separately. Animator should check clipping during dodge, block, parry, and defeat motion. U01 and the cosmetic-preview owner can use these concepts as nonbinding catalog examples; this pack changes no inventory or shop code.
