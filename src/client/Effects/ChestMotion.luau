--!strict
-- The timing of a chest that opens: it lands, shakes harder and harder, bursts open, and its armor flies onto the
-- player one piece at a time. Plain numbers from 0 to 1, so tests can check every moment.
local MotionMath = require("./MotionMath")

local LANDS = 0.3
-- The lid starts to move.
local OPENS = 1.05
local LID = 0.45
local FLIGHT = 0.7
-- The last piece is on.
local WORN = 2.6
-- Then the player can look at it for a while.
local SECONDS = 5.2
local SHAKES = 34

export type Look = {
    -- 1 while the chest stands there.
    chest: number,
    -- 0 shut, 1 all the way open. Swings a little past it.
    lid: number,
    -- -1 to 1, to turn or push the chest with.
    shake: number,
    -- Light out of the chest.
    glow: number,
    -- 0 at the chest, 1 in front of the player.
    camera: number,
    -- The name and what it does.
    words: number,
}

local smooth = MotionMath.smooth

local function sample(age: number, reduced: boolean): Look
    local tension = math.clamp((age - LANDS) / (OPENS - LANDS), 0, 1)
    local shake = 0
    if not reduced and age < OPENS then
        shake = math.sin(age * SHAKES) * tension ^ 2
    end
    local open = math.clamp((age - OPENS) / LID, 0, 1)
    -- Ease out with a small overshoot.
    local lid = if age <= OPENS then 0 elseif reduced then smooth(open) else 1 + 2.2 * (open - 1) ^ 3 + 1.2 * (open - 1) ^ 2
    return {
        chest = smooth(age / LANDS) * (1 - smooth((age - WORN) / 0.5)),
        lid = lid,
        shake = shake,
        glow = (0.25 * tension + 0.75 * smooth((age - OPENS) / 0.15)) * (1 - smooth((age - WORN + 0.3) / 0.6)),
        camera = smooth((age - OPENS) / (WORN - OPENS)),
        words = smooth((age - WORN) / 0.4),
    }
end

-- How much of its time in the air group `index` of `total` has behind it. They leave one after another.
local function flight(index: number, total: number, age: number): number
    local first = OPENS + 0.15
    local last = WORN - FLIGHT
    local leaves = if total > 1 then first + (last - first) * (index - 1) / (total - 1) else first
    return math.clamp((age - leaves) / FLIGHT, 0, 1)
end

return table.freeze({ LANDS = LANDS, OPENS = OPENS, WORN = WORN, SECONDS = SECONDS, FLIGHT = FLIGHT, sample = sample, flight = flight })
