--!strict
-- The floor area each tell marks around the enemy. A hymn or glyph lies elsewhere: see Ring in Reach.
local Future = require("./FutureTuning")
local Tuning = require("./Tuning").HollowStalker

-- Every fan has as many slices as the swipe.
local SWIPE_SLICES = 12

-- `degrees` turns the strip away from the way the enemy faces. `from` and `to` are studs along it.
export type Strip = { degrees: number, from: number, to: number, width: number }

local function fan(reach: number, arcDegrees: number): { Strip }
    local list: { Strip } = {}
    local slice = arcDegrees / SWIPE_SLICES
    -- Wide enough for neighbours to meet at full reach, so the fan has no gaps.
    local width = 2 * reach * math.tan(math.rad(slice / 2))
    for index = 1, SWIPE_SLICES do
        table.insert(list, { degrees = (index - 0.5) * slice - arcDegrees / 2, from = 0, to = reach, width = width })
    end
    return list
end

-- The hit reaches its radius past both ends of the path as well as to its sides.
local function line(distance: number, radius: number): { Strip }
    return { { degrees = 0, from = -radius, to = distance + radius, width = radius * 2 } }
end

local function strips(tellId: string): { Strip }
    if tellId == "StalkerSwipe" then
        return fan(Tuning.Swipe.reach, Tuning.Swipe.arcDegrees)
    elseif tellId == "StalkerLunge" then
        return line(Tuning.Lunge.distance, Tuning.Lunge.hitRadius)
    elseif tellId == "WardenSweep" then
        local sweep = Future.VaultWarden.Sweep
        return fan(sweep.reach, sweep.arcDegrees)
    elseif tellId == "SentinelCleave" then
        local cleave = Future.HollowSentinel.Cleave
        return fan(cleave.reach, cleave.arcDegrees)
    elseif tellId == "SentinelRush" then
        local rush = Future.HollowSentinel.Rush
        return line(rush.distance, rush.hitRadius)
    end
    return {}
end

-- The radius of an attack that goes off all around the enemy.
local function circle(tellId: string): number?
    if tellId == "WardenSlam" then
        return Future.VaultWarden.Slam.radius
    elseif tellId == "SentinelPulse" then
        return Future.HollowSentinel.Pulse.radius
    end
    return nil
end

return table.freeze({ strips = strips, circle = circle })
