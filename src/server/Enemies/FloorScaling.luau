--!strict
-- Regular enemy scaling from docs/MILESTONE_1_FIVE_FLOOR.md. HollowSentinel has authored numbers and does not use this.
local HEALTH_PER_FLOOR, DAMAGE_PER_FLOOR, XP_PER_FLOOR = 0.12, 0.08, 0.10

local function scale(perFloor: number): (base: number, floor: number) -> number
    return function(base: number, floor: number): number
        return math.round(base * (1 + perFloor * (floor - 1)))
    end
end

return table.freeze({ health = scale(HEALTH_PER_FLOOR), damage = scale(DAMAGE_PER_FLOOR), xp = scale(XP_PER_FLOOR) })
