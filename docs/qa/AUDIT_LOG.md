# QA-03 audit log

Baseline: `main` at `c1947ef2d61f976bef944ba6bb4c539735e5b79b`
(`Merge pull request #118 from stokes-codes/feature/dodge-on-ramps`).

This log records the first QA-03 pass. File paths and line numbers were read
from that checkout. No `src/` file was edited. Roblox Studio was not run.

## Environment and tools

The Linux agent image did not ship Rojo or the Luau CLI. QA-03 installed:

| Tool | Version / identity | How it was obtained |
|---|---|---|
| Python | 3.12.3 (`/usr/bin/python3`) | Already on `PATH` |
| Git | 2.43.0 | Already on `PATH` |
| Rojo | 7.8.1 | GitHub release `rojo-7.8.1-linux-x86_64.zip` |
| `luau` | Luau 0.751 Ubuntu binary, sha256 `2df43919213daf7cd84b822f96793c8382da5c8c6ae17d41d99ba1d6f48c6f58` | GitHub release `luau-ubuntu.zip`. The `luau` binary has no `--version` flag. |
| `luau-analyze` | Luau 0.751 | Same archive |
| `luau-compile` | Luau 0.751 | Same archive |
| `luau-lsp` | 1.71.0 | GitHub release `luau-lsp-linux-x86_64.zip` |
| Roblox types | `scripts/globalTypes.d.luau` from luau-lsp 1.71.0 | Downloaded after the release asset `globalTypes.d.luau` returned HTTP 404 |

Not available before that install: `rojo`, `luau`, `luau-analyze`,
`luau-compile`, `luau-lsp`. Roblox Studio is not installed in this environment.

## Repeatable checks on `main` @ `c1947ef`

Commands are the `tests/README.md` “Repeatable local checks” block, plus
`rojo build` and the other local commands named later in that file. Every
command below was run from the repository root after the tools above were on
`PATH`.

### README repeatable block (41 commands)

| # | Command | Exit | Exact output |
|---|---|---|---|
| 1 | `python3 tests/check_place.py` | 0 | `Building project 'ASCEND'` / `Built project to test.rbxlx` / `Rojo place checks passed` / `Server source boundary passed` |
| 2 | `python3 tests/check_isolation.py` | 0 | `Correctly rejected shared/ServiceTypes.luau` / `Correctly rejected shared/Nested/Other.luau` / `Correctly rejected client/ServiceTypes.luau` / `Correctly rejected shared/Types.luau` |
| 3 | `python3 tests/check_boot.py` | 0 | `C21/C23 staged combat integration passed` / `C19/C23 encounter integration passed` / `C22 transient defeat, timeout and Skip return outages passed` / `SkipReturn owner, replay, early Skip and deadline races passed` / `C23 staged Tower composition passed` / `C22 existing, late, duplicate, leave-during-load and fresh join checks passed` / `C22 transient load retries passed` / `C22 extended recovery and backoff cancellation passed` / `SkipReturn boundary passed with simulated Tower handler` / `C13 join and return replay, stale delivery and HUD recovery checks passed` / `Concurrent win/defeat, state sends	6	run sends	4` / `Repeated runs, Skip replay, disconnect and same-user reconnect passed` / `C23 session requests, owner-only snapshots and real B01 Floor 1 payout passed` / `server simulated boot checks passed` / `client simulated boot checks passed` |
| 4 | `python3 tests/check_adapter.py` | 0 | `CombatAction adapter checks passed` / `G01 parser, guard release burst and handler failure checks passed` / `Session request checks passed (29)` |
| 5 | `rojo sourcemap -o sourcemap.json` | 0 | `Created sourcemap at sourcemap.json` |
| 6 | `luau tests/foundation.luau` | 0 | `Foundation checks passed` |
| 7 | `luau tests/slice0_ui.luau` | 0 | `Slice 0 UI checks passed` |
| 8 | `luau tests/cutscene_overlay.luau` | 0 | `Cutscene overlay checks passed` |
| 9 | `luau tests/cutscene.luau` | 0 | `Cutscene checks passed (7)` |
| 10 | `luau tests/victory_screen.luau` | 0 | `Victory screen checks passed` |
| 11 | `python3 tests/check_u01.py` | 0 | `U01 source checks passed` |
| 12 | `luau tests/combat.luau` | 0 | `Combat checks passed (66)` |
| 13 | `luau tests/combat_input.luau` | 0 | `Combat input: 38 tests passed` |
| 14 | `luau tests/combat_service.luau` | 0 | `Combat service checks passed (42)` |
| 15 | `luau tests/enemy_service.luau` | 0 | `Enemy checks passed (56)` |
| 16 | `luau tests/animation.luau` | 0 | `Animation tests passed: 70` |
| 17 | `luau tests/skill_look.luau` | 0 | `Skill look tests passed: 8` |
| 18 | `luau tests/hero_models.luau` | 0 | `Hero model checks passed` |
| 19 | `luau tests/vault.luau` | 0 | `Sanctuary	47	vault pieces, both gables sealed` / `CinderLanding	59	vault pieces, both gables sealed` |
| 20 | `luau-analyze src/client/Art/VaultLayout.luau tests/vault.luau` | 0 | (no stdout) |
| 21 | `luau tests/audio.luau` | 0 | `Audio: 24 tests passed` |
| 22 | `luau tests/tower_service.luau` | 0 | `Tower checks passed (48)` |
| 23 | `python3 tests/check_solo.py` | 0 | `Solo QA passed: defeat on each floor, five full retries, stale and incomplete trace rejection` / `Cinematic victory title and cleanup passed` |
| 24 | `luau tests/progression.luau` | 0 | `Progression checks passed (20)` |
| 25 | `luau-analyze src/shared/Config.luau src/shared/Lifecycle.luau tests/foundation.luau` | 0 | (no stdout) |
| 26 | `luau-analyze src/server/Combat/*.luau tests/combat.luau tests/combat_service.luau` | 0 | (no stdout) |
| 27 | `luau-analyze src/client/Combat/*.luau src/client/Effects/CombatPose.luau src/client/Effects/CloneGuard.luau tests/combat_input.luau` | 0 | (no stdout) |
| 28 | `luau-analyze src/client/Effects/*Motion*.luau src/client/Effects/LockedSkillPose.luau src/client/Effects/PowerFlourish.luau src/client/Effects/SkillLook.luau tests/animation.luau tests/skill_look.luau` | 0 | (no stdout) |
| 29 | `luau-analyze src/client/Art/ModelLayout.luau tests/hero_models.luau` | 0 | (no stdout) |
| 30 | `luau-analyze src/client/Effects/CutsceneShots.luau tests/cutscene.luau` | 0 | (no stdout) |
| 31 | `luau-analyze src/client/Audio/*.luau tests/audio.luau` | 0 | (no stdout) |
| 32 | `luau-analyze src/server/Enemies/*.luau tests/enemy_service.luau` | 0 | (no stdout) |
| 33 | `luau-analyze src/server/Tower/*.luau tests/tower_service.luau` | 0 | (no stdout) |
| 34 | `luau-analyze src/server/Data/*.luau src/server/Progression/*.luau src/server/Economy/*.luau tests/progression.luau` | 0 | (no stdout) |
| 35 | `luau-analyze src/server/Powers/*.luau` | 0 | (no stdout) |
| 36 | `luau tests/block_release.luau` | 0 | `Block release field checks passed` |
| 37 | `luau-analyze src/server/Network/BlockRelease.luau tests/block_release.luau` | 0 | (no stdout) |
| 38 | `luau tests/art02.luau` | 0 | `7 ART-02 theme tests passed` |
| 39 | `python3 tests/check_art02.py` | 0 | `counts sanctuaryParts=104 arenaParts=140 sanctuaryLights=1/2 arenaLights=1/4 sanctuaryEmitters=6 arenaEmitters=4` / `12 ART-02 world tests passed` |
| 40 | `luau-analyze src/server/Art/Theme.luau src/server/Art/Layout.luau tests/art02.luau` | 0 | (no stdout) |
| 41 | `luau-compile --null src/*/*.luau src/client/*/*.luau src/server/Combat/*.luau src/server/Combat/Roblox/*.luau src/server/Enemies/*.luau src/server/Enemies/Roblox/*.luau src/server/Tower/*.luau src/server/Tower/Roblox/*.luau src/server/Network/*.luau src/server/Data/*.luau src/server/Progression/*.luau src/server/Economy/*.luau src/server/Powers/*.luau src/server/Art/*.luau tests/*.luau` | 0 | `Compiled 29 KLOC into 987 KB bytecode (read 0.00s, parse 0.01s, compile 0.03s)` |

README repeatable block: **41/41 exit 0**.

### Additional local commands from `tests/README.md`

| Command | Exit | Exact output |
|---|---|---|
| `rojo build -o /tmp/qa03-baseline/ASCEND-test.rbxlx` | 0 | `Building project 'ASCEND'` / `Built project to ASCEND-test.rbxlx` |
| `python3 tests/check_wiring.py` | 0 | Same staged lines as `check_boot.py` except the two simulated boot lines, ending with `C23 session requests, owner-only snapshots and real B01 Floor 1 payout passed` |
| `python3 tests/check_art_manifest.py` | 0 | `stalker_v2_1 3460` / `sanctuary_tower_gate_v1 2342` / `keeper_npc_v1 2441` / `gothic_pillar_v1 772` / `gothic_brazier_v1 728` / `gothic_arch_bay_v1 744` |
| `luau tests/c13/waves.luau` | 0 | `C13 two waves, single clear and cancellation passed` |
| `rojo build tests/roof/default.project.json -o /tmp/qa03-baseline/ASCEND-Roof-QA.rbxlx` | 0 | `Building project 'ASCEND Roof QA'` / `Built project to ASCEND-Roof-QA.rbxlx` |
| `luau-lsp analyze --platform roblox --sourcemap sourcemap.json --definitions "@roblox=$ROBLOX_TYPES" src` | 0 | `[INFO] Loading definitions file: @roblox - /tmp/qa03-tools/globalTypes.d.luau` / `[WARN] client does not allow didChangeWatchedFiles registration - automatic updating on sourcemap changes disabled` |
| `luau-lsp analyze --platform roblox --sourcemap sourcemap.json --definitions "@roblox=$ROBLOX_TYPES" --flag:LuauSolverV2=false src` | 1 | Three type errors listed under QA03-007, plus the same `didChangeWatchedFiles` warning |

### Not run

- `rojo serve` and any Roblox Studio Play, Output, Script Analysis, or device pass
- `python3 tests/c13/build.py` (Studio fixture builder)
- Live DataStore, two-client multiplayer, touch, or gamepad hardware
- Headless suites on open draft PR branches

The existing overlay suite `luau tests/cutscene_overlay.luau` passed. That file
covers layout rectangles, Skip debounce, and copy. It does not mount the
Roblox letterbox frames, so QA03-003 and QA03-004 stay invisible to it.
`CutsceneOverlay.luau` itself returns from `setLetterboxShown` when those
frames were never built.

## Findings

All six requested findings were re-read on this checkout. Each one sits in an
owned path, so this pass did not open a fix branch.

### QA03-001 — P2 — Shop audio binding leak

- **Owner:** SFX-01 (`AudioController.luau`); shop rebuild is U01 (`Slice0UI.luau`)
- **Files:** `src/client/Controllers/AudioController.luau` lines 59, 329–343, 363–376; `src/client/Controllers/Slice0UI.luau` lines 1200–1206, 1285–1333, 1345–1351
- **Reproduction:** Open the Sanctuary shop and switch tabs, or close and reopen the shop. `renderShopTab` calls `clearShopCards`, which `Destroy()`s every card `GuiObject` except `UIListLayout`, then creates new card `TextButton`s.
- **Cause:** `bindButton` stores the button in `boundButtons` and appends three connections (`MouseEnter`, `SelectionGained`, `Activated`) through `track`. There is no `Destroying` handler, and `boundButtons[button]` is never set back to `nil`. Destroyed cards stay in the table, and the connection list grows until `teardown`.
- **Impact:** Client memory and connection count grow across a long Sanctuary session. The shop is preview-only today; the leak still runs whenever cards rebuild.
- **Proposed fix (owner):** On `button.Destroying`, disconnect that button’s three connections and clear `boundButtons[button]`.
- **Tests:** `python3 tests/qa03/check_audio.py`. Studio not run.

### QA03-002 — P2 — No swing sound for touch buttons or held/queued attacks

- **Owner:** SFX-01 (`AudioController.luau`, `Router.luau`) and Claude (`CombatController.luau`); touch buttons are U01 (`Slice0UI.luau`)
- **Files:** `src/client/Controllers/AudioController.luau` lines 421–429; `src/client/Audio/Router.luau` lines 293–310; `src/client/Controllers/Slice0UI.luau` lines 1079–1088 and 1923–1927; `src/client/Controllers/CombatController.luau` lines 357–388, 491–493, 811–820
- **Reproduction:** During Combat or Boss, tap the on-screen Basic or Skill1 button, or hold mouse/keyboard Basic so `ActionGate.step` sends the next swing. Keyboard and unprocessed `MouseButton1` still play the swing because AudioController listens to `InputBegan`.
- **Cause:** `Router.onLocalAction` plays `BasicSwing*` and `Skill1Swing` only for `LocalAction`. AudioController emits `LocalAction` only from raw `InputBegan` when `processed` is false, and only for `MouseButton1` or the `KEYS` map. It never reads `Touch`. HUD buttons call `controls.press(actionId)`. Held and queued attacks go out from `ActionGate.step` inside `CombatController` with no audio event. Dodge, Parry, and Block still have later `StateChanged` fallbacks; Basic and Skill1 do not.
- **Impact:** Touch attacks and auto-chained swings are silent except for later hit cues.
- **Proposed fix (owners):** Emit one local action-performed signal from `CombatController.send` and drive swing cues from that signal.
- **Tests:** `python3 tests/qa03/check_audio.py`. Studio, touch hardware, and listening were not run.

### QA03-003 — P3 — Bottom cutscene letterbox anchor and swapped goals

- **Owner:** U01
- **File:** `src/client/UI/CutsceneOverlay.luau` lines 415, 579–581
- **Reproduction:** Mount the overlay in a client that builds Roblox frames and call `show`. Headless `CutsceneOverlay.new` never builds those frames.
- **Cause:** The bottom bar sets `AnchorPoint = Vector2.new(0, 1)`, so `Position` is the bar’s bottom edge. The shown goal is still `UDim2.new(0, 0, 1, -layout.bottomBar.h)` and the hidden goal is `UDim2.new(0, 0, 1, 0)`. Those goals would be correct for the default top-left anchor. With a bottom anchor they swap and offset the bar.
- **Math on a 720 px viewport with a 72 px bar:**
  - Shown goal places the bar at y `[576, 648]`, one bar-height above the bottom edge.
  - Hidden goal places the bar at y `[648, 720]`, which is the correct shown slot.
  - Correct goals for anchor `(0, 1)` are shown `(1, 0)` and hidden `(1, barH)`.
- **Impact:** The Floor 1 letterbox leaves a gap under the bottom bar while shown, and the hide animation does not take the bar off screen.
- **Proposed fix (owner):** Keep anchor `(0, 1)` and set shown to `UDim2.new(0, 0, 1, 0)` and hidden to `UDim2.new(0, 0, 1, layout.bottomBar.h)`, or restore the default anchor and keep the current goals.
- **Tests:** `python3 tests/qa03/check_cutscene.py`. Studio not run.

### QA03-004 — P3 — Skip `UIGradient` tints the button text

- **Owner:** U01
- **File:** `src/client/UI/CutsceneOverlay.luau` lines 633–652; `src/client/UI/Slice0UITheme.luau` lines 1078–1095
- **Reproduction:** Show the overlay and read the Skip label.
- **Cause:** Skip is a `TextButton` whose own `Text` is `SKIP`. `Theme.applyVerticalGradient(skip, "crimson", "crimsonDeep")` parents a `UIGradient` to that same `TextButton`. A `UIGradient` on a text object tints `TextColor3` as well as the background. The chevron is a child `TextLabel` and is not the Skip word.
- **Impact:** Ivory Skip text takes the crimson gradient instead of staying a flat light label.
- **Proposed fix (owner):** Put `SKIP` on a child `TextLabel`, or apply the gradient to a background child frame.
- **Tests:** `python3 tests/qa03/check_cutscene.py`. Studio not run.

### QA03-005 — P0 — Memory-only progression (known activation blocker)

- **Owner:** Claude for in-memory B01; Spencer's Astra for durability. Live boot remains Astra’s activation gate.
- **Files:** `src/server/Data/DataService.luau` lines 1–5 and 45; `src/server/Tower/TowerService.luau` line 54; `src/server/Bootstrap.server.luau` line 17
- **Reproduction:** Earn XP or Gold, then restart the server process. Profiles live in `records` and are documented as lost on restart.
- **Cause:** `DataService` is explicitly memory-only. `TowerService` notes that an owed reward survives Skip, a new run, and leaving, and that only a server shutdown can lose it. Live `Bootstrap.server.luau` still calls `Lifecycle.boot({})`, so this checkout does not run the live reward path.
- **Impact:** After activation, a restart would wipe unpaid or paid progression unless durable recovery lands first. This stays a P0 gate even while boot is inactive.
- **Proposed fix (owners):** Finish B01 durability (open drafts #45 and #119). Keep live boot off until then.
- **Tests:** `python3 tests/qa03/check_progression.py` and `luau tests/progression.luau` (20 checks, memory-only). Studio and a real server restart were not run.

### QA03-006 — P3 — Unknown status falls back to Relic flourish (not reachable today)

- **Owner:** Claude
- **Files:** `src/client/Effects/PowerFlourish.luau` lines 238–244; `src/server/Combat/CombatService.luau` line 289
- **Reproduction:** Publish a `StateChanged.activeStatuses` string that is not in `STATUS_KIND`. Current `CombatService` always publishes `activeStatuses = {}`, so the path is not reachable on this `main`.
- **Cause:** `watchState` starts `"Relic"` for any unknown status string.
- **Impact:** A future non-relic status would play the relic acquisition flourish.
- **Proposed fix (owner):** Start the Relic flourish only for known relic IDs.
- **Tests:** `python3 tests/qa03/check_flourish.py`. Studio not run.

### QA03-007 — P3 — Legacy Luau solver errors in audio modules

ID note: this log’s QA03-007 is the legacy-solver audio type errors below.
Issue #7’s 1:25 PM EST QA-03 post
([comment 8160070440](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8160070440))
used the same ID, QA03-007, for a different item: the PR #113 final-kill flash
surviving a character reset (QA-02 L2). See “Follow-up after PR #113 merged”
at the end of this log. The audio-solver finding keeps the ID QA03-007 here.

Found while running the README’s optional full-source type check. This is the
same class of defect QA-02 recorded as L4 on the previous `main`.

- **Owner:** SFX-01. Draft [#93](https://github.com/stokes-codes/ASCEND/pull/93) already carries solver fixes and is not merged.
- **Files:** `src/client/Audio/Router.luau` lines 271–272; `src/client/Controllers/AudioController.luau` line 460
- **Command:** `luau-lsp analyze --platform roblox --sourcemap sourcemap.json --definitions "@roblox=$ROBLOX_TYPES" --flag:LuauSolverV2=false src`
- **Exact diagnostics:**

```
/workspace/src/client/Audio/Router.luau [game/StarterPlayer/StarterPlayerScripts/ASCEND/Audio/Router](271,19): TypeError: Expected this to be '"floor1" | "none" | "sanctuary"', but got 'string'; none of the union options are compatible
/workspace/src/client/Audio/Router.luau [game/StarterPlayer/StarterPlayerScripts/ASCEND/Audio/Router](272,20): TypeError: Expected this to be '"floor1" | "none" | "sanctuary"', but got 'string'; none of the union options are compatible
/workspace/src/client/Controllers/AudioController.luau [game/StarterPlayer/StarterPlayerScripts/ASCEND/Controllers/AudioController](460,35): TypeError: Types 'a and Model cannot be compared with ~= because they do not have the same metatable
```

- **Default solver:** the same `luau-lsp analyze` command without `--flag:LuauSolverV2=false` exited 0.
- **Impact:** Older Script Analysis / legacy solver reports three errors. Runtime play was not checked.
- **Tests:** the two `luau-lsp` commands above. Studio Script Analysis was not run.

## Coverage gaps, not new product defects

The automated suites on this `main` all exited 0. They do not cover the
QA03-001 through QA03-004 client defects, which is why those findings needed
the new `tests/qa03/` checks. No additional `src/` crash, remote-validation, or
reward-duplication defect was reproduced by the commands in this log.

Open draft PRs were listed for ownership and conflict watch only. This pass
did not re-audit those branches.

## QA-03 baseline suite

Run on `fix/qa-03-qa-infrastructure` after the files below were added. The
suite is a characterization baseline: it exits 0 only while the confirmed
defects are still present.

| Command | Exit | Exact output |
|---|---|---|
| `python3 tests/qa03/check_audio.py` | 0 | `QA03-001 CONFIRMED: bindButton at AudioController.luau:329 tracks connections and boundButtons with no Destroying cleanup; Slice0UI.luau:1200 destroys rebuilt shop cards` / `QA03-002 CONFIRMED: swing cues still come from AudioController.luau:421 InputBegan; Slice0UI.luau:1088 press() and CombatController.luau:491 ActionGate.step never dispatch LocalAction` / `QA-03 audio baseline checks passed` |
| `python3 tests/qa03/check_cutscene.py` | 0 | `QA03-003 CONFIRMED: CutsceneOverlay.luau:579 sets bottom AnchorPoint (0, 1); line 415 uses shown y=648 which places the 720p bar at [576, 648] instead of [648, 720], and hidden y=720 which paints the shown slot [648, 720]` / `QA03-004 CONFIRMED: CutsceneOverlay.luau:633 builds a TextButton, line 642 sets its Text, and line 652 parents a UIGradient to that same TextButton` / `QA-03 cutscene baseline checks passed` |
| `python3 tests/qa03/check_progression.py` | 0 | `QA03-005 CONFIRMED: DataService.luau:5 is memory-only; Bootstrap.server.luau:17 still calls Lifecycle.boot({})` / `QA-03 progression baseline checks passed` |
| `python3 tests/qa03/check_flourish.py` | 0 | `QA03-006 CONFIRMED: PowerFlourish.luau:242 starts Relic for unknown statuses; CombatService.luau:289 still publishes activeStatuses = {}` / `QA-03 flourish baseline checks passed` |
| `python3 tests/qa03/run.py` | 0 | The four checks above, then `QA-03 baseline checks passed` |

`luau tests/cutscene_overlay.luau` still printed `Cutscene overlay checks passed`.
`python3 tests/check_u01.py` still printed `U01 source checks passed`.
Roblox Studio was not run.

## Follow-up after PR #113 merged

Recorded Dec 28, 2026, after `main` moved from the `c1947ef` baseline to
`27e93ea`. This section does not reopen or renumber QA03-001 through QA03-006,
and it does not change the audio-solver meaning of QA03-007 in this log.
No `src/` file was edited. Roblox Studio was not run by QA-03.

### ID collision

| Where | ID | What it names |
|---|---|---|
| This log, PR #120 (`docs/qa/AUDIT_LOG.md`) | QA03-007 | P3 legacy Luau solver errors in `Router.luau` lines 271–272 and `AudioController.luau` line 460 |
| Issue #7, QA-03 post at 1:25 PM EST ([comment 8160070440](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8160070440)) | QA03-007 | PR #113 final-kill flash surviving a character reset (QA-02 L2), described there as draft-PR only |

The two QA03-007 labels are different findings. Later Issue #7 notes from Claude
also call the reset-flash item QA03-007, including the 1:32 PM EST note
([comment 8160276330](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8160276330))
that it was fixed at `e25a8d0` and the 1:40 PM EST merge notice
([comment 8160494080](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8160494080)).
In this log, QA03-007 continues to mean only the audio-solver errors. The
reset-flash item is recorded below as QA-02 L2 / Issue #7 QA03-007, and it is
not given a new QA-03 number.

### PR #113 reset-flash (QA-02 L2 / Issue #7 QA03-007)

Status: **already fixed on PR #113 head `e25a8d0`, and present on `main` after the merge. Not an open defect.**

- PR #113 head `e25a8d08e2f24d197098e992a1dde9a8ecc2f6d6` (`Check the longer final-kill frame`) already ends the final-kill flash when the character body is removed or replaced.
- In `src/client/Controllers/CombatController.luau`, `showFinish` contains:

```lua
-- A reset or a new body ends it early: the drawing shows the old one.
local isGone = not body or body.root ~= current.root
if stage == "Limp" or defeat or isGone then
    finish = nil
    if not defeat then
        ImpactFrame.hide()
    end
```

- The same `isGone = not body or body.root ~= current.root` check is on `main` at the merge commit, at `CombatController.luau` line 493. On the PR head it is line 490.
- The 1:25 PM EST Issue #7 post still described this flash as surviving a reset on PR #113 at `e25a8d08`. That head already had the cleanup, so that description was already stale.

### Merge and local checks

- [PR #113](https://github.com/stokes-codes/ASCEND/pull/113) (`Impact flash on the kill that clears the floor`) merged into `main` as `27e93eab691bef6312d0ec492717846708ad3d8e` on Dec 28, 2026 at 1:39 PM EST. `main` was still at that commit when this follow-up was written.
- QA-03 reran the 41 commands in the `tests/README.md` repeatable local checks block on a detached checkout of `27e93ea`. All 41 exited 0.
- After #113, `luau tests/combat_input.luau` printed `Combat input: 41 tests passed` and `luau tests/animation.luau` printed `Animation tests passed: 71`. `luau-compile --null ...` printed `Compiled 29 KLOC into 992 KB bytecode (read 0.00s, parse 0.02s, compile 0.03s)`.
- Roblox Studio was not run. This follow-up does not claim a Studio playtest of the reset path.
