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
        { pitch = -34, drop = 0.8, fore = -0.7, yaw = 32, rightArm = -42, rightSpread = 50, leftArm = 72, leftSpread = 14, head = 28, leftLeg = 40, rightLeg = -42, headYaw = -26, wrist = 80 },
        { pitch = -40, drop = 1, fore = -1, yaw = 38, rightArm = -52, rightSpread = 54, leftArm = 82, leftSpread = 18, head = 34, leftLeg = 46, rightLeg = -46, headYaw = -32, wrist = 84 },
        { pitch = -30, yaw = -6, fore = 0.8, rightArm = 20, rightSpread = 18, leftArm = -20, head = 22, wrist = 30 },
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
        { pitch = -20, yaw = 26, drop = 0.4, rightArm = -18, rightSpread = 58, leftArm = 112, leftSpread = -62, head = 24, headYaw = -20, leftLegSpread = 14, rightLegSpread = 14, wrist = 30 },
        { pitch = -27, yaw = 31, drop = 0.6, rightArm = -26, rightSpread = 64, leftArm = 122, leftSpread = -70, head = 30, headYaw = -24, leftLegSpread = 16, rightLegSpread = 16, wrist = 38 },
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
    -- The halberd at the end of its reach, drawn round her like a compass.
    MirrorSweep = heave(
        { yaw = -40, pitch = 3, roll = 6, rightArm = 60, rightSpread = 96, leftArm = 24, leftSpread = 40, head = -6, headYaw = 34, wrist = -55, leftLeg = 14, rightLeg = -10 },
        { yaw = -52, pitch = 5, roll = 8, rightArm = 64, rightSpread = 108, leftArm = 18, leftSpread = 48, head = -8, headYaw = 44, wrist = -64, leftLeg = 18, rightLeg = -14 },
        { yaw = 4, pitch = -8, rightArm = 86, rightSpread = 18, leftArm = -14, leftSpread = 40, headYaw = 0 },
        { yaw = 54, pitch = -10, roll = -6, rightArm = 88, rightSpread = -44, leftArm = -26, leftSpread = 62, headYaw = -38, wrist = 12, leftLeg = -16, rightLeg = 24 },
        0.13, 0.65, 1.5
    ),
    -- A fencer's step: everything behind the point.
    MirrorThrust = heave(
        { yaw = -30, pitch = -10, drop = 0.5, fore = -0.5, rightArm = 34, rightSpread = 30, rightTwist = 20, leftArm = 84, leftSpread = -10, headYaw = 26, wrist = 52, leftLeg = 30, rightLeg = -34 },
        { yaw = -36, pitch = -12, drop = 0.6, fore = -0.8, rightArm = 26, rightSpread = 34, rightTwist = 24, leftArm = 90, leftSpread = -12, headYaw = 32, wrist = 60, leftLeg = 34, rightLeg = -40 },
        { yaw = 14, pitch = -18, fore = 0.8, rightArm = 92, rightSpread = 0, leftArm = 0, leftSpread = 30, headYaw = -8, wrist = 0 },
        { yaw = 38, pitch = -30, drop = 0.6, fore = 1.2, rightArm = 100, rightSpread = -14, leftArm = -58, leftSpread = 24, head = 24, headYaw = -34, leftLeg = -56, rightLeg = 52 },
        0.26, 0.85, 1.5
    ),
    -- Folds up behind her own halberd, and there is only light.
    MirrorStep = heave(
        { yaw = 30, pitch = -6, drop = 0.3, rightArm = 110, rightSpread = -34, leftArm = 60, leftSpread = -30, headYaw = -20, head = 10, wrist = -60 },
        { yaw = 44, pitch = -10, drop = 0.5, rightArm = 118, rightSpread = -44, leftArm = 70, leftSpread = -40, headYaw = -30, head = 16, wrist = -76 },
        { yaw = -30, pitch = 4, rise = 0.3, rightArm = 40, rightSpread = 40, leftArm = 10, leftSpread = 50, head = -6, wrist = 36 },
        { yaw = -44, pitch = 8, rise = 0.4, rightArm = 24, rightSpread = 62, leftArm = -8, leftSpread = 74, head = -12, headYaw = 30, wrist = 60 },
        0.14, 0.5, 1
    ),
    -- Spreads her arms like the wings of a triptych and leans back.
    MirrorShades = heave(
        { pitch = 10, rise = 0.3, rightArm = 40, rightSpread = 78, leftArm = 40, leftSpread = 78, head = -16, wrist = 84 },
        { pitch = 15, rise = 0.5, rightArm = 34, rightSpread = 96, leftArm = 34, leftSpread = 96, head = -24, wrist = 92 },
        { pitch = -10, rightArm = 74, rightSpread = 0, leftArm = 74, leftSpread = 0, head = 10 },
        { pitch = -16, drop = 0.3, rightArm = 82, rightSpread = -30, leftArm = 82, leftSpread = -30, head = 20 },
        0.15, 0.6, 1.5
    ),
    -- The halberd stands straight up over the shoulder, long enough to look at every crown.
    MirrorReap = heave(
        { yaw = -20, pitch = 12, rise = 0.2, rightArm = 138, rightSpread = 8, leftArm = 104, leftSpread = -26, head = -8, headYaw = 16, wrist = 34, leftLeg = 16, rightLeg = -12 },
        { yaw = -26, pitch = 18, rise = 0.4, rightArm = 154, rightSpread = 10, leftArm = 116, leftSpread = -30, head = -14, headYaw = 22, wrist = 44, leftLeg = 20, rightLeg = -16 },
        { yaw = 6, pitch = -20, rightArm = 60, rightSpread = 4, leftArm = 44, leftSpread = -14, head = 12 },
        { yaw = 24, pitch = -32, drop = 0.6, rightArm = 60, rightSpread = -26, leftArm = 14, leftSpread = 20, head = 24, headYaw = -16, wrist = 20, leftLeg = -28, rightLeg = 32 },
        0.13, 0.8, 2.5
    ),
    -- Levels the halberd and turns with the ray, unhurried.
    MirrorBeam = heave(
        { yaw = 40, pitch = -4, rightArm = 78, rightSpread = -30, leftArm = -14, leftSpread = 22, headYaw = -34, wrist = 8, rightLeg = 12, leftLeg = -8 },
        { yaw = 50, pitch = -5, rightArm = 88, rightSpread = -34, leftArm = -20, leftSpread = 26, headYaw = -44, wrist = 4, rightLeg = 14, leftLeg = -10 },
        { yaw = 40, pitch = -8, rightArm = 92, rightSpread = 10, leftArm = -30, leftSpread = 34, headYaw = -20 },
        { yaw = -64, pitch = -3, rightArm = 92, rightSpread = 44, leftArm = -34, leftSpread = 30, headYaw = 40, rightLeg = -14, leftLeg = 16 },
        1.6, 3, 1.5
    ),
    -- And back, the other hand on the shaft.
    MirrorReturn = heave(
        { yaw = -54, pitch = -10, drop = 0.3, rightArm = 76, rightSpread = 50, leftArm = 92, leftSpread = 34, headYaw = 40, wrist = 40, leftLeg = 20, rightLeg = -18 },
        { yaw = -64, pitch = -12, drop = 0.4, rightArm = 84, rightSpread = 58, leftArm = 100, leftSpread = 40, headYaw = 50, wrist = 46, leftLeg = 24, rightLeg = -22 },
        { yaw = -30, pitch = -14, drop = 0.4, rightArm = 90, rightSpread = 10, leftArm = 100, leftSpread = 0, headYaw = 20 },
        { yaw = 60, pitch = -12, drop = 0.4, rightArm = 92, rightSpread = -40, leftArm = 96, leftSpread = -34, headYaw = -40, leftLeg = -18, rightLeg = 22 },
        1.6, 3, 1.5
    ),
    -- One finger up, a bar of silence, and she taps the floor with the halberd.
    MirrorEcho = heave(
        { pitch = 8, rise = 0.3, leftArm = 150, leftSpread = 16, rightArm = 20, rightSpread = 12, head = -20, headRoll = 10, wrist = -10 },
        { pitch = 11, rise = 0.5, leftArm = 168, leftSpread = 20, rightArm = 44, rightSpread = 14, head = -26, headRoll = 14, wrist = -34 },
        { pitch = -8, drop = 0.2, leftArm = 60, leftSpread = 40, rightArm = 0, rightSpread = 14, head = 12, headRoll = 0 },
        { pitch = -14, drop = 0.4, leftArm = 24, leftSpread = 66, rightArm = -12, rightSpread = 18, head = 20, headRoll = -8, wrist = 6 },
        0.12, 1, 2.5
    ),
    -- The whole mason swings, the maul only comes along.
    RiftSwing = heave(
        { yaw = -44, pitch = -20, drop = 0.7, roll = -10, rightArm = 40, rightSpread = 70, leftArm = 86, leftSpread = -40, head = 14, headYaw = 36, leftLeg = 36, rightLeg = -20, wrist = 24 },
        { yaw = -58, pitch = -24, drop = 0.9, roll = -14, rightArm = 34, rightSpread = 84, leftArm = 96, leftSpread = -48, head = 18, headYaw = 46, leftLeg = 42, rightLeg = -24, wrist = 34 },
        { yaw = 0, pitch = -16, drop = 0.4, rightArm = 70, rightSpread = 30, leftArm = 60, leftSpread = -20, headYaw = 0 },
        { yaw = 70, pitch = -8, roll = 12, rightArm = 74, rightSpread = -34, leftArm = -10, leftSpread = 70, headYaw = -46, leftLeg = -34, rightLeg = 38 },
        0.16, 0.85, 3
    ),
    -- One knee up, the maul far behind his back, and then the whole room hears it.
    RiftMaul = heave(
        { pitch = 20, yaw = -14, rise = 0.2, rightArm = 160, rightSpread = 6, leftArm = 130, leftSpread = -36, leftLeg = 50, rightLeg = -8, head = -10, wrist = 40 },
        { pitch = 28, yaw = -20, rise = 0.5, rightArm = 184, rightSpread = 10, leftArm = 150, leftSpread = -42, leftLeg = 70, rightLeg = -12, head = -18, wrist = 60 },
        { pitch = -50, drop = 1.1, fore = 0.9, rightArm = 66, rightSpread = -10, leftArm = 60, leftSpread = -24, leftLeg = 30, rightLeg = -50, head = 34, wrist = -20 },
        { pitch = -54, drop = 1.2, fore = 1, rightArm = 60, rightSpread = -12, leftArm = 56, leftSpread = -26, leftLeg = 26, rightLeg = -58, head = 38, wrist = -26 },
        0.1, 0.9, 5
    ),
    -- Pushes the air open with a flat hand, like a door of stone.
    RiftGate = heave(
        { yaw = 38, pitch = -10, drop = 0.4, leftArm = 50, leftSpread = 60, rightArm = 26, rightSpread = 24, headYaw = -30, leftLeg = -20, rightLeg = 26 },
        { yaw = 50, pitch = -14, drop = 0.5, leftArm = 40, leftSpread = 78, rightArm = 30, rightSpread = 30, headYaw = -42, leftLeg = -26, rightLeg = 32 },
        { yaw = -20, pitch = -14, fore = 0.4, leftArm = 92, leftSpread = 0, rightArm = 0, rightSpread = 30, headYaw = 14 },
        { yaw = -48, pitch = -20, fore = 0.8, leftArm = 100, leftSpread = -14, rightArm = -30, rightSpread = 40, headYaw = 36, leftLeg = 40, rightLeg = -34 },
        0.16, 0.6, 1.5
    ),
    -- Shoulder first, the maul held across him like a gate bar.
    RiftCharge = heave(
        { pitch = -36, yaw = 30, drop = 0.9, fore = -0.5, leftArm = 96, leftSpread = -44, rightArm = 70, rightSpread = -30, head = 20, headYaw = -26, leftLeg = -36, rightLeg = 34 },
        { pitch = -44, yaw = 40, drop = 1.1, fore = -0.8, leftArm = 104, leftSpread = -52, rightArm = 76, rightSpread = -36, head = 26, headYaw = -36, leftLeg = -44, rightLeg = 40 },
        { pitch = -30, yaw = 20, fore = 0.9, leftArm = 60, leftSpread = 0, rightArm = 60, rightSpread = 10, head = 18 },
        { pitch = -18, yaw = -40, fore = 1.1, leftArm = 20, leftSpread = 64, rightArm = 50, rightSpread = 76, head = 8, headYaw = 30, leftLeg = 46, rightLeg = -44 },
        0.3, 1, 3
    ),
    -- Knocks on the floor with the head of the maul, and the floor answers in squares.
    RiftGrid = heave(
        { pitch = -8, roll = 10, rightArm = 96, rightSpread = 16, leftArm = 16, leftSpread = 34, head = 16, wrist = -70, rise = 0.2 },
        { pitch = -4, roll = 14, rightArm = 112, rightSpread = 20, leftArm = 10, leftSpread = 42, head = 20, wrist = -92, rise = 0.4 },
        { pitch = -24, drop = 0.6, rightArm = 40, rightSpread = 8, leftArm = 24, leftSpread = 40, head = 24, wrist = -30 },
        { pitch = -30, drop = 0.8, rightArm = 28, rightSpread = 4, leftArm = 34, leftSpread = 60, head = 30, wrist = -20, roll = -8 },
        0.12, 1, 3
    ),
    -- Turns the maul over and knocks with the other end, from the other side.
    RiftRelay = heave(
        { pitch = 6, yaw = -30, roll = -12, rightArm = 120, rightSpread = 50, leftArm = 104, leftSpread = 10, head = -8, headYaw = 26, wrist = 70 },
        { pitch = 9, yaw = -38, roll = -16, rightArm = 134, rightSpread = 60, leftArm = 116, leftSpread = 14, head = -12, headYaw = 34, wrist = 96 },
        { pitch = -20, yaw = 10, drop = 0.4, rightArm = 60, rightSpread = 0, leftArm = 50, leftSpread = 10, wrist = 20 },
        { pitch = -26, yaw = 34, drop = 0.6, rightArm = 50, rightSpread = -26, leftArm = 26, leftSpread = 30, head = 12, headYaw = -30, wrist = 10, leftLeg = -16, rightLeg = 24 },
        0.12, 1, 3
    ),
    -- Lifts something heavy that nobody sees, and drops it.
    RiftWell = heave(
        { pitch = 5, leftArm = 116, leftSpread = 56, rightArm = 46, rightSpread = 46, rise = 0.2, head = 22, leftLegSpread = 14, rightLegSpread = 14 },
        { pitch = 10, leftArm = 136, leftSpread = 66, rightArm = 56, rightSpread = 60, rise = 0.5, head = 26, leftLegSpread = 18, rightLegSpread = 18 },
        { pitch = -16, leftArm = 60, leftSpread = 20, rightArm = 30, rightSpread = 24, drop = 0.4, head = 10 },
        { pitch = -32, leftArm = 14, leftSpread = 10, rightArm = 14, rightSpread = 14, drop = 1, head = 28, leftLegSpread = 18, rightLegSpread = 18 },
        0.12, 0.9, 4
    ),
    -- Draws a stone out of the wall of air with two fingers and lets the floor miss it.
    RiftCrumble = heave(
        { yaw = 16, pitch = 6, leftArm = 74, leftSpread = 10, leftTwist = 50, rightArm = -26, rightSpread = 26, head = -4, headRoll = 12 },
        { yaw = 24, pitch = 9, leftArm = 84, leftSpread = 14, leftTwist = 74, rightArm = -34, rightSpread = 32, head = -6, headRoll = 18 },
        { yaw = 0, pitch = -4, leftArm = 60, leftSpread = 30, leftTwist = 0, rightArm = -10, rightSpread = 24, headRoll = 0 },
        { yaw = -28, pitch = -8, leftArm = 30, leftSpread = 88, leftTwist = -50, rightArm = 6, rightSpread = 22, head = 6, headYaw = 22, headRoll = -10 },
        0.14, 0.7, 2
    ),
    -- One arm behind his back. He does not think he needs more than the other.
    CrownCut = heave(
        { yaw = -30, pitch = 6, rise = 0.3, rightArm = 96, rightSpread = 80, leftArm = -34, leftSpread = -16, leftTwist = 40, head = -14, headYaw = 26, wrist = 30, rightLeg = -16, leftLeg = 14 },
        { yaw = -40, pitch = 9, rise = 0.4, rightArm = 102, rightSpread = 98, leftArm = -38, leftSpread = -18, leftTwist = 46, head = -16, headYaw = 36, wrist = 44, rightLeg = -20, leftLeg = 18 },
        { yaw = 6, pitch = -4, rightArm = 88, rightSpread = 10, leftArm = -34, leftSpread = -14, headYaw = 0, wrist = 0 },
        { yaw = 44, pitch = -6, rightArm = 84, rightSpread = -58, leftArm = -30, leftSpread = -10, headYaw = -34, wrist = -24, rightLeg = 20, leftLeg = -14 },
        0.1, 0.5, 1.5
    ),
    -- Straight back out of the first one, rising.
    CrownReturn = heave(
        { yaw = 50, pitch = -12, drop = 0.3, rightArm = 46, rightSpread = -62, leftArm = -26, leftSpread = 20, headYaw = -38, wrist = -40, roll = 8 },
        { yaw = 56, pitch = -14, drop = 0.4, rightArm = 40, rightSpread = -70, leftArm = -30, leftSpread = 26, headYaw = -44, wrist = -52, roll = 10 },
        { yaw = 0, pitch = 0, rightArm = 92, rightSpread = 0, leftArm = -10, leftSpread = 30, headYaw = 0, wrist = 0, roll = 0 },
        { yaw = -46, pitch = 10, rise = 0.3, rightArm = 138, rightSpread = 66, leftArm = 6, leftSpread = 40, headYaw = 36, wrist = 30, roll = -10, leftLeg = 18, rightLeg = -20 },
        0.1, 0.5, 1.5
    ),
    -- The third one he means: both hands, all the way up, and he waits there longer than you think.
    CrownFall = {
        shake = 5,
        wind = {
            { at = 0.32, ease = "smooth", pose = { pitch = 12, rise = 0.5, rightArm = 168, rightSpread = -10, leftArm = 166, leftSpread = -16, head = -20, wrist = 30, leftLeg = 24, rightLeg = -10 } },
            { at = 0.9, ease = "smooth", pose = { pitch = 18, rise = 0.8, rightArm = 182, rightSpread = -12, leftArm = 180, leftSpread = -18, head = -26, wrist = 44, leftLeg = 30, rightLeg = -14 } },
            { at = 1, ease = "in", pose = { pitch = -40, drop = 1.2, fore = 0.7, rightArm = 60, rightSpread = -10, leftArm = 58, leftSpread = -16, head = 30, wrist = -20, leftLeg = 60, rightLeg = -44 } },
        },
        after = {
            { at = 0.12, ease = "out", pose = { pitch = -44, drop = 1.5, fore = 0.8, rightArm = 56, rightSpread = -10, leftArm = 54, leftSpread = -16, head = 34, wrist = -26, leftLeg = 70, rightLeg = -50 } },
            { at = 0.9, ease = "smooth", pose = EMPTY },
        },
    },
    -- A fencer's line: the point at you, the free hand over his shoulder, then the whole length of him.
    CrownLunge = heave(
        { yaw = -62, pitch = 4, drop = 0.6, rightArm = 60, rightSpread = 40, leftArm = 150, leftSpread = 40, headYaw = 58, wrist = 10, leftLegSpread = 20, rightLegSpread = 20 },
        { yaw = -72, pitch = 8, drop = 0.8, fore = -0.6, rightArm = 50, rightSpread = 52, leftArm = 162, leftSpread = 48, headYaw = 68, wrist = 16, leftLegSpread = 26, rightLegSpread = 26 },
        { yaw = -30, pitch = -14, fore = 1, rightArm = 92, rightSpread = 4, leftArm = 70, leftSpread = 40, headYaw = 28, rightLeg = 50, leftLeg = -46 },
        { yaw = -36, pitch = -22, drop = 0.7, fore = 1.4, rightArm = 98, rightSpread = 0, leftArm = -66, leftSpread = 50, headYaw = 34, rightLeg = 62, leftLeg = -56 },
        0.24, 0.8, 2
    ),
    -- One hand to the ceiling, and it closes: every sword that was ever left in the tower hears him.
    CrownBlades = heave(
        { pitch = 8, rise = 0.3, leftArm = 150, leftSpread = 24, rightArm = -10, rightSpread = 40, head = -26, leftTwist = -30, wrist = -40 },
        { pitch = 12, rise = 0.5, leftArm = 172, leftSpread = 30, rightArm = -16, rightSpread = 48, head = -34, leftTwist = -50, wrist = -54 },
        { pitch = -6, leftArm = 96, leftSpread = 10, rightArm = 0, rightSpread = 40, head = 0, leftTwist = 0 },
        { pitch = -12, drop = 0.3, leftArm = 58, leftSpread = 4, rightArm = 4, rightSpread = 44, head = 12, leftTwist = 30, wrist = -30 },
        0.14, 0.7, 2
    ),
    -- Takes the sun between his hands and puts it out.
    CrownEclipse = heave(
        { pitch = 10, rise = 0.3, leftArm = 120, leftSpread = 74, rightArm = 120, rightSpread = 74, head = -22, leftTwist = 40, rightTwist = -40, leftLegSpread = 10, rightLegSpread = 10 },
        { pitch = 15, rise = 0.6, leftArm = 138, leftSpread = 86, rightArm = 138, rightSpread = 86, head = -30, leftTwist = 56, rightTwist = -56, leftLegSpread = 14, rightLegSpread = 14 },
        { pitch = 0, leftArm = 130, leftSpread = -10, rightArm = 130, rightSpread = -10, head = -10 },
        { pitch = -8, drop = 0.3, leftArm = 104, leftSpread = -30, rightArm = 104, rightSpread = -30, head = 8, leftLegSpread = 14, rightLegSpread = 14 },
        0.16, 1.2, 4
    ),
    -- Pulls it apart again.
    CrownPulse = heave(
        { pitch = -16, drop = 0.5, leftArm = 74, leftSpread = -36, rightArm = 74, rightSpread = -36, head = 22, leftTwist = -30, rightTwist = 30 },
        { pitch = -22, drop = 0.7, leftArm = 66, leftSpread = -44, rightArm = 66, rightSpread = -44, head = 28, leftTwist = -44, rightTwist = 44 },
        { pitch = 2, leftArm = 84, leftSpread = 40, rightArm = 84, rightSpread = 40, head = 0 },
        { pitch = 12, rise = 0.4, leftArm = 88, leftSpread = 96, rightArm = 88, rightSpread = 96, head = -18, leftLegSpread = 12, rightLegSpread = 12 },
        0.14, 1.6, 4
    ),
    -- Salutes with the sword straight up, like someone who reads out a sentence.
    CrownJudgment = heave(
        { pitch = 3, rise = 0.5, rightArm = 154, rightSpread = -12, leftArm = -20, leftSpread = -12, leftTwist = 36, head = -14, wrist = 66 },
        { pitch = 5, rise = 0.8, rightArm = 176, rightSpread = -8, leftArm = -24, leftSpread = -14, leftTwist = 44, head = -30, wrist = 86 },
        { pitch = -14, rightArm = 100, rightSpread = 0, leftArm = -10, leftSpread = 10, head = 6, wrist = 20 },
        { pitch = -26, drop = 0.7, rightArm = 40, rightSpread = 6, leftArm = 10, leftSpread = 30, head = 20, wrist = -40, leftLeg = 26, rightLeg = -30 },
        0.1, 0.9, 6
    ),
    -- And once more, from his knee, with what he has left.
    CrownVerdict = heave(
        { pitch = -10, drop = 0.9, yaw = 26, rightArm = 104, rightSpread = 60, leftArm = 60, leftSpread = 46, head = -16, headYaw = -22, wrist = 80, leftLeg = 56, rightLeg = -40 },
        { pitch = -4, drop = 0.8, yaw = 34, rightArm = 122, rightSpread = 76, leftArm = 72, leftSpread = 56, head = -24, headYaw = -30, wrist = 100, leftLeg = 60, rightLeg = -44 },
        { pitch = -20, drop = 1.2, yaw = -30, rightArm = 62, rightSpread = -10, leftArm = 60, leftSpread = 76, head = 4, headYaw = 24, wrist = 0, leftLeg = 70, rightLeg = -54 },
        { pitch = -26, drop = 1.7, yaw = -44, rightArm = 44, rightSpread = -24, leftArm = 30, leftSpread = 92, head = 16, headYaw = 36, wrist = -40, leftLeg = 78, rightLeg = -60 },
        0.1, 1, 6
    ),
}
local HELD: { [string]: Pose } = {
    ForgeStuck = STUCK,
    -- Brought down by parries or a trial: nobody holds their weapon any more. Each falls in their own way.
    ForgeDown = {
        pitch = -52, roll = 12, drop = 1.5, head = 20, rightArm = 30, rightSpread = 34, leftArm = 88, leftSpread = -6, wrist = -50,
        leftLeg = 60, rightLeg = -56, leftLegSpread = 10, rightLegSpread = 10,
    },
    MirrorDown = {
        pitch = -40, yaw = 26, drop = 1.5, head = 24, headYaw = 20, leftArm = 76, leftSpread = 10, rightArm = 14, rightSpread = 44, wrist = -60,
        leftLeg = 74, rightLeg = -50,
    },
    RiftDown = {
        pitch = -62, drop = 1.7, fore = 0.6, head = 30, leftArm = 84, leftSpread = 14, rightArm = 78, rightSpread = 18, leftLeg = 66, rightLeg = -62, wrist = -10,
    },
    CrownDown = {
        pitch = -46, roll = -14, drop = 1.9, head = 30, rightArm = 70, rightSpread = 16, leftArm = 16, leftSpread = 46, wrist = -40, leftLeg = 82, rightLeg = -64,
    },
    -- The chains fly off: chest out, arms flung wide, a roar at the ceiling.
    ForgeBreak = {
        pitch = 24, rise = 0.3, head = -36, rightArm = 62, rightSpread = 98, leftArm = 62, leftSpread = 98, leftLegSpread = 18, rightLegSpread = 18,
    },
    -- Found out. She hides her face, down on one knee behind the halberd.
    MirrorStuck = {
        pitch = -26, drop = 1, head = 30, headYaw = 18, leftArm = 128, leftSpread = -34, rightArm = 46, rightSpread = 16, wrist = -44,
        leftLeg = 60, rightLeg = -44,
    },
    -- Every mirror on her cracks at once: up on her toes, wide open, very still.
    MirrorBreak = {
        pitch = 14, rise = 0.6, head = -30, rightArm = 30, rightSpread = 112, leftArm = 30, leftSpread = 112, leftLegSpread = 4, rightLegSpread = 4,
    },
    RiftStuck = {
        pitch = -54, drop = 1.2, fore = 1, rightArm = 60, rightSpread = -12, leftArm = 56, leftSpread = -26, leftLeg = 26, rightLeg = -58, head = 38,
        wrist = -26,
    },
    -- The ropes tear: he straightens up for the first time in years.
    RiftBreak = {
        pitch = 18, rise = 0.5, head = -28, leftArm = 100, leftSpread = 74, rightArm = 100, rightSpread = 74, leftLegSpread = 14, rightLegSpread = 14,
    },
    CrownStuck = {
        pitch = -38, drop = 1.7, rightArm = 60, rightSpread = -14, leftArm = 58, leftSpread = -20, head = 38, wrist = -30, leftLeg = 78, rightLeg = -60,
    },
    -- Lets go of being a man: arms open, the head back, off the ground.
    CrownBreak = {
        pitch = 14, rise = 1.4, head = -34, leftArm = 50, leftSpread = 84, rightArm = 50, rightSpread = 84, leftTwist = 30, rightTwist = -30,
        leftLeg = -12, rightLeg = -20,
    },
}

-- How they enter their floor, as in EnemyClips.ENTRANCES. The server leaves them alone for as long.
local function with(pose: Pose, changes: Pose): Pose
    local changed = table.clone(pose)
    for channel, value in changes do
        changed[channel] = value
    end
    return changed
end
local VEILED: Pose = HELD.MirrorStuck
local WALLED: Pose = {
    pitch = -18, drop = 0.5, head = 30, leftArm = 40, leftSpread = 88, rightArm = 40, rightSpread = 88, leftLegSpread = 12, rightLegSpread = 12, dim = 1,
}
local SWORN: Pose = HELD.CrownStuck
local ENTRANCES: { [string]: { seconds: number, lights: number, lifts: number, keys: { Key } } } = {
    -- Asleep over the hammer. The furnace catches, he pulls twice, and it comes loose over his head.
    ForgeRise = { seconds = 5, lights = 2.2, lifts = 3.75,
        keys = {
            { at = 2.1, ease = "smooth", pose = with(STUCK, { dim = 1 }) },
            { at = 2.5, ease = "out", pose = with(STUCK, { dim = 0, pitch = -38, head = 8 }) },
            { at = 2.95, ease = "smooth", pose = with(STUCK, { dim = 0, pitch = -24, drop = 1.2, head = 4 }) },
            { at = 3.2, ease = "smooth", pose = with(STUCK, { dim = 0, pitch = -42 }) },
            { at = 3.75, ease = "smooth", pose = { pitch = 12, head = -10, rightArm = 128, rightSpread = 8, leftArm = 60, leftSpread = 50, leftLegSpread = 14, rightLegSpread = 14 } },
            { at = 4.3, ease = "smooth", pose = { pitch = 20, rise = 0.2, head = -26, rightArm = 168, rightSpread = 14, leftArm = 62, leftSpread = 84, leftLegSpread = 16, rightLegSpread = 16 } },
            { at = 4.55, ease = "smooth", pose = { pitch = 21, rise = 0.2, head = -28, rightArm = 170, rightSpread = 14, leftArm = 64, leftSpread = 86, leftLegSpread = 16, rightLegSpread = 16 } },
            { at = 5, ease = "smooth", pose = EMPTY },
        },
    },
    -- She hides her face, looks up, and leaves the floor with her arms open.
    MirrorRise = { seconds = 5, lights = 2.2, lifts = 4.5,
        keys = {
            { at = 2.1, ease = "smooth", pose = with(VEILED, { dim = 1 }) },
            { at = 2.7, ease = "smooth", pose = with(VEILED, { dim = 0, leftArm = 84, leftSpread = 10, head = 4, headYaw = 0 }) },
            { at = 3.6, ease = "smooth", pose = { pitch = 10, rise = 1.3, head = -20, leftArm = 40, leftSpread = 86, rightArm = 40, rightSpread = 86, leftLeg = -8, rightLeg = -16 } },
            { at = 4.15, ease = "smooth", pose = { pitch = 12, rise = 1.5, head = -24, leftArm = 44, leftSpread = 100, rightArm = 44, rightSpread = 100, leftLeg = -8, rightLeg = -16 } },
            { at = 5, ease = "smooth", pose = EMPTY },
        },
    },
    -- Still held by walls that are not there. He tears out forwards and straightens up with the maul.
    RiftRise = { seconds = 5, lights = 2.2, lifts = 3.25,
        keys = {
            { at = 2.1, ease = "smooth", pose = WALLED },
            { at = 2.55, ease = "smooth", pose = with(WALLED, { dim = 0, pitch = -6, head = 4, leftArm = 50, rightArm = 50 }) },
            { at = 2.85, ease = "smooth", pose = with(WALLED, { dim = 0, pitch = 4, head = -8, leftArm = 54, rightArm = 54, leftSpread = 96, rightSpread = 96 }) },
            { at = 3.25, ease = "smooth", pose = { pitch = -44, drop = 0.9, fore = 0.5, head = 26, leftArm = 74, leftSpread = 20, rightArm = 74, rightSpread = 20, leftLeg = 30, rightLeg = -44 } },
            { at = 4.1, ease = "smooth", pose = { pitch = 8, rise = 0.3, head = -14, leftArm = 96, leftSpread = -10, rightArm = 110, rightSpread = 12, leftLegSpread = 10, rightLegSpread = 10 } },
            { at = 4.45, ease = "smooth", pose = { pitch = 10, rise = 0.3, head = -16, leftArm = 100, leftSpread = -10, rightArm = 114, rightSpread = 12, leftLegSpread = 10, rightLegSpread = 10 } },
            { at = 5, ease = "smooth", pose = EMPTY },
        },
    },
    -- On one knee before nobody. He takes his time, salutes, and only then is he ready.
    CrownRise = { seconds = 5, lights = 2.2, lifts = 4.3,
        keys = {
            { at = 2.1, ease = "smooth", pose = with(SWORN, { dim = 1 }) },
            { at = 2.6, ease = "smooth", pose = with(SWORN, { dim = 0, pitch = -26, head = 4 }) },
            { at = 3.6, ease = "smooth", pose = { pitch = -2, head = -6, rightArm = 50, rightSpread = 6, leftArm = 10, leftSpread = 14, leftLeg = 10, rightLeg = -8, wrist = 10 } },
            { at = 4.15, ease = "smooth", pose = { pitch = 4, rise = 0.3, head = -18, rightArm = 150, rightSpread = -10, leftArm = -18, leftSpread = -10, wrist = 62 } },
            { at = 4.45, ease = "smooth", pose = { pitch = 4, rise = 0.3, head = -19, rightArm = 152, rightSpread = -10, leftArm = -19, leftSpread = -10, wrist = 64 } },
            { at = 5, ease = "smooth", pose = EMPTY },
        },
    },
}

-- How they leave it (CutsceneShots.Farewells). The last pose stays. Nothing lights up or lifts off.
local KNEELING: Pose = {
    pitch = -12, drop = 1.5, head = 6, rightArm = 20, rightSpread = 16, leftArm = 24, leftSpread = 12,
    leftLeg = 66, rightLeg = -58, leftLegSpread = 8, rightLegSpread = 8,
}
ENTRANCES.ForgeFarewell = { seconds = 8, lights = math.huge, lifts = math.huge,
    keys = {
        -- Held up by the hammer alone. The chains go, and the weight is off his shoulders.
        { at = 0.8, ease = "smooth", pose = with(STUCK, { pitch = -38, head = 30 }) },
        { at = 1.15, ease = "out", pose = with(STUCK, { pitch = -24, drop = 1.1, head = 4, leftArm = 40, leftSpread = 30 }) },
        { at = 2.4, ease = "smooth", pose = with(STUCK, { pitch = -34, drop = 1.3, head = 24, leftArm = 52, leftSpread = 4 }) },
        -- Sets it down with both hands, and lets go.
        { at = 3.5, ease = "smooth", pose = with(KNEELING, { pitch = -40, head = 20, rightArm = 66, rightSpread = -8, leftArm = 70, leftSpread = -16, wrist = -14 }) },
        { at = 3.75, ease = "smooth", pose = with(KNEELING, { pitch = -38, head = 18, rightArm = 62, rightSpread = -6, leftArm = 66, leftSpread = -12 }) },
        -- Looks up at the one who stayed on their feet.
        { at = 4.5, ease = "smooth", pose = with(KNEELING, { pitch = 2, head = -12 }) },
        { at = 5.8, ease = "smooth", pose = with(KNEELING, { pitch = -1, head = -9 }) },
        { at = 7.4, ease = "smooth", pose = KNEELING },
    },
}

-- She waits behind her hand until only she is left. Then the hand that hid her takes the crown off.
ENTRANCES.MirrorFarewell = { seconds = 10, lights = math.huge, lifts = math.huge,
    keys = {
        { at = 1.7, ease = "smooth", pose = VEILED },
        { at = 2.3, ease = "smooth", pose = with(VEILED, { pitch = -14, leftArm = 104, leftSpread = 4, head = 4, headYaw = 0 }) },
        { at = 2.65, ease = "smooth", pose = with(VEILED, { pitch = -6, leftArm = 166, leftSpread = -6, head = 12, headYaw = 0 }) },
        { at = 3.2, ease = "smooth", pose = with(VEILED, { pitch = -16, leftArm = 84, leftSpread = -14, head = 20, headYaw = 8 }) },
        { at = 3.4, ease = "smooth", pose = with(VEILED, { pitch = -16, leftArm = 82, leftSpread = -14, head = 22, headYaw = 8 }) },
        -- It is gone, and she looks up with her own face.
        { at = 3.75, ease = "out", pose = with(VEILED, { pitch = -8, leftArm = 50, leftSpread = 34, head = 0, headYaw = 0 }) },
        { at = 4.9, ease = "smooth", pose = { pitch = 8, drop = 1, head = -22, leftArm = 24, leftSpread = 34, rightArm = 24, rightSpread = 34, leftLeg = 60, rightLeg = -44 } },
        -- Breathes, and lets go.
        { at = 6.6, ease = "smooth", pose = { pitch = 5, drop = 1.1, head = -15, leftArm = 20, leftSpread = 28, rightArm = 20, rightSpread = 28, leftLeg = 60, rightLeg = -44 } },
        { at = 8.6, ease = "smooth", pose = { pitch = 9, drop = 1, head = -26, leftArm = 26, leftSpread = 40, rightArm = 26, rightSpread = 40, leftLeg = 60, rightLeg = -44 } },
    },
}
-- One of her reflections.
ENTRANCES.MirrorBow = { seconds = 0.7, lights = math.huge, lifts = math.huge,
    keys = {
        { at = 0.4, ease = "smooth", pose = { pitch = -38, drop = 0.4, head = 30, leftArm = 74, leftSpread = -38, rightArm = 20, rightSpread = 20, leftLeg = 22, rightLeg = -22 } },
        { at = 0.7, ease = "smooth", pose = { pitch = -42, drop = 0.5, head = 34, leftArm = 76, leftSpread = -40, rightArm = 20, rightSpread = 20, leftLeg = 24, rightLeg = -24 } },
    },
}
-- Both hands call the floor back, press the last stone down, and then he may lean on his work.
ENTRANCES.RiftFarewell = { seconds = 9.6, lights = math.huge, lifts = math.huge,
    keys = {
        { at = 0.5, ease = "smooth", pose = { pitch = -18, drop = 0.3, head = 18, leftArm = 50, leftSpread = 62, rightArm = 50, rightSpread = 62, leftLegSpread = 12, rightLegSpread = 12 } },
        { at = 1.9, ease = "smooth", pose = { pitch = 4, head = 6, leftArm = 84, leftSpread = 46, rightArm = 84, rightSpread = 46, leftLegSpread = 12, rightLegSpread = 12 } },
        { at = 2.3, ease = "smooth", pose = { pitch = 2, head = 10, leftArm = 98, leftSpread = -4, rightArm = 98, rightSpread = -4, leftLegSpread = 12, rightLegSpread = 12 } },
        { at = 2.8, ease = "in", pose = { pitch = -50, drop = 1.4, fore = 0.4, head = 24, leftArm = 62, leftSpread = -8, rightArm = 62, rightSpread = -8, leftLeg = 58, rightLeg = -54 } },
        { at = 3.1, ease = "smooth", pose = { pitch = -52, drop = 1.5, fore = 0.4, head = 26, leftArm = 62, leftSpread = -8, rightArm = 62, rightSpread = -8, leftLeg = 58, rightLeg = -54 } },
        -- Looks at the one it was for.
        { at = 4, ease = "smooth", pose = with(KNEELING, { pitch = -16, head = 0, leftArm = 50, leftSpread = 2 }) },
        { at = 5.4, ease = "smooth", pose = with(KNEELING, { pitch = -13, head = -5, leftArm = 50, leftSpread = 2 }) },
        { at = 6.8, ease = "smooth", pose = with(KNEELING, { pitch = -24, head = 20, leftArm = 48, leftSpread = 2 }) },
    },
}
-- Gets up without his sword and goes back to the seat. His feet go as far as FarewellStage moves him.
local WEARY: Pose = { pitch = -10, drop = 0.1, head = 16, leftArm = 4, leftSpread = 10, rightArm = 4, rightSpread = 10 }
local LEFT_STEP: Pose = with(WEARY, { leftLeg = 24, rightLeg = -22, leftArm = -8, rightArm = 14, roll = 2 })
local RIGHT_STEP: Pose = with(WEARY, { leftLeg = -22, rightLeg = 24, leftArm = 14, rightArm = -8, roll = -2 })
ENTRANCES.CrownFarewell = { seconds = 12, lights = math.huge, lifts = math.huge,
    keys = {
        { at = 0.2, ease = "smooth", pose = SWORN },
        { at = 0.9, ease = "smooth", pose = WEARY },
        { at = 1.4, ease = "smooth", pose = LEFT_STEP },
        { at = 1.85, ease = "smooth", pose = RIGHT_STEP },
        { at = 2.3, ease = "smooth", pose = LEFT_STEP },
        { at = 2.75, ease = "smooth", pose = RIGHT_STEP },
        { at = 3.2, ease = "smooth", pose = LEFT_STEP },
        { at = 3.6, ease = "smooth", pose = with(WEARY, { pitch = -14, head = 26 }) },
        -- The weight is off his head, and there is light in front of him.
        { at = 4.6, ease = "smooth", pose = with(WEARY, { pitch = -8, head = 14 }) },
        { at = 6.6, ease = "smooth", pose = with(WEARY, { pitch = -4, head = 4 }) },
        { at = 8, ease = "smooth", pose = { pitch = 8, rise = 0.1, head = -20, leftArm = 22, leftSpread = 40, rightArm = 22, rightSpread = 40 } },
    },
}

return table.freeze({ STANCES = STANCES, GAITS = GAITS, CLIPS = CLIPS, HELD = HELD, ENTRANCES = ENTRANCES })
