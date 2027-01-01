--!strict
-- The timing of the kill that clears a floor: everything freezes, one slash goes through, the enemy comes apart in
-- slow motion, then speed and color return. Plain numbers, no Roblox instances. FinalBlow draws it.
local MotionMath = require("./MotionMath")

local HOLD = 0.12
local SLOW = 0.6
local FULL = 0.85
local SECONDS = 1.25
local SLOW_SPEED = 0.18
local SLASH_SECONDS = 0.07
-- The slash is a thin line again by then.
local SLASH_GONE = 0.45
local ZOOM_IN = 0.14
local SOFT_DARK = 0.45
-- Studs per second along and down, on the slowed clock.
local APART = 10
local OUTWARD = 4.5
local GRAVITY = 40
local TURN = 150
local GLOW_UNTIL = 0.07
local FADE_FROM = 0.16
local FADE_SECONDS = 0.38

-- `dark`, `slash` and `zoom` go from 0 to 1. `reach` is how far across the screen the slash is. `clock` is the time
-- that has passed for the fighters.
export type Look = { speed: number, clock: number, dark: number, slash: number, reach: number, zoom: number }
-- `across` is away from the slash, `out` away from the middle, `fall` down, in studs. `turn` is in degrees.
export type Piece = { across: number, out: number, fall: number, turn: number, fade: number, glow: number }

local function speedAt(age: number): number
    if age < HOLD then
        return 0
    elseif age < SLOW then
        return SLOW_SPEED
    end
    return math.min(1, SLOW_SPEED + (1 - SLOW_SPEED) * (age - SLOW) / (FULL - SLOW))
end

-- The sum of speedAt from 0 to `age`.
local function clockAt(age: number): number
    local slow = math.clamp(age, HOLD, SLOW) - HOLD
    local rising = math.clamp(age, SLOW, FULL) - SLOW
    return slow * SLOW_SPEED
        + rising * (SLOW_SPEED + speedAt(SLOW + rising)) / 2
        + math.max(0, age - FULL)
end

local function sample(age: number, reduced: boolean): Look
    if age >= SECONDS then
        return { speed = 1, clock = if reduced then age else clockAt(age), dark = 0, slash = 0, reach = 1, zoom = 0 }
    elseif reduced then
        local part = age / SECONDS
        local dark = MotionMath.smooth(part * 3) * MotionMath.smooth((1 - part) * 2)
        return { speed = 1, clock = age, dark = dark * SOFT_DARK, slash = 0, reach = 1, zoom = 0 }
    end
    local back = 1 - MotionMath.smooth((age - SLOW) / (SECONDS - SLOW))
    local thinner = 1 - MotionMath.smooth((age - HOLD) / (SLASH_GONE - HOLD))
    return {
        speed = speedAt(age),
        clock = clockAt(age),
        dark = back,
        slash = thinner,
        reach = math.min(1, (age + 0.02) / SLASH_SECONDS),
        -- In fast, a little closer all through the slow motion, and back with the color.
        zoom = MotionMath.smooth(age / ZOOM_IN) * (0.85 + 0.15 * math.min(age / SLOW, 1)) * back,
    }
end

-- One piece of the enemy after `clock` seconds of its own time. `side` is 1 above the slash and -1 below it.
local function piece(clock: number, side: number): Piece
    return {
        -- The halves jump apart a little at first, so the cut can be seen in the slow motion.
        across = side * (APART * clock + 0.8 * MotionMath.smooth(clock / 0.04)),
        out = OUTWARD * clock,
        fall = GRAVITY * clock * clock / 2 * (if side > 0 then 0.7 else 1),
        turn = side * TURN * clock,
        fade = MotionMath.smooth((clock - FADE_FROM) / FADE_SECONDS),
        glow = 1 - MotionMath.smooth((clock - GLOW_UNTIL) / (FADE_FROM - GLOW_UNTIL)),
    }
end

return table.freeze({ HOLD = HOLD, SLOW = SLOW, SECONDS = SECONDS, sample = sample, piece = piece })
