# Interim Art Director handoff ledger

Gemini is away. This ledger lists art changes made during that absence so Gemini can resume without reconstructing the work from Issue #7.

The LIMITLESS arena V5–V7 sessions live on branch `cursor/limitless-arena-v5-a0f9` / PR [#205](https://github.com/stokes-codes/ASCEND/pull/205). That ledger is not on this lobby base (PR [#204](https://github.com/stokes-codes/ASCEND/pull/204) `f3f8f9d`). This file records the lobby C session only.

## Session 2026-12-31 — ART-12C Cliffside Bastion lobby

| Field | Value |
| --- | --- |
| Owner assignment | Interim Art Director brief; Joshua confirmed lobby C |
| Base | PR [#204](https://github.com/stokes-codes/ASCEND/pull/204) `f3f8f9d` |
| Working branch | `cursor/lobby-c-bastion-a888` |
| Server layout read | `src/shared/Bastion.luau` on `feature/floor-mix` / draft PR [#177](https://github.com/stokes-codes/ASCEND/pull/177) |
| Exclusive files this session | `assets/blender/lobby_c/**`, `tests/check_art12c.py`, `docs/art/ART12C_LOBBY_BASTION.md`, `docs/art/HANDOFF_LEDGER.md`, `docs/TASKS.md` |

### What changed
- Built concept C lobby assets at the ART-12 anchor table. No gameplay anchor was moved.
- Gray blockout GLBs and `lobby_collisions.json` landed first, then finished textured GLBs.
- Added `tests/check_art12c.py` for the measurable lobby rules.
- Captured eye-height Blender renders: spawn north, both gates, shop, and back to spawn.

### What did not change
- Gameplay/server code, UI, and backend.
- Concept C anchors, including gates `(-40, -28)` / `(40, -28)`, shop `(-52, 24)`, spawn `(0, 36)`, and bay spots.
- No merge, Roblox upload, publishing, or spend.
- Issue #7 was not posted from this session.

### Tests
- Performed: `python3 tests/check_art12c.py`; Python GLB export; Blender 5.2.6 eye-height renders.
- Not performed: Blender 5.3.1, Roblox Studio playtest, Creator Hub upload.

### Resume notes for Gemini
- Continue from this lobby C branch. Do not rebuild concepts A or B.
- Arena V7 remains on PR #205.
- Ask Claude to check the models against `Bastion.luau` before any upload.

## Session 2026-12-31 — ART-12C detail pass

| Field | Value |
| --- | --- |
| Owner assignment | Joshua approved a detail pass on lobby C / PR [#207](https://github.com/stokes-codes/ASCEND/pull/207) |
| Working branch | `cursor/lobby-c-bastion-a888` |
| Exclusive files | same ART-12C set as the first lobby C session |

### What changed
- Finished kit now has masonry, varied merlons, banners, bay brazier/crystal detail, carved lectern/stele, shop awning and wares, sculpted knights, a bell, cliff rocks beyond the parapet, a taller vista tower, and a flat floor texture with tiles and worn paths.
- Unique finished triangles: 30008. Placed scene with two dummies: 30176.
- Re-rendered the five eye-height views and added `overview.png`.
- Validator now requires the finished kit to stay between 30000 and 60000 triangles, and allows parapet cliff rocks to drop below the old -0.55 sink limit.

### What did not change
- Concept C / `Bastion.luau` anchors and placements.
- `lobby_collisions.json` gameplay boxes.
- No merge, upload, spend, or Issue #7 post.

### Tests
- Performed: `python3 tests/check_art12c.py`; Python GLB export; Blender 5.2.6 renders of the five eye-height views and one overview.
- Not performed: Blender 5.3.1, Roblox Studio, Creator Hub upload.

## Session 2026-12-31 — ART-12C look pass after Claude review of `3cecf14`

| Field | Value |
| --- | --- |
| Owner assignment | Joshua confirmed the next lobby C version; Claude review `8262074483`; owner lighting request `8263162549` |
| Working branch | `cursor/lobby-c-bastion-a888` |
| Exclusive files | same ART-12C set, plus `assets/blender/lobby_c/lobby_lighting_proposal.json` |

### What changed
- Kept every placement and the `lobby_collisions.json` boxes. SHA-256 remains `31cd070d1cd77b288d81d9d256e739ff6e016f5d69d2e0faa372efa0bcfae871`.
- `limitless_observatory` is a round broken dome with pointed windows, open to the sky, middle left free.
- `tower_gatehouse` has a pointed arch, raised portcullis, corner turrets with spires, and chains.
- `vista_tower` has buttresses, a broken crown, and narrow pointed windows.
- Visual parapet is 3.5 studs. Collision boxes stay 16 studs high. Wall stone moved into texture. Cliff rocks and mist cards sit beyond the wall.
- Stone texture averages are in 70–90/255: wall 81.4/77.4/89.6, floor 81.6/79.6/85.6, obsidian 75.3/71.3/85.6.
- Floor top now faces up and shows large uneven paving slabs, flat at `Y=0`.
- Tower braziers are bowls with coals. Fire stays in code.
- Shop awning and knight silhouettes were kept and slightly extended.
- Training ground `x 34..62`, `z 10..38` stays free except the existing dummies and ring.
- Runtime lighting proposal: `assets/blender/lobby_c/lobby_lighting_proposal.json`. No Lighting code was edited.
- Unique finished triangles: 13000. Placed scene with two dummies: 13168.

### What did not change
- Anchors, collision boxes, gameplay/server/UI/backend.
- No merge, upload, spend, or Issue #7 post.

### Tests
- Performed: `python3 tests/check_art12c.py` PASS; Python GLB export; Blender 5.2.6 before renders of `3cecf14` and after renders of the five eye-height views, overview, and night concept angle.
- Not performed: Blender 5.3.1, Roblox Studio, Creator Hub upload. Instagram reel page loaded only a still and comments; Claude's written guidance was applied.

## Session 2026-12-31 — ART-12C face and shape pass after Claude review of `19daba5`

| Field | Value |
| --- | --- |
| Owner assignment | Joshua asked to add Claude review `8264537866` to the lobby C pass |
| Working branch | `cursor/lobby-c-bastion-a888` |
| Exclusive files | same ART-12C set |

### What changed
- Kept every placement and the `lobby_collisions.json` boxes. SHA-256 remains `31cd070d1cd77b288d81d9d256e739ff6e016f5d69d2e0faa372efa0bcfae871`.
- `glb_io.py` builders now wind closed faces outward. The `terrace_floor` top stayed facing up.
- `validate_lobby_c.py` checks positive signed volume on every closed part. Finished kit: 1183 closed parts, 0 inward. Blockout: 283 closed parts, 0 inward.
- Tower gate is one closed pointed arch joined to the wall.
- Observatory has curved dome ribs, a broken east-southeast edge, and tall framed pointed windows.
- Vista tower has flying buttresses, a jagged crown, and more lit windows.
- Knights have a helm, cloak, and planted sword outline.
- Cliff rocks and mist sit beyond the 3.5-stud wall and read from spawn.
- After the face fix, stone stayed readable at night. Texture averages: wall 74.6/73.4/83.0, floor 79.0/77.8/82.8, obsidian 74.6/73.2/84.6. Cliff rock averages 119.2/119.8/127.2.
- Unique finished triangles: 28828. Placed scene with two dummies: 28996.

### What did not change
- Anchors, collision boxes, training area `x 34..62`, `z 10..38`, gameplay/server/UI/backend.
- No merge, upload, spend, or Issue #7 post.

### Tests
- Performed: `python3 tests/check_art12c.py` PASS; Python GLB export; Blender 5.2.6 before renders of `19daba5` and 640×360 fast after previews of the five eye-height views, overview, and night concept angle.
- Not performed: Blender 5.3.1, Roblox Studio, Creator Hub upload.
- Remaining: knights still read blocky from spawn; the observatory still reads cylindrical from the gate camera; flying buttresses read more clearly from overview than from a close vista crop; some outer diagnostic cameras sit against the wall or in dark rock.

## Session 2027-01-01 — ART-12C dimensional lobby portals

| Field | Value |
| --- | --- |
| Owner assignment | Joshua portal directive `8270472744`; Astra `8270552859`; Claude `8270575032` |
| Working branch | `cursor/lobby-c-portals-a888` |
| Stacked on | `cursor/lobby-c-bastion-a888` / PR [#207](https://github.com/stokes-codes/ASCEND/pull/207) |
| Exclusive files this session | `assets/blender/lobby_c/**`, `tests/check_art12c.py`, `tests/check_portal_fx.py`, `src/client/Effects/PortalFX.luau`, `docs/art/ART12C_LOBBY_BASTION.md`, `docs/art/HANDOFF_LEDGER.md`, `docs/TASKS.md` |

### What changed
- Replaced the empty gate openings with Campaign and Limitless portal meshes and separate overhead signs. After Joshua's review of `735a91b`, Campaign is purple and Limitless is red.
- Campaign uses a dark obsidian pointed arch. Limitless uses a dark iron broken ring. Each portal surface fills the opening from the sill to the arch.
- Words stay on the sign plates. One title per gate. Player counts stay on the bay billboards.
- Campaign portal surface stays at local Z 5.4. Limitless portal surface stays at local Z 8.7, matching the triggers Claude moved in `d359cff`. The new frames do not move those surfaces.
- Each GLB embeds only the textures it uses. Finished kit size is 22.1 MB, down from 101.3 MB at `735a91b`.
- Unique finished triangles: 31316. Collision SHA-256 remains `31cd070d1cd77b288d81d9d256e739ff6e016f5d69d2e0faa372efa0bcfae871`.
- High and Low numbers stay in `portal_fx.json`. This pass does not edit `PortalFX.luau` or `ModeGates.luau`.
- After Joshua's review of `79a5528`, only Limitless was retuned: deep crimson vortex, dark core, five jagged outward shards with faint red cracks, and crimson gate accents. Campaign, sign plates, frame positions, and the Limitless surface at local Z 8.7 were left in place. Straight-on portal-surface hue measured 358.7° on the Blender 5.2.6 render from the authored scene.
- The Limitless portal is now authored in Blender 5.2.6 by `assets/blender/lobby_c/scripts/build_limitless_portal.py`, which creates the geometry, materials, and UVs and exports the GLB. Run `blender --background --factory-startup --python assets/blender/lobby_c/scripts/build_limitless_portal.py -- --mode finished`. Add `--mode blockout` for the blockout GLB, or `--render` to render the gate, wide shot, and Limitless animation from that scene.

### What did not change
- `Bastion.luau` anchors, `lobby_collisions.json`, LimitlessService, ModeScreen, WavePanel, StarterPower, and UI files.
- No merge, upload, spend, or Issue #7 post.
- The lobby review of knights, observatory front, and brick texture is not started.

### Tests
- Performed: `python3 tests/check_art12c.py` PASS, including label UV orientation; `python3 tests/check_portal_fx.py` PASS; Python GLB export; Blender 5.2.6 fast renders of both gates, a wide lobby shot, and straight-on sign close-ups; 12-frame portal animation previews. After the Limitless retune: the same two checks PASS, Campaign GLB and texture hashes unchanged, collision SHA unchanged, and Blender 5.2.6 re-renders of the Limitless gate, the wide lobby shot, and the Limitless GIF from the authored portal scene.
- Not performed: Blender 5.3.1, Roblox Studio, Creator Hub upload.

### What Claude needs to do
1. Import `campaign_portal`, `limitless_portal`, `campaign_label`, and `limitless_label` at the gate anchors in `lobby_layout.json`.
2. Keep the words on the sign plates. Remove the live doorway title so each gate has one name. Keep bay billboard player counts.
3. Wire portal motion in `ModeGates.luau` from the High and Low numbers in `portal_fx.json`. Do not treat `PortalFX.luau` as the integration path.
4. Keep the mode-open triggers at 5.4 studs before the Campaign anchor and 8.7 before the Limitless anchor.
5. Change the Limitless observatory stream to red so it matches the portal.
6. Upload portal textures only after Joshua approves.
