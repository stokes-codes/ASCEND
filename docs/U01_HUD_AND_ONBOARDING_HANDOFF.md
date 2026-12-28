# U01 — HUD and Sanctuary onboarding handoff (D04)

Status: **D04 handoff for Copilot U01**, updated with Joshua’s 27 Dec 2026 **Approved owner decisions** for victory countdown and Skip. Docs only. Not implemented. No Studio playtest has been run.

**27 Dec 2026 combat HUD ruling (Joshua):** keep the ability bar and hide the Foes list, text attack-tell box, flag chips, missed-billboard HP rows, and combat Run label during normal Floor 1 fights. Stalker HP stays on world BillboardGui bars. Attack tells stay on pose and the server floor shape. A Boss phase may still show a top-center boss bar. Stunned combat buttons still dim so the disabled state stays readable. This ruling overrides the older combat tell-timer, flag, enemy-list, and Run-label HUD rows.

**27 Dec 2026 owner-approved HUD layout (Joshua):** middle 70% stays clear. Top-right holds coins, LEVEL, and XP. Bottom-left holds HP over mana. Bottom-center holds equipped ability slots only. Top-center holds an understated floor label. Bottom-right holds compact menu / Sanctuary access. Shop opens only on request.

This file tells U01 how to present Slice 0 (Sanctuary + Floor 1) from contracts that already exist on `main` (`d366633`). It does **not** add remotes, state fields, rejection codes, or gameplay rules. It does **not** edit [API_CONTRACTS.md](API_CONTRACTS.md) or Luau. Astra owns the shared run / victory-deadline / Skip contract. U01 binds to that contract after it exists and must not invent a parallel remote.

Authority order if two files disagree: [API_CONTRACTS.md](API_CONTRACTS.md) and [src/shared/Types.luau](../src/shared/Types.luau), then recorded C01–C23 in [A01_CONTRACT_DECISIONS.md](A01_CONTRACT_DECISIONS.md), then [SLICE_0_VERTICAL_SLICE.md](SLICE_0_VERTICAL_SLICE.md), then D02/D03 presentation briefs. This handoff copies those identifiers. It does not retune them.

U01 displays snapshots only. The client never authors health, mana, damage, XP, Gold, tells, encounter IDs, or rewards.

## Identifier check (read first)

These names are **not** types on `main`. Do not invent replacements.

| Name used in briefs | What exists on `main` |
|---|---|
| `PlayerSnapshot` | **Absent.** Player HUD binds `StateChanged`. |
| `RequestRejected` | Approved C12 payload `{ request: "ChoosePower" \| "StartRun", reason }`. **Not** in `Types.luau` or the `API_CONTRACTS.md` interface table. |
| `RequestSnapshot` | Approved C13 client → server recovery. **Not** in `Types.luau` or the `API_CONTRACTS.md` interface table. |
| `hasIFrames` | Server-only `CombatState`. **Not** on `StateChanged`. Do not draw an i-frame flag from a guessed field. |
| Victory deadline / Skip | Use `RunChanged.returnsAt` and `SkipReturn:FireServer({runId = currentRunId})`. See [contract](API_CONTRACTS.md#victory-return). |

`EquipItem`, `UnlockSkill`, and `BuyItem` exist on the v0.1 table and stay deferred. Slice 0 HUD has no shop, inventory, or skill-tree chrome.

C16 `released` is on `CombatAction` and `Network/BlockRelease.isValid`. Remotes are still unwired.

---

## 1. HUD wireframe (Slice 0)

Landscape. Keep every combat read inside the device safe area (`GuiService:GetGuiInset()` plus a small margin). Obsidian and charcoal panels, subtle white/silver edges, recessed black tracks, and a restrained black-and-purple mist on the Shop / Sanctuary modal. Purple stays atmospheric. Bright lilac outlines and a flat gold XP bar are out. Contrast must hold on obsidian, ivory, crimson, sapphire, and pearl.

### Desktop / keyboard

```text
+------------------------------------------------------------------+
|                         FLOOR 1                    40 +          |
|                                                    LEVEL 1       |
|                                                    XP ####----   |
|                                                                  |
|                    (playfield / world tells)                     |
|                                                                  |
| [HP ##########]     [BAS][DOD][PAR][BLK][SWP]            [Menu]  |
| [MP ######----]                                                  |
+------------------------------------------------------------------+
```

| Region | Anchor | Contents |
|---|---|---|
| Progress | Top-right | Dark-obsidian plate: coin badge, `gold`, bold `LEVEL`, pearl/silver XP bar, Sanctuary `+` |
| Floor | Top-center | Dark-glass `FLOOR n` pill with ivory letter-spaced text |
| Vitals | Bottom-left | Recessed HP over MP housings; `HP`/`MP` tags and `78 / 100` readouts |
| Actions | Bottom-center | Recessed ability tiles with keybind pills for `Basic`, `Dodge`, `Parry`, `Block`, `Skill1`. Drawn icons: `Parry` (`F`) is a ring, `Block` (`Q`) is a gothic shield |
| Menu | Bottom-right | Compact obsidian menu / Sanctuary reopen chip |
| Reject | Top-center under the floor label | One `ActionRejected` or C12 `RequestRejected` line |
| Result | Center | Terminal `Cleared` / `Defeat` / `Conquest` only. On `Cleared`: 5-second decreasing/sliding progress bar, remaining countdown, and **Skip**. The countdown and Skip stay inside the Result panel on desktop and mobile |

Hidden during normal fights: Foes list, text attack-tell box, flag chips, backup enemy HP rows, and the combat floor/phase Run label. Enemy health stays on world BillboardGui bars. Sanctuary hides combat action chrome. It shows vitals, chosen power, starter cards, and the tower-gate prompt.

### Mobile / touch (landscape)

Thumbs own the bottom corners. Do not put timing text under the sticks.

```text
+------------------------------------------------------------------+
|                         FLOOR 1                    coins +       |
|                                                    LEVEL / XP    |
|                         (playfield)                              |
|                                                                  |
| (move stick)     HP/MP     ability slots                 [Menu]  |
| reject line sits under the floor label, never over world tells   |
+------------------------------------------------------------------+
```

- Left thumb: Roblox move stick.
- Right thumb: Basic (largest), then Skill1, Dodge, Parry, Block.
- Parry and Block are separate targets. Block is hold; release on lift.
- `Skill2`, `Skill3`, and `Ultimate` stay hidden or locked in Slice 0. They reject as `Unavailable` if sent.
- Camera look uses the remaining right-side drag area. Do not cover the tell floor shapes.

### Controller focus order

Combat uses bound buttons, not a GUI cursor. Sanctuary menus need a visible selection.

1. Flame card (Slice 0 default focus).
2. Lightning card (visible, locked, not activatable in Slice 0).
3. Frost card (same).
4. Enter tower (`StartRun` with `modeId = "Solo"`), only after `powerId` is set.
5. After `Defeat`, no purchase button and no “continue” prompt. The 2.0 s defeat return owns the beat. No victory countdown.
6. After `Cleared`, focus **Skip**. ButtonA / confirm activates Skip. No purchase button. Auto-return at the server deadline still owns the beat if Skip is unused.

Locked cards stay in the list so Milestone 1 has a landing place, but they must not look selectable in Slice 0.

---

## 2. Contract states and HUD binding map

Connect `StateChanged` and `RunChanged` listeners **before** sending `ChoosePower` or `StartRun` (C01). Ignore stale `revision` values and unsupported `version`. Version starts at 1. Do not invent missing combat or run state.

Handshake: the server pushes full `StateChanged` on join and again after a successful `ChoosePower` or `StartRun`. After `StartRun`, the server also pushes `RunChanged`. Join may have `powerId = nil` and no active run.

If listeners are connected and no snapshot arrives after **3 seconds**, C13 allows `RequestSnapshot` (empty or version-only). Rate limit: **1** request per **2** seconds per player. The client waits those 3 seconds, then retries the existing `ASCEND.Network.RequestSnapshot` remote on the client cooldown until the first `StateChanged` arrives, the retry bound is reached, or the HUD tears down. Do not spam the remote, invent state, or change the request payload. Until that remote exists on the branch, show a waiting state. Do not fill bars from defaults.

### `StateChanged` → vitals and flags

| Field | HUD widget | Notes |
|---|---|---|
| `version`, `revision` | Hidden | Drop stale packets |
| `powerId` | Power label | Optional. `nil` until chosen. Slice 0 expects `"Flame"` after select |
| `level`, `xp`, `xpToNextLevel` | Level + XP bar | `xp` is progress within the level |
| `gold` | Gold count | Slice 0: 0 until a clear grants 40 |
| `health`, `maxHealth` | Health bar + numbers | |
| `mana`, `maxMana` | Mana bar + numbers | Flash on `InsufficientMana` |
| `cooldownEndsAt` | Action pips | Keys are `ActionId`. Values are absolute `workspace:GetServerTimeNow()` timestamps |
| `isDodging` | `DODGE` flag | Text + dash shape. Cooldown still uses `Dodge` |
| `isParrying` | `PARRY` flag | Text + frontal ring |
| `isBlocking` | `BLOCK` flag | Text + shield shape. Mana drains while true |
| `isStunned` | Dimmed combat buttons | Pose + disabled-looking ability bar. The `STUN` flag chip stays hidden under the 27 Dec declutter ruling |
| `activeStatuses` | Status chips | Strings only. Slice 0 may be empty on the player. Do not invent enemy status fields |

Cooldown remaining = `cooldownEndsAt[actionId] - workspace:GetServerTimeNow()`. Clamp at 0. Missing keys mean ready.

### `RunChanged` → floor, enemies, boss

| Field | HUD widget | Notes |
|---|---|---|
| `version`, `revision` | Hidden | Same stale-drop rule |
| `runId` | Debug only | Not required on the player HUD |
| `floor` | Floor number | Slice 0: `1` |
| `phase` | Phase label | `"Combat"` \| `"Boss"` \| `"Cleared"` \| `"Defeat"` \| `"Conquest"` |
| `encounterId` | Optional debug / run chip | Optional field |
| `enemies` | Enemy list | Array of `EnemySnapshot` |
| `boss` | Boss bar | Optional `{ name, health, maxHealth }`. Slice 0 stays empty. Show when `phase` is `"Boss"` |

Terminal phases `Cleared`, `Defeat`, and `Conquest` clear combat HUD chrome, show a short result, then Sanctuary ([API_CONTRACTS.md](API_CONTRACTS.md)).

On `Cleared`, show the approved 5-second victory countdown and Skip. Remaining time = server deadline − `workspace:GetServerTimeNow()`, clamped at 0. The client displays that server deadline. It does not start its own return as authority. `Defeat` shows no victory countdown and no Skip.

### `EnemySnapshot` → enemy rows

| Field | HUD widget |
|---|---|
| `enemyId` | Row key. Match `CombatTell.sourceId` |
| `archetypeId` | Name. Slice 0: `HollowStalker` |
| `health`, `maxHealth` | Enemy health bar. Floor 1 HollowStalker max is 60 |
| `isBoss` | Boss styling. Slice 0: `false` |

Drop the row when that `enemyId` leaves `enemies`. Do not keep a client-side corpse bar.

### `CombatTell` → world tell

The text attack-tell box stays hidden. Tells read from pose and the server floor shape.

| Field | Presentation |
|---|---|
| `sourceId` | Which enemy (match `enemyId`) |
| `tellId` | Tell name. Slice 0: `StalkerSwipe`, `StalkerLunge`, `StalkerRecover` |
| `duration` | Wind-up length of the world tell |
| `startedAt` | Absolute server start. Remaining = `duration - (workspace:GetServerTimeNow() - startedAt)` |

Presentation clocks follow `startedAt`. Recover tells use pose and a missing damage shape so the punish window stays obvious.

### Client → server (U01 sends, never trusts)

| Interface | Payload | HUD use |
|---|---|---|
| `ChoosePower` | `{ powerId }` | Starter cards |
| `StartRun` | `{ modeId: "Solo" }` | Tower gate |
| `CombatAction` | `{ actionId, aim, requestId?, released? }` | Combat buttons. `released` only on `Block` |
| `RequestSnapshot` | Empty or version-only (C13) | Missed-join recovery only |

`CombatAction.aim` is a `Vector3`. Dodge sends the current move vector, or facing if that vector is near zero. Optional `requestId` is a string of at most 36 bytes.

Block: press omits `released` or sends `false`; release sends `released = true`. Both count against the **8/s** cap. A late release after Block already ended is a silent no-op, not `ActionRejected`.

---

## 3. Rejection and error feedback copy

Show **one** short local line. Do not queue a toast backlog. C02: at most **4** `ActionRejected` events per second per player; extras drop. Rejection text must not cover world tell shapes. Pair every line with a non-color cue (icon/shape + optional audio). Color is support.

### `ActionRejected`

Payload: `actionId`, `reason` (`ActionRejectReason`), optional `requestId`. Echo `requestId` only when the client sent a valid one. Invalid `requestId` rejects as `Invalid` and is not echoed.

| `reason` | Copy | Placement | Non-color cue |
|---|---|---|---|
| `Invalid` | Action failed. | Reject line | Broken-square icon. No swing |
| `Unavailable` | Skill locked. | Reject line + that button | Lock shape on `Skill2` / `Skill3` / `Ultimate` |
| `Conflict` | Busy. | Reject line | Body-block icon. Used when a dodge dash is active |
| `Duplicate` | Already sent. | Reject line | Repeat-mark icon. No second swing |
| `Cooldown` | Not ready. | Matching action pip | Pip stays filled; short tick |
| `InsufficientMana` | Not enough mana. | Mana bar + reject line | Mana bar hatch flash; action does not start |
| `Dead` | You fell. | Defeat owns the screen | Combat chrome already clearing |
| `WrongPhase` | Not now. | Reject line | Sanctuary / result phase label stays visible |
| `RateLimited` | Too fast. | Reject line | Cap icon. No extra hits |

Slice 0 `Unavailable` is the expected read for `Skill2`, `Skill3`, and `Ultimate`.

### C12 `RequestRejected`

Do **not** overload `ActionRejected.actionId` with fake combat actions. C12 reasons: `Invalid`, `Conflict`, `Unavailable`, `WrongPhase`, `RateLimited`.

Handlers own the exact `reason`. U01 shows copy for the C12 code that arrives. Do not invent extra codes.

| `reason` | Copy | Placement | Non-color cue |
|---|---|---|---|
| `Invalid` | Request failed. | Under the starter cards or tower gate | Deny mark. Cards stay readable |
| `Unavailable` | Not available. | Same | Lock / closed-gate mark |
| `Conflict` | Already done. | Same | Chosen card or active-run label stays visible |
| `WrongPhase` | Not now. | Same | Sanctuary / result phase label stays visible |
| `RateLimited` | Wait. | Same | Hourglass / wait mark |

Known cases U01 must present without silence: unknown `ChoosePower`; second `ChoosePower`; `StartRun` with `powerId = nil`; `StartRun` during an active run. Slice 0 Lightning / Frost cards stay locked in the UI and must not look selectable. `PowerId` still includes `"Lightning"` and `"Frost"`; this handoff does not add a new reject rule for those IDs.

Until `RequestRejected` exists on the tested branch, U01 still must not fail silently: keep the previous snapshot, keep the button readable, and show the waiting/unchanged state. Do not invent a new remote.

No purchase copy. No “continue for Robux”. No lost-progress scare line.

---

## 4. Keyboard / touch / controller accessibility

D02/D03 left bindings as proposals. These D04 defaults are for U01 implementation. Joshua may remap them. They are not contract edits.

Keyboard, touch, and controller must all reach `Basic`, `Dodge`, `Parry`, `Block`, and `Skill1`.

| Action | Keyboard | Controller | Touch |
|---|---|---|---|
| Move | WASD | Left stick | Left stick |
| Camera | Mouse | Right stick | Right-side drag |
| Jump | Space | ButtonA | Roblox jump, if shown |
| `Basic` | MouseButton1 | ButtonR2 | Large right tap |
| `Dodge` | LeftShift | ButtonB | Dedicated tap; `aim` from move stick |
| `Parry` | F (tap) | ButtonX (tap) | Distinct tap, not Block |
| `Block` | Q (hold) | ButtonL1 (hold) | Separate hold; release on lift |
| `Skill1` | E | ButtonY | Separate tap |
| `Skill2` | 2 | ButtonR1 | Hidden / locked in Slice 0 |
| `Skill3` | 3 | ButtonL2 | Hidden / locked in Slice 0 |
| `Ultimate` | R | DPadUp | Hidden / locked in Slice 0 |
| Confirm menu | Enter / MouseButton1 | ButtonA | Tap the focused card |
| `StartRun` | Enter at the gate, or click the gate prompt | ButtonA on the gate prompt | Large gate button |
| Skip (victory only) | Enter, or click Skip | ButtonA on focused Skip | Tap Skip |

Rules:

- Parry and Block never share a control.
- Hold-to-block works while the key, button, or thumb stays down.
- Dodge with a near-zero stick still dashes along server facing.
- Touch targets: at least **48×48** px, Basic larger. This is a D04 presentation target, not a contract field.
- Leave Space / ButtonA as jump unless Astra/G01 later disable jump for combat.
- Controller camera must keep the active tell shape on screen.
- Timing cues cannot be color-only. Use text, shape, pose, pip fill, and optional audio.
- Mute-safe: tells still read from pose + floor shape + HUD timer.
- Reduced-effects may thin particles. Shapes, poses, pips, and timings stay.
- Do not use red-versus-green as the only success/fail pair.

Flag glyphs (text required): `DODGE` dash chevron, `PARRY` ring, `BLOCK` shield, `STUN` burst. Ability-slot icons use the same defensive language: `Parry` (`F`) is a ring and `Block` (`Q`) is a shield, so the two actions cannot be confused. Health and mana bars also print numbers.

---

## 5. Sanctuary starter-power selection and onboarding

Session power is chosen once. Death and Sanctuary respawn **keep** it. Rejoin or a new Play session clears it (C03). `StartRun` without a chosen power fails.

### Slice 0 steps

1. **Spawn.** Server places the player in Sanctuary. Client already listening. First `StateChanged` may have `powerId = nil`. Show vitals. Hide combat chrome.
2. **Choose Flame.** Cards: Flame selectable; Lightning and Frost visible as locked Milestone 1 silhouettes, not selectable. Confirm sends `ChoosePower` with `powerId = "Flame"`. Success: next `StateChanged` has `powerId = "Flame"`. Second `ChoosePower` is rejected.
3. **Enter Floor 1.** Tower gate sends `StartRun` with `modeId = "Solo"`. Success: `RunChanged` with `floor = 1`, `phase = "Combat"`, `encounterId`, `enemies`. Slice 0 `boss` stays empty. Encounter `F1-Stalkers`.
4. **Fight.** Show world enemy bars, ability cooldowns, HP, mana, floor label, and coins/level. Keep the Foes list, text tell box, flag chips, backup HP rows, and combat Run label hidden. Two HollowStalkers, then two more. No clear banner while wave 2 has not spawned.
5. **Clear.** `phase = "Cleared"`. Combat chrome clears. Short result. Show a 5-second decreasing/sliding progress bar, the remaining countdown from the server deadline, and **Skip**. At zero, the server returns to Sanctuary. Skip returns immediately. Floor 1 grants **48 XP** and **40 Gold** once, independently of countdown, Skip, and arena lifetime. No shop. No paid Skip.
6. **Death.** `phase = "Defeat"`. Combat chrome clears. No victory countdown. After **2.0 s** the server respawns in Sanctuary at full health and mana. Flame stays chosen. Failed floor grants **0** XP and **0** Gold. No purchase UI. Target: controllable Sanctuary under 3 seconds from death.
7. **Retry.** Gate is available again. Same session Flame. `StartRun` `"Solo"`.
8. **Rejoin.** New session: `powerId` resets. Show starter selection again.

### Milestone 1 delta (do not ship in Slice 0)

When Milestone 1 is the active gate, Flame, Lightning, and Frost are all selectable (`Config.StarterPowers`). `Skill2`, `Skill3`, and `Ultimate` unlock on the chosen power. Boss bar appears when `phase` is `"Boss"`. `Conquest` uses the same terminal chrome rule as `Cleared` / `Defeat`. Floors 2–5 are out of this Slice 0 handoff.

### First-run prompts (short, skippable)

Keep prompts to one line, lower-center, never over world tell shapes:

1. Sanctuary, no power: `Choose Flame`.
2. Flame chosen: `Enter the tower`.
3. First `StalkerSwipe`: `Dodge or Parry`.
4. First mana spend: `Watch mana`.
5. First death: `Returned to Sanctuary`.

No lore dump. No compulsory cutscene.

---

## Victory countdown and Skip — U01 acceptance

Approved owner decision. Implement after PR #15 boot/type errors are fixed, and only against Astra’s shared contract.

- [ ] On `Cleared`, show a 5-second decreasing/sliding progress bar, the remaining countdown, and a clear **Skip** button.
- [ ] Remaining time and bar fill follow the server deadline and `workspace:GetServerTimeNow()`. A late or missing deadline does not invent a client-owned return.
- [ ] At zero, wait for the server Sanctuary return. Do not teleport or grant locally.
- [ ] Skip is reachable by keyboard, touch tap, and controller confirm. Touch target at least 48×48 px.
- [ ] One Skip activation is enough. Repeat activation does not send a second distinct return.
- [ ] `Defeat` shows no victory countdown and no Skip.
- [ ] No purchase copy, no paid Skip, no lost-progress scare line.
- [ ] Do not invent a parallel Skip remote. If Astra’s contract is not on the branch, show the waiting/unchanged state and record the playtest row Blocked.

Studio checks: [SLICE_0_PLAYTEST_MATRIX.md](SLICE_0_PLAYTEST_MATRIX.md) `VC-COUNTDOWN-01`, `VC-SKIP-01`, `VC-SKIP-UX-01`. All Observed Results remain **Not run** until a recorded Studio pass.

## Out of scope

- New remotes, fields, or reject reasons
- Editing contracts, TASKS, D01/D02/D03, or Luau
- Shop, persistence, co-op, purchases
- Lightning / Frost kits, Floors 2–5, HollowSentinel spawn
- Claiming Studio, Rojo, or Luau results from this handoff

Playtest rows stay in [SLICE_0_PLAYTEST_MATRIX.md](SLICE_0_PLAYTEST_MATRIX.md) (`HUD-*`, `UX-*`, `VC-*`). All Observed Results remain **Not run** until a recorded Studio pass.
