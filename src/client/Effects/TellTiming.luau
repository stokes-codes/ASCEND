--!strict
-- How far a ring or burst is at a given age. Plain numbers, no Roblox instances.
local MotionMath = require("./MotionMath")

local BURST_SECONDS = 0.45
local GROW_SECONDS = 0.14
local BRIGHTEST = 0.15

-- The share of the ring that is covered. It is even in time, so a player can judge how long is left.
local function fill(age: number, seconds: number): number
    return math.clamp(age / math.max(seconds, 1e-3), 0, 1)
end

-- How wide the burst is against its full size, and how see-through. With reduced motion it does not grow or flash.
local function burst(age: number, reduced: boolean): (number, number)
    local fade = math.clamp(age / BURST_SECONDS, 0, 1)
    if reduced then
        return 1, 0.6 + 0.4 * fade
    end
    return 0.3 + 0.7 * MotionMath.smooth(age / GROW_SECONDS), BRIGHTEST + (1 - BRIGHTEST) * fade
end

return table.freeze({ fill = fill, burst = burst })
