--!strict
-- C11: the one callback Tower uses to pay a cleared floor. XP first, then Gold, with the same transaction ID.
local EconomyService = require("../Economy/EconomyService")
local ProgressionService = require("./ProgressionService")

type Player = any
type Result = { ok: true } | { ok: false, reason: any }
type Grant = (player: Player, amount: number, transactionId: string) -> Result

-- C11: a failed grant is tried again at once, up to 3 times. After that Tower retries the whole reward.
-- Invalid is not tried again here: the same amount and ID would be refused again.
local TRIES = 1 + 3

local function new(
    progression: ProgressionService.ProgressionService,
    economy: EconomyService.EconomyService
): (player: Player, transactionId: string, xp: number, gold: number) -> Result
    local function pay(grant: Grant, player: Player, amount: number, transactionId: string): Result
        -- A floor may pay only XP or only Gold.
        if amount == 0 then
            return { ok = true }
        end
        local result: Result
        for _ = 1, TRIES do
            result = grant(player, amount, transactionId)
            -- C08: Duplicate means it was already paid.
            if result.ok or result.reason == "Duplicate" then
                return { ok = true }
            elseif result.reason == "Invalid" then
                break
            end
        end
        return result
    end

    return function(player: Player, transactionId: string, xp: number, gold: number): Result
        local paidXp = pay(progression.GrantExperience, player, xp, transactionId)
        if not paidXp.ok then
            return paidXp
        end
        return pay(economy.GrantGold, player, gold, transactionId)
    end
end

return table.freeze({ new = new })
