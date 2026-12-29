# Cinderlock — Floor 25 Boss Model (`cinderlock_f25_boss_v1`, Batch 2)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Built per Joshua's expanded asset directive (`#8192946006`) and GPT-6.2 Realm Arc v1 (`#8193521506`: **Forgotten Depths**, F6–F25; note `#152` Ashen Forge maps to Forgotten Depths). **Asset-only:** ZERO `.luau`, ZERO animation clips (ASCEND Animator sole owner), ZERO gameplay integration, ZERO uploads/merges, ZERO yellow/gold tells.

- **Owner:** ASCEND Gemini (Lead ART Production)
- **Branch:** `feature/gemini-art09-cinderlock-boss` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/cinderlock_boss.py`
  - `assets/blender/gemini/validate_cinderlock_boss.py`
  - `docs/art/gemini/CINDERLOCK_F25_BOSS_SPEC.md`

---

## 1. Visual Design & Rig Spec (`1,740 / 6,000` Planned Tris, `3` Packed 256×256 RGB PNGs)

- **Canon role (`#8193521506`):** Floor 25 guardian of the **Forgotten Depths** (`isPermanentCheckpoint = true`; **F100 reveal strictly unmentioned**). Proposed boss line: *"The forge tests all who pass."*
- **Silhouette:** **`11.60 H × 7.60 W` studs** (vs `HollowSentinel` `9.60 H`) — chained locked-furnace vault torso, twin smokestack shoulders, iron-grate crucible helm, heavy lock-hammer (`ForgeHammer`).
- **Handedness (verified rule from `#109`/`#135`):** Model faces **`-Y`** in Blender and turns 180° around Y in-game to face `-Z`, so striking game **`RightArm`** = Blender **`LeftArm` (`X < 0`)**. Both `ForgeHammer` and `WeaponGlow` mount on `parentLimb = "LeftArm"`.
- **Untextured runtime tint slots (`#FFFFFF`, `emission = 0.0`):** `FurnaceCore` & `WeaponGlow` tint cleanly to Cinderlock's PR `#98` boss hue **`#E85A3A`** (core `#FFD0C0`). Zero yellow/gold enemy tell hexes.
- **Textures:** `cinderlock_basalt_albedo.png`, `cinderlock_iron_albedo.png`, `cinderlock_roughness.png`.

| Part | Parent Limb | Planned Tris | Textured | Notes |
|---|---|---:|---|---|
| `Torso` | `Torso` | `352` | Yes | Locked furnace vault + twin smokestacks |
| `Head` | `Head` | `176` | Yes | Iron-grate crucible helm |
| `LeftArm` | `LeftArm` | `220` | Yes | Blender `-X` = game striking `RightArm` |
| `RightArm` | `RightArm` | `220` | Yes | Off-hand arm |
| `LeftLeg` / `RightLeg` | `LeftLeg` / `RightLeg` | `176` × 2 | Yes | Flush strictly at `Z = 0.000` |
| `FurnaceCore` | `Torso` | `12` | **No (`#FFFFFF`)** | Runtime tint `#E85A3A` |
| `ChainShackles` | `Torso` | `176` | Yes | Crossed chest lock-chains |
| `ForgeHammer` | `LeftArm` | `220` | Yes | Lock-hammer on game `RightArm` |
| `WeaponGlow` | `LeftArm` | `12` | **No (`#FFFFFF`)** | Runtime tint `#E85A3A` |

---

## 2. Animation Clip Handoff (ASCEND Animator Sole Owner)
Recommended clip list once Animator (or Joshua-assigned alternate) takes ownership: `idle`, `walk`, `slam_tell`, `lock_slam`, `chain_sweep`, `phase_unseal`, `defeat`, `entrance`. **Zero clips created in this PR.**

---

## 3. Commands
```sh
python3 assets/blender/gemini/validate_cinderlock_boss.py
python3 assets/blender/gemini/cinderlock_boss.py --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/cinderlock_boss.py -- \
  --out-dir /tmp/ascend-test/cinderlock_boss --seed 2026
```
