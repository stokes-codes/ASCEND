--!strict
-- Owns the power each player has. C03: one choice per session, kept after a defeat, and gone when the player leaves.
-- With `rules` (the play copy, Joshua 2026-12-29) it can be changed outside a run from Skills.changeLevel on, to a power
-- that was earned (shared/Trials).
-- Nothing is saved.

-- Player instances are only used as keys, so this file has no Roblox instances.
type Player = any
-- The same two words as shared/Trials, which the server cannot reach from here.
type Deed = "Evaded" | "Parried"
export type PowerId = "Flame" | "Lightning" | "Frost"
export type Result = { ok: true } | { ok: false, reason: any }
export type StarterPower = {
    ChoosePower: (player: Player, powerId: string) -> Result,
    -- nil until the player has chosen.
    GetPower: (player: Player) -> PowerId?,
    -- A dodge or parry that stopped an attack.
    Deed: (player: Player, deed: Deed) -> (),
    CleanupPlayer: (player: Player) -> (),
}

-- Every starter in the contract. Slice 0 only ships Flame, so the others cannot be picked yet.
local PLAYABLE: { [string]: boolean } = { Flame = true, Lightning = false, Frost = false }

export type Rules = {
    level: (player: Player) -> number, isInRun: (player: Player) -> boolean,
    -- How each power is earned: shared/Trials. A power without a trial needs nothing.
    trials: { [string]: { deed: string, count: number } }?,
    -- The progress of one trial changed.
    onTrial: ((player: Player, powerId: string, done: number) -> ())?,
}
-- Skills.changeLevel. tests/skills.luau compares.
local CHANGE_LEVEL = 5

local function fail(reason: any): Result
    return { ok = false, reason = reason }
end

local function new(rules: Rules?): StarterPower
    local chosen: { [Player]: PowerId } = {}
    local progress: { [Player]: { [string]: number } } = {}
    local trials: { [string]: { deed: string, count: number } } = if rules and rules.trials then rules.trials else {}

    local function isEarned(player: Player, powerId: string): boolean
        local trial = trials[powerId]
        local done = progress[player]
        return not trial or (if done then done[powerId] or 0 else 0) >= trial.count
    end

    local function Deed(player: Player, deed: Deed)
        if not rules or rules.level(player) < CHANGE_LEVEL then
            return
        end
        local done = progress[player] or {}
        progress[player] = done
        for powerId, trial in trials do
            local before = done[powerId] or 0
            if trial.deed == deed and before < trial.count then
                done[powerId] = before + 1
                if rules.onTrial then
                    rules.onTrial(player, powerId, before + 1)
                end
            end
        end
    end

    local function ChoosePower(player: Player, powerId: string): Result
        local playable = PLAYABLE[powerId]
        if playable == nil then
            return fail("Invalid")
        elseif rules and chosen[player] ~= powerId and rules.level(player) >= CHANGE_LEVEL then
            if rules.isInRun(player) then
                return fail("WrongPhase")
            elseif not isEarned(player, powerId) then
                return fail("Unavailable")
            end
        elseif rules and not playable then
            return fail("Unavailable")
        elseif chosen[player] then
            return fail("Conflict")
        elseif not playable then
            return fail("Unavailable")
        end
        chosen[player] = powerId :: any
        return { ok = true }
    end

    local function GetPower(player: Player): PowerId?
        return chosen[player]
    end

    local function CleanupPlayer(player: Player)
        chosen[player] = nil
        progress[player] = nil
    end

    return { ChoosePower = ChoosePower, GetPower = GetPower, Deed = Deed, CleanupPlayer = CleanupPlayer }
end

return table.freeze({ new = new })
