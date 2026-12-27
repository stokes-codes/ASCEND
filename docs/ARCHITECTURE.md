# Architecture

Rojo maps src/shared to ReplicatedStorage.ASCEND, src/server to ServerScriptService.ASCEND and src/client to StarterPlayer.StarterPlayerScripts.ASCEND.
Shared configs and types are safe for replication, never trusted for authoritative decisions.
Server boot initializes explicit services in dependency order. Client boot initializes input and UI. Add module folders as features land; no empty service stubs masquerading as implementations.

Ownership (create folders when needed):
- Gameplay: server/Combat, Enemies, Tower, Bosses; shared/Powers.
- Backend: server/Data, Progression, Economy, Inventory; shared/Types and Config coordinated with architecture.
- UI: client/Controllers, UI, Effects, Input.
- Architecture: project JSON, bootstraps, contract changes and integration.
- Designer: docs only.

Validate all remotes on the server: types, bounds, ownership, current run, state, cooldowns, rate and feasible action. Server computes rewards and hit results. Use stable IDs, versioned profiles, safe save failure handling and tests for double rewards. No live persistence in initial skeleton. Design co-op run membership explicitly before adding shared combat. Prefer deterministic reproducible encounter seeds.

Studio-built assets remain separate until an agreed source workflow exists; do not sync an existing production place blindly.
