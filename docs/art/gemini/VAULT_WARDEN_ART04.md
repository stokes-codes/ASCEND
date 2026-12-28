# ART-04 (Wave 2A) — VaultWarden Blender 4.x Procedural Generator

> **STATUS: EXECUTABLE BLENDER 4.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Blender is not installed on the authoring Mac (`blender` CLI and `/Applications/Blender.app` absent).
> No `.blend`, `.glb`, `.fbx`, baked PBR PNGs, or render previews have been generated or claimed.
> Provisional asset generator only until Blender 4.x execution, Claude/Astra review, and owner approval.

- **Owner:** ASCEND Gemini (`ART-04`)
- **Branch:** `feature/gemini-blender-art04-warden` (updated with `main` @ `71ddd7d`)
- **Owner-Reviewed Silhouette Preserved (`8142471324`):** Exact silhouette, proportions, layered armor, slab shield, vault-maul, and cold chest slit unchanged (`3,072` measured tris in Blender 5.3.1).
- **Pre-Studio Engineering Fixes (`8142364873`):** `WeaponGlow` and `ShieldGlow` are now **separate untextured MeshParts** (`11` parts split / `9` parts with `--merge-equipment`) and **dark matte (`#3A3642`, zero emission) at rest** so gold is strictly reserved for active attack tells, with default `--handedness game-accurate` (`VaultShield` + `ShieldGlow` → game `LeftArm`; `VaultMaul` + `WeaponGlow` → game `RightArm`).
- **Isolated paths:** `assets/blender/gemini/generate_vault_warden.py`, `assets/blender/gemini/validate_vault_warden.py`, `docs/art/gemini/VAULT_WARDEN_ART04.md` (zero overlap with PR #102 AshCantor, PR #103 Muted Nave, PR #85, PR #100, PR #101, or VFX PRs `#95`/`#97`/`#98`).
- **References:** PR #94 (`docs/visual-reference/ENEMY_ARCHETYPES.md`), PR #92 (`ENEMY_IDENTITIES_AND_BOSS_BEATS.md`), PR #100 (`FutureTuning.luau`), and Claude's ART-03 7-part enemy rig contract.

---

## 1. VaultWarden Blockout Measurements, Pivots & Budget Proof

- **Units & Orientation:** `1 Blender unit = 1 Roblox stud`, Z up, facing `-Y`, feet resting cleanly at `Z = 0.000`, transforms applied (`scale = 1`, `rotation = 0`). Roblox axes from Blender: `(X, Z, -Y)`.
- **Scale Comparison:**
  - **HollowStalker v2.1 (live baseline):** `5.925` studs tall × `3.76` studs wide (`3,460 / 3,500` tris).
  - **AshCantor v1 (PR #102 proposed):** `6.60` studs tall × `2.80` studs wide (`~3,254–3,394` tris).
  - **VaultWarden v1 (this PR, proposed):** **`7.20` studs tall × `5.60` studs wide** (including rectangular slab shield on left arm & blunt vault-maul on right arm; widest regular enemy, smaller than Floor 5 HollowSentinel).
- **Triangle Budget:** **`~3,468` planned tris** across `9` rigid parts (`7` core + `VaultShield` + `VaultMaul`) — stays **under both the `3,500` Stalker baseline AND PR #94's `5,000` VaultWarden proposal** (and `<= 10` parts).

| Mesh Name | Parent Limb | Pivot (Blender X, Y, Z) | Planned Bounds Min → Max (Blender) | Planned Weld Offset (Roblox X, Y, Z) | Target Tris | Textured / Glow |
|---|---|---|---|---|---:|---|
| `Torso` | `Torso` | `(0.00, 0.00, 3.80)` | `(-1.52, -0.84, 2.10)` → `(1.52, 0.88, 5.92)` | `(0.00, 0.21, -0.02)` | ~980 | PBR (`Body`/`Plate`/`PlateDark`/`ShieldRim`) |
| `Head` | `Head` | `(0.00, -0.08, 5.75)` | `(-0.62, -0.72, 5.68)` → `(0.62, 0.64, 7.20)` | `(0.00, 0.69, -0.04)` | ~340 | PBR (`Plate`/`PlateDark`/`ShieldRim`/`Body`) |
| `LeftArm` | `LeftArm` | `(-1.62, 0.00, 5.20)` | `(-2.12, -0.52, 1.55)` → `(-1.12, 0.52, 5.65)` | `(0.00, -1.60, 0.00)` | ~440 | PBR (`Plate`/`PlateDark`/`ShieldRim`/`Body`) |
| `RightArm` | `RightArm` | `(1.62, 0.00, 5.20)` | `(1.12, -0.52, 1.55)` → `(2.12, 0.52, 5.65)` | `(0.00, -1.60, 0.00)` | ~440 | PBR (`Plate`/`PlateDark`/`ShieldRim`/`Body`) |
| `LeftLeg` | `LeftLeg` | `(-0.78, 0.00, 2.65)` | `(-1.32, -0.62, 0.00)` → `(-0.24, 0.56, 2.82)` | `(0.00, -1.24, 0.03)` | ~380 | PBR (`Plate`/`PlateDark`/`ShieldRim`/`Body`) |
| `RightLeg` | `RightLeg` | `(0.78, 0.00, 2.65)` | `(0.24, -0.62, 0.00)` → `(1.32, 0.56, 2.82)` | `(0.00, -1.24, 0.03)` | ~380 | PBR (`Plate`/`PlateDark`/`ShieldRim`/`Body`) |
| `Chest` | `Chest` | `(0.00, -0.78, 4.35)` | `(-0.09, -0.82, 3.87)` → `(0.09, -0.73, 4.83)` | `(0.00, 0.00, -0.005)` | ~48 | **Untextured Neon** (`#A7B4C2` cold slit) |
| `VaultShield` | `LeftArm` | `(-1.62, 0.00, 5.20)` | `(-2.80, -1.16, 0.88)` → `(-2.04, 0.60, 4.78)` | `(-0.80, -2.37, 0.28)` | ~240 | PBR (`ShieldFace`/`ShieldRim`) + `ShieldGlow` |
| `VaultMaul` | `RightArm` | `(1.62, 0.00, 5.20)` | `(1.56, -0.76, 0.08)` → `(2.80, 0.62, 4.58)` | `(0.56, -2.87, 0.07)` | ~220 | PBR (`Plate`/`ShieldRim`) + `WeaponGlow` |

*(Pass `--merge-equipment` to bake `VaultShield` into `LeftArm` and `VaultMaul` into `RightArm` for a strict 7-mesh export if preferred.)*

### Silhouette & Combat Animation Clearance
- **`WardenGuard` (0.50 s raise + 1.20 s hold):** `VaultShield` sits on the outer-left forearm (`X ∈ [-2.80, -2.04]`, `Z ∈ [0.88, 4.78]`), completely clear of the torso (`X ∈ [-1.52, 1.52]`) in neutral pose so rotating `LeftArm` forward/inward covers the cold chest slit cleanly without clipping or hiding the rectangular ground guard cue.
- **`WardenSlam` (0.95 s) & `WardenSweep` (0.75 s):** `VaultMaul` rests low at `Z = 0.08..4.58` with lighter `#8A8178` metal rim flanges for mobile readability and a dedicated untextured `WeaponGlow` collar slot for wind-up tinting.
- **Immovable Stance:** Wide hip pivots (`±0.78` vs Stalker `±0.43`) and flat armored sabatons at `Z = 0.0` visually reinforce that a valid Parry negates damage without staggering the Warden.

---

## 2. Headless Blender 4.x Commands & Offline Validation

### Offline spec & syntax validation (plain Python 3 — no Blender needed)
```sh
python3 assets/blender/gemini/validate_vault_warden.py
python3 assets/blender/gemini/generate_vault_warden.py --print-blockout-json
```

### Pass 1: Geometry-only `.blend` + `.glb` + manifest (low-memory 8 GB Mac sequence)
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/generate_vault_warden.py -- \
  --out-dir /tmp/ascend-test/vault_warden_v1 \
  --seed 2026
```

### Pass 2 (optional, only after Pass 1 geometry verifies cleanly): PBR bake + renders + FBX
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/generate_vault_warden.py -- \
  --out-dir /tmp/ascend-test/vault_warden_v1 \
  --seed 2026 \
  --bake-textures \
  --render \
  --export-fbx
```
*(Add `--merge-equipment` for strict 7-mesh export or `--handedness blender-raw` if Studio skips the 180° Y-turn.)*

### Expected Output Paths under `--out-dir`
- `exports/vault_warden_v1.blend`
- `exports/vault_warden_v1.glb` (Roblox-preferred Y-up GLB, transforms applied)
- `exports/vault_warden_v1_Chest.glb` (standalone untextured Neon chest slit)
- `exports/vault_warden_v1.fbx` (when `--export-fbx` is passed)
- `textures/vault_warden_v1_{Color,Normal,Roughness,Metalness}.png` (1024×1024, OpenGL `+Y` normal)
- `renders/vault_warden_v1_{front,side,back,three_quarter,scale_comparison}.png`
- `PROPOSED_IMPORT_MANIFEST.json` (measured triangles, Blender & Roblox `(X, Z, -Y)` pivots, bounding boxes, `parentLimb`, and `weldOffsetsRoblox`)

---

## 3. Isolated Roblox Studio Import Checklist (No Production Wiring / No Uploads)

1. Confirm Blender 4.x availability first; run in a disposable workspace/output directory.
2. Verify `PROPOSED_IMPORT_MANIFEST.json` shows `feetMinZ == 0.0`, measured triangles `<= 3,500` (Stalker baseline) / `<= 5,000` (PR #94 cap), and clean `parentLimb` entries.
3. Import `vault_warden_v1.glb` at scale `1.0` into an isolated test place as visual-only MeshParts (`CanCollide = false`, `CanQuery = false`, `CanTouch = false`).
4. Apply `SurfaceAppearance` (`Color`, `Normal`, `Roughness`, `Metalness`, `AlphaMode = Opaque`) to body/armor/equipment meshes only; leave `Chest` untextured with `Material = Enum.Material.Neon` and resting `#A7B4C2` (and keep `ShieldGlow`/`WeaponGlow` untextured for runtime tinting).
5. Weld each mesh to server-owned greybox limbs using `weldOffsetsRoblox`; verify scale (`7.20 × 5.60`) against HollowStalker & AshCantor, Guard arm raise clearance, Slam/Sweep silhouette readability, and mobile frame cost.
6. No Roblox Creator Hub uploads or live wiring until owner (`@stokes-codes`) approval.
