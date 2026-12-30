# The Uncrowned — Floor 100 Boss Model (`uncrowned_f100_boss_v1`, Batch 5B)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Built per Joshua's expanded asset directive (`#8192946006`) and GPT-6.2 Realm Arc v1 (`#8193521506`: **Fallen Kingdom**, F76–F100; pairs with Batch 5A env kit). **Asset-only:** ZERO `.luau`, ZERO animation clips (ASCEND Animator sole owner), ZERO gameplay integration, ZERO uploads/merges, ZERO yellow/gold tells.

- **Owner:** ASCEND Gemini (Lead ART Production)
- **Branch:** `feature/gemini-art15-uncrowned-boss` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/uncrowned_boss.py`
  - `assets/blender/gemini/validate_uncrowned_boss.py`
  - `docs/art/gemini/UNCROWNED_F100_BOSS_SPEC.md`

---

## 1. Visual Design & Rig Spec (`1,884 / 6,000` Planned Tris, `3` Packed 256×256 RGB PNGs)

- **Canon role (`#8193521506`):** Floor 100 guardian of the **Fallen Kingdom** (`isPermanentCheckpoint = true`, `containsFalseSummitReveal = true` strictly on F100 boss/cinematic metadata). Proposed boss line: *"You have climbed far, fallen one."*
- **Silhouette (static pre-bevel rotated-box bounds):** **`14.00 H × 10.2046 W` studs** (`boundsBasis = "EXACT_PRE_BEVEL_ROTATED_BOX_CORNERS"`, derived directly from single-source `PART_BOXES`; tallest across F1–F100 vs `Riftmason` `13.20 H × 9.4380 W`, `Glasscrown` `12.40 H × 8.7488 W`, `Cinderlock` `11.60 H × 7.60 W`, `HollowSentinel` `9.60 H`) — fluted marble-and-silver sovereign, crownless veiled helm with empty brow gap, fractured open halo (`BrokenHaloArc`), sweeping dorsal cloak-vanes (`ShatteredMantle`, shifted `+0.41` in Blender `+Y` per `#8206148571`: `minY = +1.35` vs `salute_tell` peak `1.29627`, clear `+0.05373`, floating `+0.10` behind torso back), and monumental greatsword (`SovereignGreatsword`).
- **Rig offsets:** Manifest emits `plannedWeldOffsetRoblox` (center − part pivot), **`plannedWeldOffsetFromParentLimbRoblox`** (center − parent limb pivot; `SovereignGreatsword = [-0.2, -5.4618, 0.7035]`), and **`accessoryPivotMinusParentPivotRoblox`** (part pivot − parent limb pivot). Static pre-bevel estimates only — verify against final Blender export & Studio import before shipping.
- **Handedness (verified rule from `#109`/`#135`/`#153`):** Model faces **`-Y`** in Blender and turns 180° around Y in-game to face `-Z`, so striking game **`RightArm`** = Blender **`LeftArm` (`X < 0`)**. Both `SovereignGreatsword` and `WeaponGlow` mount on `parentLimb = "LeftArm"`.
- **Untextured runtime tint slots (`#FFFFFF`, `emission = 0.0`):** `HeartCore`, `VeilCrestGlow`, and `WeaponGlow` tint cleanly to The Uncrowned's PR `#98` boss hue **`#B8D4FF`** (core `#EBF3FF`). Zero yellow/gold enemy tell hexes.
- **Textures:** `uncrowned_marble_albedo.png`, `uncrowned_silver_albedo.png`, `uncrowned_roughness.png`.

| Part | Parent Limb | Planned Tris | Textured | Notes |
|---|---|---:|---|---|
| `Torso` | `Torso` | `352` | Yes | Fluted marble-and-silver cuirass |
| `Head` | `Head` | `220` | Yes | Crownless veiled helm (`Z=14.00`) |
| `LeftArm` | `LeftArm` | `176` | Yes | Blender `-X` = game striking `RightArm` |
| `RightArm` | `RightArm` | `176` | Yes | Off-hand arm |
| `LeftLeg` / `RightLeg` | `LeftLeg` / `RightLeg` | `176` × 2 | Yes | Flush strictly at `Z = 0.000` |
| `ShatteredMantle` | `Torso` | `176` | Yes | Sweeping cloak-vanes (`10.2046 W`, `minY=+1.35`, dynamic clear `+0.05373`) |
| `BrokenHaloArc` | `Head` | `176` | Yes | Open fractured ring behind helm |
| `SovereignGreatsword` | `LeftArm` | `220` | Yes | Greatsword on game `RightArm` |
| `HeartCore` | `Torso` | `12` | **No (`#FFFFFF`)** | Runtime tint `#B8D4FF` |
| `VeilCrestGlow` | `Head` | `12` | **No (`#FFFFFF`)** | Runtime tint `#B8D4FF` |
| `WeaponGlow` | `LeftArm` | `12` | **No (`#FFFFFF`)** | Runtime tint `#B8D4FF` |

---

## 2. Animation Clip Handoff (ASCEND Animator Sole Owner)
Recommended clip list once Animator (or Joshua-assigned alternate) takes ownership: `idle`, `stride`, `greatsword_tell`, `sovereign_cleave`, `halo_pulse`, `crownless_phase`, `defeat`, `entrance`. **Zero clips created in this PR.**

---

## 3. Commands
```sh
python3 assets/blender/gemini/validate_uncrowned_boss.py
python3 assets/blender/gemini/uncrowned_boss.py --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/uncrowned_boss.py -- \
  --out-dir /tmp/ascend-test/uncrowned_boss --seed 2026
```
