# ASCEND Blender Slice 0 hero pack and v1 gothic kit

Art-only source drop for task **ART-02**. Joshua Stokes approved these Blender assets for commit so another bot can import them in Roblox Studio.

This folder is **not** mapped by `default.project.json`. Rojo currently syncs only `src/shared`, `src/server`, and `src/client`. `.gitignore` does not ignore these source files. No `.gitattributes` is present.

Machine-readable import data lives in [`IMPORT_MANIFEST.json`](IMPORT_MANIFEST.json). Per-asset Studio notes live in each pack `README-ROBLOX-IMPORT.txt` where the uploaded pack included one.

## Verification honesty

All preview images in this folder are **Blender Cycles renders only**. This drop does **not** include a Roblox Studio import, a Studio playtest, MeshId/TextureId uploads, or any runtime gameplay change.

## Shared import rules

- 1 Blender unit = 1 Roblox stud.
- Prefer `.glb` in Studio's 3D Importer and keep scale `1.0`.
- Convert Blender positions to Roblox with `(X, Z, -Y)`.
- Upload the four baked PNGs as Images when a pack provides them, then assign `SurfaceAppearance`:
  - `ColorMap` = `*_Color`
  - `NormalMap` = `*_Normal` (OpenGL tangent space, +Y up)
  - `RoughnessMap` = `*_Roughness`
  - `MetalnessMap` = `*_Metalness`
- Keep art meshes visual-only. Leave collision on the existing greybox parts. Do not change server combat, rewards, arena dimensions, spawn markers, or collision bounds.

## Packs

| Directory | Asset | Tris | Source README |
|---|---|---|---|
| [`stalker_v2_1/`](stalker_v2_1/) | HollowStalker v2.1 | 3,460 | yes |
| [`sanctuary_tower_gate_v1/`](sanctuary_tower_gate_v1/) | Sanctuary Tower Gate v1 | 2,342 | yes |
| [`keeper_npc_v1/`](keeper_npc_v1/) | Hooded Sanctuary Keeper v1 | 2,441 | yes |
| [`gothic_kit_v1/`](gothic_kit_v1/) | v1 Gothic Architectural Kit | 772 + 728 + 744 | **missing from uploaded zip** |

Obsolete `stalker_v1` is not included. No temporary `_*` or `*.blend1` files are present.

---

## HollowStalker v2.1

Lean high-detail prototype. Joshua's ART-01 lean-vs-chunky choice is still open.

Seven MeshParts, names preserved: `Torso`, `Head`, `LeftArm`, `RightArm`, `LeftLeg`, `RightLeg`, `Chest`.

Triangle counts: Torso 980, Head 602, LeftArm 466, RightArm 466, LeftLeg 430, RightLeg 430, Chest 86. Total **3,460**.

The Stalker faces `-Y` in Blender. Feet rest at `Z = 0` (lowest vertex `Z = 0.011`). The glowing chest object is named `Chest`.

### Pivots (Blender world, studs)

| Part | Pivot | Role |
|---|---|---|
| Torso | `(0.00, 0.00, 3.00)` | pelvis-spine root |
| Head | `(0.00, -0.20, 4.50)` | neck base |
| LeftArm | `(-1.45, 0.00, 4.10)` | shoulder joint |
| RightArm | `(1.45, 0.00, 4.10)` | shoulder joint |
| LeftLeg | `(-0.43, 0.00, 2.00)` | hip joint |
| RightLeg | `(0.43, 0.00, 2.00)` | hip joint |
| Chest | `(0.00, -0.34, 3.48)` | shard center |

### `StalkerBody.luau` weld offsets

`StalkerBody.luau` welds each greybox part by its **center**. These meshes use **joint** pivots. Offset = mesh center minus joint pivot, in Roblox axes `(X, Y up, Z)`:

| Part | Offset |
|---|---|
| Torso | `(0.000, 0.207, -0.076)` |
| Head | `(0.000, 0.701, -0.274)` |
| LeftArm | `(0.060, -1.341, 0.077)` |
| RightArm | `(-0.060, -1.341, 0.077)` |
| LeftLeg | `(0.030, -0.815, 0.051)` |
| RightLeg | `(-0.030, -0.815, 0.051)` |
| Chest | `(0.000, 0.000, -0.006)` |

Keep collision on the existing greybox parts or simple hulls.

### Materials and SurfaceAppearance

- `StalkerPBR` on the body, using the four baked maps.
- `Forearm` on forearm, gauntlet, and claw faces of `LeftArm` / `RightArm`. Same four maps. Own slot so code can tint or glow the forearms gold during the `StalkerSwipe` wind-up.
- `EmberEyes`: no texture. Studio `Material = Neon`, Color about `#FFB347`.
- `Chest` / `EmberCore`: no `SurfaceAppearance`. Studio `Material = Neon`, Color about `#FFB040` (or `#EBC86E` to match tell gold).

Apply `SurfaceAppearance` to `Torso`, `Head`, `LeftArm`, `RightArm`, `LeftLeg`, and `RightLeg`. `AlphaMode = Overlay` or `Opaque`. Leave `MeshPart.Color` white unless tinting forearms.

Files: `exports/stalker_v2_1.glb|.fbx|.blend`, `exports/stalker_v2_1_Chest.glb|.fbx`, four 1024×1024 PBR PNGs, two 1280×720 Cycles renders.

---

## Sanctuary Tower Gate v1

One mesh object `sanctuary_tower_gate_v1`. **2,342** triangles. Material slots `GateSlate` and `GateGold` share the same four maps.

Dimensions: **11.94 × 2.17 × 17.82** studs. Clear opening **6.50 × 10.95**. Local origin is bottom-center. Player-facing front is `-Y` in Blender.

Verified GLB bounds: X `[-5.970, 5.970]`, Y up `[0.000, 17.820]`, Z `[-1.050, 1.120]`.

Do **not** set `Material = Neon`. This gate is not a light source and must not read as a tell. `AlphaMode = Opaque`.

### Placement

Sanctuary origin is `(0, 100, 0)`. Place the mesh so its bottom-center pivot sits at origin `+ (0, 0, -19)`, facing south toward the spawn pad. Rotate 180 degrees about Y if the carved front faces the wall.

Keep the existing greybox `TowerGate` parts for collision. Either hide them with `Transparency = 1` while keeping `CanCollide = true`, or leave them as collision and parent this mesh as a non-colliding visual overlay (`CanCollide = false`, `CanQuery = false`, `CanTouch = false`). Do not change post size, lintel size, the clear opening, or collision bounds. The crown is decorative and must stay non-colliding.

---

## Hooded Sanctuary Keeper v1

Static visual prototype: no rig, no `ProximityPrompt`, no remotes, no gameplay logic. Joshua's ART-01 choice between the purple marker and a hooded Keeper is still open.

Meshes: `Keeper` (2,385 tris) and separate `LanternCore` (56 tris). Total **2,441**. Combined size **1.92 × 1.85 × 5.99** studs (`1.920 × 1.850 × 5.986`). Both origins are `(0, 0, 0)`. Faces `-Y` in Blender.

Fits inside the existing 2 × 6 × 2 purple Sanctuary Keeper marker.

`Keeper` uses `SurfaceAppearance` with the four maps. `LanternCore` can use the same maps, or skip them and use Neon. Optional glow colors: `#C3A2F0` or `#C9A06A`. Do not use bright combat-tell gold.

Do not upload an intermediate height bake. `textures/_keeper_npc_v1_Height.png` is not in this pack.

### Placement

Place the visual at origin `+ (-9, 0, -8)`, bottom-center on the floor, as a visual-only overlay for the purple marker whose center is origin `+ (-9, 3, -8)`. Do not change the marker's size, collision, or any gameplay binding. Rotate 180 degrees about Y if the model faces the wrong way. Turn collision off on the art meshes if the marker should keep its collision.

---

## v1 Gothic Architectural Kit

The uploaded zip contained:

- `gothic_pillar_v1` — 772 tris
- `gothic_brazier_v1` — 728 tris
- `gothic_arch_bay_v1` — 744 tris
- `gothic_kit_v1.blend`
- `gothic_kit_preview.png`
- per-piece `.glb` / `.fbx` / `.blend`

It did **not** contain `README-ROBLOX-IMPORT.txt`, baked PBR PNGs, or a sheet render. Obsolete `stalker_v1` is excluded.

GLB measurements (Y-up studs, identity node transforms):

| Piece | Size | Material slots |
|---|---|---|
| `gothic_pillar_v1` | `6.00 × 4.50 × 6.00` | `WeatheredSlate`, `CarvedTrimStone`, `CorrodedIron` |
| `gothic_brazier_v1` | `3.1555 × 3.50 × 2.7317` | `WeatheredSlate`, `CorrodedIron`, `EmberCoals` |
| `gothic_arch_bay_v1` | `10.00 × 14.00 × 2.50` | `WeatheredSlate`, `CarvedTrimStone`, `CorrodedIron` |

Each GLB origin sits at the bottom of the Y-up bounds (`Y min = 0`). The kit GLBs embed no images, so there is no `SurfaceAppearance` map set in this pack. `EmberCoals` is emissive in glTF and must not read as a combat tell.

No Studio placement coordinates were present in the pack. Import as visual dressing only. Do not replace or resize greybox collision, arena pillars, spawn markers, or walkable bounds.

---

## Next step

Roblox Studio import of `.glb` + `SurfaceAppearance` PBR maps, upload of MeshId/TextureId assets, and wiring into client/visual builders without altering server combat, reward, arena dimensions, spawn markers, or collision bounds.
