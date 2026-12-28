--!strict
-- Client-only poses for the locked Skill2, Skill3 and Ultimate slots. Plain angles in degrees, no Roblox instances.
-- Presentation times live here: they do not change server combat clocks, tells or authority.
-- Pitch 90 points an arm forward. Positive yaw turns left. A negative Waist pitch leans forward.
local MotionMath = require("./MotionMath")

export type Joint = { pitch: number, yaw: number, roll: number }
export type Pose = { [string]: Joint }
export type PowerId = "Flame" | "Lightning" | "Frost"
export type ActionId = "Skill2" | "Skill3" | "Ultimate"
type Key = { at: number, pose: Pose }
type Clip = { seconds: number, keys: { Key } }

local JOINTS = { "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder" }
-- Share of the clip that a joint runs ahead of the arms. The arms carry the strike, so their timing stays as authored.
local LEAD: { [string]: number } = table.freeze({ Root = 0.03, Waist = 0.02, Neck = -0.02 } :: { [string]: number })
local LOCKED: { [string]: boolean } = table.freeze({
    Skill2 = true,
    Skill3 = true,
    Ultimate = true,
} :: { [string]: boolean })
local POWERS: { [string]: boolean } = table.freeze({
    Flame = true,
    Lightning = true,
    Frost = true,
} :: { [string]: boolean })

local function zero(): Joint
    return { pitch = 0, yaw = 0, roll = 0 }
end

local function joints(): Pose
    return {
        Root = zero(),
        Waist = zero(),
        Neck = zero(),
        LeftShoulder = zero(),
        RightShoulder = zero(),
    }
end

local function writeJoint(target: Joint, pitch: number, yaw: number, roll: number)
    target.pitch = pitch
    target.yaw = yaw
    target.roll = roll
end

local function clearPose(target: Pose)
    for _, joint in target do
        writeJoint(joint, 0, 0, 0)
    end
end

-- The turning speed at a beat. It flows through when the joint keeps going the same way and rests when it turns back,
-- so a limb never stops halfway and never swings past an authored beat.
local function flow(before: number, at: number, after: number, spanBefore: number, spanAfter: number): number
    local a, b = (at - before) / spanBefore, (after - at) / spanAfter
    if a * b <= 0 then
        return 0
    end
    local weightA, weightB = 2 * spanAfter + spanBefore, spanAfter + 2 * spanBefore
    return (weightA + weightB) / (weightA / a + weightB / b)
end

-- One smooth curve through every beat of one axis. `index` is the beat the segment ends on.
local function along(keys: { Key }, index: number, joint: string, axis: string, part: number): number
    local from, to = keys[index - 1], keys[index]
    local a, b = (from.pose[joint] :: any)[axis] :: number, (to.pose[joint] :: any)[axis] :: number
    local span = to.at - from.at
    local speedA, speedB = 0, 0
    local before, after = keys[index - 2], keys[index + 1]
    if before then
        speedA = flow((before.pose[joint] :: any)[axis], a, b, from.at - before.at, span)
    end
    if after then
        speedB = flow(a, b, (after.pose[joint] :: any)[axis], span, after.at - to.at)
    end
    local t = math.clamp((part - from.at) / span, 0, 1)
    local t2, t3 = t * t, t * t * t
    return (2 * t3 - 3 * t2 + 1) * a + (t3 - 2 * t2 + t) * span * speedA + (3 * t2 - 2 * t3) * b + (t3 - t2) * span * speedB
end

-- Rest, then the authored beats, then rest again so the clip hands the body back.
local function clip(seconds: number, keys: { Key }): Clip
    return { seconds = seconds, keys = keys }
end

local function key(at: number, pose: Pose): Key
    return { at = at, pose = pose }
end

local REST = joints()

-- Flame Skill2 — Hearthstep: drop, burst forward, recover. Distinct from Dodge, which throws the arms back.
local FLAME_SKILL2 = clip(0.56, {
    key(0, REST),
    key(0.22, {
        Root = { pitch = -10, yaw = 0, roll = 4 },
        Waist = { pitch = -22, yaw = -8, roll = 6 },
        Neck = { pitch = -8, yaw = 4, roll = -3 },
        LeftShoulder = { pitch = -18, yaw = -28, roll = -10 },
        RightShoulder = { pitch = 42, yaw = -48, roll = 12 },
    }),
    key(0.52, {
        Root = { pitch = -16, yaw = 0, roll = -3 },
        Waist = { pitch = -28, yaw = 10, roll = -4 },
        Neck = { pitch = 6, yaw = -6, roll = 2 },
        LeftShoulder = { pitch = 28, yaw = 36, roll = -14 },
        RightShoulder = { pitch = 118, yaw = 18, roll = 8 },
    }),
    key(0.78, {
        Root = { pitch = -6, yaw = 0, roll = 0 },
        Waist = { pitch = -12, yaw = 4, roll = 0 },
        Neck = { pitch = 2, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 16, yaw = 10, roll = -4 },
        RightShoulder = { pitch = 54, yaw = 8, roll = 4 },
    }),
    key(1, REST),
})

-- Flame Skill3 — Pyre Ring: both arms sweep a circle around the player.
local FLAME_SKILL3 = clip(0.72, {
    key(0, REST),
    key(0.28, {
        Root = { pitch = -4, yaw = 0, roll = 0 },
        Waist = { pitch = 8, yaw = -18, roll = 0 },
        Neck = { pitch = 4, yaw = 10, roll = 0 },
        LeftShoulder = { pitch = 70, yaw = 62, roll = -22 },
        RightShoulder = { pitch = 70, yaw = -62, roll = 22 },
    }),
    key(0.58, {
        Root = { pitch = -8, yaw = 0, roll = 0 },
        Waist = { pitch = -10, yaw = 22, roll = 0 },
        Neck = { pitch = -4, yaw = -8, roll = 0 },
        LeftShoulder = { pitch = 48, yaw = -70, roll = 18 },
        RightShoulder = { pitch = 48, yaw = 70, roll = -18 },
    }),
    key(0.82, {
        Root = { pitch = -2, yaw = 0, roll = 0 },
        Waist = { pitch = -4, yaw = 6, roll = 0 },
        Neck = { pitch = 0, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 24, yaw = -16, roll = 4 },
        RightShoulder = { pitch = 24, yaw = 16, roll = -4 },
    }),
    key(1, REST),
})

-- Flame Ultimate — Ashen Verdict: 1.0 s plant and raise, then a downward verdict strike.
local FLAME_ULTIMATE = clip(1.35, {
    key(0, REST),
    key(0.28, {
        Root = { pitch = -12, yaw = 0, roll = 0 },
        Waist = { pitch = -16, yaw = 0, roll = 0 },
        Neck = { pitch = 18, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 128, yaw = 24, roll = -12 },
        RightShoulder = { pitch = 142, yaw = -18, roll = 10 },
    }),
    key(0.74, {
        Root = { pitch = -14, yaw = 0, roll = 0 },
        Waist = { pitch = 12, yaw = -6, roll = 0 },
        Neck = { pitch = 26, yaw = 4, roll = 0 },
        LeftShoulder = { pitch = 156, yaw = 18, roll = -16 },
        RightShoulder = { pitch = 168, yaw = -12, roll = 14 },
    }),
    key(0.82, {
        Root = { pitch = -10, yaw = 0, roll = 0 },
        Waist = { pitch = -8, yaw = 2, roll = 0 },
        Neck = { pitch = 8, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 96, yaw = 22, roll = -12 },
        RightShoulder = { pitch = 104, yaw = -22, roll = 12 },
    }),
    key(0.90, {
        Root = { pitch = -6, yaw = 0, roll = 0 },
        Waist = { pitch = -26, yaw = 8, roll = 0 },
        Neck = { pitch = -10, yaw = -4, roll = 0 },
        LeftShoulder = { pitch = 36, yaw = 28, roll = -8 },
        RightShoulder = { pitch = 22, yaw = -34, roll = 10 },
    }),
    key(0.96, {
        Root = { pitch = -2, yaw = 0, roll = 0 },
        Waist = { pitch = -10, yaw = 3, roll = 0 },
        Neck = { pitch = -3, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 16, yaw = 10, roll = -3 },
        RightShoulder = { pitch = 12, yaw = -12, roll = 4 },
    }),
    key(1, REST),
})

-- Lightning Skill2 — Static Needle: draw a thin line back, then snap it forward.
local LIGHTNING_SKILL2 = clip(0.50, {
    key(0, REST),
    key(0.30, {
        Root = { pitch = 2, yaw = 0, roll = -6 },
        Waist = { pitch = 4, yaw = -28, roll = -8 },
        Neck = { pitch = 2, yaw = 16, roll = 4 },
        LeftShoulder = { pitch = 78, yaw = -18, roll = -6 },
        RightShoulder = { pitch = 64, yaw = -92, roll = 18 },
    }),
    key(0.46, {
        Root = { pitch = -1, yaw = 0, roll = -1 },
        Waist = { pitch = -3, yaw = -4, roll = -2 },
        Neck = { pitch = 0, yaw = 2, roll = 1 },
        LeftShoulder = { pitch = 58, yaw = 2, roll = -7 },
        RightShoulder = { pitch = 80, yaw = -28, roll = 6 },
    }),
    key(0.62, {
        Root = { pitch = -4, yaw = 0, roll = 3 },
        Waist = { pitch = -10, yaw = 18, roll = 4 },
        Neck = { pitch = -2, yaw = -10, roll = -2 },
        LeftShoulder = { pitch = 40, yaw = 22, roll = -8 },
        RightShoulder = { pitch = 96, yaw = 28, roll = -6 },
    }),
    key(0.82, {
        Root = { pitch = 0, yaw = 0, roll = 0 },
        Waist = { pitch = -4, yaw = 6, roll = 0 },
        Neck = { pitch = 0, yaw = -2, roll = 0 },
        LeftShoulder = { pitch = 18, yaw = 8, roll = 0 },
        RightShoulder = { pitch = 48, yaw = 10, roll = 0 },
    }),
    key(1, REST),
})

-- Lightning Skill3 — Chain Flash: clap a compact arc, then snap both hands open.
local LIGHTNING_SKILL3 = clip(0.64, {
    key(0, REST),
    key(0.26, {
        Root = { pitch = -2, yaw = 0, roll = 0 },
        Waist = { pitch = 6, yaw = 0, roll = 0 },
        Neck = { pitch = 4, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 88, yaw = -42, roll = 16 },
        RightShoulder = { pitch = 88, yaw = 42, roll = -16 },
    }),
    key(0.54, {
        Root = { pitch = -6, yaw = 0, roll = 0 },
        Waist = { pitch = -8, yaw = 12, roll = 0 },
        Neck = { pitch = -2, yaw = -6, roll = 0 },
        LeftShoulder = { pitch = 102, yaw = 54, roll = -20 },
        RightShoulder = { pitch = 102, yaw = -54, roll = 20 },
    }),
    key(0.80, {
        Root = { pitch = -2, yaw = 0, roll = 0 },
        Waist = { pitch = -2, yaw = 4, roll = 0 },
        Neck = { pitch = 0, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 36, yaw = 16, roll = -6 },
        RightShoulder = { pitch = 36, yaw = -16, roll = 6 },
    }),
    key(1, REST),
})

-- Lightning Ultimate — Stormstride: a short coil, then a charged upright stride. Not a Dodge dive.
local LIGHTNING_ULTIMATE = clip(0.55, {
    key(0, REST),
    key(0.32, {
        Root = { pitch = -8, yaw = 0, roll = 8 },
        Waist = { pitch = -14, yaw = -16, roll = 10 },
        Neck = { pitch = -4, yaw = 8, roll = -4 },
        LeftShoulder = { pitch = 22, yaw = -34, roll = -18 },
        RightShoulder = { pitch = 22, yaw = 34, roll = 18 },
    }),
    key(0.62, {
        Root = { pitch = 4, yaw = 0, roll = -4 },
        Waist = { pitch = 10, yaw = 8, roll = -6 },
        Neck = { pitch = 8, yaw = -4, roll = 2 },
        LeftShoulder = { pitch = 58, yaw = 26, roll = -10 },
        RightShoulder = { pitch = 72, yaw = -22, roll = 12 },
    }),
    key(0.84, {
        Root = { pitch = 2, yaw = 0, roll = 0 },
        Waist = { pitch = 4, yaw = 2, roll = 0 },
        Neck = { pitch = 4, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 28, yaw = 10, roll = -4 },
        RightShoulder = { pitch = 34, yaw = -8, roll = 4 },
    }),
    key(1, REST),
})

-- Frost Skill2 — Rime Field: plant and press a lattice into the ground.
local FROST_SKILL2 = clip(0.68, {
    key(0, REST),
    key(0.30, {
        Root = { pitch = -14, yaw = 0, roll = 0 },
        Waist = { pitch = -24, yaw = 0, roll = 0 },
        Neck = { pitch = -16, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 18, yaw = -20, roll = -8 },
        RightShoulder = { pitch = 18, yaw = 20, roll = 8 },
    }),
    key(0.58, {
        Root = { pitch = -18, yaw = 0, roll = 0 },
        Waist = { pitch = -30, yaw = 8, roll = 0 },
        Neck = { pitch = -12, yaw = -4, roll = 0 },
        LeftShoulder = { pitch = 8, yaw = -48, roll = 14 },
        RightShoulder = { pitch = 8, yaw = 48, roll = -14 },
    }),
    key(0.82, {
        Root = { pitch = -6, yaw = 0, roll = 0 },
        Waist = { pitch = -10, yaw = 2, roll = 0 },
        Neck = { pitch = -4, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 14, yaw = -12, roll = 4 },
        RightShoulder = { pitch = 14, yaw = 12, roll = -4 },
    }),
    key(1, REST),
})

-- Frost Skill3 — Iceguard: arms cross into a body-hugging ward. Distinct from Block's open frontal guard.
local FROST_SKILL3 = clip(0.48, {
    key(0, REST),
    key(0.34, {
        Root = { pitch = -2, yaw = 0, roll = 0 },
        Waist = { pitch = 4, yaw = 0, roll = 0 },
        Neck = { pitch = -6, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 62, yaw = -58, roll = 28 },
        RightShoulder = { pitch = 62, yaw = 58, roll = -28 },
    }),
    key(0.64, {
        Root = { pitch = -4, yaw = 0, roll = 0 },
        Waist = { pitch = -2, yaw = 0, roll = 0 },
        Neck = { pitch = -8, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 74, yaw = -72, roll = 34 },
        RightShoulder = { pitch = 74, yaw = 72, roll = -34 },
    }),
    key(0.86, {
        Root = { pitch = -2, yaw = 0, roll = 0 },
        Waist = { pitch = 0, yaw = 0, roll = 0 },
        Neck = { pitch = -4, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 40, yaw = -28, roll = 12 },
        RightShoulder = { pitch = 40, yaw = 28, roll = -12 },
    }),
    key(1, REST),
})

-- Frost Ultimate — Stillheart: gather inward, then a crystalline nova.
local FROST_ULTIMATE = clip(0.88, {
    key(0, REST),
    key(0.30, {
        Root = { pitch = -10, yaw = 0, roll = 0 },
        Waist = { pitch = -8, yaw = 0, roll = 0 },
        Neck = { pitch = -10, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 54, yaw = -64, roll = 22 },
        RightShoulder = { pitch = 54, yaw = 64, roll = -22 },
    }),
    key(0.58, {
        Root = { pitch = -16, yaw = 0, roll = 0 },
        Waist = { pitch = -18, yaw = 0, roll = 0 },
        Neck = { pitch = 8, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 132, yaw = 38, roll = -18 },
        RightShoulder = { pitch = 132, yaw = -38, roll = 18 },
    }),
    key(0.82, {
        Root = { pitch = -4, yaw = 0, roll = 0 },
        Waist = { pitch = -6, yaw = 0, roll = 0 },
        Neck = { pitch = 2, yaw = 0, roll = 0 },
        LeftShoulder = { pitch = 42, yaw = 12, roll = -6 },
        RightShoulder = { pitch = 42, yaw = -12, roll = 6 },
    }),
    key(1, REST),
})

local CLIPS: { [string]: Clip } = {
    FlameSkill2 = FLAME_SKILL2,
    FlameSkill3 = FLAME_SKILL3,
    FlameUltimate = FLAME_ULTIMATE,
    LightningSkill2 = LIGHTNING_SKILL2,
    LightningSkill3 = LIGHTNING_SKILL3,
    LightningUltimate = LIGHTNING_ULTIMATE,
    FrostSkill2 = FROST_SKILL2,
    FrostSkill3 = FROST_SKILL3,
    FrostUltimate = FROST_ULTIMATE,
}

local scratch: Pose = joints()

local function locked(actionId: string): boolean
    return LOCKED[actionId] == true
end

local function owns(name: string): boolean
    return CLIPS[name] ~= nil
end

local function powerOf(powerId: string?): PowerId
    if powerId == "Lightning" or powerId == "Frost" or powerId == "Flame" then
        return powerId
    end
    return "Flame"
end

local function clipName(powerId: string?, actionId: string): string?
    if not locked(actionId) then
        return nil
    end
    return powerOf(powerId) .. actionId
end

local function seconds(name: string): number
    local found = CLIPS[name]
    return if found then found.seconds else 0
end

local function reach(name: string): number
    if name == "LightningSkill2" then
        return 28
    elseif name == "FrostSkill2" or name == "FlameUltimate" then
        return 18
    elseif name == "FlameSkill3" or name == "FrostUltimate" then
        return 16
    elseif name == "FlameSkill2" then
        return 10
    elseif name == "LightningSkill3" then
        return 10
    end
    return 12
end

-- `progress` runs from 0 to 1. The second value says how strongly the pose replaces the normal animation.
-- Dead or stunned bodies keep weight 0 so a locked cast never covers a collapse or a stun.
local function sample(name: string, progress: number, reduced: boolean?, suppressed: boolean?): (Pose, number)
    clearPose(scratch)
    if suppressed == true then
        return scratch, 0
    end
    local found = CLIPS[name]
    if not found then
        return scratch, 0
    end
    local part = math.clamp(progress, 0, 1)
    local weight = MotionMath.smooth(math.min(part / 0.12, (1 - part) / 0.25, 1))
    local keys = found.keys
    local scale = if reduced then 0.5 else 1
    -- The hips and chest move a moment before the arms and the head follows them, and all meet again at both ends.
    local offset = 4 * part * (1 - part)
    for _, name in JOINTS do
        local moment = math.clamp(part + (LEAD[name] or 0) * offset, 0, 1)
        local index = 2
        while index < #keys and moment > keys[index].at do
            index += 1
        end
        writeJoint(
            scratch[name],
            along(keys, index, name, "pitch", moment) * scale,
            along(keys, index, name, "yaw", moment) * scale,
            along(keys, index, name, "roll", moment) * scale
        )
    end
    return scratch, weight
end

local function names(): { string }
    return {
        "FlameSkill2",
        "FlameSkill3",
        "FlameUltimate",
        "LightningSkill2",
        "LightningSkill3",
        "LightningUltimate",
        "FrostSkill2",
        "FrostSkill3",
        "FrostUltimate",
    }
end

return table.freeze({
    sample = sample,
    locked = locked,
    owns = owns,
    clipName = clipName,
    seconds = seconds,
    reach = reach,
    names = names,
    powerOf = powerOf,
    POWERS = POWERS,
})
