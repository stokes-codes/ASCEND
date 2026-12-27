--!strict
-- Unapproved proposal. Do not consume until owner approval. Server-only interfaces for the solo prototype.
export type Result = { ok: true } | { ok: false, reason: "Invalid" | "Unavailable" | "Conflict" | "Duplicate" }
export type Profile = {
    version: number,
    level: number,
    xp: number,
    gold: number,
}

export type DataService = {
    GetProfile: (player: Player) -> Profile?,
}
export type ProgressionService = {
    GrantExperience: (player: Player, amount: number, transactionId: string) -> Result,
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
    -- Look up the validated attack, attacker, hit targets and damage on the server.
    ApplyDamage: (attackId: string) -> Result,
}

return table.freeze({})
