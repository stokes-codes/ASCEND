--!strict
-- The shape of the whole tower. Floors 1 to 5 are built by hand. Every floor above has a room of its own (RoomPlans),
-- and goes through the three fights that suit any room, until it has its own. Provisional.
local TOP = 100
local LEVEL_CAP = 100
local BUILT = 5
local AGAIN = table.freeze({ 2, 3, 4 })

-- Whose waves and pay a floor uses.
local function fightOf(floor: number): number
    return if floor <= BUILT then floor else AGAIN[(floor - BUILT - 1) % #AGAIN + 1]
end

-- More waves the higher it goes: one from Floor 12, two from Floor 35, three from Floor 60.
local function extraWaves(floor: number): number
    return (if floor >= 12 then 1 else 0) + (if floor >= 35 then 1 else 0) + (if floor >= 60 then 1 else 0)
end

-- Floors with a boss or a scene. Nobody can buy their way past one that they have not beaten.
local MILESTONES = table.freeze({ [1] = true, [5] = true, [25] = true, [50] = true, [75] = true, [100] = true })
local function isMilestone(floor: number): boolean
    return MILESTONES[floor] == true
end

-- Those with a boss are checkpoints.
local function isBoss(floor: number): boolean
    return floor ~= 1 and isMilestone(floor)
end

return table.freeze({ TOP = TOP, LEVEL_CAP = LEVEL_CAP, BUILT = BUILT, fightOf = fightOf, extraWaves = extraWaves, isMilestone = isMilestone, isBoss = isBoss })
