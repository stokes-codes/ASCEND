--!strict
-- Owns the XP curve and level-ups. DataService keeps the numbers and refuses repeated transactions.
local DataService = require("../Data/DataService")
local Tuning = require("./Tuning")

type Player = any
type Result = DataService.Result
export type ProgressionService = {
    GrantExperience: (player: Player, amount: number, transactionId: string) -> Result,
    GetXpToNextLevel: (level: number) -> number,
}

local function GetXpToNextLevel(level: number): number
    local last = #Tuning.xpToNext
    if level <= last then
        return Tuning.xpToNext[level]
    end
    local needed = Tuning.xpToNext[last]
    for above = 1, level - last do
        needed += Tuning.laterStep + Tuning.laterStepGrowth * (above // 2)
    end
    return needed
end

local function new(applyGrant: DataService.ApplyGrant): ProgressionService
    local function GrantExperience(player: Player, amount: number, transactionId: string): Result
        return applyGrant(player, "Experience", amount, transactionId, function(profile)
            profile.xp += amount
            while profile.xp >= GetXpToNextLevel(profile.level) do
                profile.xp -= GetXpToNextLevel(profile.level)
                profile.level += 1
            end
        end)
    end

    return { GrantExperience = GrantExperience, GetXpToNextLevel = GetXpToNextLevel }
end

return table.freeze({ new = new })
