--!strict
-- How a piece of armor gets from the chest onto a body of any size: round the player to a place beside the limb, where it is
-- whole and turned right, and from there straight on. So nothing flies through a face, however wide or tall the body is.
-- In the player's own space: right is +X, up +Y, and the chest stands at -Z. No Roblox instances.
local MotionMath = require("../Effects/MotionMath")

-- From here on a piece only closes.
local HOVER = 0.74
local SMALL = 0.3
-- Radians it has still to turn when it leaves the chest.
local SPIN = 2.6
local KNOCK = 0.07
-- From the legs up. The helmet is last, because then the face is gone.
local STAGES: { [string]: number } = { LowerLeg = 1, Leg = 1, UpperTorso = 2, Torso = 2, LowerArm = 3, Arm = 4, UpperArm = 4, Head = 5 }

local function plain(limb: string): string
    return (string.gsub(string.gsub(string.gsub(limb, "Left", ""), "Right", ""), " ", ""))
end

-- The back of a set follows its front closely.
local function stage(limb: string, isBack: boolean): number
    return (STAGES[plain(limb)] or 2) + if isBack then 0.5 else 0
end

-- `half` is from the middle of the body to the outside of an arm, and `top` the height of the head.
local function path(limb: string, isBack: boolean, goal: vector, chest: vector, half: number, top: number): (part: number) -> vector
    local kind = plain(limb)
    local side = if string.find(limb, "Left", 1, true) then -1 else 1
    local hover: vector, bend: vector
    if kind == "Head" then
        hover = vector.create(goal.x, math.max(goal.y, top) + 1.1, goal.z)
        bend = vector.create(goal.x, hover.y + 1.5, -4)
    elseif isBack then
        -- On the side away from the camera.
        hover = goal + vector.create(0, 0, 2.2)
        bend = vector.create(-(half * 2 + 5), goal.y + 1, 0.5)
    elseif kind == "LowerArm" or kind == "UpperArm" or kind == "Arm" then
        hover = vector.create(side * (half + 1), goal.y + (if kind == "LowerArm" then 0 else 0.5), goal.z)
        bend = vector.create(side * (half + 2.4), goal.y + 1.6, -3.4)
    else
        hover = goal + vector.create(0, 0, -2.2)
        bend = vector.create(goal.x, goal.y + 2, -4.4)
    end
    return function(part: number): vector
        if part >= HOVER then
            -- Slow away from there, then it snaps shut.
            local closed = math.clamp((part - HOVER) / (1 - HOVER), 0, 1) ^ 2
            return hover + (goal - hover) * closed
        end
        local t = MotionMath.smooth(part / HOVER)
        return chest * ((1 - t) * (1 - t)) + bend * (2 * t * (1 - t)) + hover * (t * t)
    end
end

-- The size of a piece, `landedFor` seconds after it arrived.
local function size(part: number, landedFor: number, reduced: boolean): number
    if part < 1 then
        return SMALL + (1 - SMALL) * MotionMath.smooth(part / HOVER)
    end
    return if reduced then 1 else 1 + KNOCK * MotionMath.jolt(landedFor)
end

local function turn(part: number, reduced: boolean): number
    return if reduced then 0 else SPIN * (1 - MotionMath.smooth(part / HOVER))
end

return table.freeze({ HOVER = HOVER, stage = stage, path = path, size = size, turn = turn })
