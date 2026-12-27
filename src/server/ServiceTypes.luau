--!strict
-- Owner-approved v0.1 server-only interfaces for the solo prototype.
-- Keep this module under ServerScriptService.ASCEND. Do not replicate it.
-- CombatAction and FailureReason must stay aligned with ReplicatedStorage.ASCEND.Types.
-- This types-only module does not require Types at runtime.

export type ActionId = "Basic" | "Dodge" | "Parry" | "Block" | "Skill1" | "Skill2" | "Skill3" | "Ultimate"
-- C16: the server must reject released on every action except Block, even false.
export type CombatAction = { actionId: ActionId, aim: Vector3, requestId: string?, released: boolean? }
export type FailureReason =
    "Invalid"
    | "Unavailable"
    | "Conflict"
    | "Duplicate"
    | "Cooldown"
    | "InsufficientMana"
    | "Dead"
    | "WrongPhase"
    | "RateLimited"
export type CombatFailureReason = FailureReason
export type Result = { ok: true } | { ok: false, reason: FailureReason }
export type DamageResult =
    { ok: true, hitEnemyIds: { string }, killedEnemyIds: { string } }
    | { ok: false, reason: CombatFailureReason }

export type Profile = {
    version: number,
    level: number,
    xp: number,
    gold: number,
}

export type CombatState = {
    health: number,
    maxHealth: number,
    mana: number,
    maxMana: number,
    isDodging: boolean,
    isParrying: boolean,
    isBlocking: boolean,
    isStunned: boolean,
    hasIFrames: boolean,
    activeStatuses: { string },
}

export type DataService = {
    GetProfile: (player: Player) -> Profile?,
}
export type ProgressionService = {
    GrantExperience: (player: Player, amount: number, transactionId: string) -> Result,
    GetXpToNextLevel: (level: number) -> number,
}
export type EconomyService = {
    GrantGold: (player: Player, amount: number, transactionId: string) -> Result,
}
export type TowerService = {
    BeginRun: (player: Player, modeId: "Solo") -> Result,
    -- Resolve the encounter against server state and deduplicate by player, ID and operation.
    CompleteFloor: (player: Player, transactionId: string) -> Result,
}
export type CombatService = {
    HandleAction: (player: Player, action: CombatAction) -> Result,
    -- Look up the validated attack, attacker, hit targets and damage on the server.
    ApplyDamage: (attackId: string) -> DamageResult,
    GetCombatState: (player: Player) -> CombatState?,
    ApplyIncomingDamage: (player: Player, amount: number, sourceId: string) -> Result,
    BindEncounter: (player: Player, encounterId: string) -> Result,
    UnbindEncounter: (player: Player, encounterId: string) -> Result,
    SpawnPlayer: (player: Player) -> (),
    CleanupPlayer: (player: Player) -> (),
}
export type EnemyService = {
    SpawnEncounter: (encounterId: string, floor: number, seed: number) -> Result,
    ClearEncounter: (encounterId: string) -> (),
    GetAliveCount: (encounterId: string) -> number,
}
export type BossService = {
    SpawnEncounter: (encounterId: string, floor: number, seed: number) -> Result,
    StartPhase: (encounterId: string, phase: number) -> Result,
    ClearEncounter: (encounterId: string) -> (),
    GetAliveCount: (encounterId: string) -> number,
}

return table.freeze({})
