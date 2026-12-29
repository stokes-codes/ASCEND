# ASCEND Floors 1–5 — Modular Progression Armor Kit (`f1_5_progression_armor_kit_v1`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Blender is not installed on the authoring Mac. Built for Joshua's F1–F5 priority directive (`#8176667806`, Item 6: armor visual concepts and rig-compatible modular pieces). Zero Creator Hub uploads, zero shared contract changes, zero live stats/prices, zero yellow/gold tells.

- **Owner:** ASCEND Gemini (`VFX-01` / `ART-05B` visual concepts & modular geometry)
- **Branch:** `feature/gemini-blender-f1-5-armor` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths (zero overlap with `#116` `cosmetics_and_chests_kit.py`):**
  - `assets/blender/gemini/f1_5_armor_kit.py`
  - `assets/blender/gemini/validate_f1_5_armor.py`
  - `docs/art/gemini/F1_5_PROGRESSION_ARMOR.md`

---

## 1. Visual Design Tiers & Triangle Budgets

All armor pieces are strictly visual overlays (`CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `Massless = true`) with a **70-stud mobile LOD hide distance** (base avatar always remains visible). Exact box-triangulation math: `44` tris per beveled box, `12` tris per unbeveled accent box.

| Tier ID | Display Name | Floor Band | Palette (Primary / Dark / Trim) | Pieces | Planned / Budget Tris | Untextured Accent Slot |
|---|---|---|---|---:|---:|---|
| `ashen_guard` | **Ashen Guard** | F1–F2 | `#4E4A56` / `#2F2C38` / `#7C6A54` | 3 | **`572 / 1,100`** | — |
| `sanctuary_iron` | **Sanctuary Iron** | F2–F3 | `#5A6070` / `#363B48` / `#92A0B2` | 4 | **`892 / 1,100`** | `CuirassSigil` (`#FFFFFF`, `0.0` em.) |
| `sentinel_plate` | **Sentinel Plate** | F4–F5 | `#5A5568` / `#3A3548` / `#A7B4C2` | 4 | **`1,024 / 1,100`** | `PlateCrest` (`#FFFFFF`, `0.0` em.) |

**Shared textures (`4` pure-Python 256×256 RGB PNGs):** `ashen_guard_albedo.png`, `sanctuary_iron_albedo.png`, `sentinel_plate_albedo.png`, `armor_shared_roughness.png`.

**Runtime tint swatches** (for untextured `#FFFFFF` `CuirassSigil` & `PlateCrest` — zero `#EBC86E` / `#F5C542` enemy tell colors):
- Sanctuary: `#966EDC`
- Flame: `#FF7A38`
- Lightning: `#68C8FF`
- Frost: `#8CE6FF`

---

## 2. R15 / R6 Modular Attachment & Slot Matrix (`11` Pieces, `4` Equip Slots)

| Slot | Piece | R15 Attachment | R15 Part | R6 Part | Planned / Max Tris |
|---|---|---|---|---|---:|
| `Chest` | `AshenGuard_Cuirass` | `BodyFrontAttachment` | `UpperTorso` | `Torso` | `220 / 320` |
| `Shoulders` | `AshenGuard_Pauldrons` | `Left/RightShoulderRigAttachment` | `Left/RightUpperArm` | `Left/Right Arm` | `176 / 320` |
| `Hands` | `AshenGuard_Bracers` | `Left/RightWristRigAttachment` | `Left/RightLowerArm` | `Left/Right Arm` | `176 / 320` |
| `Chest` | `SanctuaryIron_Cuirass` *(+`CuirassSigil`)* | `BodyFrontAttachment` | `UpperTorso` | `Torso` | `276 / 320` |
| `Shoulders` | `SanctuaryIron_Pauldrons` | `Left/RightShoulderRigAttachment` | `Left/RightUpperArm` | `Left/Right Arm` | `264 / 320` |
| `Hands` | `SanctuaryIron_Gauntlets` | `Left/RightWristRigAttachment` | `Left/RightLowerArm` | `Left/Right Arm` | `176 / 320` |
| `Back` | `SanctuaryIron_Mantle` | `BodyBackAttachment` | `UpperTorso` | `Torso` | `176 / 320` |
| `Chest` | `SentinelPlate_Cuirass` *(+`PlateCrest`)* | `BodyFrontAttachment` | `UpperTorso` | `Torso` | `276 / 320` |
| `Shoulders` | `SentinelPlate_Pauldrons` | `Left/RightShoulderRigAttachment` | `Left/RightUpperArm` | `Left/Right Arm` | `264 / 320` |
| `Hands` | `SentinelPlate_Gauntlets` | `Left/RightWristRigAttachment` | `Left/RightLowerArm` | `Left/Right Arm` | `264 / 320` |
| `Back` | `SentinelPlate_Mantle` | `BodyBackAttachment` | `UpperTorso` | `Torso` | `220 / 320` |

Exact Blender → Roblox `(X, Z, -Y)` pivots and `weldOffsetRoblox` vectors are emitted by `f1_5_armor_kit.py --print-manifest-json`.

### Non-Overlap with PR #116 (`ART-05`)
- **PR #116 (`ART-05`):** Strictly **cosmetic-only** zero-stat accessories (`PilgrimStitch`, `AshenCuffs`, `KeepersKnot`, `QuietBellPin`, `StairSigil`, `HearthweaveHem`) + fixed-content earned reward chest.
- **This PR (`f1_5_progression_armor_kit_v1`):** Distinct **progression armor** silhouettes tied to Spencer's (`B03`) defensive progression backend.

---

## 3. PROVISIONAL Coordination Table (For Spencer `B03` & UI Alternate)

> **PROVISIONAL ONLY — NOT APPROVED LIVE STATS OR PRICES.** Awaits Spencer `B03` ownership/equip schema, Original Astra shared-contract review, and Joshua's explicit approval.

| Tier | Suggested F1–F5 Milestone | Provisional Earned-Gold Range* | Suggested Slot Rollout | Dark-Fantasy UI Card Hierarchy Note |
|---|---|---|---|---|
| `ashen_guard` | Post-F1 / F2 entry | `60–90 Gold` (full or chest first) | `Chest` → `Shoulders` → `Hands` | Matte slate plate card, bronze corner rule, single numeric mitigation delta, `EQUIP` / `OWNED` pill |
| `sanctuary_iron` | Mid-climb F2–F3 | `140–220 Gold` | `Chest` → `Back` → `Shoulders` / `Hands` | Brushed steel border + subtle elemental sigil swatch showing runtime tint |
| `sentinel_plate` | F4–F5 capstone | `260–360 Gold` or F5 earned milestone | Full 4-slot set | Cold-iron slate frame matching `HollowSentinel`, zero glowing neon clutter |

*\*Aligned provisionally with Original Astra's sensitivity probe (`#8176590404`: 80g / 150g hypothetical earned-Gold bands on `#134`).*

---

## 4. Build & Validation Commands

Offline validator (no Blender needed):
```sh
python3 assets/blender/gemini/validate_f1_5_armor.py
python3 assets/blender/gemini/f1_5_armor_kit.py --print-manifest-json
```

Headless Blender 5.3.1 build:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f1_5_armor_kit.py -- \
  --out-dir /tmp/ascend-test/f1_5_armor --seed 2026 --only all
```
