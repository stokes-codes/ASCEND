--!strict
-- Owns Gold grants. DataService keeps the numbers and refuses repeated transactions.
local DataService = require("../Data/DataService")

type Player = any
type Result = DataService.Result
export type EconomyService = {
    GrantGold: (player: Player, amount: number, transactionId: string) -> Result,
}

local function new(applyGrant: DataService.ApplyGrant): EconomyService
    local function GrantGold(player: Player, amount: number, transactionId: string): Result
        return applyGrant(player, "Gold", amount, transactionId, function(profile)
            profile.gold += amount
        end)
    end

    return { GrantGold = GrantGold }
end

return table.freeze({ new = new })
