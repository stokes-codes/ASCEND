--!strict
-- What your own body adds to the normal Roblox animations: leaning into a run, a raised guard in a fight, a held
-- Block brace, a Parry window, the dive of a dodge, the absorb of a blocked hit and the jolt of an open hit.
-- Degrees per joint, no Roblox instances. CombatPose still draws the attacks. CombatController writes these
-- offsets on Motor6D.Transform, which is the player's client-only layer; Stalkers use Weld.C1 instead.
local MotionMath = require("./MotionMath")

-- Degrees per second the body follows a change of direction, and a dodge. The dodge must keep up with its own curve.
local LEAN_SPEED = 60
local DIVE_SPEED = 420
local GUARD_SECONDS = 0.25
local BLOCK_SECONDS = 0.16
local PARRY_SECONDS = 0.10
local DIVE = 28
local HURT = 16
local ABSORB = 7
local FLOURISH = 18
local BLOCK_ARM = 16
local BLOCK_BRACE = 8

-- Positive pitch raises an arm or leans the body back. Positive yaw turns left, positive roll tips left.
export type Joint = { pitch: number, yaw: number, roll: number }
export type Pose = { [string]: Joint }
export type State = {
    pitch: number,
    roll: number,
    guard: number,
    dive: number,
    block: number,
    parry: number,
    hurtAge: number,
    absorbAge: number,
    flourishAge: number,
    pose: Pose,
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
    blocking: boolean?,
    parrying: boolean?,
    -- An attack is playing, so Block and Parry extras yield to CombatPose.
    busy: boolean?,
}

local function blankJoint(): Joint
    return { pitch = 0, yaw = 0, roll = 0 }
end

local function newPose(): Pose
    return {
        Root = blankJoint(),
        Waist = blankJoint(),
        Neck = blankJoint(),
        LeftShoulder = blankJoint(),
        RightShoulder = blankJoint(),
    }
end

local function write(joint: Joint, pitch: number, yaw: number, roll: number)
    joint.pitch = pitch
    joint.yaw = yaw
    joint.roll = roll
end

local function new(): State
    return {
        pitch = 0,
        roll = 0,
        guard = 0,
        dive = 0,
        block = 0,
        parry = 0,
        hurtAge = math.huge,
        absorbAge = math.huge,
        flourishAge = math.huge,
        pose = newPose(),
    }
end

-- An open hit jolts the body. A hit into Block is a short absorb, not a full flinch.
local function hurt(state: State, guarding: boolean)
    if guarding then
        state.absorbAge = 0
    else
        state.hurtAge = 0
    end
end

-- A successful Parry, as HitFeed already reports it from the server snapshot.
local function parried(state: State)
    state.flourishAge = 0
end

local function step(state: State, input: Input): Pose
    local deltaTime = input.deltaTime
    state.hurtAge += deltaTime
    state.absorbAge += deltaTime
    state.flourishAge += deltaTime
    local lean = -input.forward * (if input.forward > 0 then 7 else 4)
    state.pitch = MotionMath.approach(state.pitch, lean, LEAN_SPEED * deltaTime)
    state.roll = MotionMath.approach(state.roll, -input.side * 5, LEAN_SPEED * deltaTime)
    state.guard = MotionMath.approach(state.guard, if input.fighting then 1 else 0, deltaTime / GUARD_SECONDS)
    local dodging = input.dodge ~= nil
    local busy = dodging or input.busy == true
    state.block = MotionMath.approach(state.block, if input.blocking and not busy then 1 else 0, deltaTime / BLOCK_SECONDS)
    state.parry = MotionMath.approach(state.parry, if input.parrying and not busy then 1 else 0, deltaTime / PARRY_SECONDS)
    local dive = if input.dodge then -DIVE * math.sin(math.pi * math.clamp(input.dodge, 0, 1)) else 0
    state.dive = MotionMath.approach(state.dive, dive, DIVE_SPEED * deltaTime)
    local scale = if input.reduced then 0.5 else 1
    -- A dodge or attack keeps its own pose; the hit still reads on the neck and root.
    local hitKeep = if busy then 0.35 else 1
    local jolt = MotionMath.jolt(state.hurtAge) * HURT * scale * hitKeep
    local absorb = MotionMath.jolt(state.absorbAge) * ABSORB * scale
    local flourish = MotionMath.jolt(state.flourishAge) * FLOURISH * scale
    local guard = MotionMath.smooth(state.guard)
    local block = MotionMath.smooth(state.block)
    local parry = MotionMath.smooth(state.parry)
    local pose = state.pose
    write(pose.Root, state.dive - jolt * 0.2 - absorb * 0.35 - 3 * block, flourish * 0.25, 0)
    write(
        pose.Waist,
        state.pitch + jolt + absorb - BLOCK_BRACE * block - 3 * parry,
        -8 * guard - 12 * parry + flourish,
        state.roll
    )
    -- The head stays level and keeps looking ahead. Neck is free of CombatPose Block and Parry, so absorb and
    -- the deflection still read while those holds own the arms.
    write(
        pose.Neck,
        -state.pitch * 0.6 - state.dive * 0.7 + jolt * 0.6 + absorb * 0.8 + 4 * block,
        8 * guard + 6 * parry - flourish * 0.7,
        -state.roll * 0.6
    )
    write(
        pose.LeftShoulder,
        26 * guard + BLOCK_ARM * block + 18 * parry - absorb * 0.5 - jolt * 0.25,
        -8 * guard - 10 * parry - flourish * 0.4,
        0
    )
    write(
        pose.RightShoulder,
        20 * guard + (BLOCK_ARM + 4) * block + 8 * parry - absorb * 0.5 - jolt * 0.25,
        8 * guard + 4 * parry + flourish * 0.5,
        0
    )
    return pose
end

return table.freeze({ new = new, step = step, hurt = hurt, parried = parried })
