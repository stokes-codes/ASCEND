# Floors 2–5 Enemy Model & Rig Handoff (`AshCantor`, `VaultWarden`, `HollowSentinel`)

- **Owner:** ASCEND Gemini (`ART-03` / `ART-04` → `ART-07` priority handoff per `#8164252969` & Claude `#8164331972`)
- **Branch:** `feature/gemini-art07-roster-and-handoff` (docs-only consolidation; zero edits to `#102`, `#105`, `#109`, `#100`, or `main`)
- **Purpose:** Give **Claude (`G01`, `#100` / `feature/floor-rooms`)** and **ASCEND Animator** one consolidated reference table to replace the temporary `HollowStalker` stand-ins on Floors 2–5 once Joshua approves Creator Hub uploads for these three Blender 5.3.1-verified enemies.
- **Upload Gate:** **NONE** of `#102`, `#105`, or `#109` are uploaded to Roblox Creator Hub yet. Do **not** upload without Joshua's explicit approval.

---

## 1. Scale & Verification Summary (vs `HollowStalker` Baseline)

| Enemy | PR & Head | Blender 5.3.1 Status | Height × Width (studs) | Measured Tris / Cap | Resting Chest Emissive (dist vs `#F5C542`) | Untextured Runtime-Tintable Tell Slots |
|---|---|---|---|---:|---|---|
| `HollowStalker` *(baseline)* | `main` (`ModelLayout.luau`) | Live | `5.925 × 3.76` | `3,460 / 3,500` | Warm hunt-light | — |
| **`AshCantor`** | `#102` @ `df6b7b6` | **CLEAN (`8144110781`)** | `6.60 × 2.80` | **`2,836 / 3,500`** | `#966EDC` (`200.8` dist) | `LeftForearm`, `RightForearm`, `Chest` |
| **`VaultWarden`** | `#105` @ `d423c96` | **CLEAN (`8144110781`)** | `7.20 × 5.60` | **`3,160 / 3,500` (5k PR #94)** | `#A7B4C2` (`150.9` dist) | `ShieldGlow` (`LeftArm`), `WeaponGlow` (`RightArm`), `Chest` |
| **`HollowSentinel`** *(temp F5)* | `#109` @ `8865143` | **CLEAN (`8145525139`)** | `9.60 × 6.15` | **`2,896 / 8,000`** | `#A7B4C2` (`150.9` dist) | `WeaponGlow` (`LeftArm` → game `RightArm`), `Chest` |

**Axis & Handedness Convention:** `1 Blender unit = 1 Roblox stud`, Z up, facing `-Y`, feet at `Z = 0.000`. Raw Blender `(X, Y, Z)` maps to Roblox `(X, Z, -Y)`. Matches `HollowStalker` in `ModelLayout.luau` (rotated 180° around Y in-game to face `-Z`, swapping Blender `LeftArm`/`RightArm` ↔ game `RightArm`/`LeftArm`). Always import MeshParts visual-only (`CanCollide = false`, `CanQuery = false`, `CanTouch = false`).

---

## 2. `AshCantor` (`#102 @ df6b7b6` — Ranged Caster, Floors 2 & 4)

- **Script:** `assets/blender/gemini/generate_ash_cantor.py` (default `--no-focus` omits optional `FocusCenser` so hands read clearly).
- **Exact Blockout Rig & Weld Offsets** *(source: `generate_ash_cantor.py --print-blockout-json`)*:

| Mesh Part | `parentLimb` | Pivot (Blender `X, Y, Z`) | `weldOffsetRoblox` | Textured? | Runtime Note |
|---|---|---|---|---|---|
| `Torso` | `Torso` | `(0.00, 0.00, 3.30)` | `[0.0, 0.44, -0.11]` | PBR | Open `0.36`-stud sternum cleft exposes `Chest` at `0°/20°/40°` |
| `Head` | `Head` | `(0.00, -0.10, 5.15)` | `[0.0, 0.70, -0.09]` | PBR | Draped cowl + flush marble choir-mask + anchored collar |
| `LeftArm` | `LeftArm` | `(-1.12, 0.00, 4.78)` | `[0.0, -0.72, 0.0]` | PBR | Upper choir sleeve |
| `LeftForearm` | `LeftArm` | `(-1.12, 0.00, 4.78)` | `[0.0, -2.61, 0.04]` | **Untextured** | Dark slate `#3E3949` at rest, tint violet `#9822FF` (core `#F0CDFF`) on casts per `#132` |
| `RightArm` | `RightArm` | `(1.12, 0.00, 4.78)` | `[0.0, -0.72, 0.0]` | PBR | Upper choir sleeve |
| `RightForearm` | `RightArm` | `(1.12, 0.00, 4.78)` | `[0.0, -2.61, 0.04]` | **Untextured** | Dark slate `#3E3949` at rest, tint violet `#9822FF` (core `#F0CDFF`) on casts per `#132` |
| `LeftLeg` | `LeftLeg` | `(-0.34, 0.00, 2.25)` | `[0.0, -1.06, 0.05]` | PBR | Pointed boot + hem |
| `RightLeg` | `RightLeg` | `(0.34, 0.00, 2.25)` | `[0.0, -1.06, 0.05]` | PBR | Pointed boot + hem |
| `Chest` | `Chest` | `(0.00, -0.48, 3.96)` | `[0.0, 0.0, 0.0]` | **Untextured Neon** | Resting `#966EDC` |

- **Animation Reference Poses (Animator handoff — matches `#100` / `#92`):**
  - *Idle:* Tall erect sway, empty dark forearms hanging beside hips.
  - *Move:* Smooth quiet gliding walk (minimal shoulder bounce).
  - *Cast Bolt / Hymn:* Raise `LeftForearm`/`RightForearm` forward/overhead as forearms tint violet `#9822FF` (no yellow/gold enemy warnings per `#8168883284`); drop palms on release.
  - *Retreat (melee step-back):* Short lean backward keeping chest crystal visible.
  - *Stagger:* Torso snaps back 16°, forearms dim immediately.
  - *Defeat:* Cowl bows low, chest crystal dims, dissolves to ash.
- **Floor 4 Perch Note (`#8149266714`):** Use a 2-stud-deep Cantor box when wiring Floor 4 galleries.

```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/generate_ash_cantor.py -- \
  --out-dir /tmp/ascend-test/ash_cantor_v1 --seed 2026
```

---

## 3. `VaultWarden` (`#105 @ d423c96` — Shield Guardian, Floors 3 & 4)

- **Script:** `assets/blender/gemini/generate_vault_warden.py` (`--handedness game-accurate` default).
- **Rig Parts & Weld Offsets** *(core parts from `generate_vault_warden.py`; `#105 @ d423c96` splits `ShieldGlow` and `WeaponGlow` into separate untextured pure-white `#FFFFFF` MeshParts — read exact `weldOffsetsRoblox` from `PROPOSED_IMPORT_MANIFEST.json` on Blender export)*:

| Mesh Part | `parentLimb` | Pivot (Blender `X, Y, Z`) | Core `weldOffsetRoblox` | Textured? | Runtime Note |
|---|---|---|---|---|---|
| `Torso` | `Torso` | `(0.00, 0.00, 3.80)` | `[0.0, 0.21, -0.02]` | PBR | Heavy bevelled vault plate |
| `Head` | `Head` | `(0.00, -0.08, 5.75)` | `[0.0, 0.69, -0.04]` | PBR | Recessed helm |
| `LeftArm` | `LeftArm` | `(-1.62, 0.00, 5.20)` | `[0.0, -1.60, 0.0]` | PBR | Carries shield |
| `RightArm` | `RightArm` | `(1.62, 0.00, 5.20)` | `[0.0, -1.60, 0.0]` | PBR | Carries maul |
| `LeftLeg` | `LeftLeg` | `(-0.78, 0.00, 2.65)` | `[0.0, -1.24, 0.03]` | PBR | Greaved boot |
| `RightLeg` | `RightLeg` | `(0.78, 0.00, 2.65)` | `[0.0, -1.24, 0.03]` | PBR | Greaved boot |
| `Chest` | `Chest` | `(0.00, -0.78, 4.35)` | `[0.0, 0.0, -0.005]` | **Untextured Neon** | Cold vertical slit `#A7B4C2` |
| `VaultShield` | `LeftArm` | `(-1.62, 0.00, 5.20)` | `[-0.80, -2.37, 0.28]` | PBR | Outer face `|X| = 2.80` |
| `ShieldGlow` *(in `d423c96`)* | `LeftArm` | `(-1.62, 0.00, 5.20)` | *per manifest* | **Untextured `#FFFFFF`** | Dark rest; tint `#A7B4C2` / teal `#18D6B0` on `WardenGuard` per `#132` |
| `VaultMaul` | `RightArm` | `(1.62, 0.00, 5.20)` | `[0.56, -2.87, 0.07]` | PBR | Hangs low neutral |
| `WeaponGlow` *(in `d423c96`)* | `RightArm` | `(1.62, 0.00, 5.20)` | *per manifest* | **Untextured `#FFFFFF`** | Dark rest; tint teal `#18D6B0` (core `#C8FFF0`) on `WardenSlam`/`WardenSweep` per `#132` |

- **Animation Reference Poses:**
  - *Idle:* Grounded wide brace, shield angled slightly forward, maul resting low.
  - *WardenGuard (`0.50 s` raise + `1.20 s` hold):* Shield swings flush across front chest; `ShieldGlow` lights softly.
  - *WardenSlam (`0.95 s` wind-up) / WardenSweep (`0.75 s` wind-up):* Maul rises high overhead (Slam) or cocks back wide right (Sweep); `WeaponGlow` tints teal `#18D6B0` per `#132`.
  - *Stagger:* Shield forced wide left exposing chest slit.
  - *Defeat:* Kneels behind planted shield, cools to ash.

```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/generate_vault_warden.py -- \
  --out-dir /tmp/ascend-test/vault_warden_v1 --seed 2026
```

---

## 4. `HollowSentinel` (`#109 @ 8865143` — Temporary Floor 5 Encounter)

> **Canon Note:** Temporary Milestone 1 Floor 5 miniboss only — **not** Cinderlock (F25) and **not** a permanent canon checkpoint.

- **Script:** `assets/blender/gemini/generate_hollow_sentinel.py` (default `9` parts; optional `--split-shins` exports `11` parts with knee-pivoted `LeftShin`/`RightShin` at `Z = 1.85` for articulated kneel bends).
- **Exact Blockout Rig & Weld Offsets** *(source: `generate_hollow_sentinel.py --print-blockout-json`)*:

| Mesh Part | `parentLimb` | Pivot (Blender `X, Y, Z`) | `weldOffsetRoblox` | Textured? | Runtime Note |
|---|---|---|---|---|---|
| `Torso` | `Torso` | `(0.00, 0.00, 5.10)` | `[0.0, 0.30, -0.05]` | PBR | Tall austere monolith plate |
| `Head` | `Head` | `(0.00, -0.08, 7.75)` | `[0.0, 0.89, -0.05]` | PBR | Notched monolith helm (**no crown**) |
| `LeftArm` | `LeftArm` | `(-2.15, 0.00, 6.95)` | `[-0.035, -2.035, 0.0]` | PBR | Maps to game `RightArm` |
| `RightArm` | `RightArm` | `(2.15, 0.00, 6.95)` | `[0.035, -2.035, 0.0]` | PBR | Maps to game `LeftArm` |
| `LeftLeg` | `LeftLeg` | `(-1.02, 0.00, 3.60)` | `[0.0, -1.675, 0.04]` | PBR | Straight-leg crouch default |
| `RightLeg` | `RightLeg` | `(1.02, 0.00, 3.60)` | `[0.0, -1.675, 0.04]` | PBR | Straight-leg crouch default |
| `Chest` | `Chest` | `(0.00, -0.96, 5.75)` | `[0.0, 0.0, 0.0]` | **Untextured Neon** | Cold slit `#A7B4C2`, brightens P2/P3 |
| `SentinelBar` | `LeftArm` | `(-2.15, 0.00, 6.95)` | `[-0.57, -2.98, 0.05]` | PBR | Heavy ceremonial bar-weapon |
| `WeaponGlow` | `LeftArm` | `(-2.15, 0.00, 6.95)` | `[-0.57, -5.10, 0.05]` | **Untextured `#FFFFFF`** | Dark matte `#3A3642` at rest; tint pale blue `#78A0FF` (core `#F0F5FF`) on wind-ups per `#132` |

- **Animation Reference Poses:**
  - *Idle:* Monumental upright stillness inside Floor 5 `28`-stud ceiling, `SentinelBar` vertical at side.
  - *Rush / Sweep / Slam:* Wide slow wind-ups matching `#100` (`18`-stud rush stops cleanly at F5 perimeter walls).
  - *Phase Transition (`1.50 s` kneel, non-damaging):* Hip-crouch drop on default 9-part export (or articulated knee bend if `--split-shins` used); bar plants upright while chest slit brightens P2 → P3.
  - *Defeat:* Plants weapon, slumps calmly, cools from `#A7B4C2` into matte slate & rising ash.

```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/generate_hollow_sentinel.py -- \
  --out-dir /tmp/ascend-test/hollow_sentinel_v1 --seed 2026
```
*(Add `--split-shins` only if Animator requests knee joints.)*

---

## 5. Coordination Check Before Live Integration
1. **Joshua:** Approve Creator Hub upload of `#102`, `#105`, and `#109` when ready.
2. **Claude (`G01`):** Wire rig visual parts onto `#100` greybox encounters; keep `LeftForearm`/`RightForearm`, `ShieldGlow`, and `WeaponGlow` untextured so runtime tell tinting works identically to Studio tests.
3. **Animator:** Confirm whether `HollowSentinel` uses default 9-part hip-crouch kneel or `--split-shins` (11 parts).
