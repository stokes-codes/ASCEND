# ART-12 lobby C — Cliffside Bastion

Gray blockout GLBs live in `blockout/`. Finished GLBs live in `exports/`. Joshua picked concept C. North is `-Z`. 1 unit = 1 stud. Each asset origin sits on the floor at its placement in `lobby_layout.json`.

This folder is not mapped by `default.project.json`. No Roblox upload is included.

## Import notes

- Prefer `.glb` in Studio's 3D Importer, scale `1.0`.
- Nodes have no translation, rotation, or scale. Place each asset at the coordinates in `lobby_layout.json`.
- `training_dummy.glb` is one asset. Place it twice (`training_dummy_a`, `training_dummy_b`).
- `vista_tower.glb` is visual only. It has no collision.
- `campaign_portal.glb`, `limitless_portal.glb`, `campaign_label.glb`, and `limitless_label.glb` are visual only. They have no collision.
- Portal motion for Claude: `src/client/Effects/PortalFX.luau` and `portal_fx.json`. Do not start that module until the lobby is shown.
- Collision is `lobby_collisions.json`: plain boxes with `center`, `size`, and `turn`.
- Glow meshes are pure white and untextured. Color lives in the material (`GlowWarm`, `GlowCold`).
- Finished PNG textures are square 256 or 512.

## Rebuild

```
python3 assets/blender/lobby_c/build_lobby_c.py --mode blockout
python3 assets/blender/lobby_c/build_lobby_c.py --mode finished
```

`python3 assets/blender/lobby_c/validate_lobby_c.py` checks anchors, collisions, textures, and that every closed part has positive signed volume.

Preview renders: `blender --background --factory-startup --python assets/blender/lobby_c/render_lobby_c.py -- --mode finished --fast`

Portal animation preview: `blender --background --factory-startup --python assets/blender/lobby_c/render_lobby_c.py -- --mode finished --fast --anim`

Sign close-ups: `blender --background --factory-startup --python assets/blender/lobby_c/render_lobby_c.py -- --mode finished --fast --signs`

Blender and Roblox Studio playtests are separate from this export.
