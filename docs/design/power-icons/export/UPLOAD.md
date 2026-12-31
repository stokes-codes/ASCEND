# Power icon upload handoff

Claude uploads these files. This branch does not upload, and it does not wire the HUD.

Astra owns live HUD wiring. Do not edit `src/client/UI/Slice0UITheme.luau` or `src/client/Controllers/Slice0UI.luau` as part of the upload.

## What to upload

57 separate PNG files, 256×256, RGBA, in this folder.

Name pattern: `power_<id>_<state>.png`

- `<id>` is the export id in `manifest.json` (`Flame`, `VoltDash`, `CinderSweep`, …).
- `<state>` is `ready`, `cooldown`, or `locked`.

Upload every state. The HUD slots are 48–58 px, so 256 px is enough. Do not upload the 512 masters, the SVG wrappers, or a spritesheet.

Separate images are safer than one sheet: a moderation failure stays on one icon, and the HUD can swap one `ImageLabel` without slicing a sheet. A sheet would also keep unused states in memory.

## How uploads work in this repo today

There is no Tarmac, Asphalt, rbxcloud, Rojo asset config, or upload script. `default.project.json` only maps source. Past mesh and texture uploads were done by Claude onto Joshua's Roblox account, then the returned ids were written into Luau or JSON (`src/client/Art/ModelLayout.luau`, `src/client/Art/Surfaces.model.json`).

Use that same authorized account path. Issue #7 comment 8212091290 allows Claude to upload validated assets to the authorized ASCEND Roblox project, with no credential sharing and no paid upload. The repo does not name a universe id, a group id, or a Roblox Open Cloud key. GitHub workflows only reference `GITHUB_TOKEN`, `XAI_API_KEY`, and `ASCEND_AGENT`.

If Open Cloud is used, the key stays in Claude's existing authorized environment. Do not commit it.

## Where the ids go

1. After each upload, write the numeric id into `manifest.json` under that file's `assetId`. Leave the `rbxassetid://` prefix off.
2. Load each uploaded image back and confirm it matches the PNG.
3. Hand the filled manifest to Astra. Do not invent a HUD module on this branch.

Today the HUD does not read image ids. Ability buttons are built in `Slice0UI.luau` and drawn by `Theme.paintActionIcon` in `Slice0UITheme.luau`. Starter cards use text glyphs from `Theme.powerGlyphs`. When Astra wires the icons, the filled manifest is the source list. A later client module can sit beside the other asset maps; that wiring is Astra's.

## Checks

- 57 files, each 256×256 PNG
- Ready, Cooldown, and Locked for all 19 powers
- No duplicate upload of a file that already has an `assetId`
- Post the ids, the source commit, and any moderation failure on the task thread
