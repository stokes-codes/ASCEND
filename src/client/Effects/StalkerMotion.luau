--!strict
-- The movement a Stalker shows between and on top of the server's poses: breathing, walking, follow-through, stagger,
-- hits, rising and falling. Plain numbers, no Roblox instances. StalkerAnimator puts them on the body.
-- A tell belongs to the server: a hit flinch stops at once, and the other added motion fades to 0 while one is shown.
local MotionMath = require("./MotionMath")

local TAU = math.pi * 2
local MOVE_SPEED = 14
-- Studs covered by one left and one right step together.
local STRIDE = 9
local LEFT_STEP, RIGHT_STEP = 34, 28
local LEFT_ARM, RIGHT_ARM = 18, 24
local BREATH_SECONDS = 3.2
-- Shorter than the blend of every tell pose, so the server's pose is exact once it is reached.
local FADE_OUT, FADE_IN = 0.18, 0.25
local START_WALKING = 0.2
local RISE_SECONDS, RISE_DEPTH = 0.6, 3.4
local FLINCH = 16

export type Motion = {
    -- Upper body in degrees. Positive pitch leans back, like `lean` in StalkerPose.
    pitch: number, roll: number, yaw: number,
    -- Studs the upper body sinks, and studs the whole body is moved up.
    drop: number, rise: number,
    -- Degrees each limb swings forward.
    head: number, leftArm: number, rightArm: number, leftLeg: number, rightLeg: number,
    -- 0 is the server's chest light, 1 is invisible.
    dim: number,
}
export type State = {
    time: number, stride: number, walk: number, pose: string, before: string,
    free: number, recover: number, recoverAge: number, stagger: number, staggerAge: number, flinchAge: number,
    motion: Motion,
}
export type Input = { deltaTime: number, speed: number, pose: string, age: number, reduced: boolean }

local function blank(): Motion
    return {
        pitch = 0, roll = 0, yaw = 0, drop = 0, rise = 0,
        head = 0, leftArm = 0, rightArm = 0, leftLeg = 0, rightLeg = 0, dim = 0,
    }
end

local function new(seed: number): State
    return {
        time = seed * 1.3, stride = seed * 2.4, walk = 0, pose = "Idle", before = "Idle",
        free = 1, recover = 0, recoverAge = 0, stagger = 0, staggerAge = 0, flinchAge = math.huge,
        motion = blank(),
    }
end

local function flinch(state: State)
    state.flinchAge = 0
end

local function step(state: State, input: Input): Motion
    local deltaTime = input.deltaTime
    if input.pose ~= state.pose then
        state.before, state.pose = state.pose, input.pose
        if input.pose == "StalkerRecover" then
            state.recover, state.recoverAge = 1, 0
        elseif input.pose == "Stagger" then
            state.stagger, state.staggerAge = 1, 0
        end
    end
    local idle = state.pose == "Idle"
    local isTell = state.pose == "StalkerSwipe" or state.pose == "StalkerLunge"
    local fade = deltaTime / FADE_OUT
    state.time += deltaTime
    state.recoverAge += deltaTime
    state.staggerAge += deltaTime
    state.flinchAge += deltaTime
    state.free = MotionMath.approach(state.free, if idle then 1 else 0, if idle then deltaTime / FADE_IN else fade)
    if state.pose ~= "StalkerRecover" then
        state.recover = math.max(0, state.recover - fade)
    end
    if state.pose ~= "Stagger" then
        state.stagger = math.max(0, state.stagger - fade)
    end
    state.walk = MotionMath.approach(state.walk, math.min(input.speed / MOVE_SPEED, 1), deltaTime / START_WALKING)
    if idle then
        state.stride += input.speed * deltaTime / STRIDE * TAU
    end

    local free, walk = state.free, state.walk
    local swing = math.sin(state.stride) * walk * free
    local breath = math.sin(state.time / BREATH_SECONDS * TAU)
    local sway = if input.reduced then 0 else 1
    local motion = state.motion
    motion.pitch = free * MotionMath.mix(breath * 1.5, -7 + 2 * math.sin(state.stride * 2), walk)
    motion.roll = swing * 4 * sway
    motion.yaw = swing * 7 * sway
    motion.drop = free * walk * 0.12 * (1 - math.cos(state.stride * 2)) / 2
    motion.rise = 0
    -- Low while it waits, up while it hunts.
    motion.head = free * MotionMath.mix(-10 + breath * 1.5, 5, walk)
    motion.leftArm = -swing * LEFT_ARM
    motion.rightArm = swing * RIGHT_ARM
    motion.leftLeg = swing * LEFT_STEP
    motion.rightLeg = -swing * RIGHT_STEP
    motion.dim = free * (1 - walk) * 0.15 * (1 + breath)

    -- The swing carries the body round. After that it pushes itself up, but stays bent until the opening ends.
    if state.recover > 0 then
        if state.before == "StalkerSwipe" then
            motion.yaw += state.recover * 22 * math.sin(math.pi * math.min(state.recoverAge / 0.3, 1))
        end
        motion.pitch += state.recover * 14 * MotionMath.smooth((state.recoverAge - 0.15) / 0.3)
    end
    if state.stagger > 0 and not input.reduced then
        local age = state.staggerAge
        motion.roll += state.stagger * (12 * math.exp(-7 * age) * math.sin(age * TAU * 3.5) + 0.8 * math.sin(age * 5))
    end
    -- Wind-ups stay the server's pose. A hit still reads once the tell has ended.
    if not isTell then
        local scale = if input.reduced then 0.5 else 1
        motion.pitch += FLINCH * MotionMath.mix(0.3, 1, free) * MotionMath.jolt(state.flinchAge) * scale
    end
    if not isTell and input.age < RISE_SECONDS then
        local left = 1 - MotionMath.smooth(input.age / RISE_SECONDS)
        motion.rise = -RISE_DEPTH * left
        motion.pitch -= 25 * left
    end
    return motion
end

-- A dead Stalker folds forward. `progress` runs from 0 to 1 over the server's fade.
local function collapse(progress: number): Motion
    local part = math.clamp(progress, 0, 1) ^ 2
    return {
        pitch = -70 * part, roll = 0, yaw = 0, drop = 1.5 * part, rise = 0,
        head = -20 * part, leftArm = 40 * part, rightArm = 40 * part, leftLeg = 0, rightLeg = 0, dim = 0,
    }
end

return table.freeze({ new = new, step = step, flinch = flinch, collapse = collapse })
