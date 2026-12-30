--!strict
-- ART-09 V2 attaches all four weapons to LeftArm. Keep large arcs for attacks.
-- Speeds are provisional StalkerMotion units, pending moveSpeed / (body.height / 3).
type Pose = { [string]: number }
type Gait = {
    speed: number, strideStuds: number, heavy: boolean,
    add: (motion: any, walk: number, state: any, sway: number) -> (),
}

local STANCES: { [string]: Pose } = {
    Cinderlock = {
        pitch = -16, roll = 7, head = 13, leftArm = 32, leftSpread = 15,
        rightArm = -14, rightSpread = 28, leftLegSpread = 9, rightLegSpread = 9,
    },
    Glasscrown = {
        pitch = 5, yaw = 21, head = -9, headYaw = -18, leftArm = 4,
        leftSpread = 7, rightArm = 58, rightSpread = 36, rightTwist = -24,
    },
    Riftmason = {
        pitch = -9, yaw = -24, headYaw = 21, leftArm = 41, leftSpread = 22,
        rightArm = 66, rightSpread = -12, rightTwist = 26, leftLegSpread = 8, rightLegSpread = 8,
    },
    Uncrowned = {
        pitch = 2, head = -13, leftArm = 23, leftSpread = 25, leftTwist = -17,
        rightArm = -8, rightSpread = 17, rightTwist = 20,
    },
}

local TAU = 2 * math.pi
local GAITS: { [string]: Gait } = {
    -- Shorten the hammer-side step. The free fist swings to counter its weight.
    Cinderlock = { speed = 6, strideStuds = 7.6, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * TAU / 3.6) * (1 - walk) * sway
        m.leftLeg += 18 * step
        m.rightLeg -= 25 * step
        m.leftArm -= 5 * step
        m.rightArm += 19 * step
        m.pitch += 2.4 * breath - 5 * walk
        m.roll += 4 * step * sway
        m.drop += 0.14 * step * step * sway
        m.head -= 1.5 * breath
    end },
    -- Level halo and vertical halberd. The open hand trails the turn.
    Glasscrown = { speed = 8, strideStuds = 7, heavy = false, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * TAU / 4.2) * (1 - walk) * sway
        m.leftLeg += 13 * step
        m.rightLeg -= 13 * step
        m.pitch += 0.9 * breath
        m.head -= 0.9 * breath
        m.leftArm -= 0.9 * breath
        m.rightSpread += 7 * breath + 6 * math.cos(state.stride) * walk * sway
        m.yaw += 4 * step * sway
        m.headYaw -= 4 * step * sway
    end },
    -- Brace the maul across the body. Transfer the load over each planted leg.
    Riftmason = { speed = 5.5, strideStuds = 8, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * TAU / 3) * (1 - walk) * sway
        m.leftLeg += 21 * step
        m.rightLeg -= 21 * step
        m.pitch += 1.6 * breath - 3 * walk
        m.leftArm -= 4 * step
        m.rightArm += 5 * step
        m.side += 0.13 * step * sway
        m.drop += 0.09 * step * step * sway
        m.rightTwist += 5 * breath
    end },
    -- Even procession. Hold the blade clear of the mantle and keep the gaze fixed.
    Uncrowned = { speed = 7, strideStuds = 8.8, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * TAU / 5) * (1 - walk) * sway
        m.leftLeg += 24 * step
        m.rightLeg -= 24 * step
        m.leftArm -= 3 * step
        m.rightArm += 13 * step
        m.pitch += 1.2 * breath
        m.head -= 1.2 * breath
        m.rightSpread += 4 * breath
        m.yaw += 3 * step * sway
        m.headYaw -= 3 * step * sway
    end },
}

-- Claude supplies the attack clips and runtime registration.
return table.freeze({ STANCES = STANCES, GAITS = GAITS, CLIPS = {} })
