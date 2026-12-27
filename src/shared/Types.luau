--!strict
-- Unapproved proposal. Do not consume until owner approval. These types describe validated data, never raw remote input.
export type PowerId = "Flame" | "Lightning" | "Frost"
export type ActionId = "Basic" | "Dodge" | "Parry" | "Skill1" | "Skill2" | "Skill3" | "Ultimate"
export type ChoosePower = { powerId: PowerId }
export type StartRun = { modeId: "Solo" }
export type CombatAction = { actionId: ActionId, aim: Vector3 }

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
    cooldownEndsAt: {[string]: number},
}

export type RunChanged = {
    version: number,
    revision: number,
    runId: string,
    floor: number,
    phase: "Combat" | "Boss" | "Cleared" | "Defeat" | "Conquest",
    boss: { name: string, health: number, maxHealth: number }?,
}

return table.freeze({})
