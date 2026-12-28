# ART-03 — Floor 2: Muted Nave Modular Gothic Kit & Room Assembly (P1 Room #1, Reconciled with C24/C25)

> **STATUS: EXECUTABLE BLENDER 4.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Blender is not installed on this Mac (`blender` CLI and `/Applications/Blender.app` absent).
> No `.blend`, `.glb`, `.fbx`, or PNG renders have been generated or claimed.
> Provisional layout reconciled with Original Astra C24 (#101) and C25 (#104) pre-Blender comparator.

- **Owner:** ASCEND Gemini (`ART-03` / `ART-04`)
- **Branch:** `feature/gemini-blender-art03-muted-nave` (updated with `main` @ `71ddd7d`)
- **Isolated paths:** `assets/blender/gemini/muted_nave_kit.py`, `assets/blender/gemini/validate_muted_nave.py`, `docs/art/gemini/MUTED_NAVE_ART03.md`
- **Reconciliation & Blender 5.3.1 Visual Fixes (Astra `8141903875` / `8142527487` & Claude `8142364873`):**
  1. **Exact `#101` Room Registration (zero 180° room yaw):** North dais at `(0, 0, -38)`, south entry `(0, 0, +36)`, East collapsed column `(16, 0, -13)`, and Wave A/B markers pass `tests/c25/compare_plans.py` with zero holds.
  2. **Hidden Render Proxies & Smooth Wedge Ramp:** `CollisionProxies` are hidden in renders/viewports so `Proxy_Floor` never Z-fights / turns the floor black, and `Proxy_DaisRamp` (plus the visual dais ramp) is now a true rising wedge (`shape = "wedge_north_up"`) with zero vertical step!
  3. **Enclosed North Apse Wall & Refined Aisle Border:** Added `NorthApseWall` (`nave_north_wall`, 3 tall blind lancet arches closing the north end behind the dais, `10 / 12` modular pieces) and replaced center road-marking dashes with a continuous worn thin matte-gold gothic aisle border.
  4. **Physical Roof Separation & AST Guard:** `exports/muted_nave_v1_roof.glb` isolates `RoofVisual` (`Z = 24..28`) from `exports/muted_nave_v1.glb`; `validate_muted_nave.py` uses `ast.Attribute` inspection.

---

## 1. Room Dimensions, Registration & Budget Proof

| Constraint | Target (D02 / PR #94 / C24 `#101`) | Muted Nave Kit Value | Status |
|---|---|---|---|
| Walkable room bounds | `52 × 96` studs | `52.0 × 96.0` studs (`X ∈ [-26, 26]`, Roblox `Z ∈ [-48, 48]`) | Matches |
| Center aisle clear width | `>= 16` studs | `20.0` studs (`X ∈ [-10, +10]` strictly clear of pews/column) | Exceeds |
| Low cover visual max height | `<= 2.5` studs | Broken pews `2.0` studs; east collapsed column `2.4` studs | Passes |
| North dais & south ramp | `52×20×2` @ `Z=-38`; `24×8` ramp @ `Z=-24` | Exact match under raw `(X, Z, -Y)`, climbs toward `-Z` | Matches `#101` |
| South entry / Wave A & B markers | `(0,0,36)`, `(±6,0,14)`, `(-8,2,-35)`, `(6,2,-35)` | Exact match verified by `tests/c25/compare_plans.py` | Matches `#101` |
| Overhead clear height & roof | `>= 24` studs; separate `RoofVisual` | `24.0` clear; `muted_nave_v1_roof.glb` isolated at `Z = 24..28` | Matches `#85` |
| Unique modular MeshParts | `<= 12` | `9` reusable modular pieces | Under cap |
| Total environment triangles | `<= 18,000` | `~9,060` planned tris across `51` placed instances | Well under cap |
| Combat floor color | `#48454C` matte Slate | `#48454C` (`5.84:1` tell-gold contrast preserved) | Matches |

---

## 2. Headless Blender 4.x Commands (Low-Memory Sequence for 8 GB Mac)

### Offline validation (plain Python 3 — no Blender required)
```sh
python3 assets/blender/gemini/validate_muted_nave.py
python3 assets/blender/gemini/muted_nave_kit.py --print-layout-json
```

### Pass 1: Geometry-only `.blend` + `.glb` + `kit/` + manifest (minimal RAM)
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/muted_nave_kit.py -- \
  --out-dir /tmp/ascend-test/muted_nave_v1 \
  --seed 2026
```

### Pass 2 (optional, after Pass 1 passes): Preview renders + FBX
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/muted_nave_kit.py -- \
  --out-dir /tmp/ascend-test/muted_nave_v1 \
  --seed 2026 \
  --render \
  --export-fbx
```

---

## 3. Isolated Roblox Studio Import Checklist (Close Blender Before Opening Studio)

1. Validate `PROPOSED_ROOM_MANIFEST.json` with `python3 tests/c25/stage.py /tmp/ascend-test/muted_nave_v1/PROPOSED_ROOM_MANIFEST.json`.
2. Import `exports/muted_nave_v1.glb` (room visual) and `exports/muted_nave_v1_roof.glb` (`RoofVisual` fade group) separately with `CanCollide = false`, `CanQuery = false`, `CanTouch = false`.
3. Keep all walkable bounds, pews, collapsed column, dais, and ramp collision on server-owned greybox parts matching `CollisionProxies` / `#101`. No Creator Hub uploads or production wiring without owner approval.
