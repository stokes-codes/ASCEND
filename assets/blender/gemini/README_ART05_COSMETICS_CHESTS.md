# ART-05 — Earned-Gold Cosmetics & Fixed-Content Earned Reward Chest

> **PROPOSED VISUAL PROTOTYPES ONLY — NOT IMPORTED OR WIRED INTO RUNTIME.**
> No MeshId/TextureId uploads, shop logic, loot tables, economy changes, or `assets/blender/IMPORT_MANIFEST.json` edits are included in this PR.

## Contents
- `cosmetics_and_chests_kit.py` — Deterministic Blender 4.x/5.x (`bpy` + `bmesh`) generator (also runs offline in plain Python 3 via `--print-manifest-json`).
- `validate_art05_cosmetics_chests.py` — Offline AST & specification validator (zero Blender dependency).

## 1. Earned-Gold Cosmetics (PR #94 `COSMETIC_CONCEPTS.md`)
Shared constraints enforced across all 6 items:
- **Visual only:** `CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `Massless = true`.
- **Zero gameplay advantage**, zero Neon, zero emission, zero particles/trails/lights/audio/floor markings.
- **Mobile rule:** Hide cosmetic detail beyond **60 studs** while retaining the base avatar.
- **Shared atlas concept:** One 512×512 color atlas across all 6 items when textured in production.

| ID | Display Name | Parts | Attachment(s) | Material | Size W×H×D (studs) | Planned / Budget Tris |
|---|---|---|---|---|---|---|
| `pilgrim_stitch` | Pilgrim Stitch | `PilgrimStitch` (1) | `BodyFrontAttachment` | `Fabric` | 0.80 × 0.80 × 0.05 | 48 / 100 |
| `ashen_cuffs` | Ashen Cuffs | `LeftCuff`, `RightCuff` (2) | `LeftWristRigAttachment`, `RightWristRigAttachment` | `Leather` | 0.90 × 0.35 × 0.90 | 192 / 240 |
| `keepers_knot` | Keeper's Knot | `KeepersKnot` (1) | `WaistFrontAttachment` | `Fabric` | 0.70 × 0.60 × 0.15 | 108 / 300 |
| `quiet_bell_pin` | Quiet Bell Pin | `QuietBellPin` (1) | `BodyFrontAttachment` (+0.5 X offset) | `Metal` (matte) | 0.45 × 0.55 × 0.15 | 88 / 200 |
| `stair_sigil` | Stair Sigil | `StairSigil` (1) | `BodyBackAttachment` | `Fabric` | 1.20 × 1.40 × 0.05 | 64 / 100 |
| `hearthweave_hem` | Hearthweave Hem | `HearthweaveHem` (1) | `WaistBackAttachment` | `Fabric` | 1.80 × 0.80 × 0.08 | 84 / 200 |

## 2. Fixed-Content Earned Reward Chest (`earned_reward_chest`)
Aligned with `docs/ECONOMY.md` (fixed known earned contents only; zero RNG, lootboxes, or paid currency).

- **Footprint:** `2.40 W × 1.60 H × 1.50 D` studs, seated flush at `Z = 0.0`.
- **Total budget:** `492 / 1,400` planned visual triangles.
- **Collision proxy:** `Proxy_ChestCollision` (`2.40 × 1.50 × 1.60`, centered `(0, 0, 0.80)`) inside `CollisionProxies` (`hide_render = True`, `hide_viewport = True`, excluded from `.glb`).
- **Lid hinge pivot:**
  - Blender: `(0.0, 0.72, 1.05)`
  - Roblox `(X, Z, -Y)`: `(0.0, 1.05, -0.72)`
  - Open rotation: **`-92.0°` around `+X`** (swings front `-Y` edge cleanly upward into `+Z`).

| MeshPart | Pivot (Blender) | Planned / Budget Tris | Export Notes |
|---|---|---|---|
| `ChestBase` | `(0.0, 0.0, 0.0)` | 252 / 650 | Hollow top recess, ironwood/slate/muted bronze |
| `ChestLid` | `(0.0, 0.72, 1.05)` | 192 / 550 | Local space relative to rear hinge |
| `ChestLockSigil` | `(0.0, -0.78, 1.02)` | 36 / 120 | **Pure white `#FFFFFF` untextured** (`emission = 0.0`) |
| `ChestInteriorGlow` | `(0.0, 0.0, 0.90)` | 12 / 40 | **Pure white `#FFFFFF` untextured** (`emission = 0.0`) |

### Resting `Part.Color` Variants (distinct from hostile `tellGold` `#F5C542`)
Because Roblox multiplies MeshPart colors by `Part.Color`, `ChestLockSigil` and `ChestInteriorGlow` export pure white (`#FFFFFF`, `emission = 0.0`) and receive their tint at runtime:
- `standardEarned`: `#966EDC` (Sanctuary Amethyst — RGB distance `200.8` from `#F5C542`)
- `milestoneEarned`: `#8E7546` (Aged Bronze — RGB distance `130.5` from `#F5C542`)
- `sanctuaryAccent`: `#6A8A9E` (Sanctuary Steel-Blue — RGB distance `176.8` from `#F5C542`)

Pairs cleanly with **PR #97 `ProgressionEffects`** once integrated with Joshua's approval.

## 3. Build & Validation Commands

Offline validator (no Blender needed):
```sh
python3 assets/blender/gemini/validate_art05_cosmetics_chests.py
python3 assets/blender/gemini/cosmetics_and_chests_kit.py --print-manifest-json
```

Blender 4.x/5.x headless build (closed & open chest states):
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/cosmetics_and_chests_kit.py -- \
  --out-dir /tmp/ascend-test/art05_v1 --seed 2026 --only all --chest-state closed

blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/cosmetics_and_chests_kit.py -- \
  --out-dir /tmp/ascend-test/art05_v1_open --seed 2026 --only chest --chest-state open
```

## 4. Verification Status & Guardrails
- **Verified offline:** `validate_art05_cosmetics_chests.py` (AST safety rules, PR #94 specs, RGB distance >= 120, hinge direction), `check_art_manifest.py`, `check_place.py`, `check_isolation.py`, `git diff --check`.
- **Not yet run:** Blender 5.3.1 export/render verification and Roblox Studio import/animation clipping checks.
- **Owner approval required:** Creator Hub uploads, economy pricing, shop UI, and runtime wiring.
