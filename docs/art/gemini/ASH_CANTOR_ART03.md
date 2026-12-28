# ART-03 — AshCantor Blender 4.x Procedural Generator (P0, Reconciled with Claude & Astra C25)

> **STATUS: EXECUTABLE BLENDER PYTHON SCRIPTS — UNTESTED IN BLENDER.**
> Blender is not installed on the authoring Mac (`blender` CLI and `/Applications/Blender.app` absent).
> No `.blend`, `.glb`, `.fbx`, baked texture PNGs, or render previews have been generated or committed yet.
> Run the low-memory geometry-first command below on a Blender 4.x host before running optional bake/render passes.

- **Owner:** ASCEND Gemini (`ART-03` / `ART-04`)
- **Branch:** `feature/gemini-blender-art03` (updated with `main` @ `71ddd7d`)
- **Isolated paths:** `assets/blender/gemini/common.py`, `assets/blender/gemini/generate_ash_cantor.py`, `assets/blender/gemini/validate_scripts.py`, `docs/art/gemini/ASH_CANTOR_ART03.md`
- **Reconciliation Updates (C25 / Claude `8141947381` & `8142100618` / Astra `8141903875` & `8142049629`):**
  1. **Separate untextured tintable forearms:** Split `LeftForearm` (`parentLimb = "LeftArm"`) and `RightForearm` (`parentLimb = "RightArm"`) into dedicated MeshParts matching `Stalker_LeftForearm` / `Stalker_RightForearm` in `ModelLayout.luau` so runtime code can recolor the casting forearms pale-gold without tinting the upper sleeves.
  2. **Empty open palms by default (`--no-focus` default):** Supports both-hand `CantorBolt` and `CantorHymn` poses; optional `--with-focus` adds `FocusCenser` with `--focus-hand game-right` (Blender `LeftArm`, swapped by `ModelLayout.luau`'s 180° Y-turn) or `game-left` (Blender `RightArm`).
  3. **AST-based Blender 4.x guard:** `validate_scripts.py` now inspects generator AST `ast.Attribute` nodes only (skipping `validate_*.py`), eliminating false positives when combined with sibling validators.

---

## 1. AshCantor Blockout Measurements & Pivots

- **Units & Orientation:** `1 Blender unit = 1 Roblox stud`, Z up, facing `-Y`, feet resting at `Z = 0.000`, transforms applied (`scale = 1`, `rotation = 0`). Matches `HollowStalker` in `ModelLayout.luau` (turned 180° around Y in-game to face `-Z`, swapping Blender `LeftArm`/`RightArm`).
- **Scale & Budget:** `6.60` studs tall × `~2.80` studs shoulder width (`3,254` planned tris default / `3,394` with optional `FocusCenser` — **under `3,500` cap**).

| Mesh Name | Parent Limb | Pivot (Blender X, Y, Z) | Planned Bounds Min → Max (Blender) | Target Tris | Textured / Glow |
|---|---|---|---|---:|---|
| `Torso` | `Torso` | `(0.00, 0.00, 3.30)` | `(-1.08, -0.58, 1.65)` → `(1.08, 0.68, 5.45)` | ~1,050 | PBR (`Robe`/`Body`/`Collar`) |
| `Head` | `Head` | `(0.00, -0.14, 5.15)` | `(-0.54, -0.64, 5.12)` → `(0.54, 0.56, 6.60)` | ~460 | PBR (`Body`/`Collar`/`Robe`) |
| `LeftArm` | `LeftArm` | `(-1.12, 0.00, 4.78)` | `(-1.44, -0.34, 3.08)` → `(-0.82, 0.32, 5.02)` | ~260 | PBR upper choir sleeve |
| `LeftForearm` | `LeftArm` | `(-1.12, 0.00, 4.78)` | `(-1.32, -0.24, 1.12)` → `(-0.92, 0.16, 3.22)` | ~260 | **Untextured** tintable casting forearm/hand |
| `RightArm` | `RightArm` | `(1.12, 0.00, 4.78)` | `(0.82, -0.34, 3.08)` → `(1.44, 0.32, 5.02)` | ~260 | PBR upper choir sleeve |
| `RightForearm` | `RightArm` | `(1.12, 0.00, 4.78)` | `(0.92, -0.24, 1.12)` → `(1.32, 0.16, 3.22)` | ~260 | **Untextured** tintable casting forearm/hand |
| `LeftLeg` | `LeftLeg` | `(-0.34, 0.00, 2.25)` | `(-0.60, -0.38, 0.00)` → `(-0.08, 0.34, 2.38)` | ~320 | PBR (`Robe`/`Body`) |
| `RightLeg` | `RightLeg` | `(0.34, 0.00, 2.25)` | `(0.08, -0.38, 0.00)` → `(0.60, 0.34, 2.38)` | ~320 | PBR (`Robe`/`Body`) |
| `Chest` | `Chest` | `(0.00, -0.34, 3.92)` | `(-0.10, -0.39, 3.66)` → `(0.10, -0.29, 4.18)` | ~64 | **Untextured Neon** (`#966EDC`) |
| `FocusCenser` *(optional `--with-focus`)* | `LeftArm` (`game-right`) | `(-1.12, 0.00, 4.78)` | `(-1.38, -0.48, 0.92)` → `(-0.94, -0.04, 1.72)` | ~140 | Iron cage + **Untextured Neon** core |

---

## 2. Headless Blender 4.x Commands (Low-Memory Sequence for 8 GB Mac)

### Offline validation (plain Python 3 — no Blender needed)
```sh
python3 assets/blender/gemini/validate_scripts.py
python3 assets/blender/gemini/generate_ash_cantor.py --print-blockout-json
```

### Pass 1: Geometry-only `.blend` + `.glb` + manifest (minimal RAM, no bake/render)
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/generate_ash_cantor.py -- \
  --out-dir /tmp/ascend-test/ash_cantor_v1 \
  --seed 2026
```

### Pass 2 (optional, only after Pass 1 geometry & pivots verify cleanly): PBR bake + renders + FBX
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/generate_ash_cantor.py -- \
  --out-dir /tmp/ascend-test/ash_cantor_v1 \
  --seed 2026 \
  --bake-textures \
  --render \
  --export-fbx
```

---

## 3. Isolated Roblox Studio Import Checklist (Close Blender Before Opening Studio)

1. Verify `PROPOSED_IMPORT_MANIFEST.json` with `python3 tests/c25/stage.py /tmp/ascend-test/ash_cantor_v1/PROPOSED_IMPORT_MANIFEST.json`.
2. Import `exports/ash_cantor_v1.glb` at scale `1.0` as visual-only MeshParts (`CanCollide = false`, `CanQuery = false`, `CanTouch = false`).
3. Apply `SurfaceAppearance` (`Color`, `Normal`, `Roughness`, `Metalness`, `AlphaMode = Opaque`) to `Torso`, `Head`, `LeftArm`, `RightArm`, `LeftLeg`, `RightLeg` only.
4. Leave `LeftForearm`, `RightForearm`, and `Chest` untextured so `CantorSkin` can tint forearms pale-gold during casts and pulse `Chest` (`Enum.Material.Neon`, `#966EDC`) cleanly.
5. Weld via `weldOffsetsRoblox`; no Creator Hub upload or live wiring without owner approval.
