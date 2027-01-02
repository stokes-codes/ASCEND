# Task board

| ID | Owner | Status | Acceptance |
|---|---|---|---|
| A01 | Astra | In review | Rojo sync, clean boot, contracts |
| D01 | Grok | In review | Design and balance proposal; see D01 docs below |
| D02 | Grok | Done | Slice 0 visual brief, planned playtest matrix and floor variations ([#9](https://github.com/stokes-codes/ASCEND/pull/9)) |
| D03 | Grok | Done | Milestone 1 telegraphs and planned playtest matrix ([#11](https://github.com/stokes-codes/ASCEND/pull/11)) |
| D04 | Grok | Done | HUD and onboarding handoff ([#12](https://github.com/stokes-codes/ASCEND/pull/12)) |
| G01 | Claude | Ready | Combat and three powers |
| B01 | Claude | In review ([#40](https://github.com/stokes-codes/ASCEND/pull/40)) | In-memory XP, Gold, levels, profiles and encounter rewards |
| B01 durability | Spencer's Astra | [Assigned](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8127147489) | Recover profiles and unpaid rewards across disconnects and restarts without duplicate payouts. Required before activation. |
| U01 | Copilot | In progress | Starter selection, combat HUD, approved victory countdown and Skip UI; Studio validation remains |
| A02 | Astra | Blocked by G01/B01/U01 | Five-floor integrated Studio playtest. [Floor proposal and asset checks](M1_FLOOR_ARCHITECTURE.md) pending review. |
| O01 | GPT-6.2 | In review | ASCEND DevOps inbox and opt-in digest; owner review and manual workflow validation |
| ART-02 | Art & World Builder | In review | Sanctuary and Floor 1 gothic prototype; Studio screenshots remain |
| C18 shop timer | Original Astra | In review | Show the server deadline in the gear panel on repeat team floors. Rojo build, both Luau solvers and 16 clock cases passed. Studio still needs two clients, narrow screens, reopening and teammate departure. |
| U01 power icons | Original Astra | In review | PR #197 art on action buttons, starter and gear power cards. Rojo, both Luau solvers, icon and simulated input checks passed. Studio still needs cold loads, altar swaps and phone/controller readability. |

Owner approves each milestone.

## D01 proposal links

D01 is a docs/design proposal. Joshua approves or overrides before implementation owners treat these files as design truth. These links do not change other task owners, branches, or blocked status.

- [Slice 0 vertical slice](SLICE_0_VERTICAL_SLICE.md) — one floor, Flame, HollowStalker, combat, death, Sanctuary respawn
- [Milestone 1 five-floor specification](MILESTONE_1_FIVE_FLOOR.md) — three powers, three archetypes, HollowSentinel, balance tables
- [A01 contract decision sheet](A01_CONTRACT_DECISIONS.md) — recorded decisions C01–C23
- [Future attack library](FUTURE_ATTACK_LIBRARY.md) — idea backlog for higher floors, kept at Joshua's request; nothing in it is approved for building
- [GitHub coordination](GITHUB_COORDINATION.md) — task tracking, labels, review routing
- [Digest and handoff protocol](DIGEST_AND_HANDOFF.md) — proposal only; no scheduled automation
- Pull request: https://github.com/stokes-codes/ASCEND/pull/6

No Luau runtime code changed in D01. No Studio playtest is claimed.

## Slice 0 handoff

[Joshua’s reported Studio pass](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8115155656)
and the [supervisor handoff](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8115275397)
clear C15 for independent work on approved contracts. The pass covers the tested
foundation. Its exact commit and individual fault cases were not reported.
A01 stays in review. A02 still requires all three feature reviews.

| Owner | Branch | First handoff |
|---|---|---|
| Claude G01 | `feature/gameplay-slice` | Flame tuning and combat rules, then HollowStalker on one floor. Coordinate the first shared Powers allowlist entry with Astra (C20). |
| Claude B01 | `feature/progression-memory` | In-memory profiles and idempotent XP and Gold. Test partial retries and duplicate grants. |
| Spencer's Astra B01 | To be confirmed | Coordinate persistent transaction IDs, replay and partial-failure tests with Claude. |
| Copilot U01 | `feature/client-slice` | Starter selection, snapshot HUD and Block press/release fixtures. |
| Astra A01 | `feature/c23-tower-composition` | C23 combat integration and C21 boot checks. Coordinate activation with C19, C22, B01 and U01. |

Use current main as the base. Coordinate C16 consumers before integrating input.
Keep character auto-loading enabled until the complete [C22 spawn change](A01_CONTRACT_DECISIONS.md#implementation-sequence).
Slice 0 precedes the five-floor milestone. Joshua reviews each merge.

## Approved Slice 0 owner decisions — 27 Dec 2026

Recorded from [Joshua, Issue #7](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8126366571). Docs only in this change. No Luau, tests, or Bootstrap edits. No Studio playtest.

1. **Victory precedence.** Same-step final-enemy and player defeat awards victory. Earlier player deaths stay ordinary defeat. Award victory only once. Deterministic tests for both orders and stale/later damage.
2. **Victory countdown and Skip.** Supersedes the earlier 2.0 s victory return. On victory: 5-second decreasing/sliding progress bar, remaining countdown, and Skip. Auto-return at zero. Skip returns immediately on keyboard, touch, and controller. No countdown on defeat. Server owns state, deadline, and transition. Not a paid feature.
3. **Reliable reward recovery.** Replaces any 10 s cutoff. Rewards and retries are independent of countdown, Skip, and arena lifetime. Stable transaction ID, idempotent grants, durable pending/recovery across disconnects and restarts, partial-failure without double grant. **Blocker** until durable recovery exists. Do not claim production readiness.

Details and U01 acceptance: [SLICE_0_VERTICAL_SLICE.md](SLICE_0_VERTICAL_SLICE.md#approved-owner-decisions-27-dec-2026), [U01_HUD_AND_ONBOARDING_HANDOFF.md](U01_HUD_AND_ONBOARDING_HANDOFF.md), [SLICE_0_PLAYTEST_MATRIX.md](SLICE_0_PLAYTEST_MATRIX.md). Astra owns the shared Skip contract. This docs change does not add remotes or change G01 / B01 / U01 / A02 assignments.

Checks for this docs change: `git diff --check`. Not run: Luau tests, Rojo build, Roblox Studio.

### Sanctuary redesign for floors 1–5

Original Astra owns the UI on `feature/ui-f1-5-redesign` from `27e93ea` while U01 is away. Flame selection and solo entry share one button position. A server snapshot switches the action. Lightning and Frost stay locked. Spencer owns persistence. The [inventory proposal](F1_5_INVENTORY_PROPOSAL.md) awaits Spencer and Joshua. Shop and equipment remain previews.

- Passed the 41 existing commands, 80 viewport checks and action cases, Rojo build and Roblox-aware Luau analysis with solver V2. Legacy analysis reports the same three audio diagnostics as main. Disposable copies of #134 and #136 passed slow-save, U01, layout and build checks.
- Confirmed level gains briefly tint the existing XP track and level number. Pure Luau tests cover initial sync, repeated and stale revisions, multi-level jumps and deferred display. In Studio check a single gain, a multi-level reward behind a hidden HUD and reduced motion (static highlight).
- In the C13 Studio preview at 0500f74, desktop Enter selected Flame, empty chat Enter left it unselected, and the emulated phone shop returned to Flame bound. Portrait exposed collisions between the level and shop button and between preview text and controls.
- Follow-up separates level and XP from the shop button, scrolls shop details, aligns the subtitle background with the bottom edge and gates entry while the HUD is disabled. Passed 28 extra HUD layouts, subtitle checks and disposable builds with #143 and #146. The updated Studio pass was blocked by window timeouts.
- Remaining Studio checks include phone rotation and scrolling after the fix, controller focus, opening scene subtitles and Skip, reduced motion and level gains behind results, collapse/reopen, Floor 1 entry and return after defeat.

### Copilot U01 victory-return UI follow-up

The client displays the server-provided Cleared deadline, sends only `{runId}`
for Skip, and waits for the server-published post-return state before restoring
the Sanctuary UI. Focused foundation assertions cover deadline validation,
countdown math, and rejection of unrelated full-resource state updates before
the return deadline. Python syntax validation passed; the boot harness, Luau tests
and Rojo checks remain unavailable because Luau/Rojo are not installed. Studio
validation and live Skip remote wiring must be verified by integration.

### Stokes Grok Bot 2 U01 client follow-up

The victory panel stays up through a paid `StateChanged` snapshot, including
when HP/mana are already full and Skip is pending. `RequestRejected` for
`SkipReturn` clears the pending Skip flag and restores the Cleared UI. A missing
clear baseline adopts the first later snapshot instead of dismissing. If the
post-return snapshot is lost, the client rechecks on the existing tick and may
send C13 `RequestSnapshot` only when that remote already exists. After #49,
the client uses `ASCEND.Network.RequestSnapshot`, waits at least 3 seconds
between asks, and treats a post-deadline recovery answer with `StateChanged`
and no `RunChanged` as the Sanctuary return. Identical paid snapshots do not
dismiss Cleared by themselves. `StartRun` `Unavailable` shows
`Choose a starter power first` only when the latest snapshot has no `powerId`,
and that line is not shown together with `Choose Flame`. Skip binds only
`ReplicatedStorage.ASCEND.Network.SkipReturn` and uses a 48×48 minimum target.
Studio keyboard/touch/controller checks remain open.

### Stokes Grok Bot 2 U01 visual polish follow-up

Rebased onto `main` after #48, #53, #55 and #54. Combat HUD keeps HP, Mana
and a compact ability bar. Joshua chose the full declutter on 27 Dec 2026:
normal Floor 1 fights hide the Foes list, text attack-tell box, flag chips,
fallback HP rows, and the combat Run label. Stalkers keep world BillboardGui
HP bars. Floor tells stay on pose and the server floor shape. A Boss phase
can still show a top-center boss bar. Stunned ability buttons dim. Level, XP
and Gold sit on the Sanctuary menu and result screens. Sanctuary and HUD panels use Scale layout
so the power menu stays below the vitals and inside the viewport. Flame is
the featured starter card; Enter the tower is the ember primary action.
Studio screenshots were not captured. Live Bootstrap stays inactive.

U01 follow-ups, not built in this change:
- TODO: once C18 publishes an explicit returned or pending field, switch
  victory dismissal to that field and drop the current snapshot heuristics.
- Skip-to-Sanctuary delay after an identical return snapshot still depends on
  C13 recovery. Record that delay on `VC-SKIP-UX-01` in Studio. A distinct
  Skip "Returning…" treatment is a proposal awaiting Joshua, not an approved rule.
- C18 pending victory copy stays blocked until the payload and Joshua's 10 s
  scope ruling land. Do not show a confirmed reward after a timeout return
  until that contract exists.

### Stokes Grok Bot 2 U01 HUD animation follow-up

Client UI only. Tabs, power cards, menu buttons, HUD ability buttons, Skip,
and the Sanctuary close control use UIScale press/hover motion. Sanctuary and
result panels scale in on open and shrink/fade out before hiding. Rapid
open/close bumps a generation token so a stale tween cannot leave a panel
invisible or half-scaled. After Flame is chosen, Sanctuary can collapse with
a 48×48 `X` and reopen from a Sanctuary chip. Choose Flame stays on screen
until a power is bound. Victory still keeps Skip and the countdown; result
screens do not gain a dismiss `X`. Joshua's 27 Dec combat HUD declutter stays
in place. Headless Luau tests cover the motion helpers without TweenService.
QA follow-up: Sanctuary stats sit below the 48×48 close header, and returning
to Sanctuary hides the reject panel through the motion runtime so a stale
open/close cannot flash it back. Studio click/open/close play remains unrun.
Live Bootstrap stays inactive.

### U01 obsidian HUD craft follow-up

Client UI only. HUD and Shop chrome drop bright lilac/violet outlines for
obsidian plates, recessed charcoal tracks, and subtle white/silver edges.
Purple stays as a dark mist on the Sanctuary and Shop modal. The gold XP bar
is replaced with a pearl/silver fill. HP/MP bars use tagged readouts, ability
slots use keybind pills, and `Shop.tabs` entries are frozen. Defeat-screen
violet tokens stay intact for `DefeatScreen.luau`. C13 node names and
`LEVEL` / coin / XP text formats stay compatible. Live Bootstrap stays
inactive. Studio playtest remains unrun.
Follow-up: ability slots use drawn sword, dash, shield, diamond, and cross
icons, and the compact Shop tab strip sits below the 48×48 close button.

### U01 Floor 1 HUD polish follow-up

Client UI only. Ability slots now map `Parry` (`F`) to a ring and `Block`
(`Q`) to the gothic shield, matching the D04 frontal-ring and shield glyphs.
Missed join snapshots retry the existing C13 `RequestSnapshot` after the
3-second wait, on the client cooldown, until the first state arrives, the
retry bound is reached, or the HUD tears down. The Result panel keeps the
victory countdown and Skip inside its bounds on desktop and mobile. Icon
fade descendant lists are cached per slot, and the enemy health track keeps
one stroke. C13 node names stay compatible. Live Bootstrap stays inactive.
Studio playtest remains unrun.

### U01 cutscene overlay follow-up

Client UI only. `src/client/UI/CutsceneOverlay.luau` is a passive overlay G01
can mount for Floor 1, Sanctuary Keeper, or boss intros. It does not auto-play
on boot and is not required from Bootstrap. The compact crimson `SKIP  >>`
button is pinned to the bottom-right with safe-area padding, a 48×48 minimum
target, one-shot `onSkip` debounce, and Space / Return / ButtonB while visible.
Letterbox bars, an optional title banner, and a bottom-center subtitle stay
clear of Skip on desktop and mobile sizes. Reduced motion snaps show/hide.
Headless Luau tests cover layout, debounce, copy, and destroy. Studio playtest
remains unrun. Live Bootstrap stays inactive.

### U01 cutscene overlay skip-key and solver follow-up

Client UI only. Follow-up to merged PR #80. Cutscene Skip now matches D04
victory Skip: click/tap the bottom-right `SKIP  >>` button, `Return` on
keyboard, and `ButtonA` when Skip is focused (Roblox `Activated`). `Space`
(Jump) and `ButtonB` (D04 Dodge) no longer skip. Legacy
`luau-lsp analyze --flag:LuauSolverV2=false` nil-comparison errors in
`CutsceneOverlay.luau` are cleared. `onSkip` runs in `pcall` so a caller
error cannot break hide/destroy cleanup. Mounting without `PlayerGui` warns
once instead of parenting to `nil`. Headless tests cover the new skip keys
and the erroring-callback path. Studio playtest remains unrun. Live
Bootstrap stays inactive.

### U01 cinematic floor-cleared screen follow-up

Client UI only. Floor Cleared now uses a full-screen obsidian veil with a
subtle dark-purple mist, pearl/silver triumph glow, gothic `FLOOR CLEARED`
title, and a thin ornamental divider, inspired by the DefeatScreen timing.
Gold, XP, level-up, the auto-return countdown, and Skip stay inside the
existing `Result` container. C13 still observes `ASCENDSlice0.Result`.
Reduced motion snaps the reveal. DefeatScreen, remotes, server code, Types,
and live Bootstrap stay unchanged. Studio playtest remains unrun.

## C23 server adapter — Astra, staged integration

`feature/c23-server-adapter` adds a server-only CombatAction boundary and tests
with an injected handler. No live listeners yet. D02–D04 completion covers design
documents only. The [handoff](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8116259231)
leaves combat with G01 and input with U01.

- [x] Compose the merged adapter and CombatRuntime with injected remotes and
  owner-only snapshots. Exercise staged startup in the C21 boot harness.
- [x] Stage Tower after Enemies and Combat. Route CombatTell to the living
  owner and RunChanged to the runner. Test two simulated runs and return.
- [ ] Activate from Bootstrap only with real enemies, defeat handling, C22 join
  and respawn, B01 readers, U01 remotes and snapshot triggers. See
  [Studio checks](../tests/README.md#c21-and-c23-integration).
- [ ] Verify real Block input and late release with U01/G01, two-player isolation,
  rejection routing, cleanup and limits in Studio. See [adapter checks](../tests/README.md#c23-combat-adapter).
- [ ] Coordinate C12/C13 types separately before implementing recovery or request rejections.

## A01 evidence and remaining checks

- On 281c494 the owner confirmed the Explorer layout, clean Script Analysis after
  the client import fix, successful repeated Play sessions and no ServiceTypes
  in the shared client folder. The disposable missing-Lifecycle place produced
  errors without either ready message.
- QA revision on feature/architecture-foundation adds bounded server waits.
  Local checks cover simulated boot, lifecycle order, built-place isolation,
  compilation and Roblox-aware analysis. See [test instructions](../tests/README.md).
- Follow-up to b3248fd added four reproducible isolation regressions and separate
  wrong-class cases for Config and Lifecycle. No runtime code changed in this follow-up.
- Review follow-up on `cursor/lifecycle-boot-review-4b0c`: Lifecycle now rejects
  yielding init/start callbacks, names the failing component in errors, the client
  waits for `game.Loaded` before the existing ten-second module timeouts, and both
  bootstraps no longer shadow Roblox `shared`. Local checks cover the new yield,
  named-failure and late-load cases. Studio Play on this revision is still open.
- Owner approved the v0.1 contracts in [API_CONTRACTS.md](API_CONTRACTS.md). Shared
  payloads now include Block, combat HUD flags, enemy snapshots, tells and action
  rejection. Server-only ServiceTypes add combat, enemy and boss signatures.
  PR #1 merged. C15 now permits feature work while individual checks remain open.
- Follow-up review on PR #5: reject near-zero aim before normalize, cap echoed
  `requestId` length, keep `ServiceTypes` free of a runtime `Types` require, restore
  lifecycle failure tracebacks, and close `ActionRejected.reason` over the shared
  reject-reason union. Server boot still waits only for Config and Lifecycle.

### Remaining Studio evidence for A01

Record Studio results against the tested PR commit. Earlier Play results predate
the new server waits. Use disposable places with Rojo disconnected for fault tests.

- [ ] Run Script Analysis and two clean Play sessions. Confirm one ready line per
  side per session and five prototype floors in server Output.
- [ ] Check Client Explorer for Config, Lifecycle and Types under ReplicatedStorage.ASCEND.
  Search for ServiceTypes on the client (absent) and server (present only under ServerScriptService.ASCEND).
- [ ] Delay Lifecycle by three seconds. Expect both ready lines after it arrives.
- [ ] On a slow or delayed client load, confirm the client still reaches the ready
  line after `game.Loaded` and the replicated modules arrive.
- [ ] Omit ASCEND, Config and Lifecycle separately. Each case should time out on
  both sides after ten seconds without either ready message.
- [ ] Return to the complete place and repeat clean Play.
- [ ] After C16 wiring, exercise press, release, repeated release, forced exits,
  invalid flags and rate limits with keyboard, touch and controller.

## O01 — communication automation proposal

[Shared agent inbox #7](https://github.com/stokes-codes/ASCEND/issues/7) created. [DevOps setup and limitations](ASCEND_DEVOPS.md) document the optional digest, handoffs and owner gates. Local YAML/Python parsing and mocked workflow routing checks passed; live Actions dispatch and daily schedule are not verified. No runtime gameplay changes; no Studio test run; existing task gates unchanged.

### Astra C19/C23 follow-up — feature/c23-encounter-integration

- [x] Expose the living encounter owner, stage Enemies before Combat and deliver
  C18 synchronously. CLI wiring checks cover queued hits and stale ownership.
- [ ] Claude to validate Tower clear and defeat transitions. Keep activation
  gated on Tower, B01 and C22. In Studio verify collision groups, enemy hits,
  last-wave Burn clear, simultaneous defeat, disconnect and respawn.

### Astra C23 victory contract

- [x] Publish RunChanged.returnsAt and SkipReturn with a staged server adapter.
- [ ] Test
  owner-only Skip versus timeout on two clients. B01 durable recovery,
  C22, U01 and Studio verification remain activation dependencies.

### Astra C22 — feature/c22-player-spawn

- [x] Stage existing and arriving players after Tower. Exercise duplicate
  events, departure during a load, retry, fresh join and delayed return.
- [ ] Verify actual Studio character loads and the full two-player checklist.
  Bootstrap remains inactive. Resolve repeated-load failure UX, Cleared
  character handling, B01 recovery and U01 integration before live play.

### Astra C22 victory respawn — owner approved 27 Dec 2026

- [x] Suppress the cleared character's death callback until Tower returns the
  player. A simulated reset before return reproduces the old double load.
  The Sanctuary replacement still resets normally.
- [ ] Test reset and falling during victory with Skip and timeout in Studio.
  Verify the CombatWiring ActionId annotation under Studio's new type solver.

### C23 Skip binding — Astra

- [x] Bind the injected SkipReturn remote to TowerRuntime once in staged
  startup. Check replay, wrong owner, wrong phase and both timeout orders.
- [ ] During activation supply the real remote alongside the other network
  instances. Verify the U01 button, real latency and two-client isolation.
  B01 durable recovery and C22 Studio fault testing remain open.

### Astra C22 recovery and C23 review follow-up

- [x] Replace three-attempt exhaustion with capped backoff while connected.
  CLI checks cover recovery on attempt eight and leaving during backoff.
- [x] Verify Defeat rejects Skip with the owner's actual run ID and document
  the canonical remote path for U01.
- [ ] Test a transient outage in Studio, verify recovery without a second
  character, and check disconnect during recovery. Live activation stays gated.

### Astra C22 return outages

- [x] Simulate first-load failure on Defeat, victory timeout and Skip. Check
  that recovery loads one replacement and grants each victory once.
- [x] Preserve healthy replacements that arrive during backoff. Restore wait
  stubs between test cases.
- [ ] Run the disposable Studio outage checks in tests/README.md. Record
  actual feedback, real spawn counts and multiplayer timing before activation.

### Integration QA follow-up on d74b8b3

- [x] Match the victory fixture to the optional return deadline. Run foundation
  assertions and strict analysis with the documented CLI commands.
- [x] Single-client Studio tests passed for [join and reset](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8127193826)
  and [all three return paths](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8127286128).
  Injected load failures recovered with one character per transition.
  The fixtures counted reward requests and sent Skip directly.
- [ ] Verify two concurrent players, disconnect during retry, outage feedback
  and actual Skip controls on keyboard, touch and controller before activation.

### C23 reward snapshot follow-up

- [x] Publish the owner's HUD snapshot after settlement, including a Duplicate
  acknowledgement. Simulate early and late payments and an exception during
  delivery. Keep the return snapshot and avoid retrying successful payments.
- [ ] After B01 review, verify a fresh Floor 1 win in Studio with the real
  callback. Expect level 2, 8/55 XP and 40 Gold. Check a second client,
  late payment and victory UI timing. Live activation remains gated.

### C23 session integration

- [x] Stage SessionWiring with the existing StarterPower, SessionRequestAdapter
  and Tower stack. Bind before exposing the Network folder. Keep Bootstrap off.
- [x] Exercise owner-only rejection, join and late join, Flame, Solo, real
  in-memory Floor 1 settlement and listener cleanup with simulated players.
- [ ] Test real client arrival, missed initial snapshots (C13 pending), two
  Studio clients, victory timing and input devices. Durability remains a gate.

### Floor 1 Block and hit-reaction motion

Client-only presentation on `cursor/floor1-block-hit-anims-a4fe`. Player Block brace, blocked-hit absorb, Parry
window and successful deflection, plus player and Stalker hit flinches. During a Stalker wind-up the hit flinch
stops immediately, and walking, idle, recovery and stagger motion fade out over 0.18 s so the tell can settle on
the server pose. Reduced Motion halves those angles. Server combat timing, damage, hitboxes, tells, Types, remotes,
StalkerBody, Bootstrap and Slice0UI are unchanged. Headless `tests/animation.luau` covers the cues. Studio visual
preview and playtest remain open. Blocked-hit absorb follows the server `isBlocking` snapshots, not the local
Block key. Rear-hit flinch while Blocking is still a proposal for Joshua.
## ART-02 — Sanctuary and Floor 1 art prototype

Art-only staged prototype. Greybox collision, spawn pad, Keeper marker, Tower Gate,
Floor 1 pillars, south gate, entrance and five Stalker spawn offsets stay on the
existing contract. Decorative gothic dressing is non-colliding. Palette, lighting
and owner look toggles live in `src/server/Art/Theme.luau`. Live Bootstrap stays
inactive. ART-01 concept images are references only and are not committed.

Static checks: `luau tests/art02.luau`, `python3 tests/check_art02.py`, existing
Python/Luau suites, `luau-compile`, `rojo build`. Construction counts from the
mock after the review fixes: Sanctuary 104 BaseParts, 1 shadowed / 2
unshadowed lights, 6 emitters; Floor 1 140 BaseParts, 1 shadowed / 4 unshadowed
lights, 4 room emitters. These are not Studio measurements.

Not run: Roblox Studio playtest, before/after screenshots S1–S8, mobile device
budget measurement, tell readability with bloom reduced. Open owner picks remain
`stalkerSilhouette` (`chunky` default, `lean` optional) and `keeperStyle`
(`marker` default, `hooded` optional). Stalker look plates are welded to the
animated limbs and tagged with `LookLimb` so G01 death collapse can follow them.
`StalkerAnimator.fall()` uses `LookLimb` to keep the plates on their limbs (#63).

### G01 follow-up after #53

Static follow-up for the six Low notes on merged PR #53. G01 owner and status stay
unchanged. No Studio playtest is claimed.

- Cached pose joints and dodge `RaycastParams` in `CombatController`.
- Server dodge pull-back stays on the dodge-start side of a wall and inside the cap.
- `CombatEffects.prepare` skips parts that cannot be cloned.
- Missing `CombatAction` warns once, retries, and tells the HUD `Waiting`.
- `groundDash.luau` stays: EnemyRuntime still uses it for Stalker lunges.


### C13 recovery QA — Original Astra

- [x] Exercise missing join and return snapshots with the real HUD revision
  gate and server replay. Verify stale delivery, owner isolation, the victory
  grace period and unchanged rewards in simulated play.
- [x] Build an isolated [Studio recovery test](../tests/README.md#c13-missed-snapshot-test).
- [x] Solo on 6e9a045 passed all four checks (+0.440 s). See [evidence](../tests/README.md#studio-evidence-2026-12-28-utc).
- [x] Exercise a delayed first reply, early retry rejection and recovery via
  the HUD retry policy in the CLI wiring test.
- [ ] Run [solo retry QA](../tests/README.md#solo-join-retry-after-a-silent-request)
  with the updated HUD. Two-client timeout and late reward observation are
  deferred under the [solo roadmap](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8135210654).
  Pending victory and explicit return payloads
  still require owner approval. Keep Bootstrap off.
- [x] Align the C13 observer with the #66 Progress panel and check displayed
  level, coins and XP after return. Use bounded waits for session remotes.
  Mock HUD checks passed. Studio timing evidence remains open.

### C27 staging — Original Astra

[Isolated five-floor rehearsal](../tests/c27/README.md) in draft. CLI trace, fake confirmations and Rojo isolation checked. Claude identified a spawn race in Studio. Placement now waits for Workspace. Floors 2–5 now use 85 proxies including the Choir ring, pipes and Well pillars from Gemini’s revised kits. Claude passed the solo route on fb57ab0. Added bounded server resampling for moving gallery prompts. CLI tests cover delayed position, stale markers and distance limits. Studio pending for first E on both galleries, resets, falls, Span edges and two clients. Check wall seams, pipes and pillar collision in Studio. Assets and production approvals remain pending. QA-03 owns general audits.

### A02 integration — Original Astra

- [x] Stage offline solo Floors 1–5 catalog, progression trace validator
  and UI smoke checks in `python3 tests/check_solo.py`. Temporary boss
  and realm milestones remain separate. No runtime activation.
- [ ] Review proposed waves with G01 and design, retain confirmed offline economy references
  with B01, and exercise real transitions in Studio when available.

- [x] [Map dependencies and blockers](M1_INTEGRATION.md) and simulate repeat
  wins, concurrent defeat, invalid Skip, departure and same-user reconnect.
- [ ] Capture updated solo Studio evidence, device measurements and
  durable admission coverage. Keep live activation off.

### Floor 1 Stalker attack motion — draft

Client-only `Weld.C1` follow-through for HollowStalker swipe and lunge. Player
attack swings, `PlayerMotion.luau`, server tell timing, `StalkerPose` shapes,
`StalkerBody.luau`, Bootstrap and Slice0UI stay unchanged. Headless
`tests/animation.luau` covers tell cleanliness, distinct recover arcs, reduced
motion, interrupt continuity and table reuse. Studio visual preview and
playtest remain open. Live Bootstrap stays inactive.

### Client floor-cleared flourish — draft

Client-only `Motor6D.Transform` overhaul of the next-floor / floor-cleared cue.
The flourish waits for `Cleared` / `Conquest`, plays a three-beat brace, surge
and ascent settle, and uses distinct 25-floor checkpoint poses. Sanctuary
reset and character replacement clear the cue and do not replay it. Death
animation, attack swings, Stalker motion, remotes, Types and live Bootstrap
are unchanged. Headless animation tests cover the beats, checkpoints, reduced
motion and pose-table reuse. Studio visual preview and playtest remain open.
Live Bootstrap stays inactive.

### Floor 1 procedural animation polish — draft

Client-only remaining Floor 1 motion on `Motor6D.Transform` for the player and
`Weld.C1` for the Stalker. `StateChanged.isStunned` layers a head/torso sway
and slumped shoulders. A held Block that the server drops, including a mana
break, plays a short guard-break recoil. Standing idle adds a small breath and
weight shift. Entering `Combat` / `Boss` plays a short ready-up. A Sanctuary
`powerId` change attunes Flame, Lightning or Frost with distinct silhouettes
and is skipped if the id is unchanged or combat starts. A Stalker leaving
stationary idle for a hunt plays a crouch and head-snap that fades out during
`StalkerSwipe` / `StalkerLunge`. The floor-cleared / checkpoint flourish never
plays or persists when `health <= 0`, `Humanoid.Health <= 0`, or the phase is
`Defeat`, including a concurrent `Cleared` snapshot. Attack swings, PR #75
Stalker attacks, defeat/ragdoll, Types, remotes, `StalkerBody.luau`,
`Bootstrap.server.luau` and `Slice0UI.luau` stay unchanged. Headless animation
tests cover the new beats, reduced motion, tell fade-out, dead-player
suppression and table reuse. Studio visual preview and playtest remain open.
Live Bootstrap stays inactive.

### Locked skill and power-up procedural animations — draft

Client-only presentation for the still-locked `Skill2`, `Skill3` and `Ultimate`
slots on Flame, Lightning and Frost, plus power-up / relic / elemental surge
flourishes. Player offsets stay on `Motor6D.Transform`. Stalker `Weld.C1`
motion, server `Weld.C0`, combat timing, tells and authority are unchanged.
`Basic`, `Skill1`, `Block`, `Parry` and Dodge poses are untouched. Dead and
stunned snapshots suppress the new casts and flourishes. Slice 0 still rejects
the locked actions as `Unavailable`; no new combat keys were bound. Headless
`tests/animation.luau` covers every new clip, flourish, reduced motion, table
reuse, and regression of the unlocked poses. Studio visual preview and
playtest remain open. Live Bootstrap stays inactive.

### Sanctuary and Cinder Landing roofs — Original Astra #85

- Preserved main 71ddd7d animation and aiming. Dash casts exclude tagged
  camera vaults. Hide old flat ceiling bars locally while vaulted.
- Claude reported gables and arena replacement passed on d131b4c.
- Pending [Studio rerun](../tests/README.md#sanctuary-and-cinder-landing-roofs)
  for late bars, reset, camera zoom, wall dash, aiming and animation polish.
  Keep live Bootstrap unchanged.

### Original Astra · MAX level display · local draft on v39 (2026-12-29)

- HUD hides the XP track at MAX. Victory keeps MAX during reward counting and settlement. Gear drops the next-level promise while preserving transaction messages.
- Pending G01 confirmation of the proposed signal `level > 1 and xpToNextLevel == 0`. v39 still produces positive targets. No server, storage or contract changes. Hold integration until the signal is agreed.
- Passed Luau max_level, slice0_ui, sanctuary, gear_ui and gear, Python check_gear (wiring harness), check_gear_focus and check_u01, both analyzers on the pure helper module and test, changed Luau compilation and Rojo build.
- Studio pending on the integrated copy. Check the last level-up and a repeat victory at cap, Gold and shop feedback, phone layout and controller focus. Return to a below-cap profile and verify the XP bar and next-level text return.

### Original Astra · Cutscene Skip readability · local draft on 7fb8e4c

- Centered the 18px ivory caption and arrows together above the button gradient. Kept the original hit area, focus and activation.
- Passed check_u01, cutscene_overlay, cutscene, first_run, sanctuary, max_level, gear_ui, check_gear_focus, simulated boot, overlay compilation and Rojo build.
- Studio pending for readability at rest, hover and focus, 844×390 touch and physical controller activation. Claude owns the separate tutorial timing follow-up.

### Original Astra · Dialogue on 7fb8e4c · local draft

- Added a gold speaker plate, ivory Skip caption and capped per-grapheme reveal for spoken lines. Reduced motion and unvoiced titles show immediately. Empty lines free space for the altar prompt. Existing overlay calls are unchanged.
- Passed cutscene_overlay (including 2,911 inset layout combinations), cutscene, first_run, sanctuary, slice0_ui, screen_look, U01, simulated boot, Luau LSP with Roblox definitions, compilation, whitespace and Rojo build.
- Studio pending for text wrapping, speaker changes, fast Skip during reveal, reduced motion, the altar prompt at 844×390, portrait rotation, touch and controller focus. No publishing or merge.

### C18 client input review — Original Astra

- D-pad Down now skips lessons only when the tutorial card is enabled. The new input regression failed during the hidden frame before the fix and passed afterward, including processed input and normal Skip.
- Passed camera handover, first run, cutscene, cutscene overlay, test listing, both Luau solver checks on TutorialController and Rojo build.
- Studio pending with a controller. Press D-pad Down during Cinder Landing, confirm hints appear afterward, then press again to skip. Also check replacing the character during the opening before the altar roll.

### C18 input review — Original Astra

- Kept the first finger as the owner of HUD Block. Leaving combat clears the HUD hold so the next floor accepts a fresh press even if the previous release arrives late.
- Reproduced both failures in check_block_input before fixing them. Passed the new test, tutorial input, gate shortcut, settings panel, roll body, U01, camera handover, test listing, combat input, settings, Slice 0 UI, first run, cutscene, overlay, both Luau solvers on Slice0UI and Rojo build.
- Studio pending for two-finger Block, holding across a floor transition, the lobby Store/Return interaction and combat input during Cinder Landing.

### C18 randomized request checks — Original Astra

- Added seeded offline coverage of eight server modules and ten incoming events. The harness tracks handler dispatch, simulated state, reply caps, isolation, departures and retained player references. No production code changes.
- Seeds 1–1000 passed (1,200,000 events). Six deliberate regressions in temporary copies failed on seed 1. Existing adapter, gear and test listing checks passed.
- Service doubles model state changes. Studio still needs real replication, simultaneous clients, disconnects during callbacks and cooldown timing. No live services exercised.

### C18 player text review — Original Astra

- Updated team cards to account for shared bosses, clarified that level 5 starts power trials and added Iceguard's four-second window. Power cards follow the input device and current key labels. No tuning, victory or defeat changes.
- Added player_text comparisons for mode sizes, chest and weapon prices, armor effects, weapon sharpness, earned looks, trial progress, skill descriptions and key labels. All 132 documented Luau/Python test, analysis and compile commands passed, plus Rojo build, sourcemap and both Luau solver checks on the changed modules and test.
- Static review cannot verify every runtime string. Studio pending for mixed-input switching on the open Powers tab, rebinding, small-screen wrapping, live shop prices, revive offers and team countdowns.

### C18 unused code review — Original Astra

- Removed permanently hidden run, flag, enemy title and action name widgets, their update paths, unused theme helpers, legacy glyphs, two palette entries and 15 unused copy entries. Updated checks to follow the live Play button and icons. Kept the panel motion assertions in a typed helper so Luau checks each phase independently.
- Left staged wiring, reward integration, WorldPresentation, externally observable attributes and fallback shop paths intact. All 16 named remote events had client references. Static searches cannot rule out external or dynamic consumers.
- Passed 132 documented test/analysis/compile commands, Rojo build and sourcemap, both Luau solvers on the changed modules and UI test, and whitespace. Studio pending for HUD layout, floor and boss labels, cooldowns and stun indicators.

### C18 controller review — Original Astra

- Reproduced hidden Play focus, unavailable revive and store selections, missing mode and Limitless focus on controller pickup, hidden equipment activations and disabled ending focus using real Luau callbacks with simulated input. Fixed each group on feature/astra-controller-check from fe60c3f. B now dismisses the Limitless summary. No default binding, red Skip or result screen appearance changes.
- Passed 141 documented Python, Luau, analysis and compile commands, Rojo build and sourcemap, both Luau solvers for the changed sources and whitespace.
- Studio pending with a physical controller. Traverse every tab and shelf, switch devices with a menu open, check B and A during menu handoffs, test queue start during shopping, hold A across the altar, chest, boss order, Skip and results, and verify no jump or combat action leaks through. Simulated callbacks do not reproduce engine navigation or action processing.

### Limitless choice QA on d28755a · Original Astra · awaiting Claude review

- Offline tests cover controller focus callbacks, input switches, repeated confirmation and one idle member in all nine duo, trio and squad positions. All 143 documented Python and Luau commands passed, plus Rojo build, sourcemap and both Luau LSP solvers.
- Separate probes found a late pick can beat the next server Step and a simulated card activation after hide can select a hidden button. Claude owns both gameplay files.
- Studio still needs real controller navigation, release during timeout, and a multi-client run with one idle teammate. Verify one Flame fallback, one opening wave and no hidden focus.

### COS-01 cosmetics art review fixes — draft

Stacked on PR #195. Cape cloth, armor fit on the R15 reference body, and offline checks were revised. `python3 tests/check_cos01.py` passed. Blender 5.2.6 export and fit renders were run. Blender 5.3.1 and Roblox Studio were not run. No merge, upload, or spend.

### COS-01 cuirass corners and presentation — draft

Stacked on PR #208. Cuirass shells are rounded boxes that cover the torso corners, including the top corners after the ArmorSlots `-0.2` attach. Helmet faces stay closed, matching Gemini. The generator accepts `--seed`. Worn PBR and a preview-lighting proposal were added. `python3 tests/check_cos01.py` passed. Blender 5.2.6 export and labeled R15 before/after renders were run. Blender 5.3.1 and Roblox Studio were not run. No merge, upload, or spend.

### G01 layered sounds (2027-01-01)

Joshua: "Yes, build them" (the sounds of PR 214, without uploading anything). `feature/layered-sounds`, on top of
`feature/private-teams` and PR 214's `feature/sfx-01-round2`. Draft, not merged, nothing uploaded.

- 95 mixes of the ledger, the dodge and the common death cry play as one to four store sounds each (`src/client/Audio/Layers.luau`).
- Levels and starting points come from loudness measured in Studio. The dodge sound used to be heard 1.1 s late.
- All 100 store sounds loaded in Studio. Whether every id may play in the published game needs a check there.
- Open: Joshua's ears, a phone, and the new monsters of Floors 6 to 100, which still share four general attack warnings.

### G01 lobby leftovers and beginner numbers (2027-01-01)

Branch `feature/lobby-polish`, from main 64db1e2. Owner approval to merge: open.

- [x] The stall of the Bastion shows five looks the shop has (uploaded models, nothing new uploaded) on a dark cloth. They load after the room, which never waits for them.
- [x] The practice card stands at the left while somebody practises, clear of the targets. Narrower than 700 pixels it stays in the middle.
- [x] Studio, one player, desktop: stall and card seen. Not tested: phone, controller, two clients.
- [x] Owner, 2027-01-01: "give only admin the ability to skip floors". A "Floors" button (key J) in a Campaign run, for the owner of the game or of its group, and for whoever opens the place in Studio. The server decides and refuses everybody else. A skipped floor pays nothing and does not count as climbed. Not in Limitless. More admins: `extra` in `src/server/Admins.luau`, empty now. Tests: `tests/admins.luau`, `tests/floor_panel.luau`, `tests/tower_service.luau`, `tests/check_random_requests.py`.
- [x] Owner, 2027-01-01: "add a level skip but for robux", never past "any boss fights or cutscenes". One skip is one floor up. Floors 1, 5, 25, 50, 75 and 100 cannot be skipped before the player has beaten them in the same visit (nothing is saved yet). Only alone and during a fight; a skipped floor pays nothing. A purchase that could not be used is kept and used with the next press. Tests: `tests/skips.luau`, `tests/tower_service.luau`. Studio: 2 to 5 skipped, refused at the Sentinel. Open: the developer product and its price (`skipProduct` in `src/server/Tower/Tuning.luau` is 0, so a live place offers nothing), and saving used receipts first, as for the paid revive.
- [x] Owner, 2027-01-01: "when you get to any boss fight then you should have a check point there. there is no cutscene on the boss fights, and i want added new mechanics for the boss fights". Floors 5, 25, 50, 75 and 100 are checkpoints: the next climb starts there, or one floor after a boss that was beaten; a team starts at the lowest checkpoint among its members; the hall offers Floor 1 instead. Kept until the player leaves the game, because saving is not built. Every boss has an entrance scene of 3 s, once per visit, ended by Skip, and cannot hurt or be hurt before it is over. New mechanics: parries and blows fill a break bar (5, or 6 for the Uncrowned, times the team) that puts the boss on the floor for 3.5 s at 1.6 times the damage, and each of its two breaks is a trial in which nothing hurts it: outlast it, find the real one, or defeat its guards. Lines, words and numbers are provisional. Tests: `checkpoints`, `boss_trials`, `cutscene`. Not done: a full boss fight won by a person, and two players in real Studio.
- [x] Owner, 2027-01-01: "Yes, build them" and "i want the cut scenes to match the story". Floors 5, 50, 75 and 100 have their own defeat scene too, and all five speak the story director's words (issue 7, comment 8292676057; `docs/plans/2027-01-01-boss-endings.md`). The question after Floor 100 waits for the scene. Each ran to its end in Studio. Joshua: "i like". Open: two real players, a phone.
- [x] Joshua, 2027-01-01: "yes" to the story director's cinematic for leaving the tower, with a version for staying (`EndingShots`, `EndingStage`, `tests/ending.luau`). Open: Joshua's verdict, two real players, a phone, reduced motion.
- [x] Owner, 2027-01-01, yes to Cinderlock's defeat scene as the first example (`docs/plans/2027-01-01-boss-endings.md`). After the final-kill light he kneels, his chains fall, he lays the hammer down and turns to ash, 6.6 s, once per visit, on each screen by itself. Skip and Return end it; the victory screen waits for it; the hammer stays until the player leaves the floor. Later wins and Limitless end as before. Rewards are paid before it starts. Lines are proposals. Tests: `cutscene`. Studio, one player: whole scene, Skip, next floor. Not tested: two players, phone, controller, reduced motion. The other bosses wait for a verdict on this one.
- [x] Owner, 2027-01-01, yes to the blood red Limitless portal: five pieces uploaded and connected. The 86 sound mixes of PR 214 were reviewed and none was uploaded: the files are not in the repository, and nearly all are mixes of store sounds whose licence to upload again nobody has shown.
- [x] Owner, 2027-01-01: "for each que have like i thing where anyone can join you until its filled up but you can put a private lock on it and the person has to ask you to que with you". A team takes anybody until it is full. Whoever was there first can press Make private; others then stand at the door and press Ask to join, and get Let in or No. One no counts for that team. Anybody can take another team instead, so a locked team blocks nobody. The sign over each spot says how many wait and whether it is open. Same rules in Campaign, Limitless and the split lobby (`server/Tower/Gathering`). Details and words are provisional. Test: `tests/gathering.luau`.
- [x] Owner, 2027-01-01: "add in a robux sword and armour that are better than all the ones that can be bought with coins and will keep from campighn to limitless". Eclipse Blade (+340 %, never dull) and Eclipse Plate (80 % less damage, +36 %), names are proposals. Game passes, asked from Roblox at every join, so they are there in every mode and place. Gold cannot buy them. This replaces the earlier rule that the Robux shop sells looks only; the other items stay looks. Existing models in new colors, no uploads. Open: the two game passes and their prices, which only the owner can create (`passId` is 0, so nothing is for sale in a live place).
- [x] Owner, 2027-01-01: "on floor 11 some of the graphics are weird". Every third floor above 5 wore old wall pieces of Floors 2 to 5 in the wrong colors, and eight ring floors had bare blocks as posts. Each part of the tower now has only its own pieces, and posts are pillars with a lantern. Test: `tests/room_dress.luau`, all floors.
- [x] Owner, 2027-01-01: armor and swords matter more, and Floor 1 is only a tutorial. `tests/gear_worth.luau` keeps the rules.
- [x] QA finding on PR 217 (hub 8288887194): whoever killed each Stalker of Floor 1 during its warning saw the Dodge hint three times. Now the next attacker teaches the defence that was seen least. Test: `tests/first_run.luau`. Not played in Studio.
  - Armor takes away 12 % (first set) to 77 % (last set) of a hit, before 10 to 23 %. The best sword adds 300 % damage, before 80 %. Prices unchanged.
  - Above Floor 5 enemies hit harder the higher it goes, and have more health. A usual hit on Floor 99 ends a player without armor in 2 hits (before 6), with the best set in 7 to 8 (before 8). With the best set on Floor 1 it takes 33 hits.
  - With the set and sword of its part of the tower a floor is about as hard as before (simulated against main on Floors 20, 45 and 90).
  - Floor 1, first time: three Stalkers one by one (60, 48, 48 health) with slow attacks, one for each way to defend, then two with 36. The first had 240. Later visits: 30 health instead of 48, one attack at a time.
  - Limitless uses the same numbers. Not played in Studio.
- [x] Owner, 2027-01-01: "Make it easier". Floor 4 has 80 % health instead of 90 %, waits longer between attacks, strikes twice less often and aims less far ahead. Simulated first tries of an average player: from 38 to 50 % to 61 to 66 %. Other floors unchanged. Studio: not played.
- [x] Before that: Floor 4 was a steep step for an average player (simulated first tries, own level, no armor): Floor 1 100 %, Floor 2 72 to 85 %, Floor 3 75 %, Floor 4 38 to 50 %. AshCantor's bolt does the most damage there. Floor 3 was measured without a power.
