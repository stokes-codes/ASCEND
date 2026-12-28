# ART-03 — AshCantor Blender 4.x Procedural Generator (P0)

> **STATUS: EXECUTABLE BLENDER PYTHON SCRIPTS — UNTESTED IN BLENDER.**
> Blender is not installed on the authoring Mac (`blender` CLI and `/Applications/Blender.app` absent).
> No `.blend`, `.glb`, `.fbx`, baked texture PNGs, or render previews have been generated or committed yet.
> Run the exact headless command below on a Blender 4.x host to produce, validate, bake, render, and export all artifacts.

- **Owner:** ASCEND Gemini (`ART-03` / `VFX-01`)
- **Branch:** `feature/gemini-blender-art03` (base `main` @ `c0f07c2`)
- **Isolated paths:** `assets/blender/gemini/` and `docs/art/gemini/` only (zero edits to existing `assets/blender/*`, `assets/blender/IMPORT_MANIFEST.json`, or `src/`).
- **References:** `assets/blender/IMPORT_MANIFEST.json`, `src/client/Art/StalkerSkin.luau`, Claude's ART-03 rig handoff (Issue #7), Spencer's Grok PR #94 (`docs/visual-reference/ENEMY_ARCHETYPES.md`), STORY-01 PR #92 (`ENEMY_IDENTITIES_AND_BOSS_BEATS.md`).

---

## 1. AshCantor Blockout Measurements & Pivots (for Claude & Animator Review)

- **Units & Orientation:** `1 Blender unit = 1 Roblox stud`, Z up, facing `-Y`, feet resting at `Z = 0.000`, transforms applied (`scale = 1`, `rotation = 0`). Roblox axes from Blender: `(X, Z, -Y)`.
- **Scale comparison vs. HollowStalker v2.1:**
  - **HollowStalker v2.1:** `5.925` studs tall × `3.76` studs wide, `3,460 / 3,500` tris.
  - **AshCantor v1 (proposed):** `6.60` studs tall × `~2.80` studs shoulder width (taller and noticeably narrower per PR #94), target **`~3,254` tris** without focus / **`~3,394` tris** with optional `FocusCenser` (**under `3,500` budget**).

| Mesh Name | Parent Limb | Pivot (Blender X, Y, Z) | Planned Bounds Min → Max (Blender) | Planned Weld Offset (Roblox X, Y, Z) | Target Tris | Textured / Glow |
|---|---|---|---|---|---:|---|
| `Torso` | `Torso` | `(0.00, 0.00, 3.30)` | `(-1.08, -0.58, 1.65)` → `(1.08, 0.68, 5.45)` | `(0.00, 0.25, -0.05)` | ~1,050 | PBR (`Robe`/`Body`/`Collar`) |
| `Head` | `Head` | `(0.00, -0.14, 5.15)` | `(-0.54, -0.64, 5.12)` → `(0.54, 0.56, 6.60)` | `(0.00, 0.71, -0.10)` | ~460 | PBR (`Body`/`Collar`/`Robe`) |
| `LeftArm` | `LeftArm` | `(-1.12, 0.00, 4.78)` | `(-1.44, -0.36, 1.12)` → `(-0.82, 0.34, 5.02)` | `(-0.01, -1.71, 0.01)` | ~520 | PBR + `ForearmGlow` slot |
| `RightArm` | `RightArm` | `(1.12, 0.00, 4.78)` | `(0.82, -0.36, 1.12)` → `(1.44, 0.34, 5.02)` | `(0.01, -1.71, 0.01)` | ~520 | PBR + `ForearmGlow` slot |
| `LeftLeg` | `LeftLeg` | `(-0.34, 0.00, 2.25)` | `(-0.60, -0.38, 0.00)` → `(-0.08, 0.34, 2.38)` | `(0.00, -1.06, 0.02)` | ~320 | PBR (`Robe`/`Body`) |
| `RightLeg` | `RightLeg` | `(0.34, 0.00, 2.25)` | `(0.08, -0.38, 0.00)` → `(0.60, 0.34, 2.38)` | `(0.00, -1.06, 0.02)` | ~320 | PBR (`Robe`/`Body`) |
| `Chest` | `Chest` | `(0.00, -0.34, 3.92)` | `(-0.10, -0.39, 3.66)` → `(0.10, -0.29, 4.18)` | `(0.00, 0.00, 0.00)` | ~64 | **Untextured Neon** (`#966EDC`) |
| `FocusCenser` *(optional)* | `RightArm` | `(1.16, -0.26, 1.42)` | `(0.94, -0.48, 0.92)` → `(1.38, -0.04, 1.72)` | `(0.00, -0.10, 0.00)` | ~140 | Iron cage + **Untextured Neon** core |

- **Neutral pose:** Arms and legs hang straight down so `StalkerAnimator`-style top-pivot swings work without rest-pose distortion.
- **Casting readability (18–28 stud preferred range):** Tall flared cracked choir-collar (`#8E86A0` / `#A89F91`) separates silhouette from HollowStalker; elongated forearms carry a dedicated `ForearmGlow` slot so runtime code can tint them pale-gold during `CantorBolt` (0.70 s) and `CantorHymn` (1.00 s).
- **Focus toggle:** Pass `--no-focus` to generate the pure empty-palm PR #94 silhouette, or keep default `--with-focus` for the caged ash-focus lantern near the right hand.

---

## 2. How to Run (Headless Blender 4.x Operator Instructions)

### Offline spec & syntax validation (plain Python 3 — no Blender needed)
```sh
python3 assets/blender/gemini/validate_scripts.py
python3 assets/blender/gemini/generate_ash_cantor.py --print-blockout-json
```

### Full headless Blender 4.x generation, validation, bake, export & render
```sh
blender --background --python assets/blender/gemini/generate_ash_cantor.py -- \
  --out-dir assets/blender/gemini/ash_cantor_v1 \
  --seed 2026 \
  --bake-textures \
  --render \
  --export-fbx
```

Expected generated outputs (when run in Blender):
- `exports/ash_cantor_v1.blend`
- `exports/ash_cantor_v1.glb` (Roblox-preferred GLB, Y-up, transforms applied)
- `exports/ash_cantor_v1_Chest.glb` (standalone untextured Neon chest core)
- `exports/ash_cantor_v1.fbx` (when `--export-fbx` is passed)
- `textures/ash_cantor_v1_{Color,Normal,Roughness,Metalness}.png` (1024×1024, OpenGL `+Y` normal)
- `renders/ash_cantor_v1_{front,side,back,three_quarter,scale_comparison}.png`
- `PROPOSED_IMPORT_MANIFEST.json` (actual measured triangles, pivots, bounding boxes, and Roblox weld offsets)

---

## 3. Roblox Studio Import Checklist (After Owner Approval)

1. Import `ash_cantor_v1.glb` (scale `1.0`) as **visual-only** MeshParts (`CanCollide = false`, `CanQuery = false`, `CanTouch = false`, `CastShadow = true` optional on desktop).
2. Apply `SurfaceAppearance` (`Color`, `Normal`, `Roughness`, `Metalness`, `AlphaMode = Opaque`) to `Torso`, `Head`, `LeftArm`, `RightArm`, `LeftLeg`, `RightLeg`.
3. Do **not** attach `SurfaceAppearance` to `Chest` (or `FocusCenser` core); set `Material = Enum.Material.Neon` and resting color `#966EDC` so `CantorSkin` can dim/recolor freely.
4. Use the exact `weldOffsetsRoblox` from `PROPOSED_IMPORT_MANIFEST.json` when welding each mesh to its server-owned greybox limb (never alter server hitboxes or combat timing).
5. No Roblox Creator Hub upload without explicit owner (`@stokes-codes`) approval.
