--!strict
-- Who still has to learn the game. The server picks the gentle first floor with it and the client the hints, so both agree.
-- Anybody who earned XP has cleared a floor.
local FLOOR = 1

local function isLearning(profile: { level: number, xp: number }?, floor: number): boolean
    return profile ~= nil and floor == FLOOR and profile.level == 1 and profile.xp == 0
end

return table.freeze({ isLearning = isLearning })
