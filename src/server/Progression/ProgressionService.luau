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

-- 0 at the last level.
local function GetXpToNextLevel(level: number): number
    if level >= Tuning.levelCap then
        return 0
    end
    local last = #Tuning.xpToNext
    if level <= last then
        return Tuning.xpToNext[level]
    end
    return Tuning.xpToNext[last] + Tuning.laterStep * (level - last)
end

local function new(applyGrant: DataService.ApplyGrant): ProgressionService
    local function GrantExperience(player: Player, amount: number, transactionId: string): Result
        return applyGrant(player, "Experience", amount, transactionId, function(profile)
            profile.xp += amount
            while profile.level < Tuning.levelCap and profile.xp >= GetXpToNextLevel(profile.level) do
                profile.xp -= GetXpToNextLevel(profile.level)
                profile.level += 1
            end
            if profile.level >= Tuning.levelCap then
                profile.xp = 0
            end
        end)
    end

    return { GrantExperience = GrantExperience, GetXpToNextLevel = GetXpToNextLevel }
end

return table.freeze({ new = new })
