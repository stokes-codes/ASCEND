--!strict
-- The floor area each tell marks around the enemy. A hymn or glyph lies elsewhere: see Ring in Reach.
local Depths = require("./DepthsTuning")
local Future = require("./FutureTuning")
local Tuning = require("./Tuning").HollowStalker

-- Every fan has as many slices as the swipe.
local SWIPE_SLICES = 12

-- `degrees` turns the strip away from the way the enemy faces. `from` and `to` are studs along it.
export type Strip = { degrees: number, from: number, to: number, width: number }

-- What an attack covers in front of the enemy. A fan has `degrees` and starts at 0. A line has a `width`.
export type Area = { from: number, reach: number, degrees: number, width: number }

local function fanArea(reach: number, degrees: number): Area
    return { from = 0, reach = reach, degrees = degrees, width = 0 }
end

-- The hit reaches its radius past both ends of the path as well as to its sides.
local function lineArea(distance: number, radius: number): Area
    return { from = -radius, reach = distance + radius, degrees = 0, width = radius * 2 }
end

local Sweep, Cleave, Rush = Future.VaultWarden.Sweep, Future.HollowSentinel.Cleave, Future.HollowSentinel.Rush
local Chop = Future.SentinelShardling.Swipe
local AREAS: { [string]: Area } = {
    StalkerSwipe = fanArea(Tuning.Swipe.reach, Tuning.Swipe.arcDegrees),
    StalkerLunge = lineArea(Tuning.Lunge.distance, Tuning.Lunge.hitRadius),
    WardenSweep = fanArea(Sweep.reach, Sweep.arcDegrees),
    SentinelCleave = fanArea(Cleave.reach, Cleave.arcDegrees),
    SentinelRush = lineArea(Rush.distance, Rush.hitRadius),
    ShardlingSwipe = fanArea(Chop.reach, Chop.arcDegrees),
}
local CIRCLES: { [string]: number } = {
    WardenSlam = Future.VaultWarden.Slam.radius,
    SentinelPulse = Future.HollowSentinel.Pulse.radius,
}
for _, info in Depths do
    for _, move in info.moves do
        if move.shape == "Fan" then
            AREAS[move.id] = fanArea(move.reach :: number, move.arcDegrees :: number)
        elseif move.shape == "Line" then
            AREAS[move.id] = lineArea(move.distance :: number, move.hitRadius :: number)
        elseif move.shape == "Circle" then
            CIRCLES[move.id] = move.radius :: number
        end
    end
end

local function area(tellId: string): Area?
    return AREAS[tellId]
end

-- The same area as flat strips.
local function strips(tellId: string): { Strip }
    local covered = AREAS[tellId]
    if not covered then
        return {}
    elseif covered.degrees == 0 then
        return { { degrees = 0, from = covered.from, to = covered.reach, width = covered.width } }
    end
    local list: { Strip } = {}
    local slice = covered.degrees / SWIPE_SLICES
    -- Wide enough for neighbours to meet at full reach, so the fan has no gaps.
    local width = 2 * covered.reach * math.tan(math.rad(slice / 2))
    for index = 1, SWIPE_SLICES do
        table.insert(list, { degrees = (index - 0.5) * slice - covered.degrees / 2, from = 0, to = covered.reach, width = width })
    end
    return list
end

-- The radius of an attack that goes off all around the enemy.
local function circle(tellId: string): number?
    return CIRCLES[tellId]
end

return table.freeze({ area = area, strips = strips, circle = circle })
