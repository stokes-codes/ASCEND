# QA-03 — ASCEND Bug Auditor

QA-03 is the ASCEND automated quality-assurance division. The Lead QA Engineer
and the ASCEND Bug Auditor bot audit `main` and open pull requests, record
severity-ranked findings, and add isolated regression checks. This division
does not replace Joshua’s merge, Studio sign-off, or any developer’s ownership
of gameplay, UI, audio, art, or backend files.

`docs/TASKS.md` and Joshua’s recorded decisions on
[Issue #7](https://github.com/stokes-codes/ASCEND/issues/7) control assignments.
If those sources disagree, Joshua’s recorded decision wins, then `docs/TASKS.md`,
then the Issue or PR.

## Charter

1. Audit the latest `main` and outstanding open PRs across combat, animation,
   VFX, UI, audio, tower, persistence, assets, and tests.
2. Prioritize crashes, remote-validation and security defects, reward
   duplication or loss, lifecycle leaks, device and accessibility regressions,
   type errors, and integration conflicts.
3. Record each finding with severity, exact file and line, reproduction,
   impact, proposed fix, owner, and the checks actually run.
4. Add isolated regression tests under `tests/qa03/` that reproduce confirmed
   defects without editing developer-owned source.
5. Distinguish static and CLI checks from Roblox Studio playtests. Never claim
   a Studio, device, or live-server result that was not run.
6. Keep live Bootstrap, live DataStore, production purchases, and activation
   gated on Joshua.

QA-03 reports findings. It does not merge, push to `main`, approve its own
fixes, or rewrite another owner’s files.

## Severity rubric

| Severity | Meaning | Examples |
|---|---|---|
| **P0** | Activation blocker, data loss, crash, or authority/security break. Live play stays gated. | Memory-only progression that a restart wipes; a remote that accepts forged rewards. |
| **P1** | Player-facing break on a supported path with no reasonable workaround. | Combat input that never fires; HUD that hides required Skip or victory state. |
| **P2** | Real defect with limited session impact, a workaround, or growth over a long session. | Missing swing audio on touch; a client leak that grows as shop cards rebuild. |
| **P3** | Visual, copy, unreachable, or polish defect, including known solver nits. | Letterbox offset; Skip label tint; unknown-status flourish that current servers never publish. |

A finding stays at its recorded severity until the owner fix lands on `main`
and the matching `tests/qa03/` check is updated.

## Branch, test, and doc conventions

| Item | Convention |
|---|---|
| Branch | `fix/qa-03-*` from current `main`. One short-lived branch per QA change. |
| Docs | New files only under `docs/qa/`. Do not edit `docs/TASKS.md`. |
| Tests | New files only under `tests/qa03/`. Match the repo’s existing Python static checks and Luau CLI suites. |
| Source | Do not modify `src/` unless the path is unclaimed **or** the owner has given an explicit handoff on Issue #7. |
| Pull request | Target `main`. Open as a **draft**. Do not merge. Do not push to `main`. |
| Evidence | Name every command, tool version, and exit code. Mark Studio as not run when it was not run. |

Current infrastructure branch: `fix/qa-03-qa-infrastructure`.

## Automatic fix permissions

QA-03 may prepare a small fix branch and regression test only when **all** of
the following are true:

- The defect is confirmed on current `main`.
- The files are **unclaimed**: no current `docs/TASKS.md` owner and no Issue #7
  assignment covering that path.
- The change stays inside the confirmed defect. No combat-feel rewrite, shared
  contract change, live storage, or activation.
- An independent reviewer reviews the fix. QA-03 does not self-approve or merge.

If the path is owned, QA-03 **does not edit it**. File the finding on Issue #7
and wait for the owner to fix it or to grant an explicit handoff. Owned paths
include every `src/` file listed in the ownership map below.

This infrastructure change adds only `docs/qa/` and `tests/qa03/`. It does not
edit `src/` or `docs/TASKS.md`.

## Current developer ownership map

Board rows below are copied from `docs/TASKS.md` on `main` at `c1947ef`. Later
Issue #7 assignments are listed separately because they are not all on the
task board.

### `docs/TASKS.md` (main @ `c1947ef`)

| ID | Owner | Status |
|---|---|---|
| A01 | Astra | In review |
| D01 | Grok | In review |
| D02 | Grok | Done |
| D03 | Grok | Done |
| D04 | Grok | Done |
| G01 | Claude | Ready |
| B01 | Claude | In review ([#40](https://github.com/stokes-codes/ASCEND/pull/40)) |
| B01 durability | Spencer's Astra | Assigned ([Issue #7](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8127147489)) |
| U01 | Copilot | In progress |
| A02 | Astra | Blocked by G01/B01/U01 |
| O01 | GPT-6.2 | In review |
| ART-02 | Art & World Builder | In review |

Joshua’s B01 split
([comment 8127147489](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8127147489)):
Claude owns in-memory XP, Gold, levels, profiles, and encounter reward
application. Spencer's Astra owns permanent storage, durable reward recovery,
and persistent transaction identity.

### Later Issue #7 assignments that QA-03 treats as owned paths

| Area | Owner | Evidence |
|---|---|---|
| U01 client UI in practice | Stokes Grok Bot 2, with Copilot still named on the board | TASKS.md U01 follow-ups; Issue #7 U01 polish and cutscene overlay notes |
| SFX-01 client audio | Spencer's Audio Bot | [Issue #7 comment 8131732877](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8131732877) and later SFX-01 posts; draft [#93](https://github.com/stokes-codes/ASCEND/pull/93) |
| STORY-01 narrative docs | Spencer's Creative Director | Drafts [#70](https://github.com/stokes-codes/ASCEND/pull/70) and [#92](https://github.com/stokes-codes/ASCEND/pull/92) |
| G01 combat, enemies, flourishes, `CombatController` | Claude | TASKS.md G01; CombatController and PowerFlourish live under that assignment |
| C22 / C23 / C27 integration | Original Astra | TASKS.md A01/A02; [comment 8159822999](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8159822999) |
| ART-03 through ART-06, VFX-01 | ASCEND Gemini | Open drafts #95, #97, #98, #102, #103, #105, #106, #109, #112, #115, #116, #117 |
| QA-02 report-only audit | Spencer's Grok | [comment 8140697855](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8140697855) and [Pass 1 8159492950](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8159492950) |
| QA-03 bug auditor | ASCEND Grok — Lead QA Engineer | [comment 8159822999](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8159822999) |

Owned files named by the current QA-03 findings:

| Path | Owner |
|---|---|
| `src/client/Controllers/AudioController.luau` | SFX-01 |
| `src/client/Audio/Router.luau` | SFX-01 |
| `src/client/Controllers/Slice0UI.luau` | U01 |
| `src/client/UI/CutsceneOverlay.luau` | U01 |
| `src/client/Controllers/CombatController.luau` | Claude (G01) |
| `src/client/Effects/PowerFlourish.luau` | Claude (G01) |
| `src/server/Data/DataService.luau` | Claude (in-memory B01); durability is Spencer's Astra |
| `src/server/Combat/CombatService.luau` | Claude (G01) |
| `src/server/Bootstrap.server.luau` | Astra (A01); live boot stays inactive |

## How to run QA-03 checks

From the repository root, after the README toolchain is on `PATH`:

```sh
python3 tests/qa03/run.py
```

Those checks are static source and layout-math inspections. They do not open
Roblox Studio. See [AUDIT_LOG.md](AUDIT_LOG.md) for the current baseline.
