--!strict
-- Greybox poses for each thing an enemy does, from docs/SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md and
-- docs/MILESTONE_1_FIVE_FLOOR.md.
-- The brief describes them in words. The numbers here are placeholders until real animation exists.
local CrimsonPoses = require("./CrimsonPoses")
local DepthsPoses = require("./DepthsPoses")
local BossPoses = require("./BossPoses")
local FallenPoses = require("./FallenPoses")
local ShatteredPoses = require("./ShatteredPoses")

export type PoseId = string
export type Arm = { raise: number, spread: number }
export type Pose = {
    -- Upper body tilt in degrees. Positive leans back, negative bends forward.
    lean: number,
    -- Studs the upper body sinks toward the floor.
    drop: number,
    -- Degrees each arm swings forward and out to its side.
    armRaise: number,
    armSpread: number,
    -- Degrees each leg swings out to its side. The feet stay on the floor.
    legSpread: number,
    armsGlow: boolean,
    -- One arm that differs from armRaise and armSpread. The right one holds the weapon, the left one the shield.
    left: Arm?,
    right: Arm?,
    -- Parts of BodyPlans that light up in the color of the enemy.
    glow: { string }?,
    -- Nothing gets through. The body shows an outline.
    sealed: boolean?,
    -- 1 is the resting chest light, 0 is out.
    chestGlow: number,
    chestScale: number,
    -- Seconds to move into the pose.
    blend: number,
}

local poses: { [PoseId]: Pose } = {
    Idle = {
        lean = -4, drop = 0, armRaise = 4, armSpread = 4, legSpread = 0,
        armsGlow = false, chestGlow = 0.8, chestScale = 1, blend = 0.25,
    },
    StalkerSwipe = {
        lean = 22, drop = 0, armRaise = 15, armSpread = 70, legSpread = 0,
        armsGlow = true, chestGlow = 1, chestScale = 1, blend = 0.2,
    },
    StalkerLunge = {
        lean = -35, drop = 1.3, armRaise = -30, armSpread = 10, legSpread = 0,
        armsGlow = false, chestGlow = 1, chestScale = 0.6, blend = 0.25,
    },
    -- Moving here from a swipe or lunge is also the visible strike, so it is quick.
    StalkerRecover = {
        lean = -40, drop = 0.5, armRaise = 80, armSpread = -10, legSpread = 0,
        armsGlow = false, chestGlow = 0.2, chestScale = 1, blend = 0.12,
    },
    -- armRaise cancels the lean, so the arms hang straight down. The wide feet lower the hips by the same 0.4.
    Stagger = {
        lean = -30, drop = 0.4, armRaise = 30, armSpread = 0, legSpread = 37,
        armsGlow = false, chestGlow = 0.3, chestScale = 0.8, blend = 0.1,
    },

    -- Hands together in front, gathering the bolt.
    CantorBolt = {
        lean = 6, drop = 0, armRaise = 78, armSpread = -14, legSpread = 0,
        armsGlow = true, chestGlow = 1, chestScale = 1.2, blend = 0.25,
    },
    CantorHymn = {
        lean = 14, drop = 0, armRaise = 158, armSpread = 24, legSpread = 0,
        armsGlow = true, chestGlow = 1, chestScale = 1.5, blend = 0.3,
    },
    CantorRetreat = {
        lean = -18, drop = 0.4, armRaise = 45, armSpread = 34, legSpread = 14,
        armsGlow = false, chestGlow = 0.5, chestScale = 1, blend = 0.2,
    },
    CantorRecover = {
        lean = -14, drop = 0.2, armRaise = 92, armSpread = 6, legSpread = 0,
        armsGlow = false, chestGlow = 0.2, chestScale = 1, blend = 0.12,
    },

    WardenSlam = {
        lean = 18, drop = 0, armRaise = 0, armSpread = 0, legSpread = 10,
        left = { raise = 38, spread = 22 }, right = { raise = 168, spread = 6 }, glow = { "WeaponGlow" },
        armsGlow = false, chestGlow = 1, chestScale = 1.2, blend = 0.3,
    },
    WardenSweep = {
        lean = -4, drop = 0.3, armRaise = 0, armSpread = 0, legSpread = 20,
        left = { raise = 24, spread = 10 }, right = { raise = 40, spread = 84 }, glow = { "WeaponGlow" },
        armsGlow = false, chestGlow = 1, chestScale = 1, blend = 0.25,
    },
    WardenGuard = {
        lean = -8, drop = 0.35, armRaise = 0, armSpread = 0, legSpread = 12,
        left = { raise = 82, spread = -28 }, right = { raise = -12, spread = 12 }, glow = { "ShieldGlow" },
        armsGlow = false, chestGlow = 0.4, chestScale = 0.8, blend = 0.2,
    },
    WardenRecover = {
        lean = -30, drop = 0.5, armRaise = 0, armSpread = 0, legSpread = 12,
        left = { raise = 12, spread = 16 }, right = { raise = 52, spread = -18 },
        armsGlow = false, chestGlow = 0.2, chestScale = 1, blend = 0.14,
    },

    SentinelCleave = {
        lean = 10, drop = 0, armRaise = 0, armSpread = 0, legSpread = 10,
        left = { raise = 12, spread = 16 }, right = { raise = 96, spread = 58 }, glow = { "WeaponGlow" },
        armsGlow = false, chestGlow = 1, chestScale = 1.1, blend = 0.3,
    },
    SentinelPulse = {
        lean = 16, drop = 0, armRaise = 0, armSpread = 0, legSpread = 14,
        left = { raise = 124, spread = 20 }, right = { raise = 166, spread = 4 }, glow = { "WeaponGlow" },
        armsGlow = false, chestGlow = 1, chestScale = 1.4, blend = 0.35,
    },
    -- It points at the spot.
    SentinelGlyph = {
        lean = 2, drop = 0, armRaise = 0, armSpread = 0, legSpread = 6,
        left = { raise = 104, spread = 4 }, right = { raise = 22, spread = 12 }, glow = { "WeaponGlow" },
        armsGlow = false, chestGlow = 1, chestScale = 1.6, blend = 0.3,
    },
    SentinelRush = {
        lean = -32, drop = 0.9, armRaise = 0, armSpread = 0, legSpread = 8,
        left = { raise = 46, spread = 8 }, right = { raise = -34, spread = 14 }, glow = { "WeaponGlow" },
        armsGlow = false, chestGlow = 1, chestScale = 0.8, blend = 0.25,
    },
    SentinelRecover = {
        lean = -28, drop = 0.6, armRaise = 0, armSpread = 0, legSpread = 10,
        left = { raise = 14, spread = 14 }, right = { raise = 56, spread = -20 },
        armsGlow = false, chestGlow = 0.2, chestScale = 1, blend = 0.12,
    },
    -- Down on one knee until the player's own screen makes it get up.
    SentinelRise = {
        lean = -28, drop = 1.7, armRaise = 0, armSpread = 0, legSpread = 26,
        left = { raise = 34, spread = 6 }, right = { raise = 62, spread = 4 },
        armsGlow = false, chestGlow = 1, chestScale = 1.2, blend = 0.35,
    },
    SentinelKneel = {
        lean = -28, drop = 1.7, armRaise = 0, armSpread = 0, legSpread = 26,
        left = { raise = 34, spread = 6 }, right = { raise = 62, spread = 4 }, sealed = true,
        armsGlow = false, chestGlow = 0.15, chestScale = 0.7, blend = 0.35,
    },

    SentinelDown = {
        lean = -42, drop = 2, armRaise = 0, armSpread = 0, legSpread = 30,
        left = { raise = 40, spread = 20 }, right = { raise = 30, spread = 30 },
        armsGlow = false, chestGlow = 1, chestScale = 1.5, blend = 0.12,
    },

    -- One arm straight up.
    ShardlingSwipe = {
        lean = 14, drop = 0, armRaise = 0, armSpread = 0, legSpread = 8,
        left = { raise = -14, spread = 20 }, right = { raise = 164, spread = 8 }, glow = { "WeaponGlow" },
        armsGlow = false, chestGlow = 1, chestScale = 1.2, blend = 0.25,
    },
    ShardlingRecover = {
        lean = -34, drop = 0.2, armRaise = 0, armSpread = 0, legSpread = 10,
        left = { raise = 10, spread = 18 }, right = { raise = 58, spread = -10 },
        armsGlow = false, chestGlow = 0.2, chestScale = 1, blend = 0.12,
    },
}
for _, pose in poses do
    table.freeze(pose)
end

for _, realm in { DepthsPoses, CrimsonPoses, ShatteredPoses, FallenPoses, BossPoses } do
    for name, pose in realm do
        poses[name] = pose
    end
end
return table.freeze(poses)
