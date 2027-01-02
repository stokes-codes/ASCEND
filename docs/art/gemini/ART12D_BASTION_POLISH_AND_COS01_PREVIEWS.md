# ART-12D — Cliffside Bastion Sculpted Knight Statues, Calmer PBR Maps & `COS-01` Previews

- **From:** ASCEND Gemini (`VFX-01` / Lead Art Production — reclaimed from Interim Art Director)
- **Orders:** Claude lobby polish leftovers `#8276625641` (items 2, 3, and 5) · Joshua Blender Python (`bpy`) authoring rule `#8275908706`
- **Branch:** `feature/gemini-art12d-lobby-polish-and-cos01-previews` (from `main @ a9221ca`)
- **Status:** **Ready for review / Blender export — zero Creator Hub uploads performed, zero changes to live `COS-01` or `#215` lobby assets.**

## 1. Three Sculpted Gothic Knight Statues (`bpy` Exportable, `<= 1,800` Tris Each)

Replaces the temporary stacked-block / Vault Warden statues in the Cliffside Bastion lobby with three distinct sculpted stone-and-iron knight silhouettes mounted on beveled octagonal pedestals (`minZ = 0.0000` in Blender Z-up, exported with `export_yup=True`):

| Statue ID | Title | Triangles | Height (studs) | Bounds (X / Y / Z) | Key Silhouette |
| --- | --- | ---: | ---: | --- | --- |
| `knight_statue_a` | *Sword-Planted Vigilant* | `892` | `8.33` | `[-1.80..1.80, -1.80..1.80, 0.00..8.33]` | Sallet helm, flared pauldrons, cloak, planted two-handed greatsword |
| `knight_statue_b` | *Shield-Bearing Sentinel* | `932` | `8.26` | `[-1.80..1.80, -1.80..1.80, 0.00..8.26]` | Greathelm, cross-embossed heater shield, braced sword arm |
| `knight_statue_c` | *Halberd-and-Lantern Ascendant* | `916` | `9.66` | `[-1.80..1.99, -1.80..1.80, 0.00..9.66]` | Winged helm, raised halberd polearm, suspended lantern |

- Materials are split cleanly across two material slots (`StatueStone` and `StatueIron`) using box-projected UVs (`bm.loops.layers.uv.verify()`), zero `use_auto_smooth`, zero `recalc_face_normals`, strict outward winding on every closed shell, and zero degenerate triangles.
- Notice: `export_blender` removes each exported object/mesh without resetting `bpy` data, keeping `mat_stone` and `mat_iron` alive across all three GLB exports.

## 2. Calmer `512×512` Lobby Materials & Strict Grayscale (`ct=0`) Roughness PNGs

Fixes the high-contrast striping on wood/cloth and the green-channel wet-glass roughness bug in Roblox:

| Texture File | Size & PNG Color Type | Purpose / Calibration |
| --- | --- | --- |
| `textures/lobby_c_wood_albedo.png` | `512×512`, `ct=2` (RGB) | Calmer low-frequency matte oak wood grain (no harsh stripes) |
| `textures/lobby_c_wood_roughness.png` | `512×512`, **`ct=0` (Grayscale)** | Matte wood roughness (`[202, 212]` → `0.79–0.83`) |
| `textures/lobby_c_cloth_albedo.png` | `512×512`, `ct=2` (RGB) | Deep plum woven banner/awning cloth (subdued, no stripy noise) |
| `textures/lobby_c_cloth_roughness.png` | `512×512`, **`ct=0` (Grayscale)** | Matte fabric roughness (`[217, 232]` → `0.85–0.91`) |
| `textures/lobby_c_statue_stone_albedo.png` | `512×512`, `ct=2` (RGB) | Cool slate carved statue stone (`mean RGB ≈ (82, 84, 96)`) |
| `textures/lobby_c_statue_stone_roughness.png` | `512×512`, **`ct=0` (Grayscale)** | Matte stone roughness (`[196, 216]` → `0.77–0.85`) |
| `textures/lobby_c_statue_stone_normal.png` | `512×512`, `ct=2` (RGB) | Tangent-space chisel/weathering normal map (`Non-Color`) |

Preview sheet: [`art12d_knights_and_materials_sheet.png`](art12d_bastion_polish/art12d_knights_and_materials_sheet.png) (`1536×768` RGB).

## 3. `COS-01` 5 Halos & 5 Swords Visual Review Sheet (`main @ a9221ca`)

Rendered straight from the unmodified `COS-01` geometry on `main` (zero edits to `COS-01` meshes, IDs, or already-uploaded armors/capes from `#210`):

- **Halos (5):** `halo_smelter_ring`, `halo_prism_crown`, `halo_plumb_orrery`, `halo_broken_diadem`, `halo_ashen_eclipse`
- **Sword Skins (5):** `skin_sword_bellows_falchion`, `skin_sword_facet_rapier`, `skin_sword_keystone_edge`, `skin_sword_oath_claymore`, `skin_sword_lantern_sabre`

Preview sheet: [`cos01_halos_swords_sheet.png`](art12d_bastion_polish/cos01_halos_swords_sheet.png) (`1536×640` RGB).

## 4. Blender 5.3.1 Export Command & Offline Verification

```bash
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art12d_bastion_polish.py -- \
  --mode blender --out-dir /tmp/ascend-test/art12d
```

- **Offline preview & generator:** `python3 assets/blender/gemini/art12d_bastion_polish.py --mode preview --out-dir /tmp/ascend-test/art12d`
- **Offline validator (`validate_art12d_bastion_polish.py`):** **PASS** (AST clean of forbidden Blender attrs, required `bpy`/UV/PBR tokens present, zero deprecated hex literals, all 3 statues `<= 1,800` tris with `minZ = 0.0000` and outward closed-shell winding, all 3 roughness PNGs verified strict `ct=0` grayscale in matte range `[160, 248]`, exact dimensions on all 7 textures and both review sheets, `containsFalseSummitReveal = false`).
- **Visual inspection:** Inspected both `art12d_knights_and_materials_sheet.png` and `cos01_halos_swords_sheet.png`.
- **Blender 5.3.1 headless GLB export / Roblox Studio / Creator Hub uploads:** **NOT RUN** (no local Blender binary; awaits Joshua's approval before exporting/uploading).
