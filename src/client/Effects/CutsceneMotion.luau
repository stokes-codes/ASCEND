--!strict
-- Procedural cutscene poses: Sanctuary Keeper, Floor 1 gate / Stalker reveal, and the four realm-boss intros.
-- Plain numbers, no Roblox instances. CutsceneAnimator puts them on Motor6D.Transform, Weld.C1 and the camera.
-- Every beat is short and skippable. Skip or completion writes a clean rest into the reused frame tables.
local MotionMath = require("./MotionMath")

-- Matches StalkerMotion rise: 0.6 s, 3.4 studs down, 25 degrees of forward pitch.
local STALKER_RISE_DEPTH = 3.4
local STALKER_RISE_PITCH = 25
local MAX_SECONDS = 3

export type SequenceId =
    "SanctuaryKeeper"
    | "Floor1Gate"
    | "Cinderlock"
    | "Glasscrown"
    | "Riftmason"
    | "Uncrowned"
export type Phase = "Idle" | "Playing" | "Skipped" | "Complete"
export type Joint = { pitch: number, yaw: number, roll: number }
export type Body = {
    Root: Joint,
    Waist: Joint,
    Neck: Joint,
    LeftShoulder: Joint,
    RightShoulder: Joint,
    LeftHip: Joint,
    RightHip: Joint,
    rise: number,
    drop: number,
    head: number,
    headYaw: number,
    headRoll: number,
    dim: number,
}
export type Camera = {
    dolly: number,
    lift: number,
    truck: number,
    pitch: number,
    yaw: number,
    roll: number,
    fov: number,
    shake: number,
}
export type Prop = { gate: number, lantern: number }
export type Frame = {
    sequence: string,
    beat: string,
    age: number,
    duration: number,
    playing: boolean,
    skipped: boolean,
    complete: boolean,
    player: Body,
    actor: Body,
    camera: Camera,
    prop: Prop,
}
export type Copy = { title: string, speaker: string, line: string }
export type State = {
    sequence: string,
    phase: Phase,
    age: number,
    duration: number,
    frame: Frame,
}

type Key = {
    t: number,
    beat: string,
    player: Body,
    actor: Body,
    camera: Camera,
    prop: Prop,
}
type Sequence = {
    id: SequenceId,
    duration: number,
    copy: Copy,
    keys: { Key },
}

local JOINTS = { "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder", "LeftHip", "RightHip" }

local function joint(pitch: number?, yaw: number?, roll: number?): Joint
    return { pitch = pitch or 0, yaw = yaw or 0, roll = roll or 0 }
end

local function body(spec: {
    Root: Joint?,
    Waist: Joint?,
    Neck: Joint?,
    LeftShoulder: Joint?,
    RightShoulder: Joint?,
    LeftHip: Joint?,
    RightHip: Joint?,
    rise: number?,
    drop: number?,
    head: number?,
    headYaw: number?,
    headRoll: number?,
    dim: number?,
}?): Body
    local from: any = spec or {}
    return {
        Root = from.Root or joint(),
        Waist = from.Waist or joint(),
        Neck = from.Neck or joint(),
        LeftShoulder = from.LeftShoulder or joint(),
        RightShoulder = from.RightShoulder or joint(),
        LeftHip = from.LeftHip or joint(),
        RightHip = from.RightHip or joint(),
        rise = from.rise or 0,
        drop = from.drop or 0,
        head = from.head or 0,
        headYaw = from.headYaw or 0,
        headRoll = from.headRoll or 0,
        dim = from.dim or 0,
    }
end

local function camera(spec: {
    dolly: number?,
    lift: number?,
    truck: number?,
    pitch: number?,
    yaw: number?,
    roll: number?,
    fov: number?,
    shake: number?,
}?): Camera
    local from: any = spec or {}
    return {
        dolly = from.dolly or 0,
        lift = from.lift or 0,
        truck = from.truck or 0,
        pitch = from.pitch or 0,
        yaw = from.yaw or 0,
        roll = from.roll or 0,
        fov = from.fov or 0,
        shake = from.shake or 0,
    }
end

local function prop(gate: number?, lantern: number?): Prop
    return { gate = gate or 0, lantern = lantern or 0 }
end

local function writeJoint(target: Joint, pitch: number, yaw: number, roll: number)
    target.pitch = pitch
    target.yaw = yaw
    target.roll = roll
end

local function clearJoint(target: Joint)
    writeJoint(target, 0, 0, 0)
end

local function clearBody(target: Body)
    for _, name in JOINTS do
        clearJoint((target :: any)[name])
    end
    target.rise = 0
    target.drop = 0
    target.head = 0
    target.headYaw = 0
    target.headRoll = 0
    target.dim = 0
end

local function clearCamera(target: Camera)
    target.dolly = 0
    target.lift = 0
    target.truck = 0
    target.pitch = 0
    target.yaw = 0
    target.roll = 0
    target.fov = 0
    target.shake = 0
end

local function restFrame(frame: Frame)
    frame.sequence = ""
    frame.beat = "Rest"
    frame.age = 0
    frame.duration = 0
    frame.playing = false
    frame.skipped = false
    frame.complete = false
    clearBody(frame.player)
    clearBody(frame.actor)
    clearCamera(frame.camera)
    frame.prop.gate = 0
    frame.prop.lantern = 0
end

local function mixJoint(target: Joint, from: Joint, to: Joint, part: number, scale: number)
    writeJoint(
        target,
        MotionMath.mix(from.pitch, to.pitch, part) * scale,
        MotionMath.mix(from.yaw, to.yaw, part) * scale,
        MotionMath.mix(from.roll, to.roll, part) * scale
    )
end

local function mixBody(target: Body, from: Body, to: Body, part: number, scale: number)
    for _, name in JOINTS do
        mixJoint((target :: any)[name], (from :: any)[name], (to :: any)[name], part, scale)
    end
    target.rise = MotionMath.mix(from.rise, to.rise, part) * scale
    target.drop = MotionMath.mix(from.drop, to.drop, part) * scale
    target.head = MotionMath.mix(from.head, to.head, part) * scale
    target.headYaw = MotionMath.mix(from.headYaw, to.headYaw, part) * scale
    target.headRoll = MotionMath.mix(from.headRoll, to.headRoll, part) * scale
    -- Dim stays readable: reduced motion still hides then reveals the silhouette.
    target.dim = MotionMath.mix(from.dim, to.dim, part)
end

local function mixCamera(target: Camera, from: Camera, to: Camera, part: number, reduced: boolean)
    local scale = if reduced then 0.5 else 1
    target.dolly = MotionMath.mix(from.dolly, to.dolly, part) * scale
    target.lift = MotionMath.mix(from.lift, to.lift, part) * scale
    target.truck = MotionMath.mix(from.truck, to.truck, part) * scale
    target.pitch = MotionMath.mix(from.pitch, to.pitch, part) * scale
    target.yaw = MotionMath.mix(from.yaw, to.yaw, part) * scale
    -- Reduced motion cuts dutch roll and shake, and keeps the remaining framing readable.
    target.roll = if reduced then 0 else MotionMath.mix(from.roll, to.roll, part)
    target.fov = MotionMath.mix(from.fov, to.fov, part) * scale
    target.shake = if reduced then 0 else MotionMath.mix(from.shake, to.shake, part)
end

local function mixProp(target: Prop, from: Prop, to: Prop, part: number)
    target.gate = MotionMath.mix(from.gate, to.gate, part)
    target.lantern = MotionMath.mix(from.lantern, to.lantern, part)
end

local function key(
    t: number,
    beat: string,
    player: Body,
    actor: Body,
    cam: Camera,
    extras: Prop?
): Key
    return { t = t, beat = beat, player = player, actor = actor, camera = cam, prop = extras or prop() }
end

-- Hooded lantern Keeper. No face, no combat pose. Lantern is Sanctuary light.
local SANCTUARY: Sequence = {
    id = "SanctuaryKeeper",
    duration = 2.8,
    copy = { title = "The Keeper", speaker = "Keeper", line = "The gate opens for the bound." },
    keys = {
        key(
            0,
            "Rest",
            body({ Neck = joint(4, -8, 0), Waist = joint(0, -6, 0) }),
            body({
                RightShoulder = joint(18, 8, 6),
                LeftShoulder = joint(8, -6, -4),
                Neck = joint(-4, 0, 0),
                Waist = joint(-2, 0, 0),
            }),
            camera({ dolly = 1.2, lift = 0.4, pitch = 4, yaw = -8 }),
            prop(0, 0.35)
        ),
        key(
            0.4,
            "Raise",
            body({ Neck = joint(8, -4, 0), Waist = joint(2, -4, 0), Root = joint(0, -4, 0) }),
            body({
                RightShoulder = joint(92, 6, 10),
                LeftShoulder = joint(12, -8, -6),
                Neck = joint(6, 4, 0),
                Waist = joint(4, 2, 0),
                Root = joint(0, 2, 0),
            }),
            camera({ dolly = 1.8, lift = 0.9, pitch = 8, yaw = -4, fov = -2 }),
            prop(0, 1)
        ),
        key(
            1.2,
            "Gesture",
            body({
                Neck = joint(6, 22, 0),
                Waist = joint(2, 28, 0),
                Root = joint(0, 32, 0),
                LeftShoulder = joint(10, -8, -4),
                RightShoulder = joint(8, 6, 4),
            }),
            body({
                RightShoulder = joint(78, 4, 8),
                LeftShoulder = joint(42, -38, -12),
                Neck = joint(4, 18, 0),
                Waist = joint(2, 16, 0),
                Root = joint(0, 10, 0),
            }),
            camera({ dolly = 2.4, lift = 0.6, truck = 0.8, pitch = 3, yaw = 14 }),
            prop(0.15, 0.9)
        ),
        key(
            2.0,
            "Steady",
            body({
                Neck = joint(2, 10, 0),
                Waist = joint(-4, 12, 0),
                Root = joint(-3, 14, 0),
                LeftHip = joint(-10, 0, -4),
                RightHip = joint(-10, 0, 4),
                LeftShoulder = joint(16, -10, -4),
                RightShoulder = joint(14, 8, 4),
            }),
            body({
                RightShoulder = joint(70, 2, 6),
                LeftShoulder = joint(28, -22, -8),
                Neck = joint(2, 10, 0),
                Waist = joint(0, 8, 0),
            }),
            camera({ dolly = 1.6, lift = 0.3, pitch = 2, yaw = 8 }),
            prop(0.2, 0.75)
        ),
        key(
            2.8,
            "Steady",
            body({
                Neck = joint(0, 6, 0),
                Waist = joint(-2, 8, 0),
                Root = joint(-2, 8, 0),
                LeftHip = joint(-6, 0, -2),
                RightHip = joint(-6, 0, 2),
                LeftShoulder = joint(12, -8, -2),
                RightShoulder = joint(10, 6, 2),
            }),
            body({
                RightShoulder = joint(64, 0, 4),
                LeftShoulder = joint(18, -12, -4),
                Neck = joint(0, 6, 0),
            }),
            camera({ dolly = 0.8, lift = 0.15, yaw = 4 }),
            prop(0.2, 0.7)
        ),
    },
}

-- Floor 1: south gate, combat-ready plant, Stalker rise matching StalkerMotion, then a head-snap reveal.
local FLOOR1: Sequence = {
    id = "Floor1Gate",
    duration = 3,
    copy = { title = "Cinder Landing", speaker = "", line = "The gate takes the spark." },
    keys = {
        key(
            0,
            "Gate",
            body({ Neck = joint(6, 0, 0), Waist = joint(2, 0, 0) }),
            body({ rise = -STALKER_RISE_DEPTH, drop = 0.2, head = -STALKER_RISE_PITCH, dim = 1 }),
            camera({ dolly = 0.6, lift = 0.2, pitch = 2 }),
            prop(0, 0)
        ),
        key(
            0.8,
            "Gate",
            body({
                Neck = joint(8, 4, 0),
                Waist = joint(4, 2, 0),
                Root = joint(2, 0, 0),
                LeftShoulder = joint(8, -6, 0),
                RightShoulder = joint(8, 6, 0),
            }),
            body({ rise = -STALKER_RISE_DEPTH, drop = 0.15, head = -STALKER_RISE_PITCH, dim = 0.85 }),
            camera({ dolly = 2.6, lift = 0.35, pitch = 4, fov = -3 }),
            prop(1, 0)
        ),
        key(
            1.55,
            "Plant",
            body({
                Neck = joint(-2, 0, 0),
                Waist = joint(-8, -6, 0),
                Root = joint(-6, 0, 0),
                LeftHip = joint(-16, 0, -6),
                RightHip = joint(-14, 0, 6),
                LeftShoulder = joint(26, -8, -4),
                RightShoulder = joint(20, 8, 4),
            }),
            body({
                rise = -STALKER_RISE_DEPTH * 0.45,
                drop = 0.35,
                head = -12,
                LeftShoulder = joint(-8, 10, 6),
                RightShoulder = joint(-6, -12, -8),
                dim = 0.4,
            }),
            camera({ dolly = 1.8, lift = -0.2, pitch = -3, yaw = 4 }),
            prop(1, 0)
        ),
        key(
            2.25,
            "Rise",
            body({
                Neck = joint(0, -4, 0),
                Waist = joint(-6, -4, 0),
                Root = joint(-5, 0, 0),
                LeftHip = joint(-14, 0, -5),
                RightHip = joint(-12, 0, 5),
                LeftShoulder = joint(24, -8, -4),
                RightShoulder = joint(18, 8, 4),
            }),
            body({
                rise = 0,
                drop = 0.1,
                head = -10,
                headYaw = 0,
                Waist = joint(-7, 0, 0),
                LeftShoulder = joint(-4, 8, 4),
                RightShoulder = joint(-2, -10, -6),
                dim = 0.12,
            }),
            camera({ dolly = 2.2, lift = 0.1, pitch = 1, yaw = -6 }),
            prop(1, 0)
        ),
        key(
            2.55,
            "Snap",
            body({
                Neck = joint(2, -10, 0),
                Waist = joint(-6, -6, 0),
                Root = joint(-5, 0, 0),
                LeftHip = joint(-14, 0, -5),
                RightHip = joint(-12, 0, 5),
                LeftShoulder = joint(26, -10, -4),
                RightShoulder = joint(20, 10, 4),
            }),
            body({
                rise = 0,
                drop = 0,
                head = 8,
                headYaw = 32,
                headRoll = -8,
                Waist = joint(-4, 10, 0),
                Neck = joint(6, 18, -4),
                LeftShoulder = joint(6, 14, 8),
                RightShoulder = joint(10, -16, -10),
                dim = 0,
            }),
            camera({ dolly = 2.8, lift = 0.25, pitch = 3, yaw = -10, shake = 0.18 }),
            prop(1, 0)
        ),
        key(
            3,
            "Snap",
            body({
                Neck = joint(0, -4, 0),
                Waist = joint(-5, -4, 0),
                Root = joint(-4, 0, 0),
                LeftHip = joint(-12, 0, -4),
                RightHip = joint(-10, 0, 4),
                LeftShoulder = joint(22, -8, -2),
                RightShoulder = joint(18, 8, 2),
            }),
            body({
                rise = 0,
                head = 5,
                headYaw = 8,
                Waist = joint(-4, 4, 0),
                LeftShoulder = joint(4, 8, 4),
                RightShoulder = joint(6, -10, -6),
                dim = 0,
            }),
            camera({ dolly = 1.4, lift = 0.1, yaw = -4 }),
            prop(1, 0)
        ),
    },
}

-- Floor 25. Heavy chained ember lock. Low-angle sweep. Not named on Floors 1-5.
local CINDERLOCK: Sequence = {
    id = "Cinderlock",
    duration = 3,
    copy = { title = "Cinderlock", speaker = "", line = "The lock still wants a dodge." },
    keys = {
        key(
            0,
            "Presence",
            body({ Neck = joint(8, 0, 0), Waist = joint(2, 0, 0) }),
            body({
                drop = 0.15,
                Waist = joint(-6, 0, 0),
                Neck = joint(-8, 0, 0),
                LeftShoulder = joint(-12, 18, 10),
                RightShoulder = joint(-12, -18, -10),
                LeftHip = joint(-8, 0, -8),
                RightHip = joint(-8, 0, 8),
            }),
            camera({ dolly = 1.4, lift = -1.6, pitch = 14, fov = 2 }),
            prop()
        ),
        key(
            0.7,
            "Stomp",
            body({
                Neck = joint(4, 0, 0),
                Waist = joint(-6, 0, 0),
                Root = joint(-8, 0, 0),
                LeftHip = joint(-12, 0, -6),
                RightHip = joint(-10, 0, 6),
            }),
            body({
                drop = 0.85,
                rise = -0.2,
                Waist = joint(-18, 0, 4),
                Neck = joint(-10, 0, 0),
                Root = joint(-10, 0, 0),
                LeftShoulder = joint(-20, 22, 14),
                RightShoulder = joint(28, -8, -6),
                LeftHip = joint(-18, 0, -10),
                RightHip = joint(-6, 0, 8),
            }),
            camera({ dolly = 2.0, lift = -2.1, pitch = 18, shake = 0.55, fov = 3 }),
            prop()
        ),
        key(
            1.5,
            "LockBreak",
            body({ Neck = joint(6, -4, 0), Waist = joint(-4, -4, 0), Root = joint(-4, 0, 0) }),
            body({
                drop = 0.35,
                Waist = joint(8, -12, -6),
                Neck = joint(10, -8, 0),
                Root = joint(4, -6, 0),
                LeftShoulder = joint(36, 42, 18),
                RightShoulder = joint(48, -28, -12),
                LeftHip = joint(-10, 0, -12),
                RightHip = joint(-8, 0, 10),
            }),
            camera({ dolly = 2.4, lift = -1.8, truck = -0.6, pitch = 16, yaw = 8, roll = -4 }),
            prop()
        ),
        key(
            2.2,
            "Sweep",
            body({ Neck = joint(8, 6, 0), Waist = joint(-2, 4, 0) }),
            body({
                drop = 0.2,
                Waist = joint(4, 8, 0),
                Neck = joint(6, 6, 0),
                LeftShoulder = joint(22, 28, 12),
                RightShoulder = joint(30, -20, -8),
                LeftHip = joint(-8, 0, -8),
                RightHip = joint(-8, 0, 8),
            }),
            camera({ dolly = 2.8, lift = -1.4, truck = 1.4, pitch = 12, yaw = -16, roll = 3, shake = 0.12 }),
            prop()
        ),
        key(
            3,
            "Sweep",
            body({ Neck = joint(4, 2, 0), Waist = joint(-2, 2, 0) }),
            body({
                drop = 0.12,
                Waist = joint(2, 4, 0),
                LeftShoulder = joint(16, 20, 8),
                RightShoulder = joint(20, -14, -6),
            }),
            camera({ dolly = 1.6, lift = -0.8, pitch = 8, yaw = -6 }),
            prop()
        ),
    },
}

-- Floor 50. Levitating crystalline sovereign. Crown tilt, then a high-contrast camera rise.
local GLASSCROWN: Sequence = {
    id = "Glasscrown",
    duration = 3,
    copy = { title = "Glasscrown", speaker = "", line = "Trust the tell, not the face." },
    keys = {
        key(
            0,
            "Poise",
            body({ Neck = joint(10, 0, 0) }),
            body({
                rise = 1.1,
                Waist = joint(6, 0, 0),
                Neck = joint(8, 0, 0),
                LeftShoulder = joint(18, 24, -8),
                RightShoulder = joint(18, -24, 8),
            }),
            camera({ dolly = 1.2, lift = 0.4, pitch = 6 }),
            prop()
        ),
        key(
            0.75,
            "CrownTilt",
            body({ Neck = joint(12, 4, 0), Waist = joint(2, 2, 0) }),
            body({
                rise = 1.6,
                Waist = joint(8, 6, 4),
                Neck = joint(4, 10, 16),
                head = 2,
                headRoll = 18,
                LeftShoulder = joint(22, 28, -10),
                RightShoulder = joint(26, -18, 12),
            }),
            camera({ dolly = 1.8, lift = 1.1, pitch = 10, yaw = 6, fov = -4 }),
            prop()
        ),
        key(
            1.55,
            "Rise",
            body({ Neck = joint(16, 0, 0), Waist = joint(4, 0, 0) }),
            body({
                rise = 2.2,
                Waist = joint(10, 0, 0),
                Neck = joint(12, 0, 8),
                headRoll = 10,
                LeftShoulder = joint(34, 36, -14),
                RightShoulder = joint(34, -36, 14),
            }),
            camera({ dolly = 2.2, lift = 2.4, pitch = 16, fov = -6 }),
            prop()
        ),
        key(
            2.3,
            "Hold",
            body({ Neck = joint(12, 0, 0), Waist = joint(2, 0, 0) }),
            body({
                rise = 2.0,
                Waist = joint(8, 0, 0),
                Neck = joint(10, 0, 4),
                LeftShoulder = joint(28, 30, -10),
                RightShoulder = joint(28, -30, 10),
            }),
            camera({ dolly = 2.0, lift = 2.6, pitch = 14, fov = -5 }),
            prop()
        ),
        key(
            3,
            "Hold",
            body({ Neck = joint(8, 0, 0) }),
            body({
                rise = 1.7,
                Waist = joint(6, 0, 0),
                Neck = joint(8, 0, 0),
                LeftShoulder = joint(22, 24, -8),
                RightShoulder = joint(22, -24, 8),
            }),
            camera({ dolly = 1.2, lift = 1.6, pitch = 8 }),
            prop()
        ),
    },
}

-- Floor 75. Fractured gravity, stone-shaping stance, rift-tear arm spread, dutch-angle beat.
local RIFTMASON: Sequence = {
    id = "Riftmason",
    duration = 3,
    copy = { title = "Riftmason", speaker = "", line = "The floor will not stay loyal." },
    keys = {
        key(
            0,
            "Stance",
            body({ Neck = joint(4, 6, 0), Waist = joint(-2, 4, 0) }),
            body({
                drop = 0.25,
                Waist = joint(-10, 8, 6),
                Neck = joint(-6, 4, 4),
                Root = joint(-4, 6, 4),
                LeftShoulder = joint(8, 16, 10),
                RightShoulder = joint(4, -12, -8),
                LeftHip = joint(-10, 0, -8),
                RightHip = joint(-6, 0, 10),
            }),
            camera({ dolly = 1.3, lift = -0.3, pitch = 4, roll = 4 }),
            prop()
        ),
        key(
            0.8,
            "Spread",
            body({ Neck = joint(6, 8, 2), Waist = joint(-4, 6, 2) }),
            body({
                drop = 0.4,
                rise = 0.15,
                Waist = joint(-6, 4, 8),
                Neck = joint(-2, 0, 6),
                LeftShoulder = joint(20, 62, 22),
                RightShoulder = joint(18, -64, -24),
                LeftHip = joint(-12, 0, -14),
                RightHip = joint(-8, 0, 16),
            }),
            camera({ dolly = 1.8, lift = 0.2, pitch = 2, yaw = 6, roll = 8 }),
            prop()
        ),
        key(
            1.6,
            "Dutch",
            body({ Neck = joint(4, 10, 6), Waist = joint(-2, 8, 4), Root = joint(0, 4, 3) }),
            body({
                drop = 0.2,
                rise = 0.35,
                Waist = joint(4, -6, 10),
                Neck = joint(6, -8, 8),
                LeftShoulder = joint(28, 78, 28),
                RightShoulder = joint(26, -80, -30),
                LeftHip = joint(-8, 0, -16),
                RightHip = joint(-10, 0, 18),
            }),
            camera({ dolly = 2.2, lift = 0.5, truck = -0.8, pitch = 6, yaw = -8, roll = 14, shake = 0.2 }),
            prop()
        ),
        key(
            2.3,
            "Hold",
            body({ Neck = joint(2, 6, 3), Waist = joint(-2, 4, 2) }),
            body({
                drop = 0.15,
                rise = 0.2,
                Waist = joint(2, -4, 6),
                LeftShoulder = joint(22, 64, 20),
                RightShoulder = joint(20, -66, -22),
            }),
            camera({ dolly = 1.8, lift = 0.3, pitch = 4, yaw = -4, roll = 10 }),
            prop()
        ),
        key(
            3,
            "Hold",
            body({ Neck = joint(0, 2, 0) }),
            body({
                rise = 0.1,
                LeftShoulder = joint(14, 40, 12),
                RightShoulder = joint(12, -42, -14),
            }),
            camera({ dolly = 1.0, lift = 0.15, roll = 4 }),
            prop()
        ),
    },
}

-- Floor 100. Silent sovereign. Slow descent, blade-or-hand raise, summit framing.
-- Explicit lid language is allowed here; earlier sequences never carry it.
local UNCROWNED: Sequence = {
    id = "Uncrowned",
    duration = 3,
    copy = { title = "The Uncrowned", speaker = "", line = "The crown sits on a lid." },
    keys = {
        key(
            0,
            "Silence",
            body({ Neck = joint(14, 0, 0), Waist = joint(4, 0, 0) }),
            body({
                rise = 2.8,
                Waist = joint(8, 0, 0),
                Neck = joint(6, 0, 0),
                LeftShoulder = joint(10, 12, -4),
                RightShoulder = joint(10, -12, 4),
            }),
            camera({ dolly = 1.0, lift = 2.2, pitch = 18, fov = -2 }),
            prop()
        ),
        key(
            0.7,
            "Descent",
            body({ Neck = joint(12, 0, 0), Waist = joint(2, 0, 0) }),
            body({
                rise = 1.6,
                drop = 0.1,
                Waist = joint(6, 0, 0),
                Neck = joint(4, 0, 0),
                LeftShoulder = joint(14, 14, -6),
                RightShoulder = joint(22, -8, 6),
            }),
            camera({ dolly = 1.6, lift = 1.8, pitch = 16, fov = -3 }),
            prop()
        ),
        key(
            1.55,
            "Raise",
            body({
                Neck = joint(10, -4, 0),
                Waist = joint(-2, -2, 0),
                LeftShoulder = joint(12, -8, 0),
                RightShoulder = joint(10, 6, 0),
            }),
            body({
                rise = 0.45,
                Waist = joint(4, -6, 0),
                Neck = joint(8, -4, 0),
                LeftShoulder = joint(18, 16, -8),
                RightShoulder = joint(118, -10, 8),
            }),
            camera({ dolly = 2.2, lift = 1.4, pitch = 12, yaw = 6, fov = -5 }),
            prop()
        ),
        key(
            2.25,
            "Summit",
            body({ Neck = joint(18, 0, 0), Waist = joint(4, 0, 0) }),
            body({
                rise = 0.1,
                Waist = joint(6, 0, 0),
                Neck = joint(10, 0, 0),
                LeftShoulder = joint(16, 14, -6),
                RightShoulder = joint(132, -6, 6),
            }),
            camera({ dolly = 2.6, lift = 2.8, pitch = 22, fov = -7 }),
            prop()
        ),
        key(
            3,
            "Summit",
            body({ Neck = joint(12, 0, 0), Waist = joint(2, 0, 0) }),
            body({
                rise = 0,
                Waist = joint(4, 0, 0),
                Neck = joint(8, 0, 0),
                RightShoulder = joint(96, -4, 4),
                LeftShoulder = joint(12, 10, -4),
            }),
            camera({ dolly = 1.6, lift = 2.0, pitch = 16 }),
            prop()
        ),
    },
}

local SEQUENCES: { [SequenceId]: Sequence } = {
    SanctuaryKeeper = SANCTUARY,
    Floor1Gate = FLOOR1,
    Cinderlock = CINDERLOCK,
    Glasscrown = GLASSCROWN,
    Riftmason = RIFTMASON,
    Uncrowned = UNCROWNED,
}

local IDS: { SequenceId } = {
    "SanctuaryKeeper",
    "Floor1Gate",
    "Cinderlock",
    "Glasscrown",
    "Riftmason",
    "Uncrowned",
}

local function isSequence(id: any): boolean
    return type(id) == "string" and (SEQUENCES :: any)[id] ~= nil
end

local function sequenceOf(id: string): Sequence
    return (SEQUENCES :: any)[id]
end

local function newFrame(): Frame
    local frame: Frame = {
        sequence = "",
        beat = "Rest",
        age = 0,
        duration = 0,
        playing = false,
        skipped = false,
        complete = false,
        player = body(),
        actor = body(),
        camera = camera(),
        prop = prop(),
    }
    return frame
end

local function new(): State
    return {
        sequence = "",
        phase = "Idle",
        age = 0,
        duration = 0,
        frame = newFrame(),
    }
end

local function rest(state: State)
    state.sequence = ""
    state.phase = "Idle"
    state.age = 0
    state.duration = 0
    restFrame(state.frame)
end

local function play(state: State, id: SequenceId): boolean
    if not isSequence(id) then
        return false
    end
    local sequence = sequenceOf(id)
    state.sequence = id
    state.phase = "Playing"
    state.age = 0
    state.duration = sequence.duration
    local frame = state.frame
    restFrame(frame)
    frame.sequence = id
    frame.duration = sequence.duration
    frame.playing = true
    frame.beat = sequence.keys[1].beat
    mixBody(frame.player, sequence.keys[1].player, sequence.keys[1].player, 1, 1)
    mixBody(frame.actor, sequence.keys[1].actor, sequence.keys[1].actor, 1, 1)
    mixCamera(frame.camera, sequence.keys[1].camera, sequence.keys[1].camera, 1, false)
    mixProp(frame.prop, sequence.keys[1].prop, sequence.keys[1].prop, 1)
    return true
end

local function finish(state: State, skipped: boolean)
    local sequence = state.sequence
    restFrame(state.frame)
    state.frame.sequence = sequence
    state.frame.skipped = skipped
    state.frame.complete = not skipped
    state.frame.beat = if skipped then "Skipped" else "Complete"
    state.phase = if skipped then "Skipped" else "Complete"
    state.age = if skipped then state.age else state.duration
end

local function skip(state: State)
    if state.phase ~= "Playing" then
        if state.phase == "Idle" then
            rest(state)
        end
        return
    end
    finish(state, true)
end

local function cancel(state: State)
    skip(state)
    rest(state)
end

local function findSpan(keys: { Key }, age: number): (Key, Key, number)
    local last = keys[#keys]
    if age <= keys[1].t then
        return keys[1], keys[1], 0
    end
    if age >= last.t then
        return last, last, 1
    end
    for index = 1, #keys - 1 do
        local from = keys[index]
        local to = keys[index + 1]
        if age <= to.t then
            local span = math.max(to.t - from.t, 1e-6)
            return from, to, (age - from.t) / span
        end
    end
    return last, last, 1
end

local function sample(state: State, reduced: boolean)
    local id = state.sequence
    if id == "" or state.phase ~= "Playing" then
        return
    end
    local sequence = sequenceOf(id)
    local from, to, raw = findSpan(sequence.keys, state.age)
    local part = MotionMath.smooth(raw)
    local scale = if reduced then 0.5 else 1
    local frame = state.frame
    frame.sequence = id
    frame.beat = if raw < 1 then from.beat else to.beat
    frame.age = state.age
    frame.duration = sequence.duration
    frame.playing = true
    frame.skipped = false
    frame.complete = false
    mixBody(frame.player, from.player, to.player, part, scale)
    mixBody(frame.actor, from.actor, to.actor, part, scale)
    mixCamera(frame.camera, from.camera, to.camera, part, reduced)
    mixProp(frame.prop, from.prop, to.prop, part)
end

local function step(state: State, deltaTime: number, reduced: boolean): Frame
    local dt = if type(deltaTime) == "number" and deltaTime == deltaTime then math.max(0, deltaTime) else 0
    if state.phase == "Playing" then
        state.age += dt
        if state.age + 1e-6 >= state.duration then
            finish(state, false)
        else
            sample(state, reduced)
        end
    elseif state.phase == "Skipped" or state.phase == "Complete" then
        -- Hold a clean rest. Leftover pose never survives skip or completion.
        local skipped = state.phase == "Skipped"
        local sequence = state.frame.sequence
        restFrame(state.frame)
        state.frame.sequence = sequence
        state.frame.skipped = skipped
        state.frame.complete = not skipped
        state.frame.beat = if skipped then "Skipped" else "Complete"
    else
        restFrame(state.frame)
    end
    return state.frame
end

local function duration(id: SequenceId): number
    if not isSequence(id) then
        return 0
    end
    return sequenceOf(id).duration
end

local function beats(id: SequenceId): { string }
    local names: { string } = {}
    if not isSequence(id) then
        return names
    end
    local seen: { [string]: boolean } = {}
    for _, item in sequenceOf(id).keys do
        if not seen[item.beat] then
            seen[item.beat] = true
            table.insert(names, item.beat)
        end
    end
    return names
end

local function copyOf(id: SequenceId): Copy?
    if not isSequence(id) then
        return nil
    end
    return sequenceOf(id).copy
end

local function ids(): { SequenceId }
    return IDS
end

return table.freeze({
    new = new,
    play = play,
    step = step,
    skip = skip,
    cancel = cancel,
    rest = rest,
    duration = duration,
    beats = beats,
    copy = copyOf,
    ids = ids,
    isSequence = isSequence,
    MAX_SECONDS = MAX_SECONDS,
    STALKER_RISE_DEPTH = STALKER_RISE_DEPTH,
    STALKER_RISE_PITCH = STALKER_RISE_PITCH,
    JOINTS = table.freeze(JOINTS),
})
