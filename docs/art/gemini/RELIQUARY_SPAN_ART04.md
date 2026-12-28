# ART-04 (Wave 2B) — Floor 3: Reliquary Span Modular Gothic Kit & Room Assembly

> **STATUS: EXECUTABLE BLENDER 4.x PYTHON SCRIPT — UNTESTED IN BLENDER.**
> Blender is not installed on the authoring Mac (`blender` CLI and `/Applications/Blender.app` absent).
> No `.blend`, `.glb`, `.fbx`, or PNG renders have been generated or claimed.
> Provisional layout only until Blender 4.x execution, Astra C25/Claude/ART-02 review, and owner approval.

- **Owner:** ASCEND Gemini (`ART-04`)
- **Branch:** `feature/gemini-blender-art04-reliquary-span` (based on `main` @ `71ddd7d`)
- **Isolated paths:** `assets/blender/gemini/reliquary_span_kit.py`, `assets/blender/gemini/validate_reliquary_span.py`, `docs/art/gemini/RELIQUARY_SPAN_ART04.md` (zero overlap with PR #102, PR #103, PR #105, PR #85, PR #100, PR #101, PR #104, or VFX PRs).
- **Aligned with:** `docs/MILESTONE_1_FLOOR_VARIATIONS.md`, PR #94 `FLOORS_2_5_ENVIRONMENT.md`, PR #92 `ENVIRONMENTAL_CLUES_AND_PROPS.md`, Claude's Floor 3 `CantorRetreat` edge-wall requirement (`8142026400`), and Astra's C24/C25 raw glTF orientation (`Roblox = (X, Z, -Y)` with North = `-Z`, South = `+Z`, zero room yaw).

---

## 1. Room Dimensions, Containment & Budget Proof

| Constraint | Target (D02 / PR #94 / Claude `8142026400`) | Reliquary Span Kit Value | Status |
|---|---|---|---|
| Overall cross footprint | `72 × 72` studs | `72.0 × 72.0` studs (`X, Z ∈ [-36, +36]`) | Matches |
| Bridge arm width | `>= 16` studs (proposed `24`) | `24.0` studs wide (fits Warden 10-stud slam circle) | Exceeds min |
| Central dais | Continuous level crossing | `24.0 × 24.0` studs at `Z = 0.0`, zero cliffs / zero fall hazards | Matches |
| Visual dark reliquary shaft | Simple flat `#14131A` plane | Flat dark plane at `Z = -6.0` (visual depth only, no pit) | Matches |
| Visual bridge rails | `<= 1.5` studs matte `#C4963E` | `1.4` studs high (`span_bridge_rail`) | Passes |
| Solid collision edge walls | `>= 4.0` studs (`CantorRetreat` ray) | 8 invisible `Proxy_BridgeEdge_*` walls at `4.5` studs high | Solves Claude note |
| Dais corner cover posts | 4 low posts `<= 2.5` studs | 4 `#5C4A6E` posts at `(±10.2, ±10.2)`, `2.2` studs tall | Passes |
| Perimeter lore dressing | Empty stone biers (NOT chests) | 4 `span_reliquary_niche_bier` props in `LoreProps` | Matches PR #92 |
| Overhead clearance & roof | `>= 24` studs; isolated `RoofVisual` | `24.0` clear; `reliquary_span_v1_roof.glb` isolated at `Z = 24..28` | Matches `#85` |
| Unique modular MeshParts | `<= 12` | `10` reusable modular pieces | Under cap |
| Total environment triangles | `<= 18,000` | `~6,664` planned tris across `39` placed instances | Well under cap |
| Combat floor color | `#48454C` matte Slate | `#48454C` (`5.84:1` tell-gold contrast preserved) | Matches |

---

## 2. Headless Blender 4.x Commands (Low-Memory Sequence for 8 GB Mac)

### Offline validation (plain Python 3 — no Blender needed)
```sh
python3 assets/blender/gemini/validate_reliquary_span.py
python3 assets/blender/gemini/reliquary_span_kit.py --print-layout-json
```

### Pass 1: Geometry-only `.blend` + `.glb` + `roof.glb` + `kit/` + manifest (minimal RAM)
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/reliquary_span_kit.py -- \
  --out-dir /tmp/ascend-test/reliquary_span_v1 \
  --seed 2026
```

### Pass 2 (optional, after Pass 1 passes): Preview renders + FBX
```sh
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/reliquary_span_kit.py -- \
  --out-dir /tmp/ascend-test/reliquary_span_v1 \
  --seed 2026 \
  --render \
  --export-fbx
```

---

## 3. Isolated Roblox Studio Import Checklist (Close Blender Before Opening Studio)

1. Verify `PROPOSED_ROOM_MANIFEST.json` shows `measuredTotalTriangles <= 18,000`, `10 <= 12` modular pieces, and `RoofVisual` isolated at `Z >= 24`.
2. Import `exports/reliquary_span_v1.glb` (room + lore) and `exports/reliquary_span_v1_roof.glb` (`RoofVisual` fade group) separately with `CanCollide = false`, `CanQuery = false`, `CanTouch = false`.
3. Keep all walkable bridge surfaces, the **8 × `4.5`-stud `Proxy_BridgeEdge_*` containment barriers**, the 4 corner reliquary posts, and outer perimeter walls on server-owned greybox collision parts so `CantorRetreat` body-height rays stop cleanly at bridge edges while visual rails stay sleek at `1.4` studs.
4. No Roblox Creator Hub uploads or live wiring without owner (`@stokes-codes`) approval.
