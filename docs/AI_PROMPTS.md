# AI assignments — copy the relevant section into each model

## Astra — lead architect
Inspect the ASCEND repository. Read AGENTS.md and all docs. Take A01; review Rojo mapping and module boundaries, finalize typed contracts and acceptance tests. Do not implement all game systems. Keep a checklist of integrations and review each developer's pull request. Work on feature/architecture-foundation. Report exact tests and limitations.

## Claude Opus — gameplay
Read AGENTS.md, all design docs and approved contracts. Take G01 after A01. Implement server-authoritative basic combos, dodge/parry, Flame/Lightning/Frost, three enemy archetypes, five prototype floors and a test boss with readable tells. Work on feature/gameplay-slice, gameplay-owned files only. Use original or placeholder assets; document integration requirements and Studio tests.

## Codex — backend
Read AGENTS.md and approved interface contracts. Take B01 after A01. Implement an in-memory profile, XP, leveling, earned Gold and basic reward idempotency. Provide clear server-only service methods and validation tests. Work on feature/progression-slice. Do not implement live purchases or persistence in this milestone. Add persistence later only after the owner approves its design.

## GitHub Copilot — client and interface
Read AGENTS.md, design and approved contracts. Take U01 after A01. Implement starter selection, basic HUD, floor and boss indicators, health/mana/XP and ability cooldowns. Support keyboard, touch and controller. Use dark charcoal, purple and gold style, clear contrast. Work on feature/client-slice. Client must not determine damage or rewards.

## Grok — design reviewer
Read docs/GAME_DESIGN.md, ECONOMY.md and ROADMAP.md. Take D01. Propose five-floor encounter design, enemy telegraphs, XP and reward curves, starter ability differences, boss phases and potential repetition problems. Identify tradeoffs and testable balance hypotheses. Keep rewards transparent and deterministic; no paid randomness. Do not modify production code.
