--!strict
-- How the enemies of Floors 76 to 100 stand, walk and attack. EnemyClips explains the numbers, StalkerMotion the gaits.
-- Stances and gaits are Original Astra's (c59952a), and so is the shape of a strike.
type Pose = { [string]: number }
type Key = { at: number, ease: string, pose: Pose }
type Clip = { wind: { Key }, after: { Key }, shake: number }
type Gait = {
    speed: number, strideStuds: number, heavy: boolean,
    add: (motion: any, walk: number, state: any, sway: number) -> (),
}
local EMPTY: Pose = {}

local STANCES: { [string]: Pose } = {
    OathbreakerKnight = { pitch = -7, rightArm = 26, leftArm = 12, head = 9, yaw = 12 },
    DecreeHerald = { rightArm = 10, leftArm = 47, head = -11, leftSpread = 16, headYaw = 16 },
    CrownlessScout = { pitch = -19, roll = 13, head = 14, rightArm = -23, leftArm = 16, drop = 0.23 },
    ThroneWarden = { pitch = 3, leftArm = 58, leftSpread = 17, rightSpread = 21, head = -6, yaw = -26, rightArm = 10 },
    BannerSquire = { pitch = -13, rightArm = 22, leftArm = 51, roll = -12, head = 16 },
    CenserSeneschal = { pitch = -11, rightArm = 33, leftSpread = 26, headRoll = 9 },
    RegentHollow = { head = -14, leftArm = 13, rightArm = 21, rightSpread = 18, yaw = -9 },
}

-- Winds up, leans a little further into it while the warning lasts, and lands. `peak` is how long the follow-through takes
-- to its furthest point, `settle` when it stands again.
local function strike(ready: Pose, contact: Pose, follow: Pose, peak: number, settle: number, shake: number, recoil: Pose?): Clip
    local further: Pose = {}
    for joint, amount in ready do
        further[joint] = amount * 1.08
    end
    return {
        shake = shake,
        wind = {
            { at = 0.46, ease = "out", pose = ready }, { at = 0.84, ease = "smooth", pose = further }, { at = 1, ease = "in", pose = contact },
        },
        after = {
            { at = peak, ease = "out", pose = follow }, { at = (peak + settle) / 2, ease = "smooth", pose = recoil or follow },
            { at = settle, ease = "smooth", pose = EMPTY },
        },
    }
end

local CLIPS: { [string]: Clip } = {
    -- The first beat goes out.
    OathCut = strike(
        {
            yaw = -54, rightArm = 70, rightSpread = 92, leftArm = 66, leftSpread = -28, drop = 0.2, headYaw = 42,
            leftLeg = 22, rightLeg = -26,
        },
        { yaw = 4, rightArm = 88, rightSpread = 30, fore = 0.3 },
        {
            yaw = 54, rightArm = 94, rightSpread = -48, leftArm = -26, leftSpread = 46, fore = 0.4, pitch = -14,
            headYaw = -40, leftLeg = 34, rightLeg = -32,
        },
        0.09, 0.5, 1.5
    ),
    -- The second one comes back.
    OathReversal = strike(
        {
            yaw = 60, rightArm = 96, rightSpread = -60, roll = 10, pitch = 8, leftArm = -30, leftSpread = 56,
            headYaw = -48, wrist = -20,
        },
        { yaw = 14, rightArm = 80, rightSpread = 6, pitch = -6 },
        {
            yaw = -42, rightArm = 30, rightSpread = 78, pitch = -22, roll = -14, leftArm = 44, leftSpread = 10,
            headYaw = 34, fore = 0.4,
        },
        0.09, 0.5, 1
    ),
    -- The third one goes through you.
    OathBreak = strike(
        {
            yaw = -36, pitch = 10, drop = 0.5, fore = -0.6, rightArm = -34, rightSpread = 20, wrist = 34,
            leftArm = 86, leftSpread = 6, leftLeg = 34, rightLeg = -34,
        },
        { yaw = -6, pitch = -10, fore = 0.4, rightArm = 40, leftArm = 40 },
        {
            yaw = 26, pitch = -32, fore = 1.1, drop = 0.5, rightArm = 96, rightSpread = -6, leftArm = -52,
            leftSpread = 20, leftLeg = 46, rightLeg = -48, head = 24,
        },
        0.09, 0.7, 2
    ),
    -- Runs with the blade behind it.
    OathCharge = strike(
        {
            pitch = -28, drop = 0.12, rightArm = -44, rightSpread = 51, leftArm = 70, leftSpread = -34, leftLeg = 40,
            rightLeg = -40, head = 20, fore = -0.4,
        },
        { pitch = -34, rightArm = 10, rightSpread = 50, leftArm = 40, leftLeg = 0, rightLeg = 0, head = 24 },
        {
            pitch = -40, head = 32, fore = 0.8, rightArm = 74, rightSpread = 60, leftArm = -40, leftSpread = 26,
            leftLeg = -46, rightLeg = 44, roll = -10,
        },
        0.1, 0.85, 1.5
    ),
    -- A flat hand towards you: stop. Then the staff comes up.
    DecreeStill = strike(
        { leftArm = 92, leftSpread = 4, rightArm = 30, rightSpread = 30, head = 4, pitch = 4, rise = 0.2 },
        { leftArm = 96, leftSpread = 0, rightArm = 60 },
        { leftArm = 28, leftSpread = 80, rightArm = 112, rightSpread = 10, pitch = -14, head = 16 },
        0.09, 0.55, 0
    ),
    -- Seals it with the foot of the staff.
    DecreeSigil = strike(
        { rightArm = 156, rightSpread = 8, leftArm = 60, leftSpread = 45, pitch = 9, head = -6, roll = -8, rightTwist = -26, wrist = -60 },
        { rightArm = 90, leftArm = 40, pitch = -8, head = 8, rightSpread = 10, wrist = -32 },
        { rightArm = 58, rightSpread = 14, leftArm = -20, leftSpread = 46, pitch = -20, head = 16, drop = 0.3 },
        0.1, 0.6, 1
    ),
    -- Closes its arms over the writ and throws them open.
    DecreeArch = strike(
        { rightArm = 80, rightSpread = -34, leftArm = 80, leftSpread = -34, pitch = -14, head = -14, drop = 0.3 },
        { rightArm = 90, leftArm = 90, leftSpread = 30, rightSpread = 30, pitch = 4 },
        {
            wrist = -70, rightArm = 26, leftArm = 134, leftSpread = 70, rightSpread = 100, pitch = 14, head = 14, roll = -12,
            yaw = 16, rise = 0.3,
        },
        0.1, 0.55, 1
    ),
    -- Both daggers close like a pair of shears.
    ScoutScissor = strike(
        {
            leftArm = 60, rightArm = 60, leftSpread = 82, rightSpread = 82, pitch = 10, roll = 12, yaw = -14,
            drop = 0.3,
        },
        { leftArm = 80, rightArm = 80, leftSpread = 10, rightSpread = 10, pitch = -10, fore = 0.4 },
        {
            leftArm = 76, rightArm = 76, leftSpread = -34, rightSpread = -34, pitch = -26, fore = 0.6, leftLeg = 30,
            rightLeg = -34, head = 18,
        },
        0.07, 0.4, 1
    ),
    -- Pulls the cloak over its face.
    ScoutVanish = strike(
        {
            pitch = -40, drop = 0.8, leftArm = -30, rightArm = 100, rightSpread = -50, leftSpread = 40, head = 30,
            leftLeg = 40, rightLeg = -44, roll = -10,
        },
        { pitch = -10, drop = 0.2, rightArm = 70, rightSpread = 30, leftArm = 20, rise = 0.2 },
        {
            pitch = 12, rise = 0.4, drop = 0, rightArm = 20, rightSpread = 90, leftArm = 100, leftSpread = 50,
            yaw = 30,
        },
        0.08, 0.4, 2
    ),
    -- Down between your shoulders with both.
    ScoutAmbush = strike(
        {
            leftArm = 112, rightArm = 98, leftSpread = 24, rightSpread = 30, pitch = 14, rise = 0.3, leftLeg = -14,
            rightLeg = 18, head = -10,
        },
        { leftArm = 90, rightArm = 90, leftSpread = 0, rightSpread = 0, pitch = -12, fore = 0.4 },
        {
            leftArm = 34, rightArm = 34, leftSpread = -6, rightSpread = -6, pitch = -38, fore = 0.7, drop = 0.5,
            head = 26,
        },
        0.07, 0.42, 1.5
    ),
    -- The halberd over the rim of the shield.
    ThroneThrust = strike(
        {
            rightArm = -36, rightSpread = 22, yaw = -44, leftArm = 74, pitch = 6, fore = -0.5, wrist = -30,
            leftLeg = 24, rightLeg = -28,
        },
        { rightArm = 40, yaw = -4, fore = 0.4, wrist = -50 },
        {
            rightArm = 78, rightSpread = 2, yaw = 26, fore = 0.9, pitch = -18, wrist = -70, leftArm = 30,
            leftSpread = 40, leftLeg = 38, rightLeg = -38,
        },
        0.09, 0.6, 1
    ),
    -- Walks into you and pushes the shield aside.
    ThroneWall = strike(
        {
            leftArm = 104, leftSpread = -10, rightArm = -52, drop = 0.6, pitch = -20, yaw = 10, head = 10,
            fore = -0.3, leftLeg = 30, rightLeg = -30,
        },
        { leftArm = 60, leftSpread = 10, pitch = -6, fore = 0.5 },
        {
            leftArm = 40, leftSpread = 66, yaw = 42, fore = 0.9, pitch = -10, rightArm = -40, rightSpread = 40,
            leftLeg = 40, rightLeg = -36,
        },
        0.09, 0.55, 1.5
    ),
    -- A long cut into the gap it made.
    ThroneReap = strike(
        {
            yaw = -58, rightArm = 40, rightSpread = 104, leftArm = 14, leftSpread = 60, roll = -14, headYaw = 44,
            wrist = -49,
        },
        { yaw = 0, rightArm = 70, rightSpread = 40, wrist = -20 },
        {
            yaw = 64, rightArm = 70, rightSpread = -44, leftArm = 64, leftSpread = 58, roll = 14, headYaw = -46,
            drop = 0.4,
        },
        0.1, 0.6, 1
    ),
    -- A fist at its heart, a fist in the air.
    BannerCadence = strike(
        {
            rightArm = 166, rightSpread = 10, leftArm = 80, leftSpread = -30, pitch = 10, head = 20, rise = 0.25,
            leftLeg = 14,
        },
        { rightArm = 150, leftArm = 60, pitch = 4, leftSpread = 20 },
        { rightArm = 150, rightSpread = 60, leftArm = 120, leftSpread = 70, pitch = 16, head = 26, rise = 0.4 },
        0.12, 0.6, 0.5,
        -- Keep the salute high as the free fist drops back to the chest.
        { rightArm = 142, rightSpread = 46, leftArm = 86, leftSpread = 12, pitch = 8, head = 18, rise = 0.18 }
    ),
    -- Rams a pole into the ground that is not there.
    BannerStake = strike(
        {
            rightArm = 120, leftArm = 120, rightSpread = -20, leftSpread = -20, pitch = 16, yaw = 20, leftLeg = 26,
            rightLeg = -16, roll = 8,
        },
        { rightArm = 70, leftArm = 70, rightSpread = -10, leftSpread = -10, pitch = -12 },
        {
            rightArm = 52, leftArm = -24, rightSpread = -14, leftSpread = 44, pitch = -26, drop = 0.8, yaw = 18,
            leftLeg = -24, rightLeg = 34,
        },
        0.09, 0.55, 1.5
    ),
    -- Spins so that its pennants cut.
    BannerSweep = strike(
        {
            yaw = 50, roll = 12, rightArm = 40, rightSpread = -44, leftArm = 34, leftSpread = 76, drop = 0.3,
            headYaw = -40,
        },
        { yaw = 0, leftArm = 60, leftSpread = 40, rightArm = 50, rightSpread = 20 },
        { yaw = -58, leftArm = 80, leftSpread = -40, rightArm = 24, rightSpread = 84, roll = -12, headYaw = 42 },
        0.09, 0.5, 1
    ),
    -- Lets out the whole chain and leans against it.
    SeneschalOrbit = strike(
        {
            rightArm = 100, rightSpread = 70, roll = -12, pitch = 8, yaw = -34, leftArm = -10, leftSpread = 50,
            drop = 0.2,
        },
        { yaw = 28, rightArm = 92, rightSpread = 90 },
        { yaw = 72, rightArm = 86, rightSpread = 104, leftArm = 30, leftSpread = 70, roll = 10 },
        0.1, 0.6, 1.5
    ),
    -- Pulls it in and drops it at its own feet.
    SeneschalSmoke = strike(
        {
            rightArm = 156, rightSpread = 14, leftArm = 44, leftSpread = 66, pitch = 16, yaw = -24, roll = 10,
            head = 16, rise = 0.2,
        },
        { rightArm = 84, leftArm = 60, pitch = -10 },
        { rightArm = 10, rightSpread = 6, leftArm = 4, leftSpread = 30, pitch = -30, drop = 0.9, head = -10 },
        0.09, 0.6, 1.5
    ),
    -- Throws the censer the length of its chain.
    SeneschalCast = strike(
        {
            rightArm = -66, rightSpread = 16, pitch = 10, yaw = -20, leftArm = 96, leftSpread = 34, leftLeg = 26,
            rightLeg = -24, head = -8,
        },
        { rightArm = 34, leftArm = 40, pitch = -8 },
        {
            rightArm = 116, rightSpread = -4, leftArm = -36, leftSpread = 26, pitch = -32, fore = 0.5, yaw = 10,
            leftLeg = 36, rightLeg = -38, head = 20,
        },
        0.1, 0.55, 1
    ),
    -- A great cut from over its shoulder.
    RegentSentence = strike(
        {
            yaw = -46, rightArm = 118, rightSpread = 70, leftArm = 104, leftSpread = -40, pitch = 10, roll = -10,
            headYaw = 38,
        },
        { yaw = 4, rightArm = 88, rightSpread = 20, leftArm = 80, leftSpread = -10 },
        {
            yaw = 50, rightArm = 40, rightSpread = -36, leftArm = 30, leftSpread = 26, pitch = -18, roll = 12,
            drop = 0.4, headYaw = -36,
        },
        0.1, 0.65, 2
    ),
    -- And up again out of the same swing.
    RegentAppeal = strike(
        {
            yaw = 44, rightArm = 20, rightSpread = -50, leftArm = 10, leftSpread = 40, pitch = -24, drop = 0.6,
            wrist = -20,
        },
        { yaw = 6, rightArm = 80, rightSpread = 0, pitch = -4 },
        {
            yaw = -24, rightArm = 152, rightSpread = 22, leftArm = -30, leftSpread = 50, pitch = 16, rise = 0.2,
            wrist = 24,
        },
        0.09, 0.6, 1.5
    ),
    -- The sword upright before its face, and silence.
    RegentEdict = strike(
        { rightArm = 96, rightSpread = -30, wrist = 80, leftArm = 96, leftSpread = -20, pitch = 4, head = 6 },
        { rightArm = 90, leftArm = 60, leftSpread = 20, wrist = 40 },
        {
            rightArm = 34, rightSpread = -36, wrist = -10, leftArm = 100, leftSpread = 64, pitch = -20, yaw = -22,
            drop = 0.3, head = 14,
        },
        0.1, 0.6, 0
    ),
    -- Points at you, and waves you on.
    RegentPursuit = strike(
        { rightArm = 88, rightSpread = 10, wrist = -70, leftArm = -20, leftSpread = 40, yaw = -14, pitch = -6 },
        { rightArm = 120, rightSpread = 16, wrist = -30, leftArm = 20 },
        { rightArm = 160, rightSpread = 30, wrist = 0, leftArm = 60, leftSpread = 80, pitch = 14, rise = 0.2 },
        0.09, 0.6, 0
    ),
    -- Lifts the crown that is not there and throws it down.
    RegentCrown = strike(
        { leftArm = 128, rightArm = 128, leftSpread = 54, rightSpread = 54, pitch = 16, head = 18, rise = 0.2 },
        { leftArm = 90, rightArm = 90, leftSpread = 70, rightSpread = 70, pitch = 0 },
        { leftArm = 34, rightArm = 34, leftSpread = 96, rightSpread = 96, pitch = -20, drop = 0.6, head = -12 },
        0.1, 0.65, 2
    ),
    -- Comes itself.
    RegentMarch = strike(
        {
            pitch = 10, fore = -0.5, drop = 0.4, rightArm = -50, rightSpread = 50, leftArm = 40, leftSpread = 50,
            leftLeg = 36, rightLeg = -34, head = 4, wrist = 20,
        },
        { pitch = -12, fore = 0.3, rightArm = 20, leftArm = 20 },
        {
            pitch = -26, fore = 0.8, drop = 0.3, rightArm = 84, rightSpread = 30, leftArm = -46, leftSpread = 34,
            leftLeg = -40, rightLeg = 40, head = 18,
        },
        0.1, 0.8, 1.5
    ),
}

local GAITS: { [string]: Gait } = {
    OathbreakerKnight = { speed = 10, strideStuds = 7, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 3) * (1 - walk) * sway
        m.pitch += 1.08 * breath
        m.leftLeg += 21 * step
        m.rightLeg -= 21 * step
        m.leftArm -= 9 * step
        m.rightArm += 9 * step
        m.rightArm += 5 * breath
        m.yaw += 6 * step
    end },
    DecreeHerald = { speed = 8.6, strideStuds = 6.6, heavy = false, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 4) * (1 - walk) * sway
        m.pitch += 1.26 * breath
        m.leftLeg += 14 * step
        m.rightLeg -= 14 * step
        -- Keep the staff planted upright. The free hand marks the beat.
        m.leftArm -= 7 * step
        m.leftSpread += 5 * math.abs(step) * sway
        m.headRoll += 5 * breath
        m.leftArm += 8 * breath
    end },
    CrownlessScout = { speed = 19.3, strideStuds = 8, heavy = false, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 2) * (1 - walk) * sway
        m.pitch += 1.44 * breath
        m.leftLeg += 32 * step
        m.rightLeg -= 32 * step
        m.leftArm -= 25 * step
        m.rightArm += 25 * step
        m.roll -= 7 * step * sway
        m.headYaw -= 16 * breath
    end },
    ThroneWarden = { speed = 6.3, strideStuds = 7, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 3) * (1 - walk) * sway
        m.leftLeg += 16 * step
        m.rightLeg -= 16 * step
        m.leftArm -= 9 * step
        m.rightArm += 5 * step
        m.pitch += 2 * breath
        m.drop += 0.08 * step * step
    end },
    BannerSquire = { speed = 12, strideStuds = 6.6, heavy = false, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 2) * (1 - walk) * sway
        m.pitch += 1.62 * breath
        m.leftLeg += 26 * step
        m.rightLeg -= 26 * step
        m.leftArm -= 12 * step
        m.rightArm += 16 * step
        m.head += 8 * breath
        -- The back-mounted standards turn with the shoulders, eyes stay ahead.
        m.yaw += 5 * step * sway
        m.headYaw -= 5 * step * sway
    end },
    CenserSeneschal = { speed = 7.9, strideStuds = 6.6, heavy = false, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 4) * (1 - walk) * sway
        m.pitch += 1.8 * breath
        m.leftLeg += 13 * step
        m.rightLeg -= 13 * step
        m.leftArm -= 6 * step
        m.rightArm += 6 * step
        -- The weight trails the hand as the stride reverses.
        m.rightArm -= 5 * math.cos(state.stride) * walk * sway
        m.rightSpread += 8 * walk + 4 * math.abs(step) * sway
        m.headRoll += 4 * breath
    end },
    RegentHollow = { speed = 7, strideStuds = 9, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 4) * (1 - walk) * sway
        m.pitch += 1.98 * breath
        m.leftLeg += 18 * step
        m.rightLeg -= 18 * step
        m.leftArm -= 6 * step
        m.rightArm += 6 * step
        m.leftSpread += 7 * walk
        m.headYaw += 11 * breath
    end },
}

return table.freeze({ STANCES = STANCES, CLIPS = CLIPS, GAITS = GAITS })
