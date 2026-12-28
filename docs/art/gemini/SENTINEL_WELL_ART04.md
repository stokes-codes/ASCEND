# ART-04 (Wave 3C) - Floor 5: Sentinel Well Modular Kit

> **STATUS: EXECUTABLE BLENDER PYTHON - UNTESTED IN BLENDER.** No exports/renders generated or claimed.
> Provisional; not wired into the game. No uploads without Joshua's approval. Temporary Milestone-1 encounter room, not a canon boss arena.

- **Branch:** `feature/gemini-blender-art04-sentinel-well` (base `main` @ `71ddd7d`)
- **Files:** `assets/blender/gemini/sentinel_well_kit.py`, `validate_sentinel_well.py`, this doc (no overlap with other PRs).

| Constraint (PR #94 / GPT-6.2) | Kit value |
|---|---|
| 90x90 square well, one clean floor plate | `well_floor` 90x90 matte `#48454C`, circular focal disc ring r=18 (low contrast, not glyph-like) |
| 4 pillars, 18-stud rush lanes | 6x6 pillars at (+/-22, +/-22): pillar-to-wall 20, pillar-to-pillar 38 |
| Dry walkable perimeter channel | Flush, zero-depth inlay strips; no pit, no fall damage |
| Monumental recessed arches, thin gold rim | 3 wall bays per side, pointed blind arch, matte `#C4963E` rim |
| 28-stud ceiling | Walls 28 high; `RoofVisual` ribs at Z=28..32 exported as `_roof.glb` |
| No checkpoint shrine / adds / merchant | None present (validator rejects shrine/checkpoint/altar/chest) |
| Budget | 6 modules, ~5,690 planned tris (cap 20,000), 12 MeshParts max |

Orientation: raw glTF `Roblox = (X, Z, -Y)`, zero room yaw; south entry at Roblox +Z. `CollisionProxies` hidden in renders. Pillars are full-height visuals; runtime should fade nearby pillars/roof locally if they hide the boss (ART-02 camera work).

```sh
python3 assets/blender/gemini/validate_sentinel_well.py
blender --background --factory-startup --python-exit-code 1 --python assets/blender/gemini/sentinel_well_kit.py -- \
  --out-dir /tmp/ascend-test/sentinel_well_v1 --seed 2026
```
