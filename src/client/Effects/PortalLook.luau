--!strict
-- What going through a gate looks like over time. Plain numbers from 0 to 1, no Roblox instances: GateController
-- turns them into a camera, a body and a screen of light.
export type Look = {
    -- How far the camera has been drawn towards the gate. On arrival: how far it still has to settle.
    pull: number,
    -- How bright the gate and the player's outline are.
    glow: number,
    -- How much of the player's body is still there.
    body: number,
    -- How much of the screen the light covers.
    light: number,
}

local LEAVE_SECONDS = 0.9

local function smooth(progress: number): number
    local t = math.clamp(progress, 0, 1)
    return t * t * (3 - 2 * t)
end

-- `seconds` is how long the server keeps the player at the gate. It moves them at the end, behind the light.
local function enter(age: number, seconds: number, reduced: boolean): Look
    local t = age / seconds
    return {
        pull = if reduced then 0 else smooth(t),
        glow = smooth(t / 0.45),
        body = 1 - smooth((t - 0.3) / 0.45),
        light = smooth((t - 0.45) / 0.5),
    }
end

-- From the moment the new room is there.
local function leave(age: number, reduced: boolean): Look
    return {
        pull = if reduced then 0 else 1 - smooth(age / LEAVE_SECONDS),
        glow = 1 - smooth((age - 0.2) / (LEAVE_SECONDS - 0.2)),
        body = smooth((age - 0.05) / 0.45),
        light = 1 - smooth(age / 0.6),
    }
end

-- The gate of the hall: rings of light, one behind the other in the passage, each made of pieces that run around it.
local RINGS, PIECES = 5, 12
-- From the middle of the doorway's floor to the middle of a ring, and a ring's half width and half height.
local MIDDLE, WIDE, HIGH = 5.5, 2.9, 5
-- How many studs away somebody is when the gate begins to notice them, and when it is at its liveliest.
local FAR, CLOSE = 22, 5
-- The share of the waking that one ring takes.
local ONE = 0.4

-- Where a piece is, and how it is turned. `phase` is in radians. An oval's ends would crowd the pieces, so they are spread.
local function piece(index: number, phase: number): { x: number, y: number, turn: number }
    local along = 2 * math.pi * index / PIECES + phase
    local angle = along - 0.13 * math.sin(2 * along)
    local x, y = WIDE * math.cos(angle), HIGH * math.sin(angle)
    return { x = x, y = MIDDLE + y, turn = math.atan2(HIGH * math.cos(angle), -WIDE * math.sin(angle)) }
end

-- How far a ring is awake while the whole gate opens from 0 to 1. The first one is at the front.
local function lit(open: number, ring: number): number
    return smooth((open - (1 - ONE) * (ring - 1) / (RINGS - 1)) / ONE)
end

local function near(distance: number): number
    return 1 - smooth((distance - CLOSE) / (FAR - CLOSE))
end

return table.freeze({
    enter = enter, leave = leave, leaveSeconds = LEAVE_SECONDS,
    piece = piece, lit = lit, near = near, rings = RINGS, pieces = PIECES, middle = MIDDLE,
})
