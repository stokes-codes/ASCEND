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
