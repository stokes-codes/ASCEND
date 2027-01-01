--!strict
-- The timing of the roll at the altar: powers circle, the wheel spins, slows down and stops on the one that was given.
-- It only shows a result, it does not decide one. Plain numbers, no Roblox instances. PowerRoll draws it.
local MotionMath = require("./MotionMath")

local POWERS = table.freeze({ "Flame", "Lightning", "Frost" })
-- Each power is on the wheel this many times.
local ROUNDS_ON_WHEEL = 2
local SLOTS = #POWERS * ROUNDS_ON_WHEEL
-- The scene waits here for the press.
local READY = 3
local SPIN = 3.4
local LAND = READY + SPIN
local SECONDS = LAND + 2.9
local TURNS = 5
local REVEAL_SECONDS = 0.5
local STEP = 2 * math.pi / SLOTS

-- `front` is the power nearest to the player. `reveal` goes from 0 to 1 once the wheel stands still.
export type Look = { angle: number, front: string, reveal: number }

-- Where a slot sits on the wheel before it turns. 0 is in front of the player.
local function slotAngle(slot: number): number
    return (slot - 1) * STEP
end

local function powerOf(slot: number): string
    return POWERS[(slot - 1) % #POWERS + 1]
end

-- `winner` is the place of the given power in POWERS.
local function sample(age: number, winner: number, reduced: boolean): Look
    local stop = TURNS * 2 * math.pi - slotAngle(winner)
    -- Starts with another power in front.
    local start = -slotAngle(winner % #POWERS + 1)
    local left = 1 - math.clamp((age - READY) / SPIN, 0, 1)
    local angle = if reduced then stop else stop - (stop - start) * left ^ 3
    return {
        angle = angle,
        front = powerOf(math.round(-angle / STEP) % SLOTS + 1),
        reveal = MotionMath.smooth((age - LAND) / REVEAL_SECONDS),
    }
end

return table.freeze({
    POWERS = POWERS, SLOTS = SLOTS, READY = READY, LAND = LAND, SECONDS = SECONDS,
    slotAngle = slotAngle, powerOf = powerOf, sample = sample,
})
