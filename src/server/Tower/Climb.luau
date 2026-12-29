--!strict
-- The shape of the whole tower. Five rooms are built. The floors above them go through the three that suit any fight,
-- until rooms of their own exist. Provisional.
local TOP = 100
local LEVEL_CAP = 100
local BUILT = 5
local AGAIN = table.freeze({ 2, 3, 4 })

local function roomOf(floor: number): number
    return if floor <= BUILT then floor else AGAIN[(floor - BUILT - 1) % #AGAIN + 1]
end

-- More waves the higher it goes: one from Floor 12, two from Floor 35, three from Floor 60.
local function extraWaves(floor: number): number
    return (if floor >= 12 then 1 else 0) + (if floor >= 35 then 1 else 0) + (if floor >= 60 then 1 else 0)
end

return table.freeze({ TOP = TOP, LEVEL_CAP = LEVEL_CAP, BUILT = BUILT, roomOf = roomOf, extraWaves = extraWaves })
