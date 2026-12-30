--!strict
-- How the bosses stand, walk and attack. EnemyClips explains the numbers, StalkerMotion the gaits. Stances and gaits are
-- Original Astra's (d296c0c), mirrored: the models hold their weapons on the left, and turned to face -Z that is our right.
type Pose = { [string]: number }
type Key = { at: number, ease: string, pose: Pose }
type Clip = { wind: { Key }, after: { Key }, shake: number }
type Gait = {
    speed: number, strideStuds: number, heavy: boolean,
    add: (motion: any, walk: number, state: any, sway: number) -> (),
}

local STANCES: { [string]: Pose } = {
    Cinderlock = {
        pitch = -16, roll = -7, head = 13, rightArm = 32, rightSpread = 15,
        leftArm = -14, leftSpread = 28, rightLegSpread = 9, leftLegSpread = 9,
    },
    Glasscrown = {
        pitch = 5, yaw = -21, head = -9, headYaw = 18, rightArm = 4,
        rightSpread = 7, leftArm = 58, leftSpread = 36, leftTwist = -24,
    },
    Riftmason = {
        pitch = -9, yaw = 24, headYaw = -21, rightArm = 41, rightSpread = 22,
        leftArm = 66, leftSpread = -12, leftTwist = 26, rightLegSpread = 8, leftLegSpread = 8,
    },
    Uncrowned = {
        pitch = 2, head = -13, rightArm = 23, rightSpread = 25, rightTwist = -17,
        leftArm = -8, leftSpread = 17, leftTwist = 20,
    },
}

local TAU = 2 * math.pi
local GAITS: { [string]: Gait } = {
    -- Shorten the hammer-side step. The free fist swings to counter its weight.
    Cinderlock = { speed = 6, strideStuds = 7.6, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * TAU / 3.6) * (1 - walk) * sway
        m.rightLeg += 18 * step
        m.leftLeg -= 25 * step
        m.rightArm -= 5 * step
        m.leftArm += 19 * step
        m.pitch += 2.4 * breath - 5 * walk
        m.roll -= 4 * step * sway
        m.drop += 0.14 * step * step * sway
        m.head -= 1.5 * breath
    end },
    -- Level halo and vertical halberd. The open hand trails the turn.
    Glasscrown = { speed = 8, strideStuds = 7, heavy = false, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * TAU / 4.2) * (1 - walk) * sway
        m.rightLeg += 13 * step
        m.leftLeg -= 13 * step
        m.pitch += 0.9 * breath
        m.head -= 0.9 * breath
        m.rightArm -= 0.9 * breath
        m.leftSpread += 7 * breath + 6 * math.cos(state.stride) * walk * sway
        m.yaw -= 4 * step * sway
        m.headYaw += 4 * step * sway
    end },
    -- Brace the maul across the body. Transfer the load over each planted leg.
    Riftmason = { speed = 5.5, strideStuds = 8, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * TAU / 3) * (1 - walk) * sway
        m.rightLeg += 21 * step
        m.leftLeg -= 21 * step
        m.pitch += 1.6 * breath - 3 * walk
        m.rightArm -= 4 * step
        m.leftArm += 5 * step
        m.side -= 0.13 * step * sway
        m.drop += 0.09 * step * step * sway
        m.leftTwist += 5 * breath
    end },
    -- Even procession. Hold the blade clear of the mantle and keep the gaze fixed.
    Uncrowned = { speed = 7, strideStuds = 8.8, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * TAU / 5) * (1 - walk) * sway
        m.rightLeg += 24 * step
        m.leftLeg -= 24 * step
        m.rightArm -= 3 * step
        m.leftArm += 13 * step
        m.pitch += 1.2 * breath
        m.head -= 1.2 * breath
        m.leftSpread += 4 * breath
        m.yaw -= 3 * step * sway
        m.headYaw += 3 * step * sway
    end },
}

local EMPTY: Pose = {}
-- Lifts, holds the weight a moment while it leans on, and lets it fall.
local function heave(ready: Pose, hang: Pose, contact: Pose, follow: Pose, peak: number, settle: number, shake: number): Clip
    return {
        shake = shake,
        wind = {
            { at = 0.5, ease = "smooth", pose = ready }, { at = 0.86, ease = "smooth", pose = hang }, { at = 1, ease = "in", pose = contact },
        },
        after = {
            { at = peak, ease = "out", pose = follow }, { at = (peak + settle) / 2, ease = "smooth", pose = follow },
            { at = settle, ease = "smooth", pose = EMPTY },
        },
    }
end
-- Down on one arm, the hammer deep in the stone.
local STUCK: Pose = {
    pitch = -44, drop = 0.9, fore = 0.7, head = 26, rightArm = 74, rightSpread = -12, leftArm = 82, leftSpread = -22, wrist = -28,
    leftLeg = 38, rightLeg = -30, leftLegSpread = 12, rightLegSpread = 12,
}

local CLIPS: { [string]: Clip } = {
    -- The free hand measures you, the hammer hangs far out behind, and half a circle goes with it.
    ForgeCrescent = heave(
        { yaw = -48, pitch = 11, rise = 0.1, rightArm = 14, rightSpread = 104, leftArm = 92, leftSpread = 26, head = -10, headYaw = 40, leftLeg = 26, rightLeg = -14 },
        { yaw = -58, pitch = 15, rise = 0.2, rightArm = 8, rightSpread = 116, leftArm = 100, leftSpread = 32, head = -14, headYaw = 48, leftLeg = 32, rightLeg = -18, wrist = 16 },
        { yaw = 0, pitch = -14, rightArm = 82, rightSpread = 24, leftArm = 10, fore = 0.4, headYaw = 0 },
        { yaw = 62, pitch = -18, roll = -9, rightArm = 84, rightSpread = -52, leftArm = -34, leftSpread = 46, fore = 0.6, headYaw = -42, leftLeg = -20, rightLeg = 30 },
        0.14, 0.75, 2.5
    ),
    -- The weight pulls it round once more, low and from the other side.
    ForgeBackhand = heave(
        { yaw = 64, pitch = -20, drop = 0.6, rightArm = 58, rightSpread = -60, leftArm = -30, leftSpread = 52, headYaw = -50, roll = 12 },
        { yaw = 72, pitch = -22, drop = 0.7, rightArm = 60, rightSpread = -66, leftArm = -36, leftSpread = 58, headYaw = -58, roll = 14 },
        { yaw = 8, pitch = -14, rightArm = 76, rightSpread = 10, fore = 0.4, roll = 0 },
        { yaw = -56, pitch = 6, rise = 0.2, rightArm = 112, rightSpread = 72, leftArm = 46, leftSpread = 8, headYaw = 44, roll = -10, leftLeg = 26, rightLeg = -18 },
        0.13, 0.8, 2.5
    ),
    -- Drags the hammer behind it, then throws itself after its own shoulder.
    ForgeLunge = heave(
        { pitch = -34, drop = 0.8, fore = -0.7, yaw = 32, rightArm = -52, rightSpread = 28, leftArm = 72, leftSpread = 14, head = 28, leftLeg = 40, rightLeg = -42, headYaw = -26 },
        { pitch = -40, drop = 1, fore = -1, yaw = 38, rightArm = -62, rightSpread = 30, leftArm = 82, leftSpread = 18, head = 34, leftLeg = 46, rightLeg = -46, headYaw = -32 },
        { pitch = -30, yaw = -6, fore = 0.8, rightArm = 20, rightSpread = 18, leftArm = -20, head = 22 },
        { pitch = -26, yaw = -34, fore = 1, rightArm = 104, rightSpread = -10, leftArm = -52, leftSpread = 26, head = 20, leftLeg = -42, rightLeg = 46, headYaw = 26 },
        0.3, 1, 3
    ),
    -- Both hands over its head, up on its toes, and everything it weighs comes down.
    ForgeBreaker = heave(
        { pitch = 16, rise = 0.2, rightArm = 150, rightSpread = -10, leftArm = 146, leftSpread = -16, head = -14, leftLeg = 12, rightLeg = -14, wrist = 20 },
        { pitch = 25, rise = 0.5, rightArm = 172, rightSpread = -12, leftArm = 166, leftSpread = -18, head = -24, leftLeg = 16, rightLeg = -20, wrist = 36 },
        STUCK, STUCK, 0.1, 0.9, 5
    ),
    -- Hammers its fist against its own chest, then tears its arms apart, and the furnace breathes out.
    ForgeEmbers = heave(
        { pitch = -20, yaw = 26, drop = 0.4, rightArm = -18, rightSpread = 34, leftArm = 112, leftSpread = -62, head = 24, headYaw = -20, leftLegSpread = 14, rightLegSpread = 14 },
        { pitch = -27, yaw = 31, drop = 0.6, rightArm = -26, rightSpread = 40, leftArm = 122, leftSpread = -70, head = 30, headYaw = -24, leftLegSpread = 16, rightLegSpread = 16 },
        { pitch = 10, rise = 0.2, rightArm = 84, rightSpread = 60, leftArm = 84, leftSpread = 60, head = -16 },
        { pitch = 26, rise = 0.4, rightArm = 72, rightSpread = 104, leftArm = 72, leftSpread = 104, head = -34, leftLegSpread = 16, rightLegSpread = 16 },
        0.16, 0.9, 3
    ),
    -- One stamp, and it breathes out again to the other side.
    ForgeFlare = heave(
        { pitch = 6, yaw = -28, rise = 0.3, leftArm = 128, leftSpread = 34, rightArm = -20, rightSpread = 44, rightLeg = 52, headYaw = 22, roll = 8 },
        { pitch = 10, yaw = -34, rise = 0.4, leftArm = 142, leftSpread = 38, rightArm = -28, rightSpread = 50, rightLeg = 64, headYaw = 28, roll = 10 },
        { pitch = -20, yaw = 10, drop = 0.5, leftArm = 40, leftSpread = 20, rightArm = 20, rightSpread = 50, rightLeg = 6 },
        { pitch = -30, yaw = 16, drop = 0.8, leftArm = 22, leftSpread = 74, rightArm = 26, rightSpread = 78, head = 24, leftLegSpread = 18, rightLegSpread = 18 },
        0.12, 0.85, 3.5
    ),
}
local HELD: { [string]: Pose } = {
    ForgeStuck = STUCK,
    -- The chains fly off: chest out, arms flung wide, a roar at the ceiling.
    ForgeBreak = {
        pitch = 24, rise = 0.3, head = -36, rightArm = 62, rightSpread = 98, leftArm = 62, leftSpread = 98, leftLegSpread = 18, rightLegSpread = 18,
    },
}

return table.freeze({ STANCES = STANCES, GAITS = GAITS, CLIPS = CLIPS, HELD = HELD })
