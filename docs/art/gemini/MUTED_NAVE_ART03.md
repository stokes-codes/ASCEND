# ART-03 — Floor 2: Muted Nave Modular Gothic Kit & Room Assembly (P1 Room #1)

> **STATUS: EXECUTABLE BLENDER 4.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Blender is not installed on this Mac (`blender` CLI and `/Applications/Blender.app` absent).
> No `.blend`, `.glb`, `.fbx`, or PNG renders have been generated or claimed.
> Provisional layout only until Original Astra / Claude approve Floor 2 gameplay geometry.

- **Owner:** ASCEND Gemini (`ART-03`)
- **Branch:** `feature/gemini-blender-art03-muted-nave` (base `main` @ `c0f07c2`)
- **Isolated paths:** `assets/blender/gemini/muted_nave_kit.py`, `assets/blender/gemini/validate_muted_nave.py`, `docs/art/gemini/MUTED_NAVE_ART03.md` (zero overlap with PR #102 AshCantor, ART-02 `#85`, or VFX PRs `#95`/`#97`/`#98`).
- **Aligned with:** `docs/MILESTONE_1_FLOOR_VARIATIONS.md`, PR #94 `FLOORS_2_5_ENVIRONMENT.md`, PR #92 `ENVIRONMENTAL_CLUES_AND_PROPS.md`, and Original Astra's C24 PR #101 (`52 × 96` Muted Nave).

---

## 1. Room Dimensions, Sightlines & Budget Proof

| Constraint | Target (D02 / PR #94 / C24) | Muted Nave Kit Value | Status |
|---|---|---|---|
| Walkable room bounds | `52 × 96` studs | `52.0 × 96.0` studs (`X ∈ [-26, 26]`, `Y ∈ [-48, 48]`) | Matches |
| Center aisle clear width | `>= 16` studs | `23.0` studs between pew edges (`X ∈ [-11.5, 11.5]`) | Exceeds |
| Low cover max height | `<= 2.5` studs | Broken pews `2.2` studs; east collapsed column `2.4` studs | Passes |
| North Cantor dais rise | `2.0` studs walkable | `2.0` studs with broad `18`-stud south ramp, no fall damage | Matches |
| South gate clear opening | `>= 10 × 12` studs | `10.0 × 12.0` studs | Matches |
| Overhead clear height | `>= 24` studs | `24.0` studs clear; vault ribs at `Z = 24..28` in `RoofVisual` | Matches PR #85 fade |
| Unique modular MeshParts | `<= 12` | `9` reusable modular pieces | Under cap |
| Total environment triangles | `<= 18,000` | `~9,360` tris across `53` placed instances | Well under cap |
| Combat floor color | `#48454C` matte Slate | `#48454C` (`5.84:1` tell-gold contrast preserved) | Matches |
| Damaging hazards / pits | None | Solid floor plates, zero pits, zero new hazards | Matches |

---

## 2. Modular Kit Catalog (9 Reusable Pieces)

| Module ID | Category | Size (Studs X×Y×Z) | Planned Tris | Role |
|---|---|---|---:|---|
| `nave_floor_slab` | Room | `52.0 × 96.0 × 2.0` | ~180 | Matte `#48454C` floor with low-contrast cracks & thin matte `#C4963E` center inlay |
| `nave_arch_bay` | Room | `2.4 × 12.0 × 24.0` | ~240 | Pointed gothic nave arch bay (repeated 16× along West/East walls) |
| `nave_buttress_column` | Room | `2.4 × 2.4 × 24.0` | ~120 | Ribbed perimeter pier separating arch bays (repeated 18×) |
| `nave_vault_rib` | RoofVisual | `52.0 × 2.0 × 4.0` | ~180 | Overhead gothic rib vaults at `Z = 24..28` (isolated for local camera fade) |
| `nave_broken_pew` | Cover | `10.0 × 2.2 × 2.2` | ~160 | Waist-high broken stone pews flanking central aisle (7×) |
| `nave_collapsed_column` | Cover | `3.4 × 11.0 × 2.4` | ~220 | East-aisle fallen column cover (`X = 16.5, Y = 4.0`) |
| `nave_dais_platform` | Room | `32.0 × 18.0 × 2.0` | ~180 | North Cantor dais with walkable ramp (`Y = -39.0`) |
| `nave_south_gate` | Room | `14.0 × 2.4 × 16.0` | ~260 | South entry arch framing Cantor sightline down the nave |
| `nave_empty_lectern` | LoreProp | `2.2 × 1.8 × 2.3` | ~140 | PR #92 empty stone dais lectern + flat split song-board (visual only) |

Visual meshes (`VisualRoom`, `RoofVisual`, `LoreProps`) are exported strictly separated from simple `CollisionProxies` (`Proxy_Floor`, `Proxy_*Wall`) so Roblox greybox collision stays server-owned.

---

## 3. Headless Blender 4.x Execution & Offline Validation

### Offline validation (plain Python 3 — no Blender required)
```sh
python3 assets/blender/gemini/validate_muted_nave.py
python3 assets/blender/gemini/muted_nave_kit.py --print-layout-json
```

### Headless Blender 4.x generation, export & renders
```sh
blender --background --python assets/blender/gemini/muted_nave_kit.py -- \
  --out-dir assets/blender/gemini/muted_nave_v1 \
  --seed 2026 \
  --render \
  --export-fbx
```

Expected outputs on a Blender 4.x host:
- `exports/muted_nave_v1.blend` (with separate `VisualRoom`, `RoofVisual`, `LoreProps`, and `CollisionProxies` collections)
- `exports/muted_nave_v1.glb` (assembled visual room, Y-up, transforms applied)
- `exports/kit/<module_id>.glb` (+ `.fbx` if `--export-fbx`) for all 9 reusable modular pieces
- `renders/muted_nave_v1_south_entry_perspective.png` and `renders/muted_nave_v1_topdown_layout.png`
- `PROPOSED_ROOM_MANIFEST.json` (exact transforms in both Blender and Roblox `(X, Z, -Y)` coordinates + measured triangle count)

---

## 4. Coordination & Import Checklist (Before Live Integration)

- **ART-02 / Original Astra (#85 & #101):** Confirm `RoofVisual` collection separation matches `#85`'s local camera-fade and `CombatController` dash-cast exclusion pattern, and confirm `52 × 96` bounds & provisional spawn coordinates before wiring Floor 2 geometry.
- **Roblox Studio Import:** Set `CanCollide = false`, `CanQuery = false`, `CanTouch = false` on all visual overlays and `LoreProps`; keep authoritative walkable bounds and cover collision on simple server-owned greybox parts. No unauthorized Creator Hub uploads.
