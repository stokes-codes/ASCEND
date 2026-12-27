# Morning development digest and usage-limit handoff (D01 proposal)

Status: **proposal only**. Do not activate scheduled automation, calendar jobs, or extra API spend from this document. Joshua chooses whether, when, and where a digest runs.

## Morning development digest

### Purpose

Give Joshua one short morning read: what moved, what is blocked, what needs a playtest, and what can start next. The digest reports. It does not merge, assign, purchase usage, or claim Studio tests.

### Proposed format

Keep it under one screen when possible.

```text
ASCEND morning digest — YYYY-MM-DD (timezone)

1. Main
   - HEAD SHA
   - Merged since last digest

2. Open PRs
   - #N title | task ID | draft/ready | CI | grok-review status | needs-joshua?

3. Review / CI
   - Failing checks
   - Advisory QA comments waiting on a developer
   - On-demand Roblox review requested? yes/no

4. Blocked on Joshua
   - Approvals (design, contracts, assignments)
   - Merges
   - Studio playtests

5. Studio playtests needed
   - Branch / commit
   - Checklist link
   - Last recorded result or "not run"

6. Task board
   - Ready
   - In progress
   - Blocked, with the blocker

7. Next ready tasks
   - Only tasks whose dependencies Joshua has actually cleared

8. Usage / handoff
   - Any HANDOFF blocks from yesterday
   - Agents that stopped on limits
   - No purchase recommended unless Joshua asks
```

### Rules

- Quote TASKS.md and PR state. Do not invent progress.
- If Studio was not run, say **not run**.
- If a contract is still a proposal, say **proposal**.
- Do not mark G01 / B01 / U01 unblocked unless Joshua has cleared the gate.
- Do not include secrets, API keys, or billing tokens.

### Schedule options (pick one later)

None of these are active.

| Option | When | Tradeoff |
|---|---|---|
| A. Manual | Joshua or the coordinator posts when a session starts | Zero automation; easy to skip |
| B. Weekday morning | One digest on weekday mornings, Joshua’s local time | Predictable; needs a later owner-approved scheduler |
| C. After merge | Digest only when `main` moves | Quiet on idle days; misses stuck PRs |
| D. On request | Digest only when Joshua asks | Lowest spend; no routine visibility |

**D01 recommendation:** start with **Option A or D** until the label set and Issue tracker exist. Consider Option B only after Joshua approves a channel, a timezone, and a spend cap. Do not wire GitHub Actions cron from this proposal.

### Delivery options (pick one later)

- GitHub Issue comment on a standing “ASCEND digest” Issue
- PR comment only when a digest is about that PR
- Chat message to Joshua

The coordinator does not create the standing Issue until Joshua asks.

## Usage-limit checkpoint and handoff protocol

### Purpose

Stop cleanly when an AI session hits a usage, time, or context limit. Leave the next person or session an exact restart point. Never bypass limits. Never buy more usage unless Joshua explicitly orders a purchase.

### Working rules

1. **Small frequent commits.** Commit each coherent docs or code slice. Do not hold a day’s work in an uncommitted tree.
2. **Push the feature branch** when a checkpoint is stable enough to resume. Do not push to `main`.
3. **One task per branch.** Do not mix D01 docs with G01 combat code.
4. **Record tests honestly.** List commands that ran and commands that did not.
5. **Queue independent work.** If task X is blocked on Joshua, switch to a ready independent docs or review task. Do not start a blocked engineer’s implementation.
6. **Stop at the limit.** When the session warns or fails on usage, write the HANDOFF block and stop. Do not retry in a loop. Do not open a second paid channel to continue the same turn.
7. **No auto-purchase.** Usage top-ups, new API keys, and plan changes are Joshua-only.

### When to write a HANDOFF

Write a HANDOFF block when any of these happen:

- Usage or rate limit
- Session end with unfinished acceptance items
- Need Joshua’s decision before the next edit
- Studio is required and this environment cannot run it
- CI failed and the remaining fix is unclear

Put the block in the **PR description** if a PR exists. If no PR exists yet, put it in a branch note at `docs/handoffs/<branch>.md` only if Joshua has approved that path; otherwise put it in the next PR body. Until that path is approved, prefer the PR description.

Also add the `handoff` label after Joshua creates it.

### Standard HANDOFF block

Copy this exactly and fill every line. Use `none` or `not run` rather than omitting a field.

```text
HANDOFF
- Task ID:
- Branch:
- PR:
- Stopped because: usage limit | time | blocked on Joshua | other
- Last commit SHA:
- Exact stopping point: (file + section, or last completed checklist item)
- Done this session:
- Not done:
- Tests actually run:
- Tests not run:
- Studio playtest: not run | run by <who> on <commit> with <result>
- Blockers waiting on Joshua:
- Exact next step: (one action)
- Independent tasks that can proceed meanwhile:
- Do not: merge to main | change other assignments | purchase usage | edit unapproved contracts
```

### Resume rules

The next session:

1. Reads the HANDOFF first.
2. Checks out the named branch. Does not recreate work from memory.
3. Re-runs only the checks needed to confirm the stopping point.
4. Continues at **Exact next step**.
5. Replaces the HANDOFF when stopping again. Does not leave two conflicting next steps.

### Independent-task queue

Safe to queue while waiting on Joshua, if they stay inside the waiting agent’s assignment:

- Docs clarifications already in scope
- Review-comment replies that do not change contracts
- Test notes that distinguish static checks from Studio

Not safe to queue:

- Unblocking another developer
- Contract edits without approval
- Gameplay implementation on D01
- Live DataStore tests
- Anything that spends new API budget

### Coordinator checkpoint

If Grok Bot hits a limit while coordinating:

- Leave the digest unfinished rather than guessing PR state
- Record which PRs were actually opened
- Name the next digest section to fill
- Do not start a second coordinator session that repeats the same paid review

## What Joshua is asked to approve

- Digest format
- Schedule option A, B, C, or D
- Delivery channel
- HANDOFF block as the required stop format
- Whether `docs/handoffs/` may be used when no PR exists

Until that approval, this protocol is guidance for D01 and later sessions, not an active automation.
