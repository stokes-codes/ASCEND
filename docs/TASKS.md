# Task board

| ID | Owner | Status | Acceptance |
|---|---|---|---|
| A01 | Astra | In review, contracts owner-approved; Studio checks remain | Rojo sync, clean boot, contracts |
| D01 | Grok | In review | Design and balance proposal; see D01 docs below |
| G01 | Claude | Blocked by A01 | Combat and three powers |
| B01 | Codex | Blocked by A01 | In-memory XP, Gold and profile |
| U01 | Copilot | Blocked by A01 | Starter selection and combat HUD |
| A02 | Astra | Blocked by G01/B01/U01 | Five-floor integrated Studio playtest |
| O01 | GPT-6.2 | In review | ASCEND DevOps inbox and opt-in digest; owner review and manual workflow validation |

Owner approves each milestone.

## D01 proposal links

D01 is a docs/design proposal. Joshua approves or overrides before implementation owners treat these files as design truth. These links do not change other task owners, branches, or blocked status.

- [Slice 0 vertical slice](SLICE_0_VERTICAL_SLICE.md) — one floor, Flame, HollowStalker, combat, death, Sanctuary respawn
- [Milestone 1 five-floor specification](MILESTONE_1_FIVE_FLOOR.md) — three powers, three archetypes, HollowSentinel, balance tables
- [A01 contract decision sheet](A01_CONTRACT_DECISIONS.md) — approve or override C01–C23
- [GitHub coordination](GITHUB_COORDINATION.md) — task tracking, labels, review routing
- [Digest and handoff protocol](DIGEST_AND_HANDOFF.md) — proposal only; no scheduled automation
- Pull request: https://github.com/stokes-codes/ASCEND/pull/6

No Luau runtime code changed in D01. No Studio playtest is claimed.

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
  G01, B01 and U01 stay blocked until A01 Studio verification and merge. Studio
  checks remain the final human verification step before merging.
- Follow-up review on PR #5: reject near-zero aim before normalize, cap echoed
  `requestId` length, keep `ServiceTypes` free of a runtime `Types` require, restore
  lifecycle failure tracebacks, and close `ActionRejected.reason` over the shared
  reject-reason union. Server boot still waits only for Config and Lifecycle.

### Resume A01 on feature/architecture-foundation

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
- [ ] Owner-approved [v0.1 contracts](API_CONTRACTS.md) are recorded. Studio
  checks remain the final human verification step before merging. A01 remains open.

## O01 — communication automation proposal

[Shared agent inbox #7](https://github.com/stokes-codes/ASCEND/issues/7) created. [DevOps setup and limitations](ASCEND_DEVOPS.md) document the optional digest, handoffs and owner gates. Local YAML/Python parsing and mocked workflow routing checks passed; live Actions dispatch and daily schedule are not verified. No runtime gameplay changes; no Studio test run; existing task gates unchanged.
