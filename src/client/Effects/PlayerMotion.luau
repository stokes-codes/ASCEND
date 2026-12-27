--!strict
-- What your own body adds to the normal Roblox animations: leaning into a run, a raised guard in a fight, the dive of
-- a dodge, the jolt of a hit and the cheer of a cleared floor. Degrees per joint, no Roblox instances.
-- CombatPose still draws the attacks and Ragdoll the defeat.
local MotionMath = require("./MotionMath")

-- Degrees per second the body follows a change of direction, and a dodge. The dodge must keep up with its own curve.
local LEAN_SPEED = 60
local DIVE_SPEED = 420
local GUARD_SECONDS = 0.25
local DIVE = 28
local HURT = 14
local CHEER_UP, CHEER_HOLD, CHEER_DOWN = 0.3, 0.6, 0.5
-- Just fast enough for the cheer to follow its own curve, so one that is cut short still eases down.
local CHEER_SPEED = 1.5 / CHEER_UP

-- Positive pitch raises an arm or leans the body back. Positive yaw turns left, positive roll tips left.
export type Joint = { pitch: number, yaw: number, roll: number }

export type State = {
    pitch: number, roll: number, guard: number, dive: number, hurtAge: number,
    -- The last run and phase seen, so a repeated update never plays a pose twice.
    seen: string,
    -- Seconds since the floor was cleared.
    cheerAge: number,
    -- How far the arms are up, from 0 to 1.
    cheer: number,
}
export type Input = {
    deltaTime: number,
    -- Walking direction seen from the body, from -1 to 1.
    forward: number,
    side: number,
    fighting: boolean,
    -- 0 to 1 during a dodge.
    dodge: number?,
    reduced: boolean,
}

local function new(): State
    return {
        pitch = 0, roll = 0, guard = 0, dive = 0, hurtAge = math.huge,
        seen = "", cheerAge = math.huge, cheer = 0,
    }
end

-- A hit into a raised guard is shown by the shield and not by the body.
local function hurt(state: State, guarding: boolean)
    if not guarding then
        state.hurtAge = 0
    end
end

-- Called for every RunChanged. The server decides the phase and this only shows it. True for a new defeat.
local function watchRun(state: State, runId: string, phase: string): boolean
    local seen = runId .. " " .. phase
    if seen == state.seen then
        return false
    end
    state.seen = seen
    state.cheerAge = if phase == "Cleared" then 0 else math.huge
    return phase == "Defeat"
end

-- A new character starts standing. What was seen stays, or a repeated update would play again.
local function newBody(state: State)
    local seen = state.seen
    for key, value in new() :: any do
        (state :: any)[key] = value
    end
    state.seen = seen
end

local function step(state: State, input: Input): { [string]: Joint }
    local deltaTime = input.deltaTime
    state.hurtAge += deltaTime
    local lean = -input.forward * (if input.forward > 0 then 7 else 4)
    state.pitch = MotionMath.approach(state.pitch, lean, LEAN_SPEED * deltaTime)
    state.roll = MotionMath.approach(state.roll, -input.side * 5, LEAN_SPEED * deltaTime)
    state.guard = MotionMath.approach(state.guard, if input.fighting then 1 else 0, deltaTime / GUARD_SECONDS)
    local dive = if input.dodge then -DIVE * math.sin(math.pi * math.clamp(input.dodge, 0, 1)) else 0
    state.dive = MotionMath.approach(state.dive, dive, DIVE_SPEED * deltaTime)
    local jolt = MotionMath.jolt(state.hurtAge) * HURT * (if input.reduced then 0.5 else 1)
    local guard = MotionMath.smooth(state.guard)
    state.cheerAge += deltaTime
    local raised = MotionMath.smooth(state.cheerAge / CHEER_UP)
        * (1 - MotionMath.smooth((state.cheerAge - CHEER_UP - CHEER_HOLD) / CHEER_DOWN))
    state.cheer = MotionMath.approach(state.cheer, raised, CHEER_SPEED * deltaTime)
    local cheer = state.cheer * (if input.reduced then 0.5 else 1)
    local joints: { [string]: Joint } = {
        Root = { pitch = state.dive, yaw = 0, roll = 0 },
        Waist = { pitch = state.pitch + jolt, yaw = -8 * guard, roll = state.roll },
        -- The head stays level and keeps looking ahead.
        Neck = { pitch = -state.pitch * 0.6 - state.dive * 0.7 + jolt * 0.6, yaw = 8 * guard, roll = -state.roll * 0.6 },
        LeftShoulder = { pitch = 26 * guard, yaw = -8 * guard, roll = 0 },
        RightShoulder = { pitch = 20 * guard, yaw = 8 * guard, roll = 0 },
    }
    -- Arms up and a look at the way ahead.
    joints.LeftShoulder.pitch += 135 * cheer
    joints.RightShoulder.pitch += 135 * cheer
    joints.Waist.pitch += 6 * cheer
    joints.Neck.pitch += 14 * cheer
    return joints
end

return table.freeze({ new = new, step = step, hurt = hurt, watchRun = watchRun, newBody = newBody })
