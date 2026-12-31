--!strict
-- Owner-approved v0.1 contracts. These types describe validated data, never raw remote input.
-- Remotes are not wired yet. Runtime handlers must still validate every payload.
export type PowerId = "Flame" | "Lightning" | "Frost"
export type ActionId = "Basic" | "Dodge" | "Parry" | "Block" | "Skill1" | "Skill2" | "Skill3" | "Ultimate"
export type ChoosePower = { powerId: PowerId }
export type SkipReturn = { runId: string }
-- After Floor 100. Joshua, 2026-12-30.
export type ChooseEnding = { runId: string, choice: "Home" | "Stay" }
export type StartRun = { modeId: "Solo" }
-- requestId, when present, must be a string of at most 36 bytes.
-- C16: the server must reject released on every action except Block, even false.
export type CombatAction = { actionId: ActionId, aim: Vector3, requestId: string?, released: boolean? }

export type StateChanged = {
    version: number,
    revision: number,
    powerId: PowerId?,
    level: number,
    xp: number,
    xpToNextLevel: number,
    gold: number,
    health: number,
    maxHealth: number,
    mana: number,
    maxMana: number,
    -- Absolute server timestamps from workspace:GetServerTimeNow().
    cooldownEndsAt: { [ActionId]: number },
    isDodging: boolean,
    isParrying: boolean,
    isBlocking: boolean,
    isStunned: boolean,
    activeStatuses: { string },
}

export type EnemySnapshot = {
    enemyId: string,
    archetypeId: string,
    health: number,
    maxHealth: number,
    isBoss: boolean,
}

export type CombatTell = {
    sourceId: string,
    tellId: string,
    duration: number,
    -- Absolute server timestamp from workspace:GetServerTimeNow().
    startedAt: number,
}

export type ActionRejectReason =
    "Invalid"
    | "Unavailable"
    | "Conflict"
    | "Duplicate"
    | "Cooldown"
    | "InsufficientMana"
    | "Dead"
    | "WrongPhase"
    | "RateLimited"

export type ActionRejected = {
    actionId: ActionId,
    reason: ActionRejectReason,
    requestId: string?,
}

export type RunChanged = {
    version: number,
    revision: number,
    runId: string,
    -- Cleared only. Absolute server seconds, unchanged on snapshot replay.
    returnsAt: number?,
    floor: number,
    phase: "Combat" | "Boss" | "Cleared" | "Defeat" | "Conquest",
    encounterId: string?,
    enemies: { EnemySnapshot },
    boss: { name: string, health: number, maxHealth: number }?,
}

return table.freeze({})
