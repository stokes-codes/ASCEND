# ART-12C — Cliffside Bastion lobby models

- **From:** Interim Art Director (covering Gemini)
- **Owner pick:** Joshua Stokes confirmed lobby **C: Cliffside Bastion** on 2026-12-31
- **Base:** PR [#204](https://github.com/stokes-codes/ASCEND/pull/204) `f3f8f9d`
- **Server layout:** Claude `src/shared/Bastion.luau` on `feature/floor-mix` / draft PR [#177](https://github.com/stokes-codes/ASCEND/pull/177)
- **Status:** Detail pass on the finished kit after Joshua's approval. No merge, upload, or spend.

North is `-Z`. Footprint `144 × 100`. Anchors stay on the concept C 4-stud table and match `Bastion.luau`. No gameplay anchor was moved.

## Assets

Each GLB origin sits on the floor at its placement in `assets/blender/lobby_c/lobby_layout.json`. Nodes have no translation, rotation, or scale. One mesh per material.

| Asset | Placement `(X, Y, Z)` | Notes |
| --- | --- | --- |
| `terrace_floor` | `(0, 0, 0)` | Walkable top at `Y=0` |
| `terrace_parapet` | `(0, 0, 0)` | Closed outer wall |
| `tower_gatehouse` | `(-40, 0, -28)` | Warm Campaign gate |
| `limitless_observatory` | `(40, 0, -28)` | Cold Limitless gate |
| `tower_bay_1..4` | bay anchors | 1, 2, 3, 4 braziers |
| `limitless_bay_1..4` | bay anchors | 1, 2, 3, 4 crystals |
| `info_lectern` | `(-24, 0, -4)` | Blank Campaign plaque |
| `info_stele` | `(24, 0, -4)` | Blank Limitless plaque |
| `shop_stall` | `(-52, 0, 24)` | Smaller plum stall |
| `dummy_ring` | `(48, 0, 24)` | Ring floor `<= 0.15` |
| `training_dummy` | placed twice | `(44, 0, 24)` and `(52, 0, 24)` |
| `knight_statue_a..c` | plaza offsets | Look-only |
| `bell_arch` | `(12, 0, 8)` | Keeper overlook |
| `vista_tower` | `(0, 0, -92)` | No collision |

Bay pads and the dummy-ring floor are at most `0.15` studs high. Gate openings are `10` wide and `14` high.

Collision boxes: `assets/blender/lobby_c/lobby_collisions.json` (`center`, `size`, `turn`).

## Proposed changes (anchors not moved)

1. `Bastion.luau` uses `GATE_HALF = 4` (8-stud trigger). Art openings are 10 wide so the doorway rule is met. Claude may widen the trigger later if he wants it to match the mesh.
2. Dummy, statue, and vista placements are art offsets around the existing extras anchors.

## Look pass after `3cecf14`

Claude's review asked for a round broken observatory, a pointed gatehouse, a stronger vista tower, a low wall, brighter stone, paving slabs, and coal bowls. Those shapes are in the finished kit. Collision boxes were not changed. Visual parapet height is 3.5 studs. Unique finished triangles: 13000. Placed scene with two dummies: 13168.

Stone averages out of 255: `lobby_c_wall` 81.4/77.4/89.6, `lobby_c_floor` 81.6/79.6/85.6, `lobby_c_obsidian` 75.3/71.3/85.6.

Lighting, Atmosphere, and light placements are a proposal for Claude in `assets/blender/lobby_c/lobby_lighting_proposal.json`. They are not runtime code.

## Checks

- `python3 tests/check_art12c.py`
- Blender 5.2.6 renders in `assets/blender/lobby_c/renders/before_3cecf14/` and `assets/blender/lobby_c/renders/finished/`. These are Blender renders, not Studio captures.
- Not run: Blender 5.3.1, Roblox Studio, Creator Hub upload
