--!strict
-- Owns the starter power each player picked. C03: one choice per session, kept after a defeat,
-- and gone when the player leaves. Nothing is saved.

-- Player instances are only used as keys, so this file has no Roblox instances.
type Player = any
export type PowerId = "Flame" | "Lightning" | "Frost"
export type Result = { ok: true } | { ok: false, reason: any }
export type StarterPower = {
    ChoosePower: (player: Player, powerId: string) -> Result,
    -- nil until the player has chosen.
    GetPower: (player: Player) -> PowerId?,
    CleanupPlayer: (player: Player) -> (),
}

-- Every starter in the contract. Slice 0 only ships Flame, so the others cannot be picked yet.
local PLAYABLE: { [string]: boolean } = { Flame = true, Lightning = false, Frost = false }

local function fail(reason: any): Result
    return { ok = false, reason = reason }
end

local function new(): StarterPower
    local chosen: { [Player]: PowerId } = {}

    local function ChoosePower(player: Player, powerId: string): Result
        local playable = PLAYABLE[powerId]
        if playable == nil then
            return fail("Invalid")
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
    end

    return { ChoosePower = ChoosePower, GetPower = GetPower, CleanupPlayer = CleanupPlayer }
end

return table.freeze({ new = new })
