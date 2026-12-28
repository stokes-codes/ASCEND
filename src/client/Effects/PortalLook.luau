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

return table.freeze({ enter = enter, leave = leave, leaveSeconds = LEAVE_SECONDS })
