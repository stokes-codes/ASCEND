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

### C18 server candidate on G01 #132

Original Astra 6.3 · Draft on de3b25c with Claude’s published a8b5ec3 changes. Carries the server side of #124.
Bootstrap remains inactive and lastFloor stays 1. No shared type edits.
The staged server emits the proposed Securing and Returned phases in the
isolated harness. Joshua must approve shared snapshot changes and U01 must
handle both phases before activation. Claude owns the Studio play copy.

- Settlement precedes the inter-floor delay, gate or final countdown.
  Ten seconds releases an unpaid room without dropping the retry.
  Timed replays and crossings check the original living character.
  goUp records the climb only after the next encounter starts successfully.
- Run the README checks plus `luau tests/advance/check.luau` and
  `luau tests/advance/handoff.luau`. The advance fixture models proposed
  choice and hint behavior only. No new choice or hint UI is wired.
- In a disposable copy, overlay the six src/server/Data/Reward*.luau
  modules from #45 ad5f57411b8c8033a45562295de8a767343a196f.
  Run `luau tests/integration/five_floor_settlement.luau`,
  `luau tests/integration/victory_restart.luau` and
  `python3 tests/check_wiring.py --reward-refresh`. These use fake storage.
- Passed 52 README commands including 71 Tower checks, optional suites,
  Rojo build and new Roblox solver. Old solver reports three remaining audio errors
  (Router and AudioController). EnemyService now passes.
- Studio pending with U01 and Claude. Test death at the crossing boundary,
  character replacement during replay, resets, late settlement, reconnect,
  current-owner HUD refresh, gate hint delay, boss defeat, terminal Skip
  and two-player isolation. Check normal-strength enemies and device input.

The two-player Tower fixture now suspends one payment during the other
player’s advance, disconnects the waiting player and verifies that a late
reply cannot move a replacement. The optional B01 wiring fixture also rejects
two join scheduling attempts and runs retained callbacks. Original Astra
owns the proposed heartbeat retry in the fake composition. It retries the
registered owner’s scan after 1s then 2s, caps backoff at 30s and cancels
on leave. No grant, rejoin or manual scan is needed for the idle player.
Real runtime wiring and Studio lifecycle tests remain pending. Rerun the
delayed profile case with U01 once a compatible client is available.

### C18 Studio handoff after 7ad08de

Claude reported a five-floor Studio clear, crossing death, character replacement,
replay, and 3s and 12s saves with one player, weakened enemies and memory
storage (Issue #7, comment 8170248743). The 12s case released the arena but
left the Floor 1 label visible and the Sanctuary menu closed. A CLI probe fed
Tower snapshots to Slice0UIState.isRunSnapshot and confirmed Combat was
accepted while Securing and Returned were rejected. **Release blocker for U01.**
After shared phase approval and the HUD patch, retest the slow save, one late
payment, the restored menu and a fresh run. Two-client Studio, normal combat
and devices remain pending. EnemyShapes matches Claude’s 73a1296 correction.

### C18 solo early return during a pending save

Original Astra · Isolated proposal on #134 bd99331. Check the original
arena character for confirmed death while Securing, including when a grant
resumes before the next heartbeat. Release the room with Returned and keep
the same transaction pending. Missing or replaced characters alone still
use the existing timeout.

- Passed 52 README commands including 72 Tower checks, HUD 0/3/12s,
  advance, rejected entries, cast teardown, Rojo build and new Roblox solver.
  Old solver still reports the three inherited audio errors.
- With the disposable #45 ad5f574 overlay described above, run
  `luau tests/integration/early_return.luau`. All 18 combinations passed
  with fake writes, including lost replies and a fresh run before payment.
- Claude to verify in isolated solo Studio. Reset two seconds into a 12s
  save. Expect one prompt return, no gate or victory overlay, an available
  Sanctuary menu and one late payment. Start again before the payment and
  verify the new fight remains active. Repeat alive as a timeout control.
  Live storage and activation remain outside this proposal.
