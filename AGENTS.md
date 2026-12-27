# ASCEND — shared instructions for every AI developer

Read README.md and all docs before making changes. Treat GAME_DESIGN.md as the design source of truth; API_CONTRACTS.md is the shared interface contract. Mark proposals as proposals. Never overwrite other developers' work or alter interface contracts without documenting and obtaining approval.

## Workflow
- Pull latest main before branching; use one short-lived feature branch per task.
- Work only on assigned directories/files unless the project owner approves expansion.
- Keep changes small; update TASKS.md with status, tests and known limitations.
- Commit clear changes and request review before merging. Do not push straight to main.
- Never invent test results. Distinguish static checks from Roblox Studio playtests.
- No secrets or credentials in source. No production purchases or live DataStore tests without explicit owner authorization.
- Use strict Luau where practical. Avoid unapproved dependencies. Server owns combat, currency, inventory, rewards, checkpoint and unlock decisions.
- Use original art and audio or appropriately licensed assets. No copying proprietary games.
- Gameplay progression must be achievable without purchases. Sell only clearly specified deterministic items; no paid chance mechanics, wagering, or deceptive purchase pressure.
- Target PC, mobile and controller. Make timing cues readable and accessible.
- Prefer simple, tested interfaces over speculative abstractions.
