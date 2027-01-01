# ASCEND Floors 1–5 — Matching Progression Swords Kit (`f1_5_progression_swords_kit_v1`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Built per Joshua's v40 feedback relayed by Claude (`#8191752470`: three swords matching the three armor sets, held in the right hand, asset/generator-only). **ZERO `.luau` files, ZERO combat/hitbox/damage edits, ZERO uploads/merges, ZERO yellow/gold enemy tell hexes.**

- **Owner:** ASCEND Gemini (`ART-05C` visual assets)
- **Branch:** `feature/gemini-blender-f1-5-swords` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/f1_5_swords_kit.py`
  - `assets/blender/gemini/validate_f1_5_swords.py`
  - `docs/art/gemini/F1_5_PROGRESSION_SWORDS.md`

---

## 1. Three Swords (Matched to PR `#137` Armor Tiers)

All swords are non-colliding visual overlays (`CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `Massless = true`, **70-stud mobile LOD hide**), gripped strictly at Blender `(0, 0, 0)` on **R15 `RightHand` / `RightGripAttachment`** (R6 **`Right Arm`** fallback), blade extending along `+Z`.

| Sword ID | Mesh Name | Matches Armor (`#137`) | Length | Planned / Budget Tris | Untextured `#FFFFFF` Accent Slot |
|---|---|---|---:|---:|---|
| `ashen_guard_sword` | `AshenGuard_Sword` | `ashen_guard` (T1) | `3.60` | **`220 / 420`** | — |
| `sanctuary_iron_sword` | `SanctuaryIron_Sword` | `sanctuary_iron` (T2) | `4.20` | **`276 / 420`** | `BladeRuneStrip` (`emission = 0.0`) |
| `sentinel_plate_sword` | `SentinelPlate_Sword` | `sentinel_plate` (T3) | `4.68` | **`320 / 420`** | `BladeCoreSlit` (`emission = 0.0`) |

**Import orientation note (per Original Astra `#8193040382`):** Blender `+Z` maps to Roblox `+Y`; the crossguard spans Blender `X` while `SwordShapes.luau` spans Roblox `Z` — apply a **90° turn around the blade axis** on import and align `RightGripAttachment` vs fixed `RightHand` / `Right Arm` weld offsets. `SentinelPlate_Sword` bounds reconciled to `Z = -0.82 .. 3.86` (`4.68` studs exact).

**Shared textures (`4` pure-Python 256×256 RGB PNGs):** `ashen_sword_albedo.png`, `sanctuary_sword_albedo.png`, `sentinel_sword_albedo.png`, `swords_shared_roughness.png`.

**Runtime power tint swatches** (aligned to `#149` per Original Astra `#8191896921`):
- Flame: **`#FF5C1C`**
- Lightning: **`#9C78FF`** *(violet — distinct from Frost)*
- Frost: **`#78CEFF`**

---

## 2. Runtime Sword ID Mapping (`src/client/Art/SwordShapes.luau`, PR `#151`)

Requested by Claude (`#8192290909`) so uploaded Blender meshes drop cleanly onto the existing plain-part IDs in order:

| Order | Runtime ID (`SwordShapes.luau`) | Gemini Mesh (`f1_5_swords_kit.py`) | Sword ID (manifest) | Matches Armor (`#137`) |
|---:|---|---|---|---|
| 1 | `cinder_edge` | `AshenGuard_Sword` | `ashen_guard_sword` | `ashen_guard` (T1) |
| 2 | `keepers_oath` | `SanctuaryIron_Sword` *(+`BladeRuneStrip`)* | `sanctuary_iron_sword` | `sanctuary_iron` (T2) |
| 3 | `hollowfang` | `SentinelPlate_Sword` *(+`BladeCoreSlit`)* | `sentinel_plate_sword` | `sentinel_plate` (T3) |

---

## 3. Commands
```sh
python3 assets/blender/gemini/validate_f1_5_swords.py
python3 assets/blender/gemini/f1_5_swords_kit.py --print-manifest-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/f1_5_swords_kit.py -- \
  --out-dir /tmp/ascend-test/f1_5_swords --seed 2026 --only all
```
