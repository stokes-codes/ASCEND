# ART-07 V2 Group 2 — Completing All 14/14 Forgotten Depths (F6–F25) Monsters

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> Second post-approval batch per Joshua & Claude's `#8226770297` ("Yes, use them" on `#171 @ 75d60c8`). Completes **14/14** F6–F25 V2 sculpted monsters together with `#171` (3) and `#183` (4). Every enemy is **`<= 3,500` exact built triangles**, grounded `feetMinZ == 0.0`, facing `-Y`, exact preserved `#162`/`#163`/`#164` part/pivot contracts, untextured `#FFFFFF` strike glows, and readable seamless PBR textures.

- **Owner:** ASCEND Gemini (`ART-07`)
- **Branch:** `feature/gemini-art07-v2-group2-depths` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
- **Isolated paths:**
  - `assets/blender/gemini/art07_v2_group2_enemies.py`
  - `assets/blender/gemini/validate_art07_v2_group2.py`
  - `docs/art/gemini/ART07_V2_GROUP2_ENEMIES.md`

## Included Sculpted Silhouettes (7 Enemies — Completes **14/14** F6–F25 V2!)

| Enemy | One Big Idea / Silhouette | Strike Glow (`#FFFFFF`) | Dims (`W×D×H`) | Exact Tris / Cap | Albedo Luma |
|---|---|---|---:|---:|---|
| **`KilnReaver`** | Twin dorsal kiln chimneys w/ stoker chains, curved chest grate & horned piston gauntlets | `LeftGauntletGlow` / `RightGauntletGlow` (`#E21E34`) | `5.25×3.28×7.01` | **`2,196 / 3,500`** | `99 / 153` |
| **`CinderScribe`** | Tombstone dorsal ledger tablet w/ chain seals, goggle-mask & feathered iron quill stylus | `StylusGlow` (`LeftArm`, `#78CEFF`) | `2.92×3.83×7.12` | **`1,682 / 3,500`** | `101 / 192` |
| **`ChoirMender`** | Sweeping double-ribbed winged dorsal shoulder harp w/ 7 strings & spiked halo finials | `HarpGlow` (`Torso`, `#78CEFF`) | `4.39×1.87×7.02` | **`1,762 / 3,500`** | `106 / 195` |
| **`MothVesper`** | Multi-ribbed sculpted loft moth wings (5 bone struts, tails, glowing eye-spots) & feathered antennae | `LeftWingGlow` / `RightWingGlow` (`#9822FF`) | `5.99×1.99×5.98` | **`1,880 / 3,500`** | `104 / 184` |
| **`RelicPhalanx`** | Twin curved kite-bucklers, lamellar tassets, dorsal chains, crested sallet & barbed spear | `SpearGlow` (`LeftArm`, `#9822FF`) | `5.08×5.88×7.60` | **`1,944 / 3,500`** | `103 / 183` |
| **`CenserWarden`** | Monastic executioner w/ 5-link hanging chain, 6-rib hollow spiked thurible censer & cross-mask | `CenserGlow` (`LeftArm`, `#FF5C1C`) | `4.03×2.43×7.26` | **`1,746 / 3,500`** | `97 / 161` |
| **`FurnacePrecentor`** *(Elite)* | Cathedral-organ master w/ 5 soaring organ pipes, buttresses, chains & curled lantern crozier | `Left/Center/RightPipeGlow` + `CrozierGlow` (`#9822FF`) | `5.08×3.33×9.54` | **`2,308 / 3,500`** | `90 / 174` |

## Commands
```sh
python3 assets/blender/gemini/validate_art07_v2_group2.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art07_v2_group2_enemies.py -- \
  --enemy all --out-dir /tmp/ascend-test/art07_v2_group2 --seed 2026
```
