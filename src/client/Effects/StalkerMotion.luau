--!strict
-- The movement an enemy shows between and on top of the server's poses: breathing, walking, an idle-to-hunt alert,
-- follow-through, stagger, hits, rising and falling. Plain numbers, no Roblox instances. StalkerAnimator puts them
-- on the body. A tell belongs to the server: a hit flinch stops at once, and the other added motion fades to 0
-- while one is shown. The strike itself is the server's blend into the recover pose. This file draws the slash or
-- slam on top of that.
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
-- Recover lasts 0.45 s on the server. The slash or slam lives in that window, then settles.
local STRIKE = 0.12
local SETTLE_AT = 0.24
local SETTLE = 0.21
local STAND_AT = 0.16
local STAND = 0.29
local ALERT_SECONDS = 0.32
local ALERT_IN = 0.08
local HUNT_SPEED = 2
local STILL_WALK = 0.22

-- What rides on the recover pose after each tell. Anything else gets the swipe.
local STRIKES: { [string]: string } = {
    StalkerLunge = "lunge", SentinelRush = "lunge",
    WardenSlam = "slam", SentinelPulse = "slam",
    CantorBolt = "cast", CantorHymn = "cast", SentinelGlyph = "cast",
}
-- The poses in which a body may move on its own. In all others it holds what the server shows.
local LOOSE: { [string]: boolean } = {
    Idle = true, Stagger = true, StalkerRecover = true, CantorRecover = true, WardenRecover = true, SentinelRecover = true,
}
local RECOVER = "Recover$"

export type Motion = {
    -- Upper body in degrees. Positive pitch leans back, like `lean` in StalkerPose.
    pitch: number, roll: number, yaw: number,
    -- Studs the upper body sinks, and studs the whole body is moved up.
    drop: number, rise: number,
    -- Degrees each limb swings. Pitch is forward. Yaw and roll turn a shoulder or the neck.
    head: number, headYaw: number, headRoll: number,
    leftArm: number, rightArm: number, leftArmYaw: number, rightArmYaw: number, leftArmRoll: number, rightArmRoll: number,
    leftLeg: number, rightLeg: number,
    -- 0 is the server's chest light, 1 is invisible.
    dim: number,
}
export type State = {
    time: number, stride: number, walk: number, pose: string, before: string, attack: string,
    free: number, recover: number, recoverAge: number, stagger: number, staggerAge: number, flinchAge: number,
    alertAge: number, hunting: boolean,
    motion: Motion,
}
export type Input = { deltaTime: number, speed: number, pose: string, age: number, reduced: boolean }

local function blank(): Motion
    return {
        pitch = 0, roll = 0, yaw = 0, drop = 0, rise = 0,
        head = 0, headYaw = 0, headRoll = 0,
        leftArm = 0, rightArm = 0, leftArmYaw = 0, rightArmYaw = 0, leftArmRoll = 0, rightArmRoll = 0,
        leftLeg = 0, rightLeg = 0, dim = 0,
    }
end

local function new(seed: number): State
    return {
        time = seed * 1.3, stride = seed * 2.4, walk = 0, pose = "Idle", before = "Idle", attack = "",
        free = 1, recover = 0, recoverAge = 0, stagger = 0, staggerAge = 0, flinchAge = math.huge,
        alertAge = math.huge, hunting = false,
        motion = blank(),
    }
end

local function flinch(state: State)
    state.flinchAge = 0
end

-- How far through the slash or slam, and how far into standing back up. Both stay in 0..1.
local function recoverShape(age: number): (number, number)
    local strike = MotionMath.smooth(age / STRIKE)
    local settle = MotionMath.smooth((age - SETTLE_AT) / SETTLE)
    local live = strike * (1 - settle)
    local stand = MotionMath.smooth((age - STAND_AT) / STAND)
    return live, stand
end

-- Cross-body claw slash. The right arm is the cut; the left arm counters.
local function swipe(motion: Motion, live: number, stand: number, scale: number)
    motion.yaw += 40 * live * scale
    motion.roll -= 12 * live * scale
    motion.pitch += (-7 * live + 14 * stand) * scale
    motion.drop += 0.32 * live * scale
    motion.head += 10 * live * scale
    motion.headYaw += 18 * live * scale
    motion.headRoll -= 6 * live * scale
    motion.rightArm += 26 * live * scale
    motion.rightArmYaw -= 52 * live * scale
    motion.rightArmRoll -= 16 * live * scale
    motion.leftArm -= 14 * live * scale
    motion.leftArmYaw += 24 * live * scale
    motion.leftArmRoll += 10 * live * scale
    motion.leftLeg += 16 * live * scale
    motion.rightLeg -= 14 * live * scale
end

-- Two-armed pounce and slam. Distinct from the swipe: little yaw, deep pitch, both arms rake.
local function lunge(motion: Motion, live: number, stand: number, scale: number)
    motion.pitch += (-24 * live + 12 * stand) * scale
    motion.drop += 0.62 * live * scale
    motion.yaw += 5 * live * scale
    motion.roll += 6 * live * scale
    motion.head -= 14 * live * scale
    motion.headYaw += 4 * live * scale
    motion.leftArm += 32 * live * scale
    motion.rightArm += 34 * live * scale
    motion.leftArmYaw -= 30 * live * scale
    motion.rightArmYaw += 30 * live * scale
    motion.leftArmRoll -= 8 * live * scale
    motion.rightArmRoll += 8 * live * scale
    motion.leftLeg += 12 * live * scale
    motion.rightLeg += 12 * live * scale
end

-- One weapon arm comes down from above and the body goes with it.
local function slam(motion: Motion, live: number, stand: number, scale: number)
    motion.pitch += (-20 * live + 12 * stand) * scale
    motion.drop += 0.5 * live * scale
    motion.yaw += 10 * live * scale
    motion.head -= 8 * live * scale
    motion.rightArm -= 30 * live * scale
    motion.rightArmYaw += 12 * live * scale
    motion.leftArm -= 22 * live * scale
    motion.leftArmRoll -= 12 * live * scale
    motion.leftLeg += 12 * live * scale
    motion.rightLeg -= 10 * live * scale
end

-- Both hands push forward and the body gives a little.
local function cast(motion: Motion, live: number, stand: number, scale: number)
    motion.pitch += (-12 * live + 8 * stand) * scale
    motion.head += 8 * live * scale
    motion.leftArm += 22 * live * scale
    motion.rightArm += 22 * live * scale
    motion.leftArmRoll -= 10 * live * scale
    motion.rightArmRoll += 10 * live * scale
    motion.leftLeg += 8 * live * scale
    motion.rightLeg -= 8 * live * scale
end

local function step(state: State, input: Input): Motion
    local deltaTime = input.deltaTime
    if input.pose ~= state.pose then
        state.before, state.pose = state.pose, input.pose
        if string.find(input.pose, RECOVER) then
            state.recover, state.recoverAge = 1, 0
            state.attack = if STRIKES[state.before] then state.before else "StalkerSwipe"
        elseif input.pose == "Stagger" then
            state.stagger, state.staggerAge = 1, 0
        end
    end
    local idle = state.pose == "Idle"
    local isRecover = string.find(state.pose, RECOVER) ~= nil
    local isTell = not LOOSE[state.pose]
    local fade = deltaTime / FADE_OUT
    state.time += deltaTime
    if isRecover then
        state.recoverAge += deltaTime
    end
    state.staggerAge += deltaTime
    state.flinchAge += deltaTime
    state.free = MotionMath.approach(state.free, if idle then 1 else 0, if idle then deltaTime / FADE_IN else fade)
    if not isRecover then
        state.recover = math.max(0, state.recover - fade)
    end
    if state.pose ~= "Stagger" then
        state.stagger = math.max(0, state.stagger - fade)
    end
    local wasWalk = state.walk
    state.walk = MotionMath.approach(state.walk, math.min(input.speed / MOVE_SPEED, 1), deltaTime / START_WALKING)
    if idle then
        state.stride += input.speed * deltaTime / STRIDE * TAU
    end
    -- Stationary idle into a hunt: one crouch and head-snap. Rise-from-floor is not an aggro.
    local huntingNow = idle and input.speed >= HUNT_SPEED
    if huntingNow and not state.hunting and wasWalk < STILL_WALK and input.age >= RISE_SECONDS then
        state.alertAge = 0
    end
    if huntingNow then
        state.hunting = true
    elseif not idle or input.speed < 0.6 then
        state.hunting = false
    end
    state.alertAge += deltaTime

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
    motion.headYaw = 0
    motion.headRoll = 0
    motion.leftArm = -swing * LEFT_ARM
    motion.rightArm = swing * RIGHT_ARM
    motion.leftArmYaw = 0
    motion.rightArmYaw = 0
    motion.leftArmRoll = 0
    motion.rightArmRoll = 0
    motion.leftLeg = swing * LEFT_STEP
    motion.rightLeg = -swing * RIGHT_STEP
    motion.dim = free * (1 - walk) * 0.15 * (1 + breath)

    -- Alert rides on idle/hunt only. `free` already fades it out before a tell pose is exact.
    if state.alertAge < ALERT_SECONDS and free > 0 then
        local age = state.alertAge
        local live = if age < ALERT_IN then MotionMath.smooth(age / ALERT_IN)
            else 1 - MotionMath.smooth((age - ALERT_IN) / (ALERT_SECONDS - ALERT_IN))
        local scale = live * free * (if input.reduced then 0.5 else 1)
        motion.pitch -= 9 * scale
        motion.drop += 0.22 * scale
        motion.head -= 6 * scale
        motion.headYaw += 16 * scale
        motion.headRoll -= 4 * scale
        motion.leftArm -= 8 * scale
        motion.rightArm += 10 * scale
        motion.yaw += 5 * scale
    end

    -- The server's recover pose is the strike. This is the slash or slam that rides on it, then the stand-up.
    if state.recover > 0 then
        local live, stand = recoverShape(state.recoverAge)
        local scale = state.recover * (if input.reduced then 0.5 else 1)
        local strike = STRIKES[state.attack]
        if strike == "lunge" then
            lunge(motion, live, stand, scale)
        elseif strike == "slam" then
            slam(motion, live, stand, scale)
        elseif strike == "cast" then
            cast(motion, live, stand, scale)
        else
            swipe(motion, live, stand, scale)
        end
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

local fallen = blank()

-- A dead Stalker folds forward. `progress` runs from 0 to 1 over the server's fade.
local function collapse(progress: number): Motion
    local part = math.clamp(progress, 0, 1) ^ 2
    fallen.pitch = -70 * part
    fallen.roll = 0
    fallen.yaw = 0
    fallen.drop = 1.5 * part
    fallen.rise = 0
    fallen.head = -20 * part
    fallen.headYaw = 0
    fallen.headRoll = 0
    fallen.leftArm = 40 * part
    fallen.rightArm = 40 * part
    fallen.leftArmYaw = 0
    fallen.rightArmYaw = 0
    fallen.leftArmRoll = 0
    fallen.rightArmRoll = 0
    fallen.leftLeg = 0
    fallen.rightLeg = 0
    fallen.dim = 0
    return fallen
end

return table.freeze({ new = new, step = step, flinch = flinch, collapse = collapse })
