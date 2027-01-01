--!strict
-- How the enemies of Floors 51 to 75 stand, walk and attack. EnemyClips explains the numbers, StalkerMotion the gaits.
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
    SeamCutter = { pitch = -9, head = 6, rightArm = 18, leftSpread = 12, yaw = -24, rightSpread = 20, headRoll = 9 },
    PlumblineCaster = { head = -6, leftArm = 31, rightSpread = 9, leftTwist = 27, headYaw = 14 },
    ShardStrider = { pitch = -24, drop = 0.32, leftArm = -16, rightArm = 38, head = 18 },
    KeystoneGuard = { pitch = -4, leftArm = 53, leftSpread = 14, rightArm = 7, leftLegSpread = 9, rightLegSpread = 9, leftTwist = -23, head = 8 },
    MortarBinder = { leftArm = 26, rightArm = 26, leftSpread = 34, rightSpread = 34, head = 8 },
    RiftTiller = { pitch = -18, roll = -8, leftArm = 42, rightArm = 12, head = 11, rightSpread = 28, yaw = -14 },
    SurveyorArchon = { head = -10, leftArm = 6, rightSpread = 11, leftSpread = 35, headRoll = -9 },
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
    -- Both hands over its head, and down through the floor.
    SeamChop = strike(
        {
            pitch = 17, yaw = 17, rightArm = 150, leftArm = 118, leftSpread = -20, leftLeg = 16, rightLeg = -20,
            wrist = 20,
        },
        { pitch = -8, rightArm = 80, leftArm = 66, leftSpread = -16, fore = 0.3, leftLeg = 26, rightLeg = -26 },
        {
            pitch = -32, rightArm = 22, leftArm = 18, leftSpread = -10, fore = 0.5, drop = 0.5, leftLeg = 38,
            rightLeg = -34, wrist = -16,
        },
        0.09, 0.56, 2
    ),
    -- Tears the blade up out of the cut, and the cut runs on.
    SeamRip = strike(
        {
            wrist = 30, pitch = -34, drop = 0.62, yaw = -30, rightArm = -30, rightSpread = 24, leftArm = 40, leftSpread = 40,
            leftLeg = 40, rightLeg = -36,
        },
        {
            pitch = -10, yaw = -10, rightArm = 50, rightSpread = 10, leftArm = 10, leftSpread = 50, leftLeg = 24,
            rightLeg = -30,
        },
        {
            pitch = 16, yaw = 14, rightArm = 138, rightSpread = 12, leftArm = -34, leftSpread = 46, rise = 0.2,
            leftLeg = 14, rightLeg = -30, wrist = 30,
        },
        0.09, 0.6, 2
    ),
    -- Turns its whole back into it.
    SeamDrag = strike(
        {
            yaw = -62, roll = -10, drop = 0.4, rightArm = 34, rightSpread = 104, leftArm = 60, leftSpread = -30,
            leftLeg = 24, rightLeg = -28, headYaw = 48,
        },
        { yaw = 0, rightArm = 62, rightSpread = 60, leftArm = 30, drop = 0.5 },
        {
            yaw = 74, roll = 9, rightArm = 80, rightSpread = -34, leftArm = -20, leftSpread = 64, drop = 0.5,
            headYaw = -50, leftLeg = -26, rightLeg = 28,
        },
        0.1, 0.6, 1.5
    ),
    -- Takes aim along the staff.
    PlumbBeam = strike(
        {
            rightArm = 128, rightSpread = 18, leftArm = 58, leftSpread = 40, pitch = 9, head = 6, yaw = 16,
            rise = 0.15,
        },
        { rightArm = 92, rightSpread = 0, leftArm = 20, pitch = -4, yaw = -6, fore = 0.2 },
        {
            rightArm = 88, rightSpread = -4, leftArm = -44, leftSpread = 40, pitch = -16, yaw = -26, fore = 0.35,
            leftLeg = -20, rightLeg = 22, head = 12,
        },
        0.1, 0.49, 1
    ),
    -- One hand holds the cord over you. Then it lets go.
    PlumbDrop = strike(
        {
            leftArm = 150, leftSpread = 6, rightArm = 36, rightSpread = 46, pitch = 12, head = 22, leftTwist = 0,
            rise = 0.35,
        },
        { leftArm = 120, rightArm = 30, pitch = 4, head = 4, leftTwist = 0 },
        { leftArm = 34, leftSpread = 14, rightArm = 14, rightSpread = 60, pitch = -18, head = -16, drop = 0.35 },
        0.1, 0.5, 0.5
    ),
    -- Folds itself up, and unfolds somewhere else.
    ShardBlink = strike(
        {
            drop = 0.8, pitch = -26, yaw = 36, leftArm = 86, leftSpread = -34, rightArm = 86, rightSpread = -34,
            leftLeg = 26, rightLeg = -30, head = 8,
        },
        { drop = 0.2, pitch = 4, leftArm = 60, leftSpread = 40, rightArm = 60, rightSpread = 40, rise = 0.3 },
        {
            pitch = 10, leftArm = 10, leftSpread = 104, rightArm = 10, rightSpread = 104, rise = 0.2, drop = 0,
            yaw = -20,
        },
        0.08, 0.4, 3
    ),
    -- One blade after the other, from the same side.
    ShardReturn = strike(
        {
            yaw = -44, leftArm = 40, leftSpread = 80, rightArm = -30, rightSpread = 64, drop = 0.3, leftLeg = -22,
            rightLeg = 24,
        },
        { yaw = 10, leftArm = 90, leftSpread = 10, rightArm = 30, rightSpread = 30, roll = 10 },
        {
            yaw = 56, leftArm = 96, leftSpread = -42, rightArm = 94, rightSpread = -6, roll = 14, drop = 0.4,
            leftLeg = 30, rightLeg = -34,
        },
        0.08, 0.4, 1
    ),
    -- Throws itself after both points.
    ShardRush = strike(
        {
            pitch = 14, drop = 0.5, fore = -0.6, leftArm = -64, rightArm = -64, leftSpread = 20, rightSpread = 20,
            leftLeg = 34, rightLeg = -30,
        },
        {
            pitch = -24, drop = 0.4, fore = 0.4, leftArm = 20, rightArm = 20, leftSpread = 8, rightSpread = 8,
            leftLeg = -10, rightLeg = 14,
        },
        {
            pitch = -48, head = 40, fore = 0.9, drop = 0.5, leftArm = 88, rightArm = 88, leftSpread = -8,
            rightSpread = -8, leftLeg = -44, rightLeg = 40,
        },
        0.08, 0.62, 1.5
    ),
    -- Its shoulder first, the shield after.
    KeystoneBash = strike(
        {
            leftArm = 10, leftSpread = 4, drop = 0.45, pitch = 14, yaw = -46, rightArm = -20, rightSpread = 30,
            fore = -0.5, leftLeg = 28, rightLeg = -28, leftTwist = 0,
        },
        { leftArm = 70, yaw = 6, fore = 0.4, pitch = -14, leftTwist = 0 },
        {
            leftArm = 104, leftSpread = 10, yaw = 30, fore = 0.9, pitch = -26, drop = 0.4, rightArm = -44,
            rightSpread = 36, leftLeg = 40, rightLeg = -42, leftTwist = 0,
        },
        0.09, 0.6, 1.5
    ),
    -- Opens its guard to bring the mace down.
    KeystoneSlam = strike(
        {
            rightTwist = -25, rightArm = 162, rightSpread = 0, leftArm = 36, leftSpread = 50, pitch = 14, yaw = -16, leftLeg = 18,
            rightLeg = -18,
        },
        { rightArm = 88, pitch = -14, drop = 0.2, leftArm = 30, leftSpread = 40 },
        {
            rightArm = 24, pitch = -36, drop = 0.6, yaw = 20, leftArm = -20, leftSpread = 44, leftLeg = 34,
            rightLeg = -32,
        },
        0.1, 0.66, 2.5
    ),
    -- Lifts the stone with both hands and lets it fall on its edge.
    KeystoneFall = strike(
        {
            leftArm = 150, leftSpread = 38, rightArm = 140, rightSpread = -20, pitch = 20, rise = 0.2, head = 14,
            leftTwist = 0, leftLegSpread = 14, rightLegSpread = 14,
        },
        { leftArm = 86, rightArm = 80, leftSpread = -10, rightSpread = -14, pitch = -6, leftTwist = 0 },
        {
            leftArm = 34, rightArm = 30, leftSpread = -8, rightSpread = -10, pitch = -26, drop = 0.95, leftTwist = 0,
            leftLegSpread = 22, rightLegSpread = 22,
        },
        0.09, 0.7, 3
    ),
    -- Draws the thread out between its hands.
    MortarSeal = strike(
        { leftArm = 112, rightArm = 112, leftSpread = -30, rightSpread = -30, pitch = 12, head = 14, rise = 0.3 },
        { leftArm = 96, rightArm = 96, leftSpread = 20, rightSpread = 20, head = 4 },
        { leftArm = 84, rightArm = 84, leftSpread = 86, rightSpread = 86, pitch = 8, head = 20, rise = 0.25 },
        0.12, 0.6, 0.5,
        -- The thread pulls both hands back together before the Binder lands.
        { leftArm = 70, rightArm = 70, leftSpread = 64, rightSpread = 64, pitch = 4, head = 12, rise = 0.16 }
    ),
    -- Slings it from behind its back.
    MortarCast = strike(
        {
            rightArm = -58, rightSpread = 34, leftArm = 84, leftSpread = 10, yaw = -42, pitch = 12, leftLeg = 22,
            rightLeg = -24,
        },
        { rightArm = 40, rightSpread = 20, leftArm = 40, yaw = 6, pitch = -6 },
        {
            rightArm = 126, rightSpread = -10, leftArm = -30, leftSpread = 40, yaw = 40, pitch = -20, leftLeg = 34,
            rightLeg = -30,
        },
        0.1, 0.55, 1
    ),
    -- Arms wide, then everything down at its feet.
    MortarSpill = strike(
        {
            leftArm = 70, rightArm = 70, leftSpread = 92, rightSpread = 92, pitch = 18, head = -14, rise = 0.2,
            leftLegSpread = 10, rightLegSpread = 10,
        },
        { leftArm = 40, rightArm = 40, leftSpread = 40, rightSpread = 40, pitch = -8 },
        {
            leftArm = -26, rightArm = -26, leftSpread = 34, rightSpread = 34, pitch = -38, drop = 0.7, head = -14,
            leftLegSpread = 16, rightLegSpread = 16,
        },
        0.1, 0.55, 1.5
    ),
    -- Drives the spade in with all its weight.
    TillerFracture = strike(
        {
            rightArm = 160, leftArm = 126, leftSpread = -30, rightSpread = 6, pitch = 22, roll = 14, yaw = 12,
            leftLeg = 24, rightLeg = -26,
        },
        { rightArm = 86, leftArm = 70, leftSpread = -24, pitch = -18, drop = 0.3 },
        {
            rightArm = 18, leftArm = 12, leftSpread = -16, rightSpread = 6, pitch = -44, yaw = -20, drop = 0.7,
            leftLeg = 40, rightLeg = -34, wrist = 20,
        },
        0.1, 0.7, 2.5
    ),
    -- Low through the ground and up to the other side.
    TillerScoop = strike(
        {
            wrist = 16, yaw = -56, pitch = -26, drop = 0.35, rightArm = -16, rightSpread = 60, leftArm = 34, leftSpread = -24,
            roll = -12, headYaw = 40,
        },
        { yaw = 4, pitch = -28, rightArm = 30, rightSpread = 40, drop = 0.6 },
        {
            yaw = 58, pitch = -8, rightArm = 104, rightSpread = -28, roll = 12, leftArm = -14, leftSpread = 50,
            drop = 0.2, headYaw = -38,
        },
        0.1, 0.6, 1.5
    ),
    -- Throws what is on the spade.
    TillerFling = strike(
        {
            yaw = 52, pitch = 14, rightArm = 70, rightSpread = -44, wrist = 50, leftArm = 60, leftSpread = 26,
            leftLeg = -18, rightLeg = 20,
        },
        { yaw = 10, rightArm = 92, rightSpread = 10, wrist = 10, pitch = -4 },
        {
            yaw = -44, rightArm = 96, rightSpread = 74, wrist = -30, pitch = -20, leftArm = -30, leftSpread = 40,
            fore = 0.4,
        },
        0.09, 0.6, 1
    ),
    -- Sets the rule down on the floor. That is the first line.
    ArchonVerdict = strike(
        { rightArm = 150, rightSpread = 20, leftArm = 20, leftSpread = 70, yaw = 28, pitch = 10, head = 8 },
        { rightArm = 100, yaw = 4, leftSpread = 50 },
        { rightArm = 42, rightSpread = 4, leftArm = 30, leftSpread = 96, pitch = -14, yaw = -14, drop = 0.4 },
        0.1, 0.6, 1.5
    ),
    -- Turns the rule by half a corner.
    ArchonRevision = strike(
        { rightArm = 74, rightSpread = 92, leftArm = 104, leftSpread = -30, yaw = -44, headYaw = 36, wrist = 84 },
        { rightArm = 84, rightSpread = 50, leftArm = 70, yaw = 0, wrist = 48 },
        {
            rightArm = 92, rightSpread = -26, leftArm = 14, leftSpread = 70, yaw = 46, headYaw = -30, wrist = -20,
            pitch = -10,
        },
        0.1, 0.6, 1.5
    ),
    -- Strikes everything out with one line.
    ArchonRule = strike(
        {
            yaw = 58, rightArm = 60, rightSpread = -50, leftArm = -24, leftSpread = 50, drop = 0.2, headYaw = -44,
            roll = 8,
        },
        { yaw = 6, rightArm = 76, rightSpread = 10 },
        {
            wrist = -65, yaw = -60, rightArm = 80, rightSpread = 88, leftArm = 50, leftSpread = -10, roll = -10, headYaw = 44,
            drop = 0.3,
        },
        0.1, 0.6, 1
    ),
    -- Holds the cord between two fingers, and opens them.
    ArchonPlumb = strike(
        {
            leftArm = 158, leftSpread = 12, rightArm = -26, rightSpread = 60, pitch = 16, head = 26, yaw = -26,
            rise = 0.2,
        },
        { leftArm = 130, pitch = 4, head = 8 },
        {
            wrist = 60, leftArm = 50, leftSpread = -20, rightArm = 20, rightSpread = 84, pitch = -14, head = -20, yaw = 20,
            drop = 0.4,
        },
        0.1, 0.5, 0.5
    ),
}

local GAITS: { [string]: Gait } = {
    SeamCutter = { speed = 10.3, strideStuds = 7, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 2) * (1 - walk) * sway
        m.leftLeg += 24 * step
        m.rightLeg -= 24 * step
        m.leftArm -= 11 * step
        m.rightArm += 16 * step
        m.pitch += 2 * breath - 6 * walk
    end },
    PlumblineCaster = { speed = 8.8, strideStuds = 6.6, heavy = false, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 3) * (1 - walk) * sway
        m.pitch += 1.08 * breath
        m.leftLeg += 5 * step
        m.rightLeg -= 5 * step
        m.leftArm += 9 * breath
        -- The plumb frame stays level while the free hand balances the staff.
        m.leftArm -= 4 * step
        m.leftTwist += 6 * step * sway
        m.rise += 0.1 * walk
    end },
    ShardStrider = { speed = 16.5, strideStuds = 8, heavy = false, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 4) * (1 - walk) * sway
        m.pitch += 1.26 * breath
        m.leftLeg += 34 * step
        m.rightLeg -= 34 * step
        m.leftArm -= 24 * step
        m.rightArm += 24 * step
        m.side += 0.15 * step * sway
        m.headYaw += 14 * breath
    end },
    KeystoneGuard = { speed = 6.9, strideStuds = 6.6, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 3) * (1 - walk) * sway
        m.pitch += 1.44 * breath
        m.leftLeg += 17 * step
        m.rightLeg -= 17 * step
        -- Shift weight behind the stone without swinging it away from the face.
        m.side += 0.09 * step * sway
        m.leftArm -= 3 * step
        m.rightArm += 4 * step
        m.head += 4 * breath
        m.drop += 0.12 * math.abs(step)
    end },
    MortarBinder = { speed = 9.7, strideStuds = 6.6, heavy = false, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 3) * (1 - walk) * sway
        m.pitch += 1.62 * breath
        m.leftLeg += 6 * step
        m.rightLeg -= 6 * step
        m.rise += 0.17 * walk
        -- Both hands keep the thread taut, unlike the Squire's marching arms.
        local tension = 6 * breath + 5 * step * sway
        m.leftSpread += tension
        m.rightSpread += tension
        local lift = 3 * math.cos(state.stride) * walk * sway
        m.leftArm += lift
        m.rightArm += lift
    end },
    RiftTiller = { speed = 8.7, strideStuds = 8, heavy = true, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 3) * (1 - walk) * sway
        m.pitch += 1.8 * breath
        m.leftLeg += 23 * step
        m.rightLeg -= 23 * step
        m.leftArm -= 8 * step
        m.rightArm += 8 * step
        m.roll += 5 * step * sway
        m.rightArm += 4 * breath
    end },
    SurveyorArchon = { speed = 7.5, strideStuds = 9, heavy = false, add = function(m, walk, state, sway)
        local step = math.sin(state.stride) * walk
        local breath = math.sin(state.time * 2 * math.pi / 4) * (1 - walk) * sway
        m.pitch += 1.98 * breath
        m.leftLeg += 9 * step
        m.rightLeg -= 9 * step
        m.leftArm += 7 * breath
        m.headYaw += 13 * breath
    end },
}

return table.freeze({ STANCES = STANCES, CLIPS = CLIPS, GAITS = GAITS })
