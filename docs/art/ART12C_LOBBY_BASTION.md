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
| `campaign_portal` | `(-40, 0, -28)` | Purple Campaign portal, no collision |
| `limitless_portal` | `(40, 0, -28)` | Red Limitless portal, no collision |
| `campaign_label` | `(-40, 0, -28)` | Overhead Campaign sign |
| `limitless_label` | `(40, 0, -28)` | Overhead Limitless sign |

Bay pads and the dummy-ring floor are at most `0.15` studs high. Gate openings are `10` wide and `14` high.

Collision boxes: `assets/blender/lobby_c/lobby_collisions.json` (`center`, `size`, `turn`).

## Proposed changes (anchors not moved)

1. `Bastion.luau` uses `GATE_HALF = 4` (8-stud trigger). Art openings are 10 wide so the doorway rule is met. Claude may widen the trigger later if he wants it to match the mesh.
2. Dummy, statue, and vista placements are art offsets around the existing extras anchors.

## Look pass after `3cecf14`

Claude's review asked for a round broken observatory, a pointed gatehouse, a stronger vista tower, a low wall, brighter stone, paving slabs, and coal bowls. Those shapes are in the finished kit. Collision boxes were not changed. Visual parapet height is 3.5 studs. Unique finished triangles: 13000. Placed scene with two dummies: 13168.

Stone averages out of 255: `lobby_c_wall` 81.4/77.4/89.6, `lobby_c_floor` 81.6/79.6/85.6, `lobby_c_obsidian` 75.3/71.3/85.6.

Lighting, Atmosphere, and light placements are a proposal for Claude in `assets/blender/lobby_c/lobby_lighting_proposal.json`. They are not runtime code.

## Face and shape pass after `19daba5`

Claude's review of `19daba5` found that almost every closed piece faced inward. `glb_io.py` now winds `add_box`, `add_cylinder`, and the other builders outward. The `terrace_floor` top stayed as the earlier hand correction, facing up. `validate_lobby_c.py` now requires every closed part to have positive signed volume.

Face-orientation check: blockout 283 closed parts, 0 inward. Finished 1183 closed parts, 0 inward. `terrace_floor` top normals face up and the underside faces down.

Shapes, in Claude's order:
1. Tower gate is one closed pointed arch joined to the wall, with the spandrel filled.
2. Observatory has curved dome ribs, a broken east-southeast edge, and tall framed pointed windows.
3. Vista tower has flying buttresses, a jagged crown, and more lit windows.
4. Knights have a helm, cloak, and planted sword outline.
5. Cliff rocks and mist sit beyond the 3.5-stud wall and read from spawn.

After the face fix, stone stayed readable at night. Texture averages out of 255: wall 74.6/73.4/83.0, floor 79.0/77.8/82.8, obsidian 74.6/73.2/84.6. Cliff rock was brightened to 119.2/119.8/127.2 so the outer peaks read against the night sky. Collision boxes were not changed. Unique finished triangles: 28828. Placed scene with two dummies: 28996.

## Portal pass

Joshua's owner directive asked for dimensional animated portals and separate overhead Campaign / Limitless labels. The empty 10 × 14 gate openings hold portal meshes. Campaign is purple. Limitless is red. Overhead signs keep the mode names, read left to right from the lobby, with glyph tops at the top of each sign. `validate_lobby_c.py` checks that label UV orientation. Player counts stay on the bay billboards. One title per gate.

## Portal redesign after `735a91b`

Joshua asked for a stronger redesign and new colors: Campaign purple, Limitless red. Claude's later review of `735a91b` asked to keep the words on the sign plates, keep the portal surfaces on the mode-open triggers, fill the swirl to the bottom of the opening, use dark carved stone, and embed only the textures each GLB uses.

- Campaign frame is a dark obsidian pointed arch with a crown and hanging chains. Limitless frame is a dark iron broken ring with claws and torn shards.
- The portal surface fills the opening from the sill to the arch. The circular cutoff is gone.
- Campaign surface stays at local Z 5.4. Limitless surface stays at local Z 8.7. Those are the triggers Claude moved in `d359cff` on draft PR #177. The new frames sit around those surfaces and do not move them. Carved stone and the ground glow extend toward the lobby; the trigger plane is the front sheet.
- `glb_io.py` embeds only the images each GLB uses. Finished kit size is 22.1 MB, down from 101.3 MB at `735a91b`.
- Unique finished triangles: 31316. Collision SHA-256 remains `31cd070d1cd77b288d81d9d256e739ff6e016f5d69d2e0faa372efa0bcfae871`.

## Limitless retune after `79a5528`

Joshua said the `79a5528` portals looked right except Limitless, which read orange. This pass changes only the Limitless gate.

- The Limitless surface is a dark crimson vortex: near-black red core, deep-red spiral arms, and a thin bright red rim. The pale center disc is gone.
- Five larger jagged iron shards sit in the broken-ring gaps, torn outward, with faint red cracks. The small grey boxes and white specks are gone.
- Gate crystal tips and the sign underline are crimson. `portal_fx.json` High Limitless color is `[168, 12, 22]` and Low is `[132, 8, 16]`.
- Campaign meshes, sign plates, frame positions, and the Limitless trigger plane stay as they were. The Limitless front sheet still measures local Z 8.72, which is the 8.7 trigger plus the 0.02 stud face offset.
- On the straight-on Blender 5.2.6 gate render from the authored scene, the portal surface average is RGB 103, 22, 23 and hue 358.7°.
- The Limitless portal is authored in Blender 5.2.6 by `assets/blender/lobby_c/scripts/build_limitless_portal.py`. That script creates the frame, shards, vortex surfaces, materials, and UVs, then exports `limitless_portal.glb`. `build_lobby_c.py` no longer writes that GLB.

Run:

```bash
blender --background --factory-startup --python assets/blender/lobby_c/scripts/build_limitless_portal.py -- --mode finished
blender --background --factory-startup --python assets/blender/lobby_c/scripts/build_limitless_portal.py -- --mode blockout
blender --background --factory-startup --python assets/blender/lobby_c/scripts/build_limitless_portal.py -- --mode finished --render
```

Runtime motion belongs to Claude in `ModeGates.luau`. This pass does not edit `PortalFX.luau`, `ModeGates.luau`, Bastion, LimitlessService, ModeScreen, WavePanel, StarterPower, or UI files. High and Low numbers stay in `assets/blender/lobby_c/portal_fx.json`.

High preset: scroll 0.35 studs/s, 2 emitters, 10 particles per portal, light brightness 1.15 / range 18. Low/mobile preset: scroll 0.18 studs/s, 1 emitter, 3 particles per portal, light brightness 0.55 / range 14. The Limitless observatory stream is drawn in code and should become red to match the portal.

## Checks

- `python3 tests/check_art12c.py`
- Blender 5.2.6 renders in `assets/blender/lobby_c/renders/before_19daba5/` and `assets/blender/lobby_c/renders/finished/`. After views are 640×360 fast previews. These are Blender renders, not Studio captures.
- Portal before/after: `assets/blender/lobby_c/renders/before_735a91b/` and `assets/blender/lobby_c/renders/portals/`. The wide shot is `lobby_portals.png`. Sign close-ups are `campaign_label_close.png` and `limitless_label_close.png`. Animation previews are 12-frame Blender GIFs, not Studio captures.
- Limitless retune before/after: `assets/blender/lobby_c/renders/before_79a5528/gate_limitless.png` and `assets/blender/lobby_c/renders/portals/gate_limitless.png`. The wide shot and `limitless_portal.gif` were re-rendered after that retune.
- Not run: Blender 5.3.1, Roblox Studio, Creator Hub upload
