--!strict
-- What your own body adds to the normal Roblox animations: leaning into a run, a raised guard in a fight, the dive of
-- a dodge, the jolt of a hit, the fall of a defeat and the cheer of a cleared floor. Degrees per joint, no Roblox instances. CombatPose still draws the attacks.
local MotionMath = require("./MotionMath")

-- Degrees per second the body follows a change of direction, and a dodge. The dodge must keep up with its own curve.
local LEAN_SPEED = 60
local DIVE_SPEED = 420
local GUARD_SECONDS = 0.25
local DIVE = 28
local HURT = 14
local FALL_SECONDS = 0.6
local CHEER_UP, CHEER_HOLD, CHEER_DOWN = 0.3, 0.6, 0.5

-- Positive pitch raises an arm or leans the body back. Positive yaw turns left, positive roll tips left.
export type Joint = { pitch: number, yaw: number, roll: number }
-- Face down with one arm stretched out.
local LYING: { [string]: Joint } = {
    Root = { pitch = -90, yaw = 0, roll = 0 },
    Waist = { pitch = -4, yaw = 0, roll = 0 },
    Neck = { pitch = 20, yaw = 35, roll = 0 },
    LeftShoulder = { pitch = -8, yaw = 0, roll = 0 },
    RightShoulder = { pitch = 168, yaw = 0, roll = 0 },
}

export type State = {
    pitch: number, roll: number, guard: number, dive: number, hurtAge: number,
    -- The last run and phase seen, so a repeated update never plays a pose twice.
    seen: string, ending: "Defeat" | "Cleared" | nil, endingAge: number,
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
        seen = "", ending = nil, endingAge = 0,
    }
end

-- A hit into a raised guard is shown by the shield and not by the body.
local function hurt(state: State, guarding: boolean)
    if not guarding then
        state.hurtAge = 0
    end
end

-- Called for every RunChanged. The server decides the phase and this only shows it.
local function watchRun(state: State, runId: string, phase: string)
    local seen = runId .. " " .. phase
    if seen == state.seen then
        return
    end
    state.seen, state.endingAge = seen, 0
    state.ending = if phase == "Defeat" then "Defeat" elseif phase == "Cleared" then "Cleared" else nil
end

-- A new character starts standing. What was seen stays, or a repeated defeat would knock it over.
local function newBody(state: State)
    local seen = state.seen
    for key, value in new() :: any do
        (state :: any)[key] = value
    end
    state.seen, state.ending = seen, nil
end

-- The second value says how far the body has sunk to the floor, from 0 to 1.
local function step(state: State, input: Input): ({ [string]: Joint }, number)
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
    state.endingAge += deltaTime
    local age = state.endingAge
    local cheer = 0
    if state.ending == "Cleared" then
        cheer = MotionMath.smooth(age / CHEER_UP) * (1 - MotionMath.smooth((age - CHEER_UP - CHEER_HOLD) / CHEER_DOWN))
    end
    -- Slow at first and fast at the end, like something heavy.
    local fall = if state.ending == "Defeat" then math.min(age / FALL_SECONDS, 1) ^ 2 else 0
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
    if fall > 0 then
        for name, joint in joints do
            local lying = LYING[name]
            joint.pitch = MotionMath.mix(joint.pitch, lying.pitch, fall)
            joint.yaw = MotionMath.mix(joint.yaw, lying.yaw, fall)
            joint.roll = MotionMath.mix(joint.roll, lying.roll, fall)
        end
    end
    return joints, fall
end

return table.freeze({ new = new, step = step, hurt = hurt, watchRun = watchRun, newBody = newBody })
