--!strict
-- Owns each player's level, XP and Gold, and which transactions were already applied to them.
-- Records are keyed on UserId and kept until the server stops, so a reward that is paid or
-- retried after the player left or rejoined still reaches the same record, once.
-- Memory only: a server restart loses everything. Durable storage is still open in B01.
local Tuning = require("./Tuning")

-- Only UserId is read, so this file has no Roblox instances.
type Player = any
export type Profile = { version: number, level: number, xp: number, gold: number }
export type Result = { ok: true } | { ok: false, reason: any }
-- Runs change once per player, kind and transaction. change must not yield.
export type ApplyGrant = (
    player: Player,
    kind: "Experience" | "Gold",
    amount: number,
    transactionId: string,
    change: (profile: Profile) -> ()
) -> Result
export type Store = {
    service: {
        -- A detached copy. nil for something that is not a player.
        GetProfile: (player: Player) -> Profile?,
    },
    -- Hand this to ProgressionService and EconomyService only.
    applyGrant: ApplyGrant,
}
type Record = {
    profile: Profile,
    -- "Kind:transactionId" of every grant already made, so XP cannot suppress Gold.
    applied: { [string]: true },
}

local PROFILE_VERSION = 1

local function fail(reason: any): Result
    return { ok = false, reason = reason }
end

local function validAmount(amount: any): boolean
    return type(amount) == "number" and amount >= 1 and amount <= Tuning.maxGrant and amount % 1 == 0
end

local function new(): Store
    local records: { [number]: Record } = {}

    local function getRecord(player: Player): Record?
        local userId = player.UserId
        if type(userId) ~= "number" then
            return nil
        end
        local known = records[userId]
        if known then
            return known
        end
        local record: Record = {
            profile = { version = PROFILE_VERSION, level = Tuning.startLevel, xp = 0, gold = 0 },
            applied = {},
        }
        records[userId] = record
        return record
    end

    local function GetProfile(player: Player): Profile?
        local record = getRecord(player)
        return if record then table.clone(record.profile) else nil
    end

    local function applyGrant(
        player: Player,
        kind: "Experience" | "Gold",
        amount: number,
        transactionId: string,
        change: (profile: Profile) -> ()
    ): Result
        local record = getRecord(player)
        if not record or not validAmount(amount) or type(transactionId) ~= "string" or transactionId == "" then
            return fail("Invalid")
        end
        local key = `{kind}:{transactionId}`
        if record.applied[key] then
            return fail("Duplicate")
        end
        change(record.profile)
        record.applied[key] = true
        return { ok = true }
    end

    return { service = { GetProfile = GetProfile }, applyGrant = applyGrant }
end

return table.freeze({ new = new })
