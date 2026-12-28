# ART-07 Batch 1 — Procedural Enemy Generators (`CinderHound`, `BrazierAcolyte`, `IroncladFlayer`)

> **STATUS: EXECUTABLE BLENDER 4.x/5.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Blender is not installed on the authoring Mac (`blender` CLI and `/Applications/Blender.app` absent).
> Offline plain-Python AST, PNG, rig pivot, budget, and `tellGold` checks have passed; **no `.blend`, `.glb`, or renders have been generated yet.**
> Zero Creator Hub uploads, zero combat mechanics/hitboxes, zero production wiring.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-batch1-enemies` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_batch1_enemies.py`
  - `assets/blender/gemini/validate_art07_batch1.py`
  - `docs/art/gemini/ART07_BATCH1_ENEMIES.md`

---

## 1. Included Enemies (3 Sharply Contrasting Silhouettes)

| Enemy | Archetype | Floors *(proposed)* | Size (H × Footprint) | Envelope Cap | Packed Textures | Resting Chest Color (RGB dist vs `#F5C542`) | Tell Glow Mesh (untextured `#FFFFFF`) |
|---|---|---|---|---:|---:|---|---|
| **`CinderHound`** | Mobile skirmisher (quadruped) | F6–F12 | `3.40 × 1.90W × 5.40L` | `2,580 / 3,500` | 4 × 256×256 PNG | `#B8491C` (`143.3`) | `JawGlow` (`parentLimb = Head`) |
| **`BrazierAcolyte`** | Support (yoked twin braziers) | F8–F16 | `6.80 × 4.60W yoke` | `3,164 / 3,500` | 4 × 256×256 PNG | `#8F62C8` (`195.3`) | `BrazierGlow` (`parentLimb = Torso`) |
| **`IroncladFlayer`** | Floor 10 Elite (twin flails) | F10 / F18 | `8.20 × 5.20W` | `3,876 / 4,500` | 4 × 256×256 PNG | `#B8491C` (`143.3`) | `FlailGlow` (`parentLimb = Torso`) |

All three stay completely distinct from `HollowStalker` (`5.925`), `AshCantor` (`6.60`), `VaultWarden` (`7.20`), and `HollowSentinel` (`9.60`).

---

## 2. Verification & Headless Blender 5.3.1 Commands

### Offline validation (plain Python 3 — run & PASS on authoring Mac)
```sh
python3 assets/blender/gemini/validate_art07_batch1.py
python3 assets/blender/gemini/art07_batch1_enemies.py --enemy all --print-blockout-json
```

### Headless Blender 5.3.1 build (run by authorized operator with Blender)
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_batch1_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_batch1 --seed 2026
```

Each enemy writes:
- `<enemy_id>/exports/<enemy_id>.blend` (with packed 256×256 textures)
- `<enemy_id>/exports/<enemy_id>.glb` (Y-up, transforms applied, materials exported)
- `<enemy_id>/textures/<enemy_id>_{main,trim}_{albedo,roughness}.png`
- `<enemy_id>/PROPOSED_IMPORT_MANIFEST.json` (`measuredTriangles`, `measuredFeetMinZ`, Blender & Roblox `(X, Z, -Y)` pivots, `parentLimb`, `weldOffsetsRoblox`, `animationPoses`)

---

## 3. Isolated Roblox Studio Test Checklist (No Uploads / No Wiring)

1. Confirm `.blend`/`.glb` build cleanly in Blender 5.3.1 with `measuredFeetMinZ == 0.0`, zero floating/inside-out parts, and measured triangles under `3,500` (`4,500` for `IroncladFlayer`).
2. Import into a disposable test place as visual-only MeshParts (`CanCollide = false`, `CanQuery = false`, `CanTouch = false`).
3. Leave `Chest` (`Enum.Material.Neon`, resting hex from table above) and tell slots (`JawGlow`, `BrazierGlow`, `FlailGlow`) strictly **untextured** for whole-part runtime color tinting.
4. Check silhouette contrast at 30-stud camera distance alongside `HollowStalker`, `AshCantor`, `VaultWarden`, and `HollowSentinel`.
5. Wait for Joshua's explicit approval before any Creator Hub upload, combat design lock, Animator clip creation, or live wiring.
