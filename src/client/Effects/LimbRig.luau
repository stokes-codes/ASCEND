--!strict
-- Which part of the one motion each limb follows, so a body can have two legs, four, one or none, and wings.
-- StalkerAnimator turns the numbers into places. A limb this does not know keeps its place on the chest.
-- Limb names were agreed with Original Astra on the hub (8212970412). No Roblox instances.
type Motion = {
    leftArm: number, leftSpread: number, leftTwist: number, rightArm: number, rightSpread: number, rightTwist: number,
    leftLeg: number, leftLegSpread: number, rightLeg: number, rightLegSpread: number,
}
-- Degrees. `side` is 1 on the right. The joint is where the limb turns, as a share of its size from its middle.
-- `lower` limbs hang from the hips and do not lean with the chest.
export type Swing = {
    forward: number, spread: number, twist: number, side: number, lower: boolean, jointX: number, jointY: number,
}

-- Legs across from each other go together, which is a trot.
local LEGS: { [string]: { channel: "left" | "right", side: number, lower: boolean } } = {
    LeftLeg = { channel = "left", side = -1, lower = true },
    RightLeg = { channel = "right", side = 1, lower = true },
    FrontLeftLeg = { channel = "left", side = -1, lower = false },
    FrontRightLeg = { channel = "right", side = 1, lower = false },
    BackLeftLeg = { channel = "right", side = -1, lower = true },
    BackRightLeg = { channel = "left", side = 1, lower = true },
}
local WINGS: { [string]: number } = { LeftWing = -1, RightWing = 1 }
-- A slow, heavy beat.
local WING_REST, WING_BEAT, WING_SPEED = 10, 24, 6

local function new(): Swing
    return { forward = 0, spread = 0, twist = 0, side = 1, lower = false, jointX = 0, jointY = 0.5 }
end

local function legOf(name: string, motion: Motion): (number, number)
    if LEGS[name].channel == "left" then
        return motion.leftLeg, motion.leftLegSpread
    end
    return motion.rightLeg, motion.rightLegSpread
end

-- Fills `into`. False when the limb only follows the chest.
local function swing(name: string, motion: Motion, time: number, reduced: boolean, into: Swing): boolean
    into.twist, into.lower, into.jointX, into.jointY = 0, false, 0, 0.5
    local leg, wing = LEGS[name], WINGS[name]
    if name == "LeftArm" then
        into.forward, into.spread, into.twist, into.side = motion.leftArm, motion.leftSpread, motion.leftTwist, -1
    elseif name == "RightArm" then
        into.forward, into.spread, into.twist, into.side = motion.rightArm, motion.rightSpread, motion.rightTwist, 1
    elseif leg then
        into.forward, into.spread = legOf(name, motion)
        into.side, into.lower = leg.side, leg.lower
    elseif wing then
        into.forward, into.side = 0, wing
        into.spread = WING_REST + (if reduced then 0 else WING_BEAT * math.sin(time * WING_SPEED))
        into.jointX, into.jointY = -0.5 * wing, 0
    else
        return false
    end
    return true
end

local function isLeg(name: string): boolean
    return LEGS[name] ~= nil
end

-- With its legs apart a body stands lower. This is the share of a leg's length, so the straightest leg stays on the floor.
local function sink(legs: { string }, motion: Motion): number
    local reach = 0
    for _, name in legs do
        local forward, spread = legOf(name, motion)
        reach = math.max(reach, math.cos(math.rad(forward)) * math.cos(math.rad(spread)))
    end
    return if #legs > 0 then 1 - reach else 0
end

return table.freeze({ new = new, swing = swing, isLeg = isLeg, sink = sink })
