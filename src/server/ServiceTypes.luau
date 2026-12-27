--!strict
-- Review draft. Server-only interfaces for the solo prototype.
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
    CompleteFloor: (player: Player, runId: string, floor: number) -> Result,
}
export type CombatService = {
    ApplyDamage: (attacker: Model, target: Model, amount: number) -> Result,
}

return table.freeze({})
