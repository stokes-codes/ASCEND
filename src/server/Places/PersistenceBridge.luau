--!strict
-- Same-universe persistence handoff contract (coordinating with Spencer's DataStore work).
-- Pure Luau: zero direct DataStoreService calls and zero live writes until owner approval.
-- TeleportData is strictly non-sensitive routing context only — never trusted for currency,
-- inventory, progression, or authorization.

local Departure = require("./Departure")

type Player = any
type Modes = any

export type CarryAdapter = {
    saveProfile: (userId: number) -> boolean,
    loadProfile: (userId: number) -> boolean,
}

export type Carry = {
    leave: (player: Player) -> boolean,
    arrive: (player: Player) -> boolean,
}

local UNIVERSE_STORE_NAME = "ASCEND_Profile_v1"
-- Kept strictly false until Spencer's same-universe DataStore adapter is reviewed and owner-approved.
local LIVE_WRITES_ENABLED = false

local warnedDryRun = false

local function userIdOf(player: Player): number?
    local id = if type(player) == "table" or type(player) == "userdata" then player.UserId else nil
    return if type(id) == "number" and id > 0 and id % 1 == 0 then id else nil
end

-- Strictly copies ONLY { version = 1, mode, size, result } from untrusted TeleportData.
-- Any injected gold, xp, level, inventory, admin, or authorization keys are discarded.
local function sanitizeTicket(raw: any, modes: Modes, expectedWorld: string?): Departure.Ticket?
    if type(raw) ~= "table" or raw.version ~= 1 or type(raw.mode) ~= "string" then
        return nil
    end
    local mode = modes.get(raw.mode)
    if not mode or raw.size ~= mode.size then
        return nil
    end
    if expectedWorld ~= nil and mode.world ~= expectedWorld then
        return nil
    end
    local cleanResult: string? = nil
    if mode.world == "Limitless" and type(raw.result) == "string" and #raw.result <= 80 then
        cleanResult = string.match(raw.result, "^[%w%-]+|%d+|%d+|%d+$")
    end
    return {
        version = 1,
        mode = mode.id,
        size = mode.size,
        result = cleanResult,
    }
end

-- Returns a fail-closed Travel.Carry.
-- Without an injected adapter (or while LIVE_WRITES_ENABLED is false without explicit test opt-in),
-- leave/arrive safely return false so no live DataStore writes or silent profile loss can occur.
local function createCarry(adapter: CarryAdapter?, allowLive: boolean?): Carry
    local liveAllowed = adapter ~= nil and (LIVE_WRITES_ENABLED or allowLive == true)
    if not liveAllowed then
        return {
            leave = function(_player: Player): boolean
                if not warnedDryRun then
                    warnedDryRun = true
                    warn(`[ASCEND] PersistenceBridge ({UNIVERSE_STORE_NAME}): live DataStore writes disabled pending Spencer/owner approval`)
                end
                return false
            end,
            arrive = function(_player: Player): boolean
                if not warnedDryRun then
                    warnedDryRun = true
                    warn(`[ASCEND] PersistenceBridge ({UNIVERSE_STORE_NAME}): live DataStore reads disabled pending Spencer/owner approval`)
                end
                return false
            end,
        }
    end
    local bound = adapter :: CarryAdapter
    return {
        leave = function(player: Player): boolean
            local userId = userIdOf(player)
            if not userId then
                return false
            end
            local ok, saved = pcall(bound.saveProfile, userId)
            return ok and saved == true
        end,
        arrive = function(player: Player): boolean
            local userId = userIdOf(player)
            if not userId then
                return false
            end
            local ok, loaded = pcall(bound.loadProfile, userId)
            return ok and loaded == true
        end,
    }
end

return table.freeze({
    UNIVERSE_STORE_NAME = UNIVERSE_STORE_NAME,
    LIVE_WRITES_ENABLED = LIVE_WRITES_ENABLED,
    sanitizeTicket = sanitizeTicket,
    createCarry = createCarry,
})
