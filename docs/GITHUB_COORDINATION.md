# GitHub progress reporting and task tracking (D01 proposal)

Status: **proposal**. Not activated. Joshua must approve before labels, issue templates, or board rules change. This document does not create labels, issues, or automations.

## Purpose

Give ASCEND one reporting path so daily work, reviews, and owner decisions stay visible without double reviews or silent assignment changes.

## Single source of truth

Use three layers. If they disagree, **Joshua’s recorded decision wins**, then `docs/TASKS.md`, then the GitHub Issue or PR.

| Layer | Role |
|---|---|
| [docs/TASKS.md](TASKS.md) | Assignment, owner, status, acceptance. Only Joshua changes owners or unblocks tasks. |
| GitHub Issues | One issue per task ID (`A01`, `D01`, `G01`, …) plus blocker issues. Discussion and checklists live here. |
| Pull requests | Implementation or docs for one task. A PR never silently rewrites another owner’s TASKS row. |

`docs/TASKS.md` stays short. Evidence, Studio notes, and HANDOFF blocks live on the Issue or PR.

Until Issues exist, TASKS.md plus PR descriptions are enough. Creating the Issues is an owner action.

## Team roles (approved)

These roles are recorded as approved for coordination. They do not change existing engineer assignments.

| Role | Who | Authority |
|---|---|---|
| Owner / Playtester / Merger | Joshua | Approves design, contracts, merges, assignment changes, spending, and Studio sign-off |
| Lead Game Designer & Daily Development Coordinator | Grok Bot | D01 design docs, balance proposals, contract decision sheets, morning digest drafts, task-board hygiene proposals |
| On-demand secondary reviewer | Roblox Code Reviewer | Deep Roblox / Luau review when Joshua or the coordinator asks |
| Routine automated reviewer | GitHub Actions Grok QA Reviewer | Advisory PR comments when the `grok-review` label is present and auto-review is enabled |
| Independent technical advisor & supervisor | GPT-6.2 | Independent technical advice and supervision; not a substitute for Joshua’s merge |
| Lead architect | Astra / Codex (A01, A02) | Architecture, contracts after approval, integration playtest ownership as already assigned |
| Gameplay | Claude (G01) | Combat, powers, enemies, floors, as already assigned |
| Backend | Codex (B01) | In-memory profile, XP, Gold, as already assigned |
| Client and interface | Copilot (U01) | Starter selection and HUD, as already assigned |

Do not change Astra, Claude, Codex, or Copilot task IDs, branches, or acceptance lines without Joshua’s approval.

Grok Bot’s earlier prompt text in [AI_PROMPTS.md](AI_PROMPTS.md) still describes a design-reviewer slice. Day-to-day coordination follows the approved roles above. Updating AI_PROMPTS.md is a separate owner-approved docs change.

## Task status vocabulary

Use only these TASKS.md status phrases unless Joshua adds more:

- `Ready`
- `In progress`
- `In review`
- `Blocked by <IDs>`
- `Done`

`Done` requires Joshua’s milestone approval. Studio claims require a recorded playtest. Static checks must be named as static checks.

## GitHub Issues

Proposed Issue title format:

```text
[A01] Architecture foundation
[D01] Design, balance, contract decisions, coordination
```

Proposed Issue body:

```text
Owner:
Branch:
Depends on:
Acceptance: (copy from TASKS.md)
Studio required: yes/no
Links: PRs, decision sheets
```

One open Issue per task ID. Close the Issue only when Joshua marks the task Done.

## Pull request conventions

Every PR targets `main` unless Joshua names another base. Do not merge without Joshua.

Title:

```text
D01 — Slice 0 and Milestone 1 design proposals
```

Body must include:

- Task ID
- Summary of files
- What needs Joshua’s approval
- Tests actually run
- Tests not run
- Known limitations
- Explicit statement if no Luau runtime code changed
- Explicit statement if no Studio playtest ran

Docs/design PRs say so in the first paragraph.

Draft PRs are for unfinished work. Ready PRs are for review.

Do not apply `grok-review` to drafts.

## Minimal label set

Existing GitHub default labels may stay. Add only these project labels after Joshua approves:

| Label | Use |
|---|---|
| `task-a01` … `task-a02`, `task-d01`, `task-g01`, `task-b01`, `task-u01` | Bind Issue/PR to the board |
| `docs` | Design or documentation only |
| `needs-joshua` | Waiting on owner approval, playtest, or merge |
| `studio-needed` | Human Studio playtest still required |
| `blocked` | Cannot proceed |
| `handoff` | Usage-limit or session stop; HANDOFF block present |
| `grok-review` | Opt in to the routine GitHub Actions Grok QA Reviewer |

### `grok-review` rule

The existing workflow reviews a PR only when it is open, non-draft, same-repository, targeting `main`, auto-review is enabled, **and** the `grok-review` label is present. See [GROK_REVIEW_AGENT.md](GROK_REVIEW_AGENT.md).

Apply `grok-review` only when:

1. The PR is ready for review, and
2. Routine automated review is wanted.

Do **not** apply `grok-review` when:

- The PR is a draft
- The Roblox Code Reviewer was just asked to do the same pass and a second routine review would duplicate spend
- Joshua requested a manual workflow run instead

Remove `grok-review` after the advisory comment if further pushes should not spend more API usage. Re-add it when a new ready revision needs another routine pass.

The coordinator does not enable `GROK_AUTO_REVIEW`, create API keys, or raise spending caps.

## Review routing

| Situation | Reviewer |
|---|---|
| Ready implementation or docs PR, routine pass | GitHub Actions Grok QA Reviewer via `grok-review` |
| Architecture, remotes, authority, or disputed QA finding | Roblox Code Reviewer, on demand |
| Cross-cutting technical risk or process supervision | GPT-6.2 |
| Feel, readability, difficulty, fairness | Joshua Studio playtest |
| Merge | Joshua only |

Routine QA is advisory. It is not approval, not a Studio test, and not a merge.

Avoid double review: one routine Grok QA pass per ready revision unless Joshua asks for another. On-demand Roblox review is extra, not automatic.

## Coordinator daily duties

Grok Bot, as coordinator:

1. Read `main`, open PRs, TASKS.md, and review comments.
2. Draft the morning digest in [DIGEST_AND_HANDOFF.md](DIGEST_AND_HANDOFF.md). Do not send or schedule it until Joshua approves a channel and time.
3. Propose TASKS.md status text. Do not change other owners’ assignments.
4. Keep D01 design docs aligned with approved contracts.
5. Stop at usage limits and leave a HANDOFF block.

## What Joshua is asked to approve

- This tracking model
- The label set, including `grok-review` usage rules
- Whether to open one Issue per current task ID
- Whether a PR template file should be added later under `.github/` (not in this docs PR)

## Out of scope

- Changing engineer assignments
- Merging to `main`
- Enabling scheduled digests
- Purchasing API usage
- Editing Luau contracts
