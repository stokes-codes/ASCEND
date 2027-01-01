--!strict
-- Regular enemy scaling from docs/MILESTONE_1_FIVE_FLOOR.md. HollowSentinel has authored numbers and does not use this.
local HEALTH_PER_FLOOR, DAMAGE_PER_FLOOR, XP_PER_FLOOR = 0.12, 0.08, 0.10

-- The document stops at Floor 5. Above it health grows with what a player of that level and with a sword of that floor deals,
-- or every fight would only get shorter.
local WRITTEN = 5
local HEALTH_ABOVE = 0.042
-- Damage grows faster and faster. Near the top somebody without armor falls after one or two hits, and the armor of those
-- floors makes up for it (Joshua, 2027-01-01; tests/gear_worth). Above the tower, in Limitless, it goes on as steeply as at its
-- top, but no steeper. Provisional.
local TOP = 100
local DAMAGE_RISE = 0.0025

local function grown(base: number, perFloor: number, floor: number, more: number): number
    return math.round(base * (1 + perFloor * (floor - 1) + more))
end

local function health(base: number, floor: number): number
    local above = math.max(0, floor - WRITTEN)
    return grown(base, HEALTH_PER_FLOOR, floor - above, HEALTH_ABOVE * above)
end

local function damage(base: number, floor: number): number
    local above, beyond = math.clamp(floor - WRITTEN, 0, TOP - WRITTEN), math.max(0, floor - TOP)
    return grown(base, DAMAGE_PER_FLOOR, floor, DAMAGE_RISE * above * (above + 2 * beyond))
end

local function xp(base: number, floor: number): number
    return grown(base, XP_PER_FLOOR, floor, 0)
end

return table.freeze({ health = health, damage = damage, xp = xp })
