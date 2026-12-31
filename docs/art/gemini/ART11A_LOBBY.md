# ART-11A — Sanctuary Lobby, 5 Mode Gates & Robux Shop Alcove

- **Author:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Specs:** Claude `#8241065977` (Order A) · Owner `#8241016062` / `#8241035982`
- **Status:** `OFFLINE_PASS_UNTESTED_IN_BLENDER` (pure-Python verified; not yet executed in Blender 5.3.1 or Roblox Studio)
- **Coordinate System:** 1 stud = 1 unit, origin `(0, 0, 0)` on floor center, `+Y` up, **north is `-Z`**. Converted to Blender `(X, -Z, Y)` during export so glTF `export_yup=True` is an exact identity round-trip.

## Exact Dimensions & Anchors

- **Sanctuary enclosure:** `80` wide (`X = -40..+40`) × `40` deep (`Z = -20..+20`), walls `20` high (`Y = 0..20`), flat floor strictly at `Y = 0.0`.
- **Player spawn:** `(0, 0, 10)` facing north (`-Z`).
- **Keeper anchor:** `(-9, 0, -8)` — unobstructed.
- **Robux shop alcove:** `(37, 0, 4)` facing west (`-X`), `15.54W × 4.77D × 11.59H` (`<= 16 × 5 × 12`), **3 plinths** (VIP = taller stepped center plinth at local `Z = 0` with brass collar & crown frame).

## Assets (`2,080` total built triangles + `7` seamless `256×256` PBR PNGs)

| `assetId` | Kind | Game Position | Tris / Cap | Size (W × H × D) | Clear Opening / Silhouette |
| --- | --- | --- | ---: | --- | --- |
| `lobby_floor` | shell | `(0, 0, 0)` | `32 / 64` | `80.00 × 0.60 × 40.00` | Top flush at `Y = 0.0` (no white floor) |
| `lobby_walls` | shell | `(0, 0, 0)` | `304 / 320` | `82.40 × 20.00 × 42.40` | `20H` ashlar walls + flush stone ribs |
| `lobby_ceiling` | shell | `(0, 0, 0)` | `96 / 120` | `82.40 × 1.90 × 42.40` | Transverse dark-iron ribs |
| `gate_trio` | gate | `(-28, 0, -19)` | `280 / 320` | `9.50 × 13.80 × 1.92` | `6.76W × 10.20H` — **3 stepped blade finials** |
| `gate_duo` | gate | `(-14, 0, -19)` | `240 / 260` | `9.50 × 13.70 × 1.92` | `6.76W × 10.20H` — **2 tilted twin blade finials** |
| `gate_solo` | gate | `(0, 0, -19)` | `216 / 220` | `9.50 × 13.88 × 1.92` | `6.76W × 10.20H` — **1 tall central spire blade** |
| `gate_squad` | gate | `(14, 0, -19)` | `384 / 400` | `9.50 × 13.63 × 1.92` | `6.76W × 10.20H` — **4 fortified rampart blades** |
| `gate_limitless` | gate | `(28, 0, -19)` | `192 / 220` | `9.24 × 13.91 × 1.84` | `6.76W × open top` — **broken, NO lintel/top** |
| `robux_shop_alcove` | shop | `(37, 0, 4)` | `336 / 360` | `4.77D × 11.59H × 15.54W` | Faces west (`-X`), **3 plinths (VIP center)** |

## Guardrails & PBR Wiring

- **Shape-first silhouettes:** Every mode gate is distinct even in solid black silhouette (`1 / 2 / 3 / 4` blades vs broken open-top monoliths for Limitless).
- **Material & UV pipeline:** Tri-planar box-projected UVs (`scale = 0.25`), wired `Principled BSDF` nodes (`sRGB` albedo / `Non-Color` roughness & normal -> `ShaderNodeNormalMap` `Strength = 0.85`), shared brushed-metal trim roughness (`Metallic = 0.82`), and `bpy.ops.file.pack_all()`.
- **No unauthorized scope:** Zero `.luau`, zero animation clips, zero contract edits, zero deprecated gold hexes, `containsFalseSummitReveal = false` on all assets.

## Commands

```bash
python3 assets/blender/gemini/validate_art11a_lobby.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/art11a_lobby.py -- \
  --out-dir /tmp/ascend-test/art11a_lobby --seed 2026
```

## Asset Provenance

100% original procedurally generated meshes and seamless PBR textures authored by ASCEND Gemini (`art11a_lobby.py`). Zero third-party assets, zero uploads, zero paid assets.
