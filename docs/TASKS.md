# Task board

| ID | Owner | Status | Acceptance |
|---|---|---|---|
| A01 | Astra | In review, owner approval pending | Rojo sync, clean boot, contracts |
| D01 | Grok | Ready | Design and balance proposal |
| G01 | Claude | Blocked by A01 | Combat and three powers |
| B01 | Codex | Blocked by A01 | In-memory XP, Gold and profile |
| U01 | Copilot | Blocked by A01 | Starter selection and combat HUD |
| A02 | Astra | Blocked by G01/B01/U01 | Five-floor integrated Studio playtest |

Owner approves each milestone.

## A01 evidence and remaining checks

- On 281c494 the owner confirmed the Explorer layout, clean Script Analysis after
  the client import fix, successful repeated Play sessions and no ServiceTypes
  in the shared client folder. The disposable missing-Lifecycle place produced
  errors without either ready message.
- QA revision on feature/architecture-foundation adds bounded server waits.
  Local checks cover simulated boot, lifecycle order, built-place isolation,
  compilation and Roblox-aware analysis. See [test instructions](../tests/README.md).
- [ ] Repeat Studio analysis, Play and client visibility with the revised server.
  Check delayed and missing dependencies, then restore and repeat clean boot.
- [ ] Owner reviews and approves the [proposed interfaces](API_CONTRACTS.md)
  before any feature depends on them. A01 remains open.
