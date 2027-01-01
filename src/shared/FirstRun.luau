--!strict
-- Who still has to learn the game. The server picks the gentle first floor with it and the client the hints, so both agree.
-- Anybody who earned XP has cleared a floor.
local FLOOR = 1

local function isNew(profile: { level: number, xp: number }?): boolean
    return profile ~= nil and profile.level == 1 and profile.xp == 0
end

local function isLearning(profile: { level: number, xp: number }?, floor: number): boolean
    return floor == FLOOR and isNew(profile)
end

return table.freeze({ isLearning = isLearning, isNew = isNew })
