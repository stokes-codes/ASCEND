--!strict
-- Shared shapes for StalkerMotion, PlayerMotion, LockedSkillPose and StrikeClips.
local JOLT_IN = 0.04
local JOLT_SECONDS = 0.3

local function mix(a: number, b: number, part: number): number
    return a + (b - a) * part
end

local function approach(current: number, target: number, step: number): number
    return current + math.clamp(target - current, -step, step)
end

local function smooth(part: number): number
    local x = math.clamp(part, 0, 1)
    return x * x * (3 - 2 * x)
end

-- A quick knock that eases back to 0. `age` is the time since the hit.
local function jolt(age: number): number
    if age >= JOLT_SECONDS then
        return 0
    elseif age < JOLT_IN then
        return age / JOLT_IN
    end
    local left = 1 - (age - JOLT_IN) / (JOLT_SECONDS - JOLT_IN)
    return left * left
end

-- The share of its way a picture catches up in `deltaTime`, when it follows something the server moves in steps.
-- By time and not by frame: on a slow phone a ring was drawn more than a stud behind the place it hits.
local FOLLOW_SPEED = 26
local function follow(deltaTime: number): number
    return 1 - math.exp(-FOLLOW_SPEED * deltaTime)
end

-- How much of the new attack shows `age` seconds after it took over from another one, so a combo is one movement.
local BLEND_SECONDS = 0.07
local function blend(age: number): number
    return smooth(age / BLEND_SECONDS)
end

-- A pose at a moment of a clip, from 0 to 1. Every joint has a pitch, a yaw and a roll.
export type Key = { at: number, pose: { [string]: { pitch: number, yaw: number, roll: number } } }

-- The turning speed at a beat. It flows through when the joint keeps going the same way and rests when it turns back,
-- so a limb never stops halfway and never swings past an authored beat.
local function flow(before: number, at: number, after: number, spanBefore: number, spanAfter: number): number
    local a, b = (at - before) / spanBefore, (after - at) / spanAfter
    if a * b <= 0 then
        return 0
    end
    local weightA, weightB = 2 * spanAfter + spanBefore, spanAfter + 2 * spanBefore
    return (weightA + weightB) / (weightA / a + weightB / b)
end

-- One smooth curve through every beat of one axis. `index` is the beat the segment ends on.
local function along(keys: { Key }, index: number, joint: string, axis: string, part: number): number
    local from, to = keys[index - 1], keys[index]
    local a, b = (from.pose[joint] :: any)[axis] :: number, (to.pose[joint] :: any)[axis] :: number
    local span = to.at - from.at
    local speedA, speedB = 0, 0
    local before, after = keys[index - 2], keys[index + 1]
    if before then
        speedA = flow((before.pose[joint] :: any)[axis], a, b, from.at - before.at, span)
    end
    if after then
        speedB = flow(a, b, (after.pose[joint] :: any)[axis], span, after.at - to.at)
    end
    local t = math.clamp((part - from.at) / span, 0, 1)
    local t2, t3 = t * t, t * t * t
    return (2 * t3 - 3 * t2 + 1) * a + (t3 - 2 * t2 + t) * span * speedA + (3 * t2 - 2 * t3) * b + (t3 - t2) * span * speedB
end

return table.freeze({ mix = mix, approach = approach, smooth = smooth, jolt = jolt, follow = follow, along = along, blend = blend })
