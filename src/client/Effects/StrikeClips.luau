--!strict
-- Short whole-body attacks: the three hits with a sword in the hand, Volt Dash and Frost Bolt. Only what the player sees:
-- windups, reach and damage stay in Timing and Skills. The hits of an empty hand are those of CombatPose with the steps
-- of the same hit under them.
-- Degrees per joint and no Roblox instances, signs as in PlayerClips. A wrist at -55 puts the blade in line with the arm.
local CombatPose = require("./CombatPose")
local MotionMath = require("./MotionMath")
local PlayerClips = require("./PlayerClips")

-- `share` is how much of the joint the clip takes: the legs of somebody who walks keep walking.
export type Joint = { pitch: number, yaw: number, roll: number, share: number }
export type Pose = { [string]: Joint }
type Angles = { number }
-- `seconds` is as long as CombatController shows it. `legs` are part of the attack, also while a movement key is down.
type Clip = { seconds: number, legs: boolean, keys: { MotionMath.Key } }

local JOINTS = {
    "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow", "RightWrist",
    "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle",
}
local LEGS: { [string]: boolean } = table.freeze({
    LeftHip = true, RightHip = true, LeftKnee = true, RightKnee = true, LeftAnkle = true, RightAnkle = true,
} :: { [string]: boolean })
-- With reduced motion these stay whole, or nobody could tell a cut from a flinch.
local ARMS: { [string]: boolean } = table.freeze({
    LeftShoulder = true, RightShoulder = true, LeftElbow = true, RightElbow = true, RightWrist = true,
} :: { [string]: boolean })

local function key(at: number, pose: { [string]: Angles }): MotionMath.Key
    local full: { [string]: { pitch: number, yaw: number, roll: number } } = {}
    for _, name in JOINTS do
        local angles = pose[name]
        full[name] = if angles then { pitch = angles[1], yaw = angles[2], roll = angles[3] } else { pitch = 0, yaw = 0, roll = 0 }
    end
    return { at = at, pose = full }
end

local CLIPS: { [string]: Clip } = {
    -- Forehand: wound up on the right, a step with the left foot, the free arm flies back.
    Blade1 = { seconds = 0.32, legs = false, keys = {
        key(0, {
            Root = { 0, -10, 0 }, Waist = { 2, -34, -4 }, Neck = { 0, 38, 0 },
            RightShoulder = { 88, -44, 0 }, RightElbow = { 34, 0, 0 }, RightWrist = { -40, 0, 0 },
            LeftShoulder = { 44, 18, 0 }, LeftElbow = { 52, 0, 0 },
            LeftHip = { 14, 0, -4 }, LeftKnee = { -22, 0, 0 }, RightHip = { -12, 0, 4 }, RightKnee = { -18, 0, 0 },
        }),
        key(0.22, {
            Root = { 0, -12, 0 }, Waist = { 2, -38, -5 }, Neck = { 0, 42, 0 },
            RightShoulder = { 88, -50, 0 }, RightElbow = { 26, 0, 0 }, RightWrist = { -46, 0, 0 },
            LeftShoulder = { 48, 16, 0 }, LeftElbow = { 46, 0, 0 },
            LeftHip = { 22, 0, -4 }, LeftKnee = { -30, 0, 0 }, RightHip = { -16, 0, 4 }, RightKnee = { -14, 0, 0 },
        }),
        key(0.64, {
            Root = { -4, 8, 0 }, Waist = { -10, 34, 4 }, Neck = { 6, -34, 0 },
            RightShoulder = { 76, 44, 0 }, RightElbow = { 6, 0, 0 }, RightWrist = { -52, 0, 0 },
            LeftShoulder = { -34, 0, -18 }, LeftElbow = { 30, 0, 0 },
            LeftHip = { 34, 0, -4 }, LeftKnee = { -40, 0, 0 }, RightHip = { -26, 0, 4 }, RightKnee = { -12, 0, 0 },
        }),
        key(1, {
            Root = { -2, 8, 0 }, Waist = { -6, 36, 2 }, Neck = { 2, -34, 0 },
            RightShoulder = { 62, 54, 0 }, RightElbow = { 30, 0, 0 }, RightWrist = { -40, 0, 0 },
            LeftShoulder = { -10, 0, -14 }, LeftElbow = { 34, 0, 0 },
            LeftHip = { 20, 0, -4 }, LeftKnee = { -26, 0, 0 }, RightHip = { -14, 0, 4 }, RightKnee = { -14, 0, 0 },
        }),
    } },
    -- Backhand: from the left hip up across, the right foot comes through.
    Blade2 = { seconds = 0.32, legs = false, keys = {
        key(0, {
            Root = { -2, 8, 0 }, Waist = { -6, 38, 3 }, Neck = { 2, -38, 0 },
            RightShoulder = { 62, 50, 0 }, RightElbow = { 42, 0, 0 }, RightWrist = { -44, 0, 0 },
            LeftShoulder = { -8, 0, -14 }, LeftElbow = { 40, 0, 0 },
            LeftHip = { 12, 0, -4 }, LeftKnee = { -22, 0, 0 }, RightHip = { -6, 0, 4 }, RightKnee = { -24, 0, 0 },
        }),
        key(0.22, {
            Root = { -2, 10, 0 }, Waist = { -6, 40, 4 }, Neck = { 2, -40, 0 },
            RightShoulder = { 66, 50, 0 }, RightElbow = { 32, 0, 0 }, RightWrist = { -48, 0, 0 },
            LeftShoulder = { 6, 0, -12 }, LeftElbow = { 46, 0, 0 },
            LeftHip = { 2, 0, -4 }, LeftKnee = { -18, 0, 0 }, RightHip = { 16, 0, 4 }, RightKnee = { -36, 0, 0 },
        }),
        key(0.64, {
            Root = { -2, -10, 0 }, Waist = { 4, -34, -5 }, Neck = { 0, 36, 0 },
            RightShoulder = { 98, -46, 0 }, RightElbow = { 4, 0, 0 }, RightWrist = { -54, 0, 0 },
            LeftShoulder = { 34, 0, -52 }, LeftElbow = { 18, 0, 0 },
            LeftHip = { -26, 0, -4 }, LeftKnee = { -12, 0, 0 }, RightHip = { 34, 0, 4 }, RightKnee = { -38, 0, 0 },
        }),
        key(1, {
            Root = { 0, -8, 0 }, Waist = { 6, -30, -3 }, Neck = { 0, 32, 0 },
            RightShoulder = { 118, -40, 0 }, RightElbow = { 30, 0, 0 }, RightWrist = { -30, 0, 0 },
            LeftShoulder = { 48, 0, -30 }, LeftElbow = { 34, 0, 0 },
            LeftHip = { -14, 0, -4 }, LeftKnee = { -14, 0, 0 }, RightHip = { 22, 0, 4 }, RightKnee = { -28, 0, 0 },
        }),
    } },
    -- The finisher: both hands on the hilt, up on the toes, then the whole weight comes down into a deep step.
    Blade3 = { seconds = 0.40, legs = false, keys = {
        key(0, {
            Root = { 2, 0, 0 }, Waist = { 10, -6, 0 }, Neck = { -6, 4, 0 },
            RightShoulder = { 128, 6, 0 }, RightElbow = { 50, 0, 0 }, RightWrist = { -24, 0, 0 },
            LeftShoulder = { 122, -12, 0 }, LeftElbow = { 52, 0, 0 },
            LeftHip = { 2, 0, -5 }, LeftKnee = { -12, 0, 0 }, RightHip = { 6, 0, 5 }, RightKnee = { -18, 0, 0 },
        }),
        key(0.27, {
            Root = { 4, 0, 0 }, Waist = { 18, 0, 0 }, Neck = { -12, 0, 0 },
            RightShoulder = { 164, 8, 0 }, RightElbow = { 24, 0, 0 }, RightWrist = { -44, 0, 0 },
            LeftShoulder = { 160, -10, 0 }, LeftElbow = { 28, 0, 0 },
            LeftHip = { 30, 0, -5 }, LeftKnee = { -44, 0, 0 }, RightHip = { -10, 0, 5 }, RightKnee = { -6, 0, 0 },
        }),
        key(0.70, {
            Root = { -8, 0, 0 }, Waist = { -34, 0, 0 }, Neck = { 28, 0, 0 },
            RightShoulder = { 78, 14, 0 }, RightElbow = { 6, 0, 0 }, RightWrist = { -50, 0, 0 },
            LeftShoulder = { 74, -16, 0 }, LeftElbow = { 8, 0, 0 },
            LeftHip = { 66, 0, -6 }, LeftKnee = { -76, 0, 0 }, RightHip = { -30, 0, 6 }, RightKnee = { -26, 0, 0 },
        }),
        key(1, {
            Root = { -4, 0, 0 }, Waist = { -22, 0, 0 }, Neck = { 18, 0, 0 },
            RightShoulder = { 58, 10, 0 }, RightElbow = { 20, 0, 0 }, RightWrist = { -40, 0, 0 },
            LeftShoulder = { 54, -12, 0 }, LeftElbow = { 22, 0, 0 },
            LeftHip = { 44, 0, -6 }, LeftKnee = { -54, 0, 0 }, RightHip = { -20, 0, 6 }, RightKnee = { -24, 0, 0 },
        }),
    } },
    -- Volt Dash: a fencer's lunge, low and long, with the blade straight ahead and the other arm straight back.
    LightningSkill1 = { seconds = 0.28, legs = true, keys = {
        key(0, {
            Root = { -8, 0, 0 }, Waist = { -14, -14, 0 }, Neck = { 14, 12, 0 },
            RightShoulder = { 88, 8, 0 }, RightElbow = { 40, 0, 0 }, RightWrist = { -50, 0, 0 },
            LeftShoulder = { -30, 0, -14 }, LeftElbow = { 20, 0, 0 },
            LeftHip = { -20, 0, 0 }, LeftKnee = { -30, 0, 0 }, RightHip = { 40, 0, 0 }, RightKnee = { -60, 0, 0 },
        }),
        key(0.26, {
            Root = { -14, 0, 0 }, Waist = { -22, -18, 0 }, Neck = { 26, 16, 0 },
            RightShoulder = { 124, 16, 0 }, RightElbow = { 2, 0, 0 }, RightWrist = { -52, 0, 0 },
            LeftShoulder = { -62, 0, -16 }, LeftElbow = { 4, 0, 0 },
            LeftHip = { -36, 0, 0 }, LeftKnee = { -14, 0, 0 }, RightHip = { 72, 0, 0 }, RightKnee = { -66, 0, 0 },
        }),
        key(0.70, {
            Root = { -12, 0, 0 }, Waist = { -20, -14, 0 }, Neck = { 24, 12, 0 },
            RightShoulder = { 118, 12, 0 }, RightElbow = { 4, 0, 0 }, RightWrist = { -52, 0, 0 },
            LeftShoulder = { -54, 0, -18 }, LeftElbow = { 6, 0, 0 },
            LeftHip = { -32, 0, 0 }, LeftKnee = { -18, 0, 0 }, RightHip = { 66, 0, 0 }, RightKnee = { -62, 0, 0 },
        }),
        key(1, {
            Root = { -4, 0, 0 }, Waist = { -8, -4, 0 }, Neck = { 8, 4, 0 },
            RightShoulder = { 70, 6, 0 }, RightElbow = { 24, 0, 0 }, RightWrist = { -40, 0, 0 },
            LeftShoulder = { -14, 0, -12 }, LeftElbow = { 20, 0, 0 },
            LeftHip = { -10, 0, 0 }, LeftKnee = { -14, 0, 0 }, RightHip = { 24, 0, 0 }, RightKnee = { -30, 0, 0 },
        }),
    } },
    -- Frost Bolt: the free hand gathers at the shoulder and drives the bolt out with the palm. The blade stays back.
    FrostSkill1 = { seconds = 0.40, legs = false, keys = {
        key(0, {
            Root = { 0, 4, 0 }, Waist = { 2, 16, 0 }, Neck = { 0, -18, 0 },
            LeftShoulder = { 40, 10, -10 }, LeftElbow = { 96, 0, 0 },
            RightShoulder = { 20, 0, 18 }, RightElbow = { 30, 0, 0 }, RightWrist = { -10, 0, 0 },
            LeftHip = { -6, 0, -4 }, LeftKnee = { -16, 0, 0 }, RightHip = { 10, 0, 4 }, RightKnee = { -18, 0, 0 },
        }),
        key(0.22, {
            Root = { 0, 8, 0 }, Waist = { 4, 30, 0 }, Neck = { 0, -34, 0 },
            LeftShoulder = { 30, 8, -12 }, LeftElbow = { 112, 0, 0 },
            RightShoulder = { 34, 0, 16 }, RightElbow = { 34, 0, 0 }, RightWrist = { -14, 0, 0 },
            LeftHip = { -14, 0, -4 }, LeftKnee = { -20, 0, 0 }, RightHip = { 16, 0, 4 }, RightKnee = { -28, 0, 0 },
        }),
        key(0.45, {
            Root = { -4, -8, 0 }, Waist = { -8, -28, 0 }, Neck = { 6, 32, 0 },
            LeftShoulder = { 102, 34, 0 }, LeftElbow = { 2, 0, 0 },
            RightShoulder = { -14, 0, 34 }, RightElbow = { 52, 0, 0 }, RightWrist = { -10, 0, 0 },
            LeftHip = { 36, 0, -4 }, LeftKnee = { -42, 0, 0 }, RightHip = { -26, 0, 4 }, RightKnee = { -12, 0, 0 },
        }),
        key(0.72, {
            Root = { -3, -7, 0 }, Waist = { -6, -24, 0 }, Neck = { 4, 28, 0 },
            LeftShoulder = { 98, 30, 0 }, LeftElbow = { 8, 0, 0 },
            RightShoulder = { -8, 0, 30 }, RightElbow = { 48, 0, 0 }, RightWrist = { -10, 0, 0 },
            LeftHip = { 32, 0, -4 }, LeftKnee = { -38, 0, 0 }, RightHip = { -22, 0, 4 }, RightKnee = { -14, 0, 0 },
        }),
        key(1, {
            Root = { 0, -2, 0 }, Waist = { -2, -8, 0 }, Neck = { 0, 8, 0 },
            LeftShoulder = { 50, 12, 0 }, LeftElbow = { 36, 0, 0 },
            RightShoulder = { 6, 0, 16 }, RightElbow = { 30, 0, 0 }, RightWrist = { -10, 0, 0 },
            LeftHip = { 12, 0, -4 }, LeftKnee = { -20, 0, 0 }, RightHip = { -8, 0, 4 }, RightKnee = { -14, 0, 0 },
        }),
    } },
}

local STEPS: { [string]: string } = table.freeze({ Basic1 = "Blade1", Basic2 = "Blade2", Basic3 = "Blade3" } :: { [string]: string })

local scratch: Pose, fists: Pose = {}, {}
for _, name in JOINTS do
    scratch[name] = { pitch = 0, yaw = 0, roll = 0, share = 1 }
end
local NOTHING: Pose = table.freeze({} :: Pose)

local function owns(name: string): boolean
    return CLIPS[name] ~= nil or STEPS[name] ~= nil
end

-- The pose of a hit: with a blade in the hand that hand does all the work.
local function pick(name: string, hasSword: boolean): string
    return if hasSword then STEPS[name] or name else name
end

local function seconds(name: string): number
    local clip = CLIPS[name]
    return if clip then clip.seconds else 0
end

-- `progress` runs from 0 to 1, `standing` from 0 for somebody who walks to 1. The second value says how strongly the pose
-- replaces the normal animation, the third how far the hips sink, in parts of the hip height.
local function sample(name: string, progress: number, reduced: boolean, standing: number): (Pose, number, number)
    local steps = STEPS[name]
    local clip = CLIPS[steps or name]
    if not clip then
        return NOTHING, 0, 0
    end
    local part = math.clamp(progress, 0, 1)
    local keys, index = clip.keys, 2
    while index < #keys and part > keys[index].at do
        index += 1
    end
    local legs = if clip.legs then 1 else math.clamp(standing, 0, 1)
    for _, joint in JOINTS do
        local target = scratch[joint]
        local scale = if reduced and not ARMS[joint] then 0.5 else 1
        target.pitch = MotionMath.along(keys, index, joint, "pitch", part) * scale
        target.yaw = MotionMath.along(keys, index, joint, "yaw", part) * scale
        target.roll = MotionMath.along(keys, index, joint, "roll", part) * scale
        target.share = if LEGS[joint] then legs else 1
    end
    if steps then
        -- The hips keep straight, as they always did.
        scratch.Root.pitch, scratch.Root.yaw, scratch.Root.roll = 0, 0, 0
        local sink = PlayerClips.plant(scratch :: any) * legs
        local arms, weight = CombatPose.sample(name, progress)
        table.clear(fists)
        for joint in LEGS do
            fists[joint] = scratch[joint]
        end
        for joint, angles in arms do
            fists[joint] = { pitch = angles.pitch, yaw = angles.yaw, roll = 0, share = 1 }
        end
        return fists, weight, sink
    end
    local weight = MotionMath.smooth(math.min(part / 0.12, (1 - part) / 0.25, 1))
    return scratch, weight, PlayerClips.plant(scratch :: any) * legs
end

return table.freeze({ sample = sample, owns = owns, pick = pick, seconds = seconds })
