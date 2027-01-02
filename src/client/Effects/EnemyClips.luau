--!strict
-- How each attack is acted out: wind-up, hold, blow, follow-through. Plain numbers, no Roblox instances.
-- Angles are degrees, `drop`, `rise`, `fore` and `side` are studs on a body as tall as a Stalker.
--   pitch: + leans back. yaw: + turns left. roll: + tips left. Arms: the angle forward from hanging down, *Spread to the
--   outside, *Twist around itself. Legs: + forward. wrist: + tips the weapon back.
-- `wind` runs over the server's warning, from 0 to 1. `after` is in seconds since the warning ended. The last key of `wind`
-- is the moment it lands, so a swing is half way there. A joint that a key leaves out is in the enemy's stance.
local BossClips = require("./BossClips")
local CrimsonClips = require("./CrimsonClips")
local DepthsClips = require("./DepthsClips")
local FallenClips = require("./FallenClips")
local MotionMath = require("./MotionMath")
local ShatteredClips = require("./ShatteredClips")

export type Pose = { [string]: number }
export type Key = { at: number, ease: string, pose: Pose }
-- `shake` is how hard the body trembles as the blow comes closer.
export type Clip = { wind: { Key }, after: { Key }, shake: number }

local CHANNELS = {
    "pitch", "yaw", "roll", "drop", "rise", "fore", "side", "head", "headYaw", "headRoll",
    "leftArm", "leftSpread", "leftTwist", "rightArm", "rightSpread", "rightTwist",
    "leftLeg", "leftLegSpread", "rightLeg", "rightLegSpread", "wrist", "dim",
}

-- How each enemy stands ready. It returns here after every attack.
local STANCES: { [string]: Pose } = {
    -- Hunched, claws forward.
    HollowStalker = {
        pitch = -20, drop = 0.3, head = 12, leftArm = 34, leftSpread = 16, rightArm = 26, rightSpread = 20,
        leftLeg = 10, rightLeg = -8, leftLegSpread = 6, rightLegSpread = 6,
    },
    -- Floats with its hands before its chest.
    AshCantor = {
        pitch = -3, rise = 0.35, head = -8, leftArm = 48, leftSpread = -14, rightArm = 54, rightSpread = -14,
        leftLeg = -10, rightLeg = -16,
    },
    -- Behind its shield, maul low.
    VaultWarden = {
        pitch = -7, drop = 0.15, yaw = -10, head = 5, headYaw = 9, leftArm = 50, leftSpread = -10, rightArm = 4, rightSpread = 16,
        leftLeg = 9, rightLeg = -9, leftLegSpread = 7, rightLegSpread = 7,
    },
    -- Upright, the bar held out to one side.
    HollowSentinel = {
        pitch = 2, yaw = 8, head = -5, headYaw = -7, leftArm = 8, leftSpread = 12, rightArm = -10, rightSpread = 30,
        leftLeg = -7, rightLeg = 7, leftLegSpread = 4, rightLegSpread = 4, wrist = 10,
    },
    -- Stout, head forward, both blades held away from its sides.
    SentinelShardling = {
        pitch = -12, drop = 0.1, head = -10, leftArm = -16, leftSpread = 30, rightArm = -16, rightSpread = 30,
        leftLegSpread = 12, rightLegSpread = 12,
    },
}
local EMPTY: Pose = {}

local function key(at: number, ease: string, pose: Pose): Key
    return { at = at, ease = ease, pose = pose }
end

local CLIPS: { [string]: Clip } = {
    -- Winds one claw far behind it and rips across.
    StalkerSwipe = { shake = 2.5,
        wind = {
            key(0.5, "out", {
                pitch = -8, yaw = -46, roll = -8, drop = 0.55, head = 6, headYaw = 40, leftArm = 74, leftSpread = -18,
                rightArm = 92, rightSpread = 104, rightTwist = 30, leftLeg = 22, rightLeg = -26,
            }),
            key(0.85, "smooth", {
                pitch = -4, yaw = -56, roll = -11, drop = 0.7, head = 6, headYaw = 48, leftArm = 80, leftSpread = -22,
                rightArm = 98, rightSpread = 118, rightTwist = 34, leftLeg = 24, rightLeg = -30,
            }),
            key(1, "in", {
                pitch = -22, yaw = 6, drop = 0.75, fore = 0.3, head = 14, headYaw = 0, leftArm = 48, leftSpread = 24,
                rightArm = 90, rightSpread = 42, leftLeg = 26, rightLeg = -30,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -34, yaw = 62, roll = 10, drop = 0.9, fore = 0.6, head = 20, headYaw = -42, leftArm = 4, leftSpread = 74,
                rightArm = 82, rightSpread = -62, rightTwist = -30, leftLeg = 30, rightLeg = -34,
            }),
            key(0.24, "smooth", {
                pitch = -38, yaw = 54, roll = 8, drop = 0.95, fore = 0.5, head = 22, headYaw = -38, leftArm = 10, leftSpread = 64,
                rightArm = 74, rightSpread = -54, leftLeg = 28, rightLeg = -32,
            }),
            key(0.45, "smooth", EMPTY),
        },
    },
    -- Coils on all fours, flies, and lands with both claws.
    StalkerLunge = { shake = 3,
        wind = {
            key(0.45, "out", {
                pitch = -54, drop = 1.25, fore = -0.7, head = 44, leftArm = -34, leftSpread = 34, rightArm = -34, rightSpread = 34,
                leftLeg = 36, rightLeg = -40,
            }),
            key(0.84, "smooth", {
                pitch = -60, drop = 1.45, fore = -1, head = 50, leftArm = -48, leftSpread = 40, rightArm = -48, rightSpread = 40,
                leftLeg = 42, rightLeg = -46,
            }),
            key(1, "in", {
                pitch = -66, drop = 0.7, rise = 0.2, head = 52, leftArm = 24, leftSpread = 36, rightArm = 24, rightSpread = 36,
                leftLeg = -10, rightLeg = -40,
            }),
        },
        after = {
            key(0.12, "out", {
                pitch = -76, drop = 0.1, rise = 0.7, head = 58, leftArm = 162, leftSpread = 26, rightArm = 162, rightSpread = 26,
                leftLeg = -58, rightLeg = -46,
            }),
            key(0.24, "smooth", {
                pitch = -70, drop = 0.1, rise = 0.6, head = 56, leftArm = 168, leftSpread = 20, rightArm = 168, rightSpread = 20,
                leftLeg = -52, rightLeg = -58,
            }),
            key(0.34, "in", {
                pitch = -56, drop = 1.2, fore = 0.4, head = 40, leftArm = 64, leftSpread = -16, rightArm = 64, rightSpread = -16,
                leftLeg = 32, rightLeg = -34,
            }),
            key(0.5, "smooth", {
                pitch = -50, drop = 1.1, fore = 0.3, head = 34, leftArm = 54, leftSpread = -8, rightArm = 54, rightSpread = -8,
                leftLeg = 28, rightLeg = -30,
            }),
            key(0.73, "smooth", EMPTY),
        },
    },

    -- Pulls the ash in from both sides, presses it together, and throws it.
    CantorBolt = { shake = 1.5,
        wind = {
            key(0.4, "out", {
                pitch = 14, rise = 0.6, head = -4, leftArm = 72, leftSpread = 66, rightArm = 72, rightSpread = 66, leftLeg = -22, rightLeg = -30,
            }),
            key(0.86, "smooth", {
                pitch = 18, rise = 0.8, yaw = -10, head = -10, headYaw = 10, leftArm = 88, leftSpread = 44, rightArm = 62, rightSpread = 44,
                leftLeg = -26, rightLeg = -34,
            }),
            key(1, "in", { pitch = 0, rise = 0.6, head = 0, leftArm = 82, leftSpread = 6, rightArm = 82, rightSpread = 6, leftLeg = -10, rightLeg = -16 }),
        },
        after = {
            key(0.07, "out", {
                pitch = -30, rise = 0.3, fore = 0.5, yaw = 14, head = 22, headYaw = -12, leftArm = 108, leftSpread = -14, rightArm = 124, rightSpread = -10,
                leftLeg = -34, rightLeg = -46,
            }),
            key(0.2, "smooth", {
                pitch = -26, rise = 0.3, fore = 0.4, yaw = 12, head = 20, headYaw = -10, leftArm = 104, leftSpread = -10, rightArm = 118, rightSpread = -8,
                leftLeg = -30, rightLeg = -40,
            }),
            key(0.45, "smooth", EMPTY),
        },
    },
    -- Rises with its arms to the roof, then calls the ground up.
    CantorHymn = { shake = 1.5,
        wind = {
            key(0.45, "out", {
                pitch = 16, rise = 1.1, head = 26, leftArm = 142, leftSpread = 46, rightArm = 142, rightSpread = 46, leftLeg = -20, rightLeg = -28,
            }),
            key(0.9, "smooth", {
                pitch = 22, rise = 1.5, head = 32, leftArm = 160, leftSpread = 30, rightArm = 160, rightSpread = 30, leftLeg = -26, rightLeg = -36,
            }),
            key(1, "smooth", {
                pitch = 24, rise = 1.6, head = 34, leftArm = 166, leftSpread = 26, rightArm = 166, rightSpread = 26, leftLeg = -28, rightLeg = -38,
            }),
        },
        after = {
            key(0.27, "smooth", {
                pitch = 26, rise = 1.7, head = 34, leftArm = 172, leftSpread = 22, rightArm = 172, rightSpread = 22, leftLeg = -28, rightLeg = -40,
            }),
            key(0.38, "in", {
                pitch = -30, rise = 0.4, head = -6, leftArm = 62, leftSpread = 52, rightArm = 62, rightSpread = 52, leftLeg = -6, rightLeg = -12,
            }),
            key(0.7, "smooth", EMPTY),
        },
    },
    -- Folds itself up and is blown backward.
    CantorRetreat = { shake = 1,
        wind = {
            key(0.5, "out", {
                pitch = -34, rise = 0.1, drop = 0.3, head = 18, leftArm = 104, leftSpread = -40, rightArm = 96, rightSpread = -40, leftLeg = 14, rightLeg = 6,
            }),
            key(0.88, "smooth", {
                pitch = -40, rise = 0.05, drop = 0.4, head = 22, leftArm = 110, leftSpread = -44, rightArm = 102, rightSpread = -44, leftLeg = 18, rightLeg = 10,
            }),
            key(1, "in", { pitch = -14, rise = 0.4, head = 4, leftArm = 70, leftSpread = 20, rightArm = 70, rightSpread = 20, leftLeg = 24, rightLeg = 18 }),
        },
        after = {
            key(0.07, "out", {
                pitch = 26, rise = 0.8, head = -18, leftArm = 56, leftSpread = 84, rightArm = 56, rightSpread = 84, leftLeg = 44, rightLeg = 30,
            }),
            key(0.28, "smooth", {
                pitch = 20, rise = 0.7, head = -14, leftArm = 50, leftSpread = 70, rightArm = 50, rightSpread = 70, leftLeg = 34, rightLeg = 22,
            }),
            key(0.7, "smooth", EMPTY),
        },
    },

    -- Heaves the maul over its head and buries it.
    WardenSlam = { shake = 2,
        wind = {
            key(0.3, "out", {
                pitch = -14, yaw = -22, roll = -8, drop = 0.4, head = 10, headYaw = 20, leftArm = 44, leftSpread = 10, rightArm = 30, rightSpread = 44,
                leftLeg = 18, rightLeg = -20, wrist = 10,
            }),
            key(0.62, "smooth", {
                pitch = 20, yaw = -8, drop = 0, rise = 0.15, head = -14, headYaw = 6, leftArm = 82, leftSpread = 30, rightArm = 168, rightSpread = 14,
                leftLeg = 24, rightLeg = -22, wrist = 34,
            }),
            key(0.9, "smooth", {
                pitch = 26, yaw = -10, drop = 0, rise = 0.25, head = -18, headYaw = 8, leftArm = 90, leftSpread = 36, rightArm = 182, rightSpread = 12,
                leftLeg = 27, rightLeg = -24, wrist = 46,
            }),
            key(1, "in", {
                pitch = -16, drop = 0.5, fore = 0.3, head = 6, leftArm = 40, leftSpread = 40, rightArm = 112, rightSpread = 2, leftLeg = 34, rightLeg = -30,
            }),
        },
        after = {
            key(0.05, "out", {
                pitch = -44, yaw = 12, drop = 1, fore = 0.7, head = 28, headYaw = -8, leftArm = 6, leftSpread = 52, rightArm = 80, rightSpread = -8,
                leftLeg = 40, rightLeg = -38, wrist = -14,
            }),
            key(0.13, "out", {
                pitch = -38, yaw = 11, drop = 0.85, fore = 0.7, head = 26, headYaw = -8, leftArm = 10, leftSpread = 46, rightArm = 77, rightSpread = -8,
                leftLeg = 39, rightLeg = -37, wrist = -8,
            }),
            key(0.42, "smooth", {
                pitch = -42, yaw = 12, drop = 0.95, fore = 0.7, head = 26, headYaw = -8, leftArm = 12, leftSpread = 44, rightArm = 80, rightSpread = -8,
                leftLeg = 40, rightLeg = -38, wrist = -12,
            }),
            key(0.8, "smooth", EMPTY),
        },
    },
    -- Turns its whole body away and swings the maul flat around itself.
    WardenSweep = { shake = 2,
        wind = {
            key(0.5, "out", {
                pitch = -12, yaw = -58, roll = -6, drop = 0.6, head = 8, headYaw = 46, leftArm = 66, leftSpread = -20, rightArm = 58, rightSpread = 98,
                leftLeg = 26, rightLeg = -30, wrist = 22,
            }),
            key(0.88, "smooth", {
                pitch = -12, yaw = -70, roll = -8, drop = 0.75, head = 8, headYaw = 54, leftArm = 72, leftSpread = -26, rightArm = 60, rightSpread = 110,
                leftLeg = 29, rightLeg = -34, wrist = 30,
            }),
            key(1, "in", {
                pitch = -16, yaw = 0, drop = 0.7, fore = 0.2, head = 10, leftArm = 44, leftSpread = 26, rightArm = 66, rightSpread = 30,
                leftLeg = 26, rightLeg = -30, wrist = 0,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -18, yaw = 74, roll = 12, drop = 0.7, fore = 0.4, head = 8, headYaw = -52, leftArm = -18, leftSpread = 58, rightArm = 68, rightSpread = -50,
                leftLeg = 30, rightLeg = -34, wrist = -16,
            }),
            key(0.34, "smooth", {
                pitch = -22, yaw = 84, roll = 14, drop = 0.8, fore = 0.4, head = 10, headYaw = -56, leftArm = -22, leftSpread = 52, rightArm = 60, rightSpread = -56,
                leftLeg = 30, rightLeg = -34, wrist = -18,
            }),
            key(0.8, "smooth", EMPTY),
        },
    },
    -- Plants itself behind the shield, and stays there.
    WardenGuard = { shake = 0,
        wind = {
            key(0.55, "out", {
                pitch = -20, yaw = -26, drop = 0.8, fore = 0.2, head = 14, headYaw = 22, leftArm = 100, leftSpread = -30, rightArm = -34, rightSpread = 26,
                leftLeg = 32, rightLeg = -36,
            }),
            key(1, "smooth", {
                pitch = -16, yaw = -24, drop = 0.75, fore = 0.1, head = 12, headYaw = 20, leftArm = 94, leftSpread = -28, rightArm = -30, rightSpread = 24,
                leftLeg = 30, rightLeg = -34,
            }),
        },
        after = {},
    },

    -- Both hands take the bar high over one shoulder and cut down across the whole front.
    SentinelCleave = { shake = 2,
        wind = {
            key(0.5, "out", {
                pitch = 14, yaw = -44, roll = 12, rise = 0.2, head = -8, headYaw = 38, leftArm = 128, leftSpread = -42, rightArm = 150, rightSpread = 56,
                leftLeg = 24, rightLeg = -24, wrist = 40,
            }),
            key(0.86, "smooth", {
                pitch = 20, yaw = -54, roll = 16, rise = 0.3, head = -12, headYaw = 46, leftArm = 140, leftSpread = -48, rightArm = 164, rightSpread = 62,
                leftLeg = 28, rightLeg = -28, wrist = 52,
            }),
            key(1, "in", {
                pitch = -6, yaw = -4, roll = 2, drop = 0.3, fore = 0.4, head = 4, headYaw = 4, leftArm = 100, leftSpread = -20, rightArm = 122, rightSpread = 26,
                leftLeg = 34, rightLeg = -32, wrist = 12,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -34, yaw = 58, roll = -14, drop = 0.8, fore = 0.9, head = 18, headYaw = -44, leftArm = 34, leftSpread = 26, rightArm = 78, rightSpread = -46,
                leftLeg = 42, rightLeg = -42, wrist = -20,
            }),
            key(0.32, "smooth", {
                pitch = -38, yaw = 66, roll = -16, drop = 0.9, fore = 0.9, head = 20, headYaw = -48, leftArm = 26, leftSpread = 30, rightArm = 66, rightSpread = -52,
                leftLeg = 42, rightLeg = -42, wrist = -22,
            }),
            key(0.65, "smooth", EMPTY),
        },
    },
    -- Lifts the bar with both hands and drives it into the floor.
    SentinelPulse = { shake = 3,
        wind = {
            key(0.4, "out", {
                pitch = 14, rise = 0.25, head = 14, leftArm = 138, leftSpread = -4, rightArm = 150, rightSpread = 0, leftLeg = 12, rightLeg = -12, wrist = 60,
            }),
            key(0.9, "smooth", {
                pitch = 24, rise = 0.5, head = 20, leftArm = 166, leftSpread = -10, rightArm = 176, rightSpread = -6, leftLeg = 14, rightLeg = -14, wrist = 78,
            }),
            key(1, "in", {
                pitch = -10, drop = 0.5, head = 4, leftArm = 104, leftSpread = -12, rightArm = 104, rightSpread = -8, leftLeg = 26, rightLeg = -26, wrist = 20,
            }),
        },
        after = {
            key(0.05, "out", {
                pitch = -42, drop = 1.1, fore = 0.3, head = 26, leftArm = 70, leftSpread = -14, rightArm = 66, rightSpread = -10, leftLeg = 40, rightLeg = -44, wrist = -20,
            }),
            key(0.4, "smooth", {
                pitch = -38, drop = 1, fore = 0.3, head = 22, leftArm = 68, leftSpread = -14, rightArm = 64, rightSpread = -10, leftLeg = 40, rightLeg = -42, wrist = -18,
            }),
            key(0.65, "smooth", EMPTY),
        },
    },
    -- One hand to the sky holds the falling blade, then pulls it down.
    SentinelGlyph = { shake = 1.5,
        wind = {
            key(0.4, "out", {
                pitch = 8, yaw = 26, head = 16, headYaw = -20, leftArm = 128, leftSpread = 12, rightArm = -22, rightSpread = 46, leftLeg = 14, rightLeg = -12, wrist = 20,
            }),
            key(0.9, "smooth", {
                pitch = 14, yaw = 32, head = 24, headYaw = -26, leftArm = 164, leftSpread = 8, rightArm = -28, rightSpread = 52, leftLeg = 16, rightLeg = -14, wrist = 24,
            }),
            key(1, "smooth", {
                pitch = 15, yaw = 32, head = 24, headYaw = -26, leftArm = 168, leftSpread = 8, rightArm = -28, rightSpread = 52, leftLeg = 16, rightLeg = -14, wrist = 24,
            }),
        },
        after = {
            key(0.4, "smooth", {
                pitch = 17, yaw = 34, head = 26, headYaw = -28, leftArm = 174, leftSpread = 8, rightArm = -30, rightSpread = 54, leftLeg = 16, rightLeg = -14, wrist = 26,
            }),
            key(0.51, "in", {
                pitch = -24, yaw = -20, drop = 0.4, fore = 0.3, head = 4, headYaw = 16, leftArm = 44, leftSpread = -14, rightArm = -36, rightSpread = 40,
                leftLeg = 26, rightLeg = -24, wrist = 16,
            }),
            key(0.9, "smooth", EMPTY),
        },
    },
    -- Levels the bar like a lance and runs it home.
    SentinelRush = { shake = 2.5,
        wind = {
            key(0.45, "out", {
                pitch = -26, yaw = -40, drop = 0.9, fore = -0.5, head = 16, headYaw = 36, leftArm = 86, leftSpread = -6, rightArm = -30, rightSpread = 34,
                leftLeg = 38, rightLeg = -42, wrist = -60,
            }),
            key(0.9, "smooth", {
                pitch = -30, yaw = -48, drop = 1.05, fore = -0.8, head = 18, headYaw = 42, leftArm = 92, leftSpread = -10, rightArm = -38, rightSpread = 38,
                leftLeg = 42, rightLeg = -46, wrist = -66,
            }),
            key(1, "in", {
                pitch = -34, yaw = 0, drop = 0.7, head = 24, leftArm = 34, leftSpread = 20, rightArm = 54, rightSpread = 12, leftLeg = 10, rightLeg = -20, wrist = -10,
            }),
        },
        after = {
            key(0.07, "out", {
                pitch = -38, yaw = 34, drop = 0.6, fore = 0.5, head = 28, headYaw = -28, leftArm = -40, leftSpread = 40, rightArm = 126, rightSpread = -14,
                leftLeg = -44, rightLeg = 46, wrist = 0,
            }),
            key(0.34, "smooth", {
                pitch = -34, yaw = 32, drop = 0.6, fore = 0.5, head = 26, headYaw = -28, leftArm = -36, leftSpread = 40, rightArm = 122, rightSpread = -12,
                leftLeg = 42, rightLeg = -44, wrist = 0,
            }),
            key(0.5, "out", {
                pitch = -20, yaw = 30, drop = 1.1, head = 16, headYaw = -26, leftArm = 0, leftSpread = 44, rightArm = 92, rightSpread = -10, leftLeg = 40, rightLeg = -44, wrist = -8,
            }),
            key(0.95, "smooth", {
                pitch = -28, yaw = 24, drop = 1, head = 14, headYaw = -20, leftArm = 20, leftSpread = 26, rightArm = 60, rightSpread = 0, leftLeg = 34, rightLeg = -36, wrist = -6,
            }),
            key(1.46, "smooth", EMPTY),
        },
    },

    -- Leans far back with one blade straight up, and drops it.
    ShardlingSwipe = { shake = 3,
        wind = {
            key(0.54, "out", {
                pitch = 16, yaw = -14, rise = 0.15, head = 4, headYaw = 10, leftArm = 44, leftSpread = 34, rightArm = 160, rightSpread = 14,
                leftLeg = 20, rightLeg = -20,
            }),
            key(0.86, "smooth", {
                pitch = 24, yaw = -18, rise = 0.25, head = 8, headYaw = 12, leftArm = 52, leftSpread = 38, rightArm = 186, rightSpread = 10,
                leftLeg = 24, rightLeg = -24,
            }),
            key(1, "in", {
                pitch = -14, yaw = 2, drop = 0.3, fore = 0.4, head = 0, leftArm = 10, leftSpread = 34, rightArm = 112, rightSpread = 2,
                leftLeg = 26, rightLeg = -28,
            }),
        },
        after = {
            key(0.1, "out", {
                pitch = -34, yaw = 14, drop = 0.5, fore = 0.6, head = 14, leftArm = -40, leftSpread = 36, rightArm = 58, rightSpread = -12,
                leftLeg = 32, rightLeg = -36,
            }),
            key(0.34, "smooth", {
                pitch = -36, yaw = 12, drop = 0.55, fore = 0.55, head = 16, leftArm = -36, leftSpread = 34, rightArm = 50, rightSpread = -10,
                leftLeg = 30, rightLeg = -34,
            }),
            key(0.7, "smooth", EMPTY),
        },
    },
}

-- Poses that are held for a while and belong to no attack.
local HELD: { [string]: Pose } = {
    -- As on the server: the arms hang and the feet stand wide.
    Stagger = {
        pitch = -30, drop = 0.4, head = -14, leftArm = 30, leftSpread = 4, rightArm = 30, rightSpread = 4, leftLegSpread = 30, rightLegSpread = 30,
    },
    -- Down on one knee, leaning on the bar.
    SentinelKneel = {
        pitch = -26, drop = 0.5, head = -24, leftArm = 40, leftSpread = -8, rightArm = 70, rightSpread = 6, leftLeg = 46, rightLeg = -50, wrist = -30,
    },
    -- Brought down: the bar lies on the floor and both arms hang.
    SentinelDown = {
        pitch = -44, drop = 1.1, head = -30, leftArm = 52, leftSpread = 16, rightArm = 38, rightSpread = 26, leftLeg = 62, rightLeg = -58, wrist = -60,
    },
}

-- How an enemy enters a floor. `at` is in seconds since it appeared. The server leaves it alone for as long.
-- `lights` and `lifts` are the moments that EnemyTells draws.
local KNEELING: Pose = {
    pitch = -30, drop = 0.5, head = -34, leftArm = 40, leftSpread = -8, rightArm = 70, rightSpread = 6,
    leftLeg = 46, rightLeg = -50, wrist = -30, dim = 1,
}
local function kneeling(changes: Pose): Pose
    local pose = table.clone(KNEELING)
    for channel, value in changes do
        pose[channel] = value
    end
    return pose
end
local ENTRANCES: { [string]: { seconds: number, lights: number, lifts: number, keys: { Key } } } = {
    -- A dead statue. The chest catches fire, the head comes up, then it stands and lifts the bar.
    SentinelRise = { seconds = 5, lights = 2.15, lifts = 4.25,
        keys = {
            key(2.1, "smooth", KNEELING),
            key(2.6, "out", kneeling({ pitch = -25, dim = 0 })),
            key(3.05, "smooth", kneeling({ pitch = -18, head = 6, dim = 0 })),
            key(3.85, "smooth", {
                pitch = -5, yaw = 12, head = 2, headYaw = -10, leftArm = 18, leftSpread = 16, rightArm = 46, rightSpread = 20,
                leftLeg = 12, rightLeg = -14, wrist = -10,
            }),
            key(4.25, "smooth", {
                pitch = 13, yaw = -8, head = 4, headYaw = 6, leftArm = 24, leftSpread = 34, rightArm = 164, rightSpread = 10,
                leftLeg = 8, rightLeg = -14, wrist = 0,
            }),
            key(4.5, "smooth", {
                pitch = 14, yaw = -8, head = 5, headYaw = 6, leftArm = 26, leftSpread = 36, rightArm = 167, rightSpread = 10,
                leftLeg = 8, rightLeg = -14, wrist = 0,
            }),
            key(5, "smooth", EMPTY),
        },
    },
    -- How it leaves the floor (CutsceneShots.Farewells): down where it woke up, and the chest goes out.
    SentinelFarewell = { seconds = 6.2, lights = math.huge, lifts = math.huge,
        keys = {
            key(0.45, "smooth", kneeling({ pitch = -12, head = 10, rightArm = 96, wrist = -50, dim = 0 })),
            key(0.7, "in", kneeling({ pitch = -24, head = 4, dim = 0 })),
            key(1.3, "smooth", kneeling({ pitch = -20, head = 10, dim = 0 })),
            key(2.2, "smooth", kneeling({ pitch = -16, head = 6, dim = 0 })),
            key(3.4, "smooth", KNEELING),
        },
    },
}

for _, realm in { DepthsClips, CrimsonClips, ShatteredClips, FallenClips, BossClips } :: { any } do
    for name, stance in realm.STANCES do
        STANCES[name] = stance
    end
    for name, clip in realm.CLIPS do
        CLIPS[name] = clip
    end
end

for name, pose in BossClips.HELD do
    HELD[name] = pose
end
for name, entrance in BossClips.ENTRANCES do
    ENTRANCES[name] = entrance
end

local function get(name: string): Clip?
    return CLIPS[name]
end

local function ease(kind: string, part: number): number
    if kind == "in" then
        return part * part * part
    elseif kind == "out" then
        return 1 - (1 - part) ^ 3
    end
    return MotionMath.smooth(part)
end

local function write(out: Pose, from: Pose, to: Pose, stance: Pose, part: number)
    for _, channel in CHANNELS do
        local rest = stance[channel] or 0
        local a, b = from[channel] or rest, to[channel] or rest
        out[channel] = a + (b - a) * part
    end
end

local function along(out: Pose, keys: { Key }, before: Pose, at: number, stance: Pose)
    local from, startAt = before, 0
    for _, current in keys do
        if at < current.at then
            write(out, from, current.pose, stance, ease(current.ease, (at - startAt) / (current.at - startAt)))
            return
        end
        from, startAt = current.pose, current.at
    end
    write(out, from, from, stance, 1)
end

-- Writes the pose `age` seconds after a warning of `seconds` began into `out`.
local function sample(out: Pose, name: string, stance: Pose, age: number, seconds: number)
    local clip = CLIPS[name]
    if age < seconds then
        along(out, clip.wind, EMPTY, math.max(age, 0) / seconds, stance)
    else
        along(out, clip.after, clip.wind[#clip.wind].pose, age - seconds, stance)
    end
end

local function enter(out: Pose, name: string, stance: Pose, age: number)
    local keys = ENTRANCES[name].keys
    along(out, keys, keys[1].pose, math.max(age, 0), stance)
end

return table.freeze({ ENTRANCES = ENTRANCES, enter = enter, CHANNELS = CHANNELS, STANCES = STANCES, HELD = HELD, get = get, sample = sample, write = write })
