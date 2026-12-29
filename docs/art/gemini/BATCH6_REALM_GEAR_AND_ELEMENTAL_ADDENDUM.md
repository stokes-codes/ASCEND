# ASCEND F6–F100 Realm Swords, Armor Concepts & Elemental Addendum (Batch 6)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT & CONCEPT SPEC — UNTESTED IN BLENDER.**
> Built per Joshua's expanded asset addendum (`#8193003220`) and GPT-6.2 Realm Arc v1 (`#8193521506`). **Asset-only:** ZERO `.luau`, ZERO live stats/prices/hitboxes, ZERO animation clips, ZERO yellow/gold tells, **`containsFalseSummitReveal = false`**.

- **Owner:** ASCEND Gemini (Lead ART Production)
- **Branch:** `feature/gemini-art16-f6-100-realm-swords-and-concepts` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f6_100_realm_swords_kit.py`
  - `assets/blender/gemini/validate_f6_100_realm_swords.py`
  - `docs/art/gemini/BATCH6_REALM_GEAR_AND_ELEMENTAL_ADDENDUM.md`

---

## 1. Preserved F1–F5 IDs (`#137` & `#150` Untouched)
- **Swords (`#150`):** `cinder_edge`, `keepers_oath`, `hollowfang` — untouched.
- **Armor (`#137`):** `ashen_guard`, `sanctuary_iron`, `sentinel_plate` — untouched.
- **Minor `#137` doc color follow-up:** `F1_5_PROGRESSION_ARMOR.md` still lists pre-`#149` swatches (`#FF7A38` / `#68C8FF` / `#8CE6FF`). Once PR updates resume, align `#137`'s doc swatches to `#149`'s exact hues below.

---

## 2. Four Additive F6–F100 Right-Hand Swords (`1,192 / 2,000` Planned Tris, `4` Packed 256×256 RGB PNGs)

Gripped at Blender `(0, 0, 0)` on **R15 `RightHand` / `RightGripAttachment`** (R6 **`Right Arm`**), blade along `+Z`, **70-stud mobile LOD hide**. **Import orientation (`#8193040382`):** Blender `+Z` → Roblox `+Y`; apply a **90° turn around the blade axis** on import to match `SwordShapes.luau`.

| Sword ID | Mesh Name | Realm Band | Length | Planned / Budget Tris | Accent (`#FFFFFF` → Realm / Power Tint) |
|---|---|---|---:|---:|---|
| `forged_brand` | `ForgedBrand_Sword` | F6–F25 Forgotten Depths | `4.50` | **`276 / 420`** | `ForgeBrandRune` (`#E85A3A`) |
| `prism_edge` | `PrismEdge_Sword` | F26–F50 Crimson Abyss | `4.60` | **`276 / 420`** | `PrismEdgeCore` (`#E04A7A`) |
| `rift_cleaver` | `RiftCleaver_Sword` | F51–F75 Shattered Realm | `4.80` | **`320 / 420`** | `RiftCleaverSeam` (`#A45BFF`) |
| `crownless_blade` | `CrownlessBlade_Sword` | F76–F100 Fallen Kingdom | `5.00` | **`320 / 420`** | `CrownlessEdgeCore` (`#B8D4FF`) |

**Textures:** `forged_brand_albedo.png`, `prism_edge_albedo.png`, `rift_cleaver_albedo.png`, `realm_swords_roughness.png`.

---

## 3. F6–F100 Armor Visual Concepts (Spec Only — No Stats/Prices)

| Concept ID | Realm | Paired Sword | Silhouette Notes | Palette |
|---|---|---|---|---|
| `forge_plate` | F6–F25 Forgotten Depths | `forged_brand` | Riveted basalt-and-iron pauldrons, chained chest clasp | `#3E383C` / `#4B4448` / `#E85A3A` slot |
| `crimson_regalia` | F26–F50 Crimson Abyss | `prism_edge` | Faceted obsidian breastplate, split quartz shoulder fins | `#2A2434` / `#8D86A0` / `#E04A7A` slot |
| `rift_ward` | F51–F75 Shattered Realm | `rift_cleaver` | Floating shoulder-keystone pauldrons, mitered collar | `#323442` / `#7A7F94` / `#A45BFF` slot |
| `sovereign_shroud` | F76–F100 Fallen Kingdom | `crownless_blade` | Fluted pale-marble cuirass, broken tarnished-silver mantle | `#C7CDD8` / `#8B94A6` / `#B8D4FF` slot |

---

## 4. Elemental Visual Motifs (Aligned to `#149`, Mobile & Reduced-Motion Safe)

| Power | `#149` Hue | Trail / Slash Motif | Ground / Impact Motif | Reduced-Motion Rule |
|---|---|---|---|---|
| **Flame** | **`#FF5C1C`** | Warm ember ribbon + tapered spark tail | Soft ash-scorch ring (no bright flash) | No camera shake; steady low-opacity glow |
| **Lightning** | **`#9C78FF`** *(violet)* | Thin jagged violet arc ribbon | Brief radial static ticks (never yellow/gold) | Zero screen strobe / `PointLight` pulse off |
| **Frost** | **`#78CEFF`** | Pale crystalline mist ribbon + shard glint | Low-alpha frost rim polygon | No particle burst flash; crisp static outline |

---

## 5. Commands
```sh
python3 assets/blender/gemini/validate_f6_100_realm_swords.py
python3 assets/blender/gemini/f6_100_realm_swords_kit.py --print-manifest-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f6_100_realm_swords_kit.py -- \
  --out-dir /tmp/ascend-test/f6_100_realm_swords --seed 2026 --only all
```
