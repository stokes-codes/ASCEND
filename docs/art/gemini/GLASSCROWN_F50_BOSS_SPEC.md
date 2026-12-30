# Glasscrown — Floor 50 Boss Model (`glasscrown_f50_boss_v1`, Batch 3B)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Built per Joshua's expanded asset directive (`#8192946006`) and GPT-6.2 Realm Arc v1 (`#8193521506`: **Crimson Abyss**, F26–F50; pairs with `#154` env kit). **Asset-only:** ZERO `.luau`, ZERO animation clips (ASCEND Animator sole owner), ZERO gameplay integration, ZERO uploads/merges, ZERO yellow/gold tells.

- **Owner:** ASCEND Gemini (Lead ART Production)
- **Branch:** `feature/gemini-art11-glasscrown-boss` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/glasscrown_boss.py`
  - `assets/blender/gemini/validate_glasscrown_boss.py`
  - `docs/art/gemini/GLASSCROWN_F50_BOSS_SPEC.md`

---

## 1. Visual Design & Rig Spec (`1,884 / 6,000` Planned Tris, `3` Packed 256×256 RGB PNGs)

- **Canon role (`#8193521506`):** Floor 50 sovereign guardian of the **Crimson Abyss** (`isPermanentCheckpoint = true`; **F100 reveal strictly unmentioned**). Proposed boss line: *"Power has a price."*
- **Silhouette (static pre-bevel rotated-box bounds):** **`12.40 H × 8.7488 W` studs** (`boundsBasis = "EXACT_PRE_BEVEL_ROTATED_BOX_CORNERS"`, derived directly from single-source `PART_BOXES`; vs `Cinderlock` `11.60 H × 7.60 W`, `HollowSentinel` `9.60 H`) — narrow obsidian-and-quartz monarch, multi-spired shatter-crown, floating halo arc (`CrownHalo`), wide jagged dorsal prism mantle (`GlassMantle`, shifted `+0.37` in Blender `+Y` per `#8206148571`: `minY = +1.23` vs `sweep_tell` peak `1.17875`, clear `+0.05125`, floating `+0.18` behind torso back), and tall sweeping crystal halberd (`PrismHalberd`).
- **Rig offsets:** Manifest emits `plannedWeldOffsetRoblox` (center − part pivot), **`plannedWeldOffsetFromParentLimbRoblox`** (center − parent limb pivot), and **`accessoryPivotMinusParentPivotRoblox`** (part pivot − parent limb pivot). Static pre-bevel estimates only — verify against final Blender export & Studio import before shipping.
- **Handedness (verified rule from `#109`/`#135`/`#153`):** Model faces **`-Y`** in Blender and turns 180° around Y in-game to face `-Z`, so striking game **`RightArm`** = Blender **`LeftArm` (`X < 0`)**. Both `PrismHalberd` and `WeaponGlow` mount on `parentLimb = "LeftArm"`.
- **Untextured runtime tint slots (`#FFFFFF`, `emission = 0.0`):** `PrismCore`, `CrownShardGlow`, and `WeaponGlow` tint cleanly to Glasscrown's PR `#98` boss hue **`#E04A7A`** (core `#FFD0DE`). Zero yellow/gold enemy tell hexes.
- **Textures:** `glasscrown_obsidian_albedo.png`, `glasscrown_quartz_albedo.png`, `glasscrown_roughness.png`.

| Part | Parent Limb | Planned Tris | Textured | Notes |
|---|---|---:|---|---|
| `Torso` | `Torso` | `352` | Yes | Narrow sovereign cuirass + cathedral shoulder fins |
| `Head` | `Head` | `220` | Yes | Masked helm + multi-spired shatter-crown (`Z=12.40`) |
| `LeftArm` | `LeftArm` | `176` | Yes | Blender `-X` = game striking `RightArm` |
| `RightArm` | `RightArm` | `176` | Yes | Off-hand arm |
| `LeftLeg` / `RightLeg` | `LeftLeg` / `RightLeg` | `176` × 2 | Yes | Flush strictly at `Z = 0.000` |
| `CrownHalo` | `Head` | `176` | Yes | Floating shattered quartz halo arc |
| `GlassMantle` | `Torso` | `176` | Yes | Dorsal crystal mantle (`8.7488 W`, `minY=+1.23`, dynamic clear `+0.05125`) |
| `PrismHalberd` | `LeftArm` | `220` | Yes | Tall crystal halberd on game `RightArm` |
| `PrismCore` | `Torso` | `12` | **No (`#FFFFFF`)** | Runtime tint `#E04A7A` |
| `CrownShardGlow` | `Head` | `12` | **No (`#FFFFFF`)** | Runtime tint `#E04A7A` |
| `WeaponGlow` | `LeftArm` | `12` | **No (`#FFFFFF`)** | Runtime tint `#E04A7A` |

---

## 2. Animation Clip Handoff (ASCEND Animator Sole Owner)
Recommended clip list once Animator (or Joshua-assigned alternate) takes ownership: `idle`, `glide_walk`, `halberd_tell`, `prism_cleave`, `mirror_ring`, `crown_shatter_phase`, `defeat`, `entrance`. **Zero clips created in this PR.**

---

## 3. Commands
```sh
python3 assets/blender/gemini/validate_glasscrown_boss.py
python3 assets/blender/gemini/glasscrown_boss.py --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/glasscrown_boss.py -- \
  --out-dir /tmp/ascend-test/glasscrown_boss --seed 2026
```
