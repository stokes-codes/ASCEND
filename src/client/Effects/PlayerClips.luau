--!strict
-- Whole-body moves of the player: how a killing blow makes them stagger, the win that ends a run, and how they wake up
-- in the Sanctuary.
-- Degrees per joint and no Roblox instances. Positive pitch leans the body back and swings a limb forward, positive yaw
-- turns left, positive roll tips left. A knee bends with negative pitch, an elbow with positive pitch.
-- Nobody writes ankles or how far the body sinks: `plant` works them out, so a foot or a knee is always on the floor.
local MotionMath = require("./MotionMath")

export type Joint = { pitch: number, yaw: number, roll: number }
export type Pose = { [string]: Joint }
type Angles = { number }
type Key = { at: number, ease: string, pose: { [string]: Angles } }
type Clip = { Key }

local JOINTS = {
    "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow",
    "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle",
}
-- Parts of the hip height. Together they make 1.
local THIGH = 0.42
local SHIN = 0.42
local FOOT = 0.16
local KNEE = 0.08
local ZERO: Angles = { 0, 0, 0 }

local function key(at: number, ease: string, pose: { [string]: Angles }): Key
    return { at = at, ease = ease, pose = pose }
end

-- Relaxed and proud: weight on both feet, chin up, fists low.
local STANCE: { [string]: Angles } = {
    Waist = { 6, 0, 0 }, Neck = { 8, 0, 0 },
    LeftShoulder = { 10, 0, -16 }, RightShoulder = { 14, 0, 16 }, LeftElbow = { 34, 0, 0 }, RightElbow = { 34, 0, 0 },
    LeftHip = { 6, 0, -8 }, RightHip = { -6, 0, 8 }, LeftKnee = { -6, 0, 0 }, RightKnee = { -6, 0, 0 },
}

local FALLEN: { [string]: Angles } = {
    Root = { -8, 0, 0 }, Waist = { -36, 0, 0 }, Neck = { -34, 0, 0 },
    LeftShoulder = { 34, 0, -8 }, RightShoulder = { 34, 0, 8 }, LeftElbow = { 14, 0, 0 }, RightElbow = { 14, 0, 0 },
    LeftHip = { 8, 0, -6 }, LeftKnee = { -100, 0, 0 }, RightHip = { 8, 0, 6 }, RightKnee = { -100, 0, 0 },
}

local CLIPS: { [string]: Clip } = {
    -- Hit in the chest: arms fly forward, the head snaps back, two steps back and the knees fold.
    Back = {
        key(0.08, "out", {
            Root = { 6, 0, 0 }, Waist = { 26, 6, 0 }, Neck = { -20, 0, 0 },
            LeftShoulder = { 50, 0, -14 }, RightShoulder = { 46, 0, 14 }, LeftElbow = { 20, 0, 0 }, RightElbow = { 26, 0, 0 },
            LeftHip = { -26, 0, 0 }, LeftKnee = { -22, 0, 0 }, RightHip = { 14, 0, 0 }, RightKnee = { -8, 0, 0 },
        }),
        key(0.22, "smooth", {
            Root = { 10, 0, 0 }, Waist = { 38, -8, 0 }, Neck = { 28, 0, 0 },
            LeftShoulder = { 88, 0, -34 }, RightShoulder = { 78, 0, 40 }, LeftElbow = { 34, 0, 0 }, RightElbow = { 18, 0, 0 },
            LeftHip = { 24, 0, -4 }, LeftKnee = { -40, 0, 0 }, RightHip = { -26, 0, 4 }, RightKnee = { -30, 0, 0 },
        }),
        key(0.42, "in", {
            Root = { 16, 0, 0 }, Waist = { 26, -4, 0 }, Neck = { 34, 6, 0 },
            LeftShoulder = { 60, 0, -46 }, RightShoulder = { 52, 0, 52 }, LeftElbow = { 40, 0, 0 }, RightElbow = { 30, 0, 0 },
            LeftHip = { 42, 0, -8 }, LeftKnee = { -96, 0, 0 }, RightHip = { 34, 0, 8 }, RightKnee = { -92, 0, 0 },
        }),
    },
    -- Hit from behind: the chest is driven out, one long step to catch it, then down on both knees.
    Front = {
        key(0.08, "out", {
            Root = { -4, 0, 0 }, Waist = { 26, -6, 0 }, Neck = { 28, 0, 0 },
            LeftShoulder = { -44, 0, -26 }, RightShoulder = { -50, 0, 26 }, LeftElbow = { 24, 0, 0 }, RightElbow = { 24, 0, 0 },
            LeftHip = { 24, 0, 0 }, LeftKnee = { -14, 0, 0 }, RightHip = { -16, 0, 0 }, RightKnee = { -10, 0, 0 },
        }),
        key(0.24, "smooth", {
            Root = { -12, 0, 0 }, Waist = { 2, 6, 0 }, Neck = { 12, 0, 0 },
            LeftShoulder = { -14, 0, -34 }, RightShoulder = { -22, 0, 36 }, LeftElbow = { 40, 0, 0 }, RightElbow = { 36, 0, 0 },
            LeftHip = { -18, 0, 0 }, LeftKnee = { -34, 0, 0 }, RightHip = { 50, 0, 0 }, RightKnee = { -54, 0, 0 },
        }),
        key(0.42, "in", {
            Root = { -8, 0, 0 }, Waist = { -30, 4, 0 }, Neck = { -28, 0, 0 },
            LeftShoulder = { 34, 0, -10 }, RightShoulder = { 26, 0, 12 }, LeftElbow = { 16, 0, 0 }, RightElbow = { 12, 0, 0 },
            LeftHip = { 6, 0, -5 }, LeftKnee = { -98, 0, 0 }, RightHip = { 14, 0, 5 }, RightKnee = { -104, 0, 0 },
        }),
    },
    -- Hit from the left: tips over to the right, turns with it and reaches for the floor.
    Right = {
        key(0.08, "out", {
            Root = { 0, -10, -8 }, Waist = { 4, -18, -24 }, Neck = { 0, 10, 20 },
            LeftShoulder = { 24, 0, -50 }, RightShoulder = { 10, 0, 30 }, LeftElbow = { 30, 0, 0 }, RightElbow = { 44, 0, 0 },
            LeftHip = { 6, 0, 10 }, LeftKnee = { -14, 0, 0 }, RightHip = { 10, 0, 18 }, RightKnee = { -16, 0, 0 },
        }),
        key(0.24, "smooth", {
            Root = { -4, -34, -10 }, Waist = { -8, -30, -22 }, Neck = { 6, 24, 6 },
            LeftShoulder = { 58, 0, -62 }, RightShoulder = { 34, 0, 46 }, LeftElbow = { 20, 0, 0 }, RightElbow = { 14, 0, 0 },
            LeftHip = { -20, 0, 4 }, LeftKnee = { -34, 0, 0 }, RightHip = { 36, 0, 14 }, RightKnee = { -44, 0, 0 },
        }),
        key(0.42, "in", {
            Root = { -6, -46, -12 }, Waist = { -26, -20, -20 }, Neck = { -26, 8, -10 },
            LeftShoulder = { 20, 0, -30 }, RightShoulder = { 64, 0, 28 }, LeftElbow = { 30, 0, 0 }, RightElbow = { 6, 0, 0 },
            LeftHip = { -4, 0, 0 }, LeftKnee = { -96, 0, 0 }, RightHip = { 66, 0, 10 }, RightKnee = { -108, 0, 0 },
        }),
    },
    -- The last enemy falls and so does the strain: down on one knee, two breaths, the head comes up, then the fist.
    Victory = {
        key(0.3, "smooth", {
            Root = { -2, 0, 0 }, Waist = { -8, 0, 0 }, Neck = { -4, 0, 0 },
            LeftShoulder = { 8, 0, -8 }, RightShoulder = { 8, 0, 8 }, LeftElbow = { 14, 0, 0 }, RightElbow = { 14, 0, 0 },
            LeftHip = { 16, 0, 0 }, LeftKnee = { -24, 0, 0 }, RightHip = { 4, 0, 0 }, RightKnee = { -18, 0, 0 },
        }),
        key(0.85, "smooth", {
            Root = { -6, 0, 0 }, Waist = { -30, 4, 0 }, Neck = { -26, 0, 0 },
            LeftShoulder = { 62, 0, 4 }, RightShoulder = { 34, 0, 10 }, LeftElbow = { 46, 0, 0 }, RightElbow = { 8, 0, 0 },
            LeftHip = { 96, 0, -4 }, LeftKnee = { -126, 0, 0 }, RightHip = { 4, 0, 6 }, RightKnee = { -94, 0, 0 },
        }),
        key(1.2, "smooth", {
            Root = { -5, 0, 0 }, Waist = { -21, 4, 0 }, Neck = { -24, 0, 0 },
            LeftShoulder = { 57, 0, 4 }, RightShoulder = { 28, 0, 12 }, LeftElbow = { 48, 0, 0 }, RightElbow = { 12, 0, 0 },
            LeftHip = { 95, 0, -4 }, LeftKnee = { -126, 0, 0 }, RightHip = { 3, 0, 6 }, RightKnee = { -94, 0, 0 },
        }),
        key(1.5, "smooth", {
            Root = { -6, 0, 0 }, Waist = { -31, 4, 0 }, Neck = { -20, 0, 0 },
            LeftShoulder = { 63, 0, 4 }, RightShoulder = { 34, 0, 10 }, LeftElbow = { 46, 0, 0 }, RightElbow = { 8, 0, 0 },
            LeftHip = { 96, 0, -4 }, LeftKnee = { -126, 0, 0 }, RightHip = { 4, 0, 6 }, RightKnee = { -94, 0, 0 },
        }),
        key(1.8, "smooth", {
            Root = { -6, 0, 0 }, Waist = { -14, 2, 0 }, Neck = { 20, 0, 0 },
            LeftShoulder = { 56, 0, 2 }, RightShoulder = { 20, 0, 14 }, LeftElbow = { 50, 0, 0 }, RightElbow = { 40, 0, 0 },
            LeftHip = { 96, 0, -4 }, LeftKnee = { -124, 0, 0 }, RightHip = { 4, 0, 6 }, RightKnee = { -92, 0, 0 },
        }),
        key(2.3, "smooth", {
            Root = { -10, 0, 0 }, Waist = { -14, 12, 0 }, Neck = { 12, -6, 0 },
            LeftShoulder = { 30, 0, -10 }, RightShoulder = { -8, 0, 16 }, LeftElbow = { 50, 0, 0 }, RightElbow = { 84, 0, 0 },
            LeftHip = { 46, 0, -6 }, LeftKnee = { -58, 0, 0 }, RightHip = { 2, 0, 7 }, RightKnee = { -44, 0, 0 },
        }),
        key(2.75, "smooth", {
            Root = { 4, 0, 0 }, Waist = { 16, -14, 0 }, Neck = { 28, 4, 0 },
            LeftShoulder = { -12, 0, -28 }, RightShoulder = { 164, 0, 6 }, LeftElbow = { 56, 0, 0 }, RightElbow = { 8, 0, 0 },
            LeftHip = { 10, 0, -9 }, LeftKnee = { -8, 0, 0 }, RightHip = { -16, 0, 9 }, RightKnee = { -4, 0, 0 },
        }),
        key(3.25, "smooth", {
            Root = { 5, 0, 0 }, Waist = { 19, -12, 0 }, Neck = { 30, 4, 0 },
            LeftShoulder = { -14, 0, -30 }, RightShoulder = { 170, 0, 6 }, LeftElbow = { 60, 0, 0 }, RightElbow = { 4, 0, 0 },
            LeftHip = { 9, 0, -9 }, LeftKnee = { -8, 0, 0 }, RightHip = { -16, 0, 9 }, RightKnee = { -4, 0, 0 },
        }),
        key(3.9, "smooth", STANCE),
    },
    -- The opening: on both knees in the dark, a slow breath, the head finds the light, one foot, then up.
    Arise = {
        key(0, "smooth", FALLEN),
        key(1.6, "smooth", {
            Root = { -6, 0, 0 }, Waist = { -26, 0, 0 }, Neck = { -30, 0, 0 },
            LeftShoulder = { 26, 0, -8 }, RightShoulder = { 26, 0, 8 }, LeftElbow = { 16, 0, 0 }, RightElbow = { 16, 0, 0 },
            LeftHip = { 6, 0, -6 }, LeftKnee = { -98, 0, 0 }, RightHip = { 6, 0, 6 }, RightKnee = { -98, 0, 0 },
        }),
        key(3.0, "smooth", FALLEN),
        key(4.4, "smooth", {
            Root = { -4, 0, 0 }, Waist = { -14, 4, 0 }, Neck = { 16, 14, 0 },
            LeftShoulder = { 20, 0, -8 }, RightShoulder = { 20, 0, 8 }, LeftElbow = { 18, 0, 0 }, RightElbow = { 18, 0, 0 },
            LeftHip = { 4, 0, -6 }, LeftKnee = { -96, 0, 0 }, RightHip = { 4, 0, 6 }, RightKnee = { -96, 0, 0 },
        }),
        key(6.2, "smooth", {
            Root = { -4, 0, 0 }, Waist = { -14, 4, 0 }, Neck = { 20, 14, 0 },
            LeftShoulder = { 22, 0, -8 }, RightShoulder = { 20, 0, 8 }, LeftElbow = { 18, 0, 0 }, RightElbow = { 18, 0, 0 },
            LeftHip = { 4, 0, -6 }, LeftKnee = { -96, 0, 0 }, RightHip = { 4, 0, 6 }, RightKnee = { -96, 0, 0 },
        }),
        key(7.0, "smooth", {
            Root = { -6, 0, 0 }, Waist = { -20, 4, 0 }, Neck = { 14, 8, 0 },
            LeftShoulder = { 56, 0, 2 }, RightShoulder = { 20, 0, 12 }, LeftElbow = { 46, 0, 0 }, RightElbow = { 24, 0, 0 },
            LeftHip = { 92, 0, -4 }, LeftKnee = { -122, 0, 0 }, RightHip = { 4, 0, 6 }, RightKnee = { -94, 0, 0 },
        }),
        key(7.9, "smooth", {
            Root = { -10, 0, 0 }, Waist = { -14, 4, 0 }, Neck = { 16, 6, 0 },
            LeftShoulder = { 34, 0, -8 }, RightShoulder = { 6, 0, 14 }, LeftElbow = { 40, 0, 0 }, RightElbow = { 30, 0, 0 },
            LeftHip = { 44, 0, -6 }, LeftKnee = { -56, 0, 0 }, RightHip = { 0, 0, 6 }, RightKnee = { -42, 0, 0 },
        }),
        key(9.0, "smooth", STANCE),
    },
    -- The same win, or the same waking up, with reduced motion.
    Calm = { key(0.5, "smooth", STANCE) },
}

local function mirrored(clip: Clip): Clip
    local result: Clip = {}
    for _, from in clip do
        local pose: { [string]: Angles } = {}
        for name, angles in from.pose do
            local other = if string.sub(name, 1, 4) == "Left" then "Right" .. string.sub(name, 5)
                elseif string.sub(name, 1, 5) == "Right" then "Left" .. string.sub(name, 6)
                else name
            pose[other] = { angles[1], -angles[2], -angles[3] }
        end
        table.insert(result, key(from.at, from.ease, pose))
    end
    return result
end
CLIPS.Left = mirrored(CLIPS.Right)

local function new(): Pose
    local pose: Pose = {}
    for _, name in JOINTS do
        pose[name] = { pitch = 0, yaw = 0, roll = 0 }
    end
    return pose
end

local function ease(kind: string, part: number): number
    if kind == "in" then
        return part * part * part
    elseif kind == "out" then
        return 1 - (1 - part) ^ 3
    end
    return MotionMath.smooth(part)
end

-- How deep the foot or the bent knee of one leg is under the hip. Also turns the foot.
local function reach(pose: Pose, hip: string, knee: string, ankle: string): number
    local thigh = pose.Root.pitch + pose[hip].pitch
    local shin = thigh + pose[knee].pitch
    -- From a shin that lies back 35 degrees to one flat on the floor, the foot turns from its sole to its instep.
    local lying = math.clamp((-shin - 35) / 50, 0, 1)
    pose[ankle].pitch = MotionMath.mix(math.clamp(-shin, -50, 35), -45, lying)
    local kneeAt = THIGH * math.cos(math.rad(thigh))
    return math.max(kneeAt + KNEE, kneeAt + SHIN * math.cos(math.rad(shin)) + FOOT)
end

-- Sets the ankles and returns how far the body must sink, in parts of the hip height.
local function plant(pose: Pose): number
    local left = reach(pose, "LeftHip", "LeftKnee", "LeftAnkle")
    local right = reach(pose, "RightHip", "RightKnee", "RightAnkle")
    return 1 - math.max(left, right)
end

local function seconds(name: string): number
    local clip = CLIPS[name]
    return clip[#clip].at
end

-- Writes the pose `age` seconds into the move into `out` and returns how far the body sinks. The last pose holds.
local function sample(out: Pose, name: string, age: number): number
    local from: { [string]: Angles }, startAt = {}, 0
    local to, part = from, 1
    for _, current in CLIPS[name] do
        to = current.pose
        if age < current.at then
            part = ease(current.ease, math.max(age - startAt, 0) / (current.at - startAt))
            break
        end
        from, startAt = current.pose, current.at
    end
    for _, joint in JOINTS do
        local a, b, target = from[joint] or ZERO, to[joint] or ZERO, out[joint]
        target.pitch = MotionMath.mix(a[1], b[1], part)
        target.yaw = MotionMath.mix(a[2], b[2], part)
        target.roll = MotionMath.mix(a[3], b[3], part)
    end
    return plant(out)
end

-- Which way to fall. `awayX` and `awayZ` point from the attacker to the player. Without them the body falls backwards.
local function fall(awayX: number, awayZ: number, lookX: number, lookZ: number): string
    local along = awayX * lookX + awayZ * lookZ
    local side = awayZ * lookX - awayX * lookZ
    if math.abs(side) > math.abs(along) then
        return if side > 0 then "Right" else "Left"
    end
    return if along > 0 then "Front" else "Back"
end

return table.freeze({ new = new, plant = plant, seconds = seconds, sample = sample, fall = fall })
