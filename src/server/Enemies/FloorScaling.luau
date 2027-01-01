--!strict
-- Regular enemy scaling from docs/MILESTONE_1_FIVE_FLOOR.md. HollowSentinel has authored numbers and does not use this.
local HEALTH_PER_FLOOR, DAMAGE_PER_FLOOR, XP_PER_FLOOR = 0.12, 0.08, 0.10

-- The document stops at Floor 5. Above it health grows with what a player of that level deals, or every fight would only
-- get longer. Provisional.
local WRITTEN = 5
local HEALTH_ABOVE = 0.025

local function scale(perFloor: number, above: number?): (base: number, floor: number) -> number
    return function(base: number, floor: number): number
        local written = math.min(floor, WRITTEN)
        return math.round(base * (1 + perFloor * (written - 1) + (above or perFloor) * (floor - written)))
    end
end

return table.freeze({ health = scale(HEALTH_PER_FLOOR, HEALTH_ABOVE), damage = scale(DAMAGE_PER_FLOOR), xp = scale(XP_PER_FLOOR) })
