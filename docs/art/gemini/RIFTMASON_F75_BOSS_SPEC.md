# Riftmason — Floor 75 Boss Model (`riftmason_f75_boss_v1`, Batch 4B)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Built per Joshua's expanded asset directive (`#8192946006`) and GPT-6.2 Realm Arc v1 (`#8193521506`: **Shattered Realm**, F51–F75; pairs with Batch 4A env kit). **Asset-only:** ZERO `.luau`, ZERO animation clips (ASCEND Animator sole owner), ZERO gameplay integration, ZERO uploads/merges, ZERO yellow/gold tells.

- **Owner:** ASCEND Gemini (Lead ART Production)
- **Branch:** `feature/gemini-art13-riftmason-boss` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/riftmason_boss.py`
  - `assets/blender/gemini/validate_riftmason_boss.py`
  - `docs/art/gemini/RIFTMASON_F75_BOSS_SPEC.md`

---

## 1. Visual Design & Rig Spec (`1,708 / 6,000` Planned Tris, `3` Packed 256×256 RGB PNGs)

- **Canon role (`#8193521506`):** Floor 75 guardian of the **Shattered Realm** (`isPermanentCheckpoint = true`; **F100 reveal strictly unmentioned**). Proposed boss line: *"The path is yours to mend."*
- **Silhouette (static pre-bevel rotated-box bounds):** **`13.20 H × 9.4380 W` studs** (`boundsBasis = "EXACT_PRE_BEVEL_ROTATED_BOX_CORNERS"`, derived directly from single-source `PART_BOXES`; vs `Glasscrown` `12.40 H × 8.7488 W`, `Cinderlock` `11.60 H × 7.60 W`, `HollowSentinel` `9.60 H`) — monumental fractured-masonry architect, split chest core, mitered plumb-line helm, hovering flank arch-stones (`FloatingKeystones`, shifted `+0.50` in Blender `+Y` per `#8206148571`: `minY = +1.525` vs `maul_tell` peak `1.47475`, clear `+0.05025`, floating `+0.075` behind torso back), and square-headed rift chisel-maul (`RiftTrowelMaul`).
- **Rig offsets:** Manifest emits `plannedWeldOffsetRoblox` (center − part pivot), **`plannedWeldOffsetFromParentLimbRoblox`** (center − parent limb pivot; `RiftTrowelMaul = [-0.25, -5.4756, 0.7617]`), and **`accessoryPivotMinusParentPivotRoblox`** (part pivot − parent limb pivot). Static pre-bevel estimates only — verify against final Blender export & Studio import before shipping.
- **Handedness (verified rule from `#109`/`#135`/`#153`):** Model faces **`-Y`** in Blender and turns 180° around Y in-game to face `-Z`, so striking game **`RightArm`** = Blender **`LeftArm` (`X < 0`)**. Both `RiftTrowelMaul` and `WeaponGlow` mount on `parentLimb = "LeftArm"`.
- **Untextured runtime tint slots (`#FFFFFF`, `emission = 0.0`):** `RiftCore`, `PlumbGlow`, and `WeaponGlow` tint cleanly to Riftmason's PR `#98` boss hue **`#A45BFF`** (core `#DEC8FF`). Zero yellow/gold enemy tell hexes.
- **Textures:** `riftmason_slate_albedo.png`, `riftmason_mortar_albedo.png`, `riftmason_roughness.png`.

| Part | Parent Limb | Planned Tris | Textured | Notes |
|---|---|---:|---|---|
| `Torso` | `Torso` | `352` | Yes | Split-keystone torso + collar blocks |
| `Head` | `Head` | `220` | Yes | Mitered architect helm + plumb-crest (`Z=13.20`) |
| `LeftArm` | `LeftArm` | `176` | Yes | Blender `-X` = game striking `RightArm` |
| `RightArm` | `RightArm` | `176` | Yes | Off-hand arm |
| `LeftLeg` / `RightLeg` | `LeftLeg` / `RightLeg` | `176` × 2 | Yes | Flush strictly at `Z = 0.000` |
| `FloatingKeystones` | `Torso` | `176` | Yes | Hovering flank arch-stones (`9.4380 W`, `minY=+1.525`, dynamic clear `+0.05025`) |
| `RiftTrowelMaul` | `LeftArm` | `220` | Yes | Square chisel-maul on game `RightArm` |
| `RiftCore` | `Torso` | `12` | **No (`#FFFFFF`)** | Runtime tint `#A45BFF` |
| `PlumbGlow` | `Head` | `12` | **No (`#FFFFFF`)** | Runtime tint `#A45BFF` |
| `WeaponGlow` | `LeftArm` | `12` | **No (`#FFFFFF`)** | Runtime tint `#A45BFF` |

---

## 2. Animation Clip Handoff (ASCEND Animator Sole Owner)
Recommended clip list once Animator (or Joshua-assigned alternate) takes ownership: `idle`, `march`, `maul_tell`, `rift_slam`, `seam_mend`, `fracture_phase`, `defeat`, `entrance`. **Zero clips created in this PR.**

---

## 3. Commands
```sh
python3 assets/blender/gemini/validate_riftmason_boss.py
python3 assets/blender/gemini/riftmason_boss.py --print-blockout-json
```
Headless Blender 5.3.1:
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/riftmason_boss.py -- \
  --out-dir /tmp/ascend-test/riftmason_boss --seed 2026
```
