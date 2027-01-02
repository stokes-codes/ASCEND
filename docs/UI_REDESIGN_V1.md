# ASCEND UI Redesign V1 (Draft)

Focused dark-fantasy HUD redesign addressing Issue #7 owner request (`#8301336125`) on a clean branch from `main` (`feature/gemini-ui-redesign`).

## Design Tokens & Reusable Chrome (`src/client/UI/HudChrome.luau`)

- **Surface:** translucent charcoal plates (`RGB(16, 14, 22)`, `0.16–0.22` alpha) with `8px` corners (`99px` pill for `FloorChip`), crisp `1.2px` hairline borders (antique gold `RGB(166, 134, 68)` or muted slate `RGB(88, 80, 114)`), and subtle `1px` top inner bevel highlights.
- **Typography & Hierarchy:** restrained ivory (`RGB(240, 234, 220)`), muted silver (`RGB(174, 168, 184)`), crimson HP, sapphire MP, and antique-gold XP/coin emblems (`RGB(206, 168, 78)`). Zero deprecated hexes (`EBC86E`, `F5C542`, `FFD700`, `EAB308`).
- **Buttons:** replaced flat orange/grey rectangles with crafted primary (forged ember-burgundy + antique-gold rim), secondary (charcoal + hairline rim), and utility (compact obsidian-slate + original geometric icons) variants respecting `ReducedMotionEnabled`.
- **Original Geometric Icons (zero external uploads):** 8-tooth iron cog (`paintGearIcon`), bound antique-gold chest (`paintShopIcon`), and beveled coin medallion (`paintCoinEmblem`).

## Before → After Changes

| Area | Before | After |
|---|---|---|
| **Shop & Settings buttons** (`GearLayout.luau`, `GearController.luau`) | Two oversized stacked flat grey rectangles | One compact horizontal utility strip directly under top-right `Progress` (`Shop & Powers` + `Settings` with geometric icons, `>= 44px` tall, fallback to existing non-overlapping placement on tight screens) |
| **Lobby/Sanctuary HP/MP** (`Slice0UI.luau`) | Always visible in Lobby/Sanctuary | Hidden outside combat/practice (`vitals.Visible = isPractising()`) |
| **Duplicate `+` Shop button** (`Slice0UI.luau`) | Shown alongside `Shop & Powers` | Suppressed when `gear.ready()` is true |
| **Progression cluster** (`Slice0UI.luau`) | Flat coin circle & grey XP bar | Translucent charcoal + antique-gold trimmed plate, beveled coin medallion, antique-gold XP bar |
| **Play / Choose Flame buttons** (`Slice0UI.luau`, `SanctuaryView.luau`) | Flat bright orange rectangle | Crafted forged-ember primary button with antique-gold rim & top bevel |
| **Combat attack/skill slots** (`Slice0UITheme.luau`, `Slice0UI.luau`) | Plain dark squares | `8px` obsidian slots, `1.4px` slate hairline border, subtle `TopRim`, re-centered weapon/skill glyphs, crisp `4px` recessed keybind chips, matching `8px` cooldown sweep |
| **FloorChip & Reject** (`Slice0UI.luau`) | Floating text / unwrapped label | Sleek antique-gold hairline pill (`FloorChip`) + `TextWrapped = true` (`RejectLabel`) |

## Ownership & Preserved Contracts

- Preserved **exact owner combat layout** (top-center floor, top-right progression, bottom-left HP/MP, bottom-center abilities, bottom-right menu).
- Preserved `Theme.panelCornerRadius() == 4`, `Theme.buttonCornerRadius() == 3`, and zero `UIStroke` inside `Theme.styleButton` (`tests/check_u01.py`, `tests/slice0_ui.luau`).
- **Zero overlap with Claude's paused PR `#224`** (`docs/TASKS.md`, `src/client/UI/TeamPanel.luau`, `tests/team_panel.luau` untouched).

## Verification Status

- **Offline (performed here):** `python3 tests/check_ui_redesign.py`, `check_place.py`, `check_isolation.py`, `check_listed.py`, `check_u01.py`, `check_art_manifest.py`, `check_kits.py`, cross-boundary `require()` audit, and weak-table audit.
- **Not run locally:** `luau` CLI tests (`gear_ui.luau`, `slice0_ui.luau`, `check_lobby_focus.py` — `luau` not installed on this Mac) and **matched Studio before/after screenshots** (desktop + `844×390` mobile landscape + compact). Capture Studio screenshots during playtest before Joshua merge approval.
