--!strict
-- How the first enemies of Floors 6 to 25 stand, walk and attack. EnemyClips explains the numbers, StalkerMotion the gaits.
-- The Hound has no arms: its attacks live in the body, the head and the legs. Its front legs follow the chest.
type Pose = { [string]: number }
type Key = { at: number, ease: string, pose: Pose }
type Clip = { wind: { Key }, after: { Key }, shake: number }
type Gait = {
    speed: number, strideStuds: number, heavy: boolean,
    add: (motion: any, walk: number, state: any, sway: number) -> (),
}

local TAU = 2 * math.pi
local EMPTY: Pose = {}
local function key(at: number, ease: string, pose: Pose): Key
    return { at = at, ease = ease, pose = pose }
end

local STANCES: { [string]: Pose } = {
    -- Low, head down, ready to run.
    CinderHound = { pitch = -4, drop = 0.15, head = 8, leftLeg = 9, rightLeg = -9 },
    -- Chest out, both flails hanging wide of its legs.
    IroncladFlayer = {
        pitch = 4, drop = 0.15, head = -8, leftArm = 14, leftSpread = 26, rightArm = 14, rightSpread = 26,
        leftLeg = 6, rightLeg = -6, leftLegSpread = 8, rightLegSpread = 8,
    },
    -- Bent under the bell on its head, one hand on the staff.
    AshBellCantor = {
        pitch = -11, head = 16, headRoll = 8, leftArm = 34, leftSpread = 4, rightArm = 10, rightSpread = 6, leftLeg = 3, rightLeg = -3,
    },
    -- Hunched to one side, the blade behind it on the floor.
    SootCleaver = {
        pitch = -15, roll = -7, yaw = 8, head = 9, headYaw = -8, leftArm = 26, leftSpread = 10, rightArm = 8, rightSpread = 16, rightTwist = -128,
        wrist = -12, leftLeg = 8, rightLeg = -10, leftLegSpread = 7, rightLegSpread = 7,
    },
    -- Bowed under the yoke, a hand under each bowl.
    BrazierAcolyte = {
        pitch = -8, head = 14, leftArm = 12, leftSpread = 20, rightArm = 12, rightSpread = 20, leftLeg = 2, rightLeg = -2,
    },
    -- One shoulder forward, behind the grate.
    GrateBulwark = {
        pitch = -6, drop = 0.3, yaw = -18, head = -5, headYaw = 15, leftArm = 8, leftSpread = -8, rightArm = -20, rightSpread = 16,
        leftLeg = 10, rightLeg = -10, leftLegSpread = 10, rightLegSpread = 10,
    },
    -- Bent back by its tank, the ladle out in front.
    SlagSower = {
        pitch = 5, yaw = 12, head = -10, headYaw = -12, leftArm = -14, leftSpread = 22, rightArm = 10, rightSpread = 2, leftLeg = -8, rightLeg = 8,
        leftLegSpread = 5, rightLegSpread = 5,
    },
    -- A boxer: one shoulder forward, both furnaces up.
    KilnReaver = {
        pitch = -9, yaw = 16, drop = 0.25, head = 2, headYaw = -14, leftArm = 48, leftSpread = 10, rightArm = 40, rightSpread = 16,
        leftLeg = -11, rightLeg = 11, leftLegSpread = 9, rightLegSpread = 9,
    },
    -- Never on the ground. Its wings beat, its feet hang.
    MothVesper = {
        pitch = -12, rise = 0.45, head = 12, leftArm = -8, leftSpread = 42, rightArm = -8, rightSpread = 42, leftLeg = -14, rightLeg = -10,
    },
    -- Behind its left shield, the spear level beside the other.
    RelicPhalanx = {
        pitch = -3, yaw = -10, head = 2, headYaw = 8, leftArm = 56, leftSpread = -20, rightArm = 14, rightSpread = 5, wrist = -12,
        leftLeg = 8, rightLeg = -8, leftLegSpread = 6, rightLegSpread = 6,
    },
    -- Bent over the page in its left hand, the pen ready in its right.
    CinderScribe = {
        pitch = -8, roll = 3, head = 20, headRoll = -5, leftArm = 52, leftSpread = -20, rightArm = 40, rightSpread = -6, leftLeg = 2, rightLeg = -3,
    },
    -- Tall and stiff, one hand behind its back, the censer held away from its robe.
    CenserWarden = {
        pitch = 3, yaw = 6, head = 8, headYaw = -6, leftArm = -26, leftSpread = -8, rightArm = 42, rightSpread = 18, wrist = -30, leftLeg = 3, rightLeg = -3,
    },
    -- Hands folded, eyes down, barely touching the floor.
    ChoirMender = {
        pitch = -3, rise = 0.08, head = 16, headRoll = 6, leftArm = 66, leftSpread = -34, rightArm = 66, rightSpread = -34, leftLeg = -2, rightLeg = -2,
    },
    -- Straight as a pillar. The crozier stands beside it, the other hand holds back a choir nobody else can see.
    FurnacePrecentor = {
        pitch = 4, head = -3, leftArm = 38, leftSpread = 34, rightArm = 24, rightSpread = 12, wrist = -24, leftLeg = 3, rightLeg = -3,
        leftLegSpread = 5, rightLegSpread = 5,
    },
}

local CLIPS: { [string]: Clip } = {
    -- Sinks onto its haunches, then is in the air.
    HoundPounce = { shake = 3,
        wind = {
            key(0.45, "out", { pitch = 20, drop = 0.55, fore = -0.5, head = -14, leftLeg = 40, rightLeg = -46 }),
            key(0.86, "smooth", { pitch = 25, drop = 0.7, fore = -0.7, head = -20, leftLeg = 46, rightLeg = -52 }),
            key(1, "in", { pitch = 10, rise = 0.3, fore = 0.2, head = 0, leftLeg = 6, rightLeg = -6 }),
        },
        after = {
            key(0.08, "out", { pitch = -8, rise = 1, fore = 0.9, head = 22, leftLeg = -44, rightLeg = 42 }),
            key(0.26, "smooth", { pitch = -14, rise = 0.5, fore = 0.7, head = 26, leftLeg = -34, rightLeg = 32 }),
            key(0.4, "out", { pitch = 6, drop = 0.5, head = -6, leftLeg = 24, rightLeg = -24 }),
            key(0.7, "smooth", EMPTY),
        },
    },
    -- Turns its head away with an open jaw and snaps back across.
    HoundBite = { shake = 2,
        wind = {
            key(0.45, "out", { pitch = 6, yaw = 26, roll = 9, drop = 0.3, head = -12, headYaw = 40, headRoll = 20, leftLeg = 18, rightLeg = -16 }),
            key(0.86, "smooth", { pitch = 8, yaw = 32, roll = 11, drop = 0.35, head = -15, headYaw = 54, headRoll = 27, leftLeg = 21, rightLeg = -19 }),
            key(1, "in", { pitch = 0, yaw = 6, drop = 0.2, fore = 0.3, head = 6, headYaw = 6, headRoll = 0, leftLeg = 4, rightLeg = -4 }),
        },
        after = {
            key(0.08, "out", { pitch = -9, yaw = -26, roll = -10, fore = 0.8, head = 26, headYaw = -40, headRoll = -24, leftLeg = -14, rightLeg = 14 }),
            key(0.2, "smooth", { pitch = -7, yaw = -22, roll = -8, fore = 0.6, head = 22, headYaw = -34, headRoll = -18, leftLeg = -11, rightLeg = 11 }),
            key(0.45, "smooth", EMPTY),
        },
    },

    -- The left flail comes round flat, from far behind it.
    FlayerLeft = { shake = 2,
        wind = {
            key(0.5, "out", {
                pitch = 6, yaw = 44, roll = 9, drop = 0.35, head = -4, headYaw = -36, leftArm = 66, leftSpread = 92, leftTwist = -20,
                rightArm = 44, rightSpread = 0, leftLeg = -20, rightLeg = 18, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.86, "smooth", {
                pitch = 8, yaw = 54, roll = 12, drop = 0.45, head = -4, headYaw = -44, leftArm = 70, leftSpread = 106, leftTwist = -24,
                rightArm = 50, rightSpread = -4, leftLeg = -24, rightLeg = 21, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(1, "in", {
                pitch = -4, yaw = 4, drop = 0.4, fore = 0.2, headYaw = -4, leftArm = 74, leftSpread = 48, rightArm = 24, rightSpread = 20,
                leftLeg = 4, rightLeg = -4, leftLegSpread = 10, rightLegSpread = 10,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -14, yaw = -52, roll = -9, drop = 0.5, fore = 0.5, head = 4, headYaw = 38, leftArm = 76, leftSpread = -48, leftTwist = 24,
                rightArm = -14, rightSpread = 46, leftLeg = 24, rightLeg = -24, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.28, "smooth", {
                pitch = -12, yaw = -46, roll = -7, drop = 0.45, fore = 0.4, head = 4, headYaw = 32, leftArm = 66, leftSpread = -40, leftTwist = 18,
                rightArm = -8, rightSpread = 42, leftLeg = 20, rightLeg = -20, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.75, "smooth", EMPTY),
        },
    },
    -- The other one follows from above.
    FlayerRight = { shake = 2,
        wind = {
            key(0.5, "out", {
                pitch = 16, yaw = -22, roll = -14, head = -14, headYaw = 18, leftArm = -18, leftSpread = 34, rightArm = 142, rightSpread = 38,
                leftLeg = 16, rightLeg = -18, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.86, "smooth", {
                pitch = 19, yaw = -26, roll = -16, head = -16, headYaw = 20, leftArm = -22, leftSpread = 36, rightArm = 154, rightSpread = 42,
                leftLeg = 18, rightLeg = -21, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1, "in", {
                pitch = -6, yaw = 4, drop = 0.3, fore = 0.2, head = 0, headYaw = 0, leftArm = -26, leftSpread = 38, rightArm = 98, rightSpread = 16,
                leftLeg = 20, rightLeg = -22, leftLegSpread = 8, rightLegSpread = 8,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -34, yaw = 34, roll = 12, drop = 0.7, fore = 0.5, head = 18, headYaw = -20, leftArm = -40, leftSpread = 44, rightArm = 44, rightSpread = -40,
                leftLeg = 26, rightLeg = -30, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.32, "smooth", {
                pitch = -31, yaw = 30, roll = 10, drop = 0.65, fore = 0.4, head = 16, headYaw = -18, leftArm = -34, leftSpread = 42, rightArm = 38, rightSpread = -34,
                leftLeg = 23, rightLeg = -27, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.8, "smooth", EMPTY),
        },
    },
    -- Coils up low with both flails out, then lets go.
    FlayerWhirl = { shake = 3,
        wind = {
            key(0.45, "out", {
                pitch = -10, yaw = -62, drop = 0.9, head = 6, headYaw = 40, leftArm = 20, leftSpread = 74, rightArm = 20, rightSpread = 74,
                leftLeg = 14, rightLeg = -14, leftLegSpread = 22, rightLegSpread = 22,
            }),
            key(0.86, "smooth", {
                pitch = -12, yaw = -76, drop = 1.05, head = 6, headYaw = 46, leftArm = 24, leftSpread = 86, rightArm = 24, rightSpread = 86,
                leftLeg = 16, rightLeg = -16, leftLegSpread = 24, rightLegSpread = 24,
            }),
            key(1, "in", {
                pitch = -4, yaw = -20, drop = 0.6, head = 0, headYaw = 10, leftArm = 14, leftSpread = 98, rightArm = 14, rightSpread = 98,
                leftLeg = 6, rightLeg = -6, leftLegSpread = 20, rightLegSpread = 20,
            }),
        },
        after = {
            key(0.12, "out", {
                pitch = 6, yaw = 92, drop = 0.3, head = -10, headYaw = -30, leftArm = 6, leftSpread = 104, rightArm = 6, rightSpread = 104,
                leftLeg = -14, rightLeg = 14, leftLegSpread = 18, rightLegSpread = 18,
            }),
            key(0.34, "smooth", {
                pitch = 4, yaw = 104, drop = 0.4, head = -8, headYaw = -34, leftArm = 8, leftSpread = 84, rightArm = 8, rightSpread = 84,
                leftLeg = -14, rightLeg = 14, leftLegSpread = 18, rightLegSpread = 18,
            }),
            key(0.95, "smooth", EMPTY),
        },
    },
    -- Lowers one shoulder and drags the flails behind it.
    FlayerCharge = { shake = 2.5,
        wind = {
            key(0.45, "out", {
                pitch = -20, yaw = 24, roll = -6, drop = 0.6, fore = -0.5, head = 22, headYaw = -20, leftArm = -36, leftSpread = 12, rightArm = -42, rightSpread = 12,
                leftLeg = 26, rightLeg = -32,
            }),
            key(0.86, "smooth", {
                pitch = -24, yaw = 28, roll = -8, drop = 0.7, fore = -0.7, head = 26, headYaw = -24, leftArm = -44, leftSpread = 12, rightArm = -50, rightSpread = 12,
                leftLeg = 30, rightLeg = -36,
            }),
            key(1, "in", {
                pitch = -30, yaw = 20, roll = -6, drop = 0.5, fore = 0.2, head = 26, headYaw = -16, leftArm = -30, leftSpread = 16, rightArm = -34, rightSpread = 16,
                leftLeg = 2, rightLeg = -4,
            }),
        },
        after = {
            key(0.1, "out", {
                pitch = -38, yaw = 14, roll = -4, drop = 0.4, fore = 0.9, head = 30, headYaw = -10, leftArm = 24, leftSpread = 58, rightArm = 24, rightSpread = 58,
                leftLeg = -34, rightLeg = 32,
            }),
            key(0.42, "smooth", {
                pitch = -34, yaw = 10, roll = -2, drop = 0.4, fore = 0.8, head = 28, headYaw = -8, leftArm = 12, leftSpread = 46, rightArm = 12, rightSpread = 46,
                leftLeg = 30, rightLeg = -30,
            }),
            key(1.1, "smooth", EMPTY),
        },
    },

    -- Throws its head back until the bell hangs behind it, then bows. The bell rings.
    BellToll = { shake = 1,
        wind = {
            key(0.45, "out", {
                pitch = 20, rise = 0.15, head = -28, headRoll = -10, leftArm = 58, leftSpread = 62, rightArm = 16, rightSpread = 16, leftLeg = -4, rightLeg = 4,
            }),
            key(0.86, "smooth", {
                pitch = 25, rise = 0.25, head = -36, headRoll = -16, leftArm = 66, leftSpread = 74, rightArm = 18, rightSpread = 18, leftLeg = -6, rightLeg = 6,
            }),
            key(1, "in", { pitch = 0, head = -4, headRoll = 0, leftArm = 40, leftSpread = 40, rightArm = 14, rightSpread = 12, leftLeg = 2, rightLeg = -2 }),
        },
        after = {
            key(0.09, "out", {
                pitch = -40, drop = 0.5, fore = 0.3, head = 30, headRoll = 6, leftArm = -26, leftSpread = 40, rightArm = 22, rightSpread = 14, leftLeg = 8, rightLeg = -12,
            }),
            key(0.24, "smooth", { pitch = -32, drop = 0.4, fore = 0.2, head = 14, headRoll = -14, leftArm = -18, leftSpread = 32, rightArm = 20, rightSpread = 12 }),
            key(0.38, "smooth", { pitch = -22, drop = 0.2, head = 22, headRoll = 16, leftArm = 8, leftSpread = 18 }),
            key(0.65, "smooth", EMPTY),
        },
    },
    -- Lifts the staff with both hands and drives it into the floor. It rings somewhere else.
    BellKnell = { shake = 1.5,
        wind = {
            key(0.45, "out", {
                pitch = 8, yaw = -8, rise = 0.2, head = 2, headRoll = 0, leftArm = 84, leftSpread = -18, rightArm = 82, rightSpread = -8, wrist = 24,
            }),
            key(0.86, "smooth", {
                pitch = 11, yaw = -11, rise = 0.3, head = 2, headRoll = 0, leftArm = 98, leftSpread = -20, rightArm = 96, rightSpread = -10, wrist = 28,
            }),
            key(1, "in", { pitch = -6, head = 8, headRoll = 0, leftArm = 66, leftSpread = -16, rightArm = 62, rightSpread = -8, wrist = 12 }),
        },
        after = {
            key(0.08, "out", { pitch = -24, yaw = 6, drop = 0.6, head = 26, headRoll = 12, leftArm = 30, leftSpread = -14, rightArm = 22, rightSpread = -6, leftLeg = 14, rightLeg = -16 }),
            key(0.28, "smooth", { pitch = -21, yaw = 5, drop = 0.5, head = 24, headRoll = -8, leftArm = 32, leftSpread = -12, rightArm = 22, rightSpread = -4, leftLeg = 12, rightLeg = -14 }),
            key(0.62, "smooth", EMPTY),
        },
    },

    -- Heaves the blade over its head and lets it fall.
    CleaverChop = { shake = 2.5,
        wind = {
            key(0.5, "out", {
                pitch = 13, yaw = -8, roll = 0, head = -8, headYaw = 6, leftArm = 72, leftSpread = -14, rightArm = 142, rightSpread = 4, rightTwist = 0,
                wrist = 14, leftLeg = 16, rightLeg = -20, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.86, "smooth", {
                pitch = 17, yaw = -10, roll = 0, rise = 0.15, head = -11, headYaw = 8, leftArm = 80, leftSpread = -16, rightArm = 156, rightSpread = 4,
                rightTwist = 0, wrist = 20, leftLeg = 19, rightLeg = -23, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(1, "in", {
                pitch = -8, yaw = 0, roll = 0, drop = 0.3, fore = 0.2, head = 6, headYaw = 0, leftArm = 40, leftSpread = 4, rightArm = 96, rightSpread = 2,
                rightTwist = 0, wrist = 0, leftLeg = 22, rightLeg = -24,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -38, yaw = 8, roll = 0, drop = 0.8, fore = 0.5, head = 22, headYaw = -4, leftArm = -34, leftSpread = 30, rightArm = 36, rightSpread = -4,
                rightTwist = 0, wrist = -14, leftLeg = 28, rightLeg = -34,
            }),
            -- The blade is stuck. It has to be pulled out.
            key(0.4, "smooth", {
                pitch = -34, yaw = 6, roll = 3, drop = 0.75, fore = 0.4, head = 18, headYaw = -4, leftArm = -14, leftSpread = 24, rightArm = 34, rightSpread = -4,
                rightTwist = 0, wrist = -14, leftLeg = 26, rightLeg = -32,
            }),
            key(0.85, "smooth", EMPTY),
        },
    },
    -- Turns its back half way and tears the blade around itself, low over the floor.
    CleaverDrag = { shake = 2,
        wind = {
            key(0.45, "out", {
                pitch = -18, yaw = -46, roll = -12, drop = 0.6, head = 10, headYaw = 40, leftArm = 44, leftSpread = 6, rightArm = 20, rightSpread = 46,
                rightTwist = -76, wrist = -6, leftLeg = 22, rightLeg = -22, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(0.86, "smooth", {
                pitch = -20, yaw = -58, roll = -14, drop = 0.7, head = 10, headYaw = 48, leftArm = 50, leftSpread = 4, rightArm = 20, rightSpread = 56,
                rightTwist = -84, wrist = -6, leftLeg = 25, rightLeg = -25, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(1, "in", {
                pitch = -18, yaw = -6, roll = -4, drop = 0.7, fore = 0.1, head = 10, headYaw = 6, leftArm = 20, leftSpread = 30, rightArm = 40, rightSpread = 48,
                rightTwist = -36, wrist = -4, leftLeg = 6, rightLeg = -6, leftLegSpread = 14, rightLegSpread = 14,
            }),
        },
        after = {
            key(0.1, "out", {
                pitch = -20, yaw = 62, roll = 10, drop = 0.7, fore = 0.2, head = 8, headYaw = -46, leftArm = -30, leftSpread = 56, rightArm = 58, rightSpread = 6,
                rightTwist = 26, wrist = 0, leftLeg = -20, rightLeg = 20, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(0.3, "smooth", {
                pitch = -18, yaw = 70, roll = 11, drop = 0.65, fore = 0.2, head = 8, headYaw = -50, leftArm = -26, leftSpread = 50, rightArm = 54, rightSpread = 2,
                rightTwist = 30, wrist = 0, leftLeg = -20, rightLeg = 20, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(0.85, "smooth", EMPTY),
        },
    },

    -- Turns until one bowl hangs far behind it, then slings it forward.
    AcolyteCoals = { shake = 1.5,
        wind = {
            key(0.5, "out", {
                pitch = 9, yaw = -44, roll = 14, head = 2, headYaw = 38, leftArm = 30, leftSpread = 24, rightArm = -14, rightSpread = 26, leftLeg = 10, rightLeg = -12,
            }),
            key(0.86, "smooth", {
                pitch = 12, yaw = -54, roll = 18, head = 2, headYaw = 46, leftArm = 34, leftSpread = 24, rightArm = -18, rightSpread = 28, leftLeg = 12, rightLeg = -14,
            }),
            key(1, "in", {
                pitch = -4, yaw = -4, roll = 2, head = 8, headYaw = 4, leftArm = 14, leftSpread = 22, rightArm = 18, rightSpread = 22, leftLeg = 2, rightLeg = -2,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -22, yaw = 50, roll = -14, drop = 0.3, fore = 0.3, head = 14, headYaw = -36, leftArm = -14, leftSpread = 28, rightArm = 44, rightSpread = 18,
                leftLeg = -12, rightLeg = 12,
            }),
            key(0.24, "smooth", {
                pitch = -18, yaw = 44, roll = -10, drop = 0.25, fore = 0.2, head = 14, headYaw = -32, leftArm = -10, leftSpread = 26, rightArm = 38, rightSpread = 18,
                leftLeg = -10, rightLeg = 10,
            }),
            key(0.55, "smooth", EMPTY),
        },
    },
    -- The turn has already brought the other bowl behind it.
    AcolyteCoalsAgain = { shake = 1.5,
        wind = {
            key(0.45, "out", {
                pitch = 4, yaw = 56, roll = -16, head = 6, headYaw = -46, leftArm = -18, leftSpread = 30, rightArm = 40, rightSpread = 20, leftLeg = -14, rightLeg = 14,
            }),
            key(0.86, "smooth", {
                pitch = 6, yaw = 66, roll = -20, head = 6, headYaw = -54, leftArm = -22, leftSpread = 32, rightArm = 44, rightSpread = 20, leftLeg = -16, rightLeg = 16,
            }),
            key(1, "in", {
                pitch = -8, yaw = 10, roll = -2, head = 10, headYaw = -8, leftArm = 18, leftSpread = 22, rightArm = 14, rightSpread = 22, leftLeg = -2, rightLeg = 2,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -30, yaw = -52, roll = 16, drop = 0.45, fore = 0.4, head = 20, headYaw = 38, leftArm = 50, leftSpread = 16, rightArm = -20, rightSpread = 30,
                leftLeg = 14, rightLeg = -14,
            }),
            key(0.24, "smooth", {
                pitch = -26, yaw = -46, roll = 12, drop = 0.4, fore = 0.3, head = 18, headYaw = 34, leftArm = 44, leftSpread = 16, rightArm = -16, rightSpread = 28,
                leftLeg = 12, rightLeg = -12,
            }),
            key(0.55, "smooth", EMPTY),
        },
    },
    -- Stands up under the yoke for once, then bows so deep that both bowls run over.
    AcolytePour = { shake = 2,
        wind = {
            key(0.45, "out", { pitch = 19, rise = 0.2, head = -16, leftArm = 44, leftSpread = 48, rightArm = 44, rightSpread = 48, leftLeg = -4, rightLeg = -4 }),
            key(0.86, "smooth", { pitch = 24, rise = 0.3, head = -22, leftArm = 52, leftSpread = 56, rightArm = 52, rightSpread = 56, leftLeg = -6, rightLeg = -6 }),
            key(1, "in", { pitch = -4, drop = 0.2, head = 4, leftArm = 30, leftSpread = 40, rightArm = 30, rightSpread = 40 }),
        },
        after = {
            key(0.09, "out", { pitch = -50, drop = 0.9, fore = 0.1, head = 30, leftArm = -20, leftSpread = 34, rightArm = -20, rightSpread = 34, leftLeg = 16, rightLeg = -18 }),
            key(0.2, "smooth", { pitch = -46, roll = 9, drop = 0.85, head = 26, leftArm = -16, leftSpread = 32, rightArm = -16, rightSpread = 32, leftLeg = 15, rightLeg = -17 }),
            key(0.32, "smooth", { pitch = -38, roll = -7, drop = 0.6, head = 22, leftArm = -6, leftSpread = 28, rightArm = -6, rightSpread = 28, leftLeg = 11, rightLeg = -13 }),
            key(0.57, "smooth", EMPTY),
        },
    },

    -- Draws the grate back against its body, then runs with all its weight behind it.
    BulwarkShove = { shake = 2.5,
        wind = {
            key(0.45, "out", {
                pitch = 8, yaw = 24, drop = 0.6, fore = -0.5, head = -8, headYaw = -20, leftArm = -16, leftSpread = 4, rightArm = 34, rightSpread = 10,
                leftLeg = -20, rightLeg = 22, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.86, "smooth", {
                pitch = 10, yaw = 32, drop = 0.75, fore = -0.7, head = -10, headYaw = -28, leftArm = -22, leftSpread = 6, rightArm = 40, rightSpread = 10,
                leftLeg = -24, rightLeg = 26, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(1, "in", {
                pitch = -8, yaw = 4, drop = 0.6, fore = 0.1, head = 0, headYaw = -4, leftArm = 4, leftSpread = -4, rightArm = 4, rightSpread = 14,
                leftLeg = 2, rightLeg = -2, leftLegSpread = 10, rightLegSpread = 10,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -24, yaw = -36, drop = 0.5, fore = 0.9, head = 14, headYaw = 30, leftArm = 34, leftSpread = -16, rightArm = -44, rightSpread = 20,
                leftLeg = 34, rightLeg = -36, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.32, "smooth", {
                pitch = -22, yaw = -34, drop = 0.5, fore = 0.8, head = 14, headYaw = 28, leftArm = 32, leftSpread = -16, rightArm = -40, rightSpread = 20,
                leftLeg = -26, rightLeg = 26, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },
    -- Lifts the whole grate over its head with both arms and slams it down like a door.
    BulwarkSlam = { shake = 3,
        wind = {
            key(0.5, "out", {
                pitch = 12, yaw = -4, head = -12, headYaw = 2, leftArm = 104, leftSpread = -16, rightArm = 92, rightSpread = -18, leftLeg = 14, rightLeg = -14,
                leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.86, "smooth", {
                pitch = 15, yaw = -4, rise = 0.1, head = -15, headYaw = 2, leftArm = 120, leftSpread = -18, rightArm = 108, rightSpread = -20, leftLeg = 16, rightLeg = -16,
                leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(1, "in", {
                pitch = -4, yaw = -4, drop = 0.3, head = 0, headYaw = 2, leftArm = 74, leftSpread = -16, rightArm = 66, rightSpread = -14, leftLeg = 16, rightLeg = -16,
                leftLegSpread = 12, rightLegSpread = 12,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -30, yaw = -6, drop = 1, fore = 0.4, head = 18, headYaw = 4, leftArm = 22, leftSpread = -14, rightArm = 8, rightSpread = 10,
                leftLeg = 28, rightLeg = -30, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(0.4, "smooth", {
                pitch = -27, yaw = -6, drop = 0.95, fore = 0.3, head = 16, headYaw = 4, leftArm = 22, leftSpread = -14, rightArm = 4, rightSpread = 10,
                leftLeg = 26, rightLeg = -28, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },

    -- Dips the ladle low beside it and throws the slag in a high bow.
    SowerSlag = { shake = 1.5,
        wind = {
            key(0.5, "out", {
                pitch = -6, yaw = -40, roll = -12, drop = 0.4, head = 2, headYaw = 34, leftArm = 30, leftSpread = 26, rightArm = -12, rightSpread = 22,
                leftLeg = 16, rightLeg = -16, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.86, "smooth", {
                pitch = -6, yaw = -50, roll = -15, drop = 0.5, head = 2, headYaw = 42, leftArm = 34, leftSpread = 28, rightArm = -16, rightSpread = 26,
                leftLeg = 19, rightLeg = -19, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(1, "in", {
                pitch = 0, yaw = -6, roll = 0, drop = 0.1, head = -6, headYaw = 4, leftArm = 4, leftSpread = 30, rightArm = 44, rightSpread = 10,
                leftLeg = 4, rightLeg = -4, leftLegSpread = 9, rightLegSpread = 9,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = 11, yaw = 32, roll = 8, rise = 0.25, head = -16, headYaw = -24, leftArm = -34, leftSpread = 44, rightArm = 116, rightSpread = 6,
                wrist = 20, leftLeg = -18, rightLeg = 16,
            }),
            key(0.19, "smooth", {
                pitch = 9, yaw = 30, roll = 7, rise = 0.15, head = -14, headYaw = -22, leftArm = -30, leftSpread = 40, rightArm = 108, rightSpread = 6,
                wrist = 16, leftLeg = -16, rightLeg = 14,
            }),
            key(0.55, "smooth", EMPTY),
        },
    },
    -- Pulls the ladle across its body and swipes the floor in front of it clean.
    SowerScoop = { shake = 2,
        wind = {
            key(0.45, "out", {
                pitch = -12, yaw = 44, roll = 8, drop = 0.5, head = 2, headYaw = -36, leftArm = -26, leftSpread = 34, rightArm = 30, rightSpread = -30,
                rightTwist = 24, leftLeg = -18, rightLeg = 16, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.86, "smooth", {
                pitch = -14, yaw = 54, roll = 10, drop = 0.6, head = 2, headYaw = -44, leftArm = -30, leftSpread = 36, rightArm = 32, rightSpread = -36,
                rightTwist = 30, leftLeg = -21, rightLeg = 19, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(1, "in", {
                pitch = -16, yaw = 4, drop = 0.6, fore = 0.2, head = 4, headYaw = -4, leftArm = -10, leftSpread = 40, rightArm = 30, rightSpread = 6,
                leftLeg = -2, rightLeg = 2, leftLegSpread = 12, rightLegSpread = 12,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -16, yaw = -50, roll = -8, drop = 0.6, fore = 0.3, head = 6, headYaw = 38, leftArm = 40, leftSpread = 30, rightArm = 26, rightSpread = 50,
                rightTwist = -26, leftLeg = 20, rightLeg = -20, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.2, "smooth", {
                pitch = -14, yaw = -46, roll = -7, drop = 0.5, fore = 0.2, head = 4, headYaw = 34, leftArm = 34, leftSpread = 30, rightArm = 24, rightSpread = 44,
                rightTwist = -22, leftLeg = 17, rightLeg = -17, leftLegSpread = 11, rightLegSpread = 11,
            }),
            key(0.55, "smooth", EMPTY),
        },
    },

    -- Ducks behind its left fist with the right elbow cocked high, then punches straight through the gap.
    KilnJab = { shake = 2.5,
        wind = {
            key(0.45, "out", {
                pitch = -14, yaw = -30, roll = -10, drop = 0.7, fore = -0.4, head = 8, headYaw = 26, leftArm = 86, leftSpread = -22, rightArm = 6, rightSpread = 62,
                leftLeg = 20, rightLeg = -22, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.86, "smooth", {
                pitch = -17, yaw = -40, roll = -13, drop = 0.9, fore = -0.6, head = 10, headYaw = 34, leftArm = 94, leftSpread = -28, rightArm = 2, rightSpread = 74,
                leftLeg = 23, rightLeg = -25, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(1, "in", {
                pitch = -16, yaw = -4, roll = -3, drop = 0.6, fore = 0.1, head = 8, headYaw = 6, leftArm = 62, leftSpread = -6, rightArm = 42, rightSpread = 38,
                leftLeg = 10, rightLeg = -12, leftLegSpread = 9, rightLegSpread = 9,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -20, yaw = 44, drop = 0.45, fore = 0.9, head = 8, headYaw = -38, leftArm = 26, leftSpread = 18, rightArm = 92, rightSpread = -8,
                leftLeg = -32, rightLeg = 30, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.24, "smooth", {
                pitch = -18, yaw = 40, drop = 0.4, fore = 0.7, head = 8, headYaw = -34, leftArm = 30, leftSpread = 16, rightArm = 86, rightSpread = -6,
                leftLeg = -28, rightLeg = 26, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.95, "smooth", EMPTY),
        },
    },
    -- The left one comes around wide.
    KilnHook = { shake = 2.5,
        wind = {
            key(0.45, "out", {
                pitch = -4, yaw = 48, roll = 8, drop = 0.5, head = 4, headYaw = -40, leftArm = 44, leftSpread = 76, rightArm = 46, rightSpread = 2,
                leftLeg = -18, rightLeg = 18, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.86, "smooth", {
                pitch = -4, yaw = 60, roll = 10, drop = 0.6, head = 4, headYaw = -50, leftArm = 48, leftSpread = 90, rightArm = 48, rightSpread = 0,
                leftLeg = -21, rightLeg = 21, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(1, "in", {
                pitch = -12, yaw = 16, roll = 2, drop = 0.6, fore = 0.2, head = 6, headYaw = -14, leftArm = 60, leftSpread = 56, rightArm = 40, rightSpread = 8,
                leftLeg = -4, rightLeg = 4, leftLegSpread = 12, rightLegSpread = 12,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -20, yaw = -58, roll = -8, drop = 0.6, fore = 0.5, head = 10, headYaw = 46, leftArm = 74, leftSpread = -14, rightArm = 6, rightSpread = 34,
                leftLeg = 26, rightLeg = -26, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.32, "smooth", {
                pitch = -18, yaw = -62, roll = -9, drop = 0.6, fore = 0.4, head = 10, headYaw = 48, leftArm = 68, leftSpread = -12, rightArm = 8, rightSpread = 32,
                leftLeg = 25, rightLeg = -25, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.9, "smooth", EMPTY),
        },
    },
    -- Both furnaces over its head, then into the floor, down on one knee.
    KilnErupt = { shake = 3,
        wind = {
            key(0.5, "out", {
                pitch = 14, rise = 0.1, head = -14, leftArm = 142, leftSpread = 22, rightArm = 142, rightSpread = 22, leftLeg = 8, rightLeg = -8,
                leftLegSpread = 13, rightLegSpread = 13,
            }),
            key(0.86, "smooth", {
                pitch = 19, rise = 0.25, head = -19, leftArm = 160, leftSpread = 26, rightArm = 160, rightSpread = 26, leftLeg = 9, rightLeg = -9,
                leftLegSpread = 13, rightLegSpread = 13,
            }),
            key(1, "in", {
                pitch = -4, drop = 0.4, head = 0, leftArm = 108, leftSpread = 14, rightArm = 108, rightSpread = 14, leftLeg = 26, rightLeg = -26,
                leftLegSpread = 11, rightLegSpread = 11,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -46, drop = 1.35, fore = 0.2, head = 26, leftArm = 40, leftSpread = 12, rightArm = 40, rightSpread = 12, leftLeg = 56, rightLeg = -50,
                leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.38, "smooth", {
                pitch = -44, drop = 1.35, fore = 0.2, head = 14, leftArm = 38, leftSpread = 12, rightArm = 38, rightSpread = 12, leftLeg = 55, rightLeg = -49,
                leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.9, "smooth", EMPTY),
        },
    },

    -- Rises with both wings high, folds them and falls on you.
    MothDive = { shake = 1.5,
        wind = {
            key(0.5, "out", { pitch = 18, rise = 1.3, head = -12, leftArm = 14, leftSpread = 96, rightArm = 14, rightSpread = 96, leftLeg = 12, rightLeg = 18 }),
            key(0.86, "smooth", { pitch = 24, rise = 1.7, head = -18, leftArm = 18, leftSpread = 112, rightArm = 18, rightSpread = 112, leftLeg = 16, rightLeg = 22 }),
            key(1, "in", { pitch = -14, rise = 1.3, head = 4, leftArm = -8, leftSpread = 72, rightArm = -8, rightSpread = 72, leftLeg = -8, rightLeg = -4 }),
        },
        after = {
            key(0.09, "out", { pitch = -64, rise = 0.3, fore = 0.6, head = 46, leftArm = -46, leftSpread = 14, rightArm = -46, rightSpread = 14, leftLeg = -34, rightLeg = -30 }),
            key(0.34, "smooth", { pitch = -58, rise = 0.3, fore = 0.5, head = 42, leftArm = -40, leftSpread = 20, rightArm = -40, rightSpread = 20, leftLeg = -30, rightLeg = -26 }),
            key(0.8, "smooth", EMPTY),
        },
    },
    -- Wraps itself in its wings, then throws them open.
    MothDust = { shake = 2,
        wind = {
            key(0.45, "out", { pitch = -26, rise = 0.2, head = 28, leftArm = 62, leftSpread = -26, rightArm = 62, rightSpread = -26, leftLeg = 22, rightLeg = 28 }),
            key(0.86, "smooth", { pitch = -32, rise = 0.1, head = 34, leftArm = 74, leftSpread = -34, rightArm = 74, rightSpread = -34, leftLeg = 28, rightLeg = 34 }),
            key(1, "in", { pitch = -10, rise = 0.5, head = 14, leftArm = 48, leftSpread = 20, rightArm = 48, rightSpread = 20, leftLeg = 8, rightLeg = 12 }),
        },
        after = {
            key(0.09, "out", { pitch = 22, rise = 1, head = -22, leftArm = 8, leftSpread = 108, rightArm = 8, rightSpread = 108, leftLeg = -24, rightLeg = -20 }),
            key(0.2, "smooth", { pitch = 18, rise = 0.95, head = -18, leftArm = 6, leftSpread = 98, rightArm = 6, rightSpread = 98, leftLeg = -20, rightLeg = -16 }),
            key(0.52, "smooth", EMPTY),
        },
    },

    -- Draws the spear back past its hip. The shield stays up until it thrusts.
    PhalanxThrust = { shake = 1.5,
        wind = {
            key(0.5, "out", {
                pitch = 5, yaw = -42, drop = 0.3, fore = -0.5, head = -2, headYaw = 36, leftArm = 74, leftSpread = 0, rightArm = -30, rightSpread = 12,
                wrist = 24, leftLeg = 20, rightLeg = -24, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.86, "smooth", {
                pitch = 7, yaw = -52, drop = 0.4, fore = -0.7, head = -2, headYaw = 44, leftArm = 78, leftSpread = 4, rightArm = -38, rightSpread = 14,
                wrist = 30, leftLeg = 24, rightLeg = -28, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1, "in", {
                pitch = -4, yaw = -14, drop = 0.4, fore = 0.1, head = 2, headYaw = 12, leftArm = 50, leftSpread = 14, rightArm = 14, rightSpread = 8,
                wrist = -12, leftLeg = 26, rightLeg = -28, leftLegSpread = 7, rightLegSpread = 7,
            }),
        },
        after = {
            key(0.1, "out", {
                pitch = -16, yaw = 34, drop = 0.5, fore = 1.1, head = 8, headYaw = -28, leftArm = -14, leftSpread = 40, rightArm = 74, rightSpread = -6,
                wrist = -58, leftLeg = 34, rightLeg = -38, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.28, "smooth", {
                pitch = -15, yaw = 32, drop = 0.5, fore = 1, head = 8, headYaw = -26, leftArm = -10, leftSpread = 36, rightArm = 72, rightSpread = -6,
                wrist = -56, leftLeg = 33, rightLeg = -37, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.76, "smooth", EMPTY),
        },
    },
    -- Crouches behind both shields and beats them apart.
    PhalanxBash = { shake = 2.5,
        wind = {
            key(0.45, "out", {
                pitch = -26, yaw = 0, drop = 0.9, head = 20, headYaw = 0, leftArm = 82, leftSpread = -34, rightArm = 74, rightSpread = -34, wrist = 40,
                leftLeg = 36, rightLeg = -34, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.86, "smooth", {
                pitch = -31, yaw = 0, drop = 1.1, head = 24, headYaw = 0, leftArm = 88, leftSpread = -40, rightArm = 80, rightSpread = -40, wrist = 46,
                leftLeg = 42, rightLeg = -40, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(1, "in", {
                pitch = -14, yaw = 0, drop = 0.7, fore = 0.2, head = 10, headYaw = 0, leftArm = 78, leftSpread = -4, rightArm = 72, rightSpread = -4, wrist = 24,
                leftLeg = 32, rightLeg = -32, leftLegSpread = 10, rightLegSpread = 10,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = 8, yaw = 0, drop = 0.3, fore = 0.7, head = -10, headYaw = 0, leftArm = 60, leftSpread = 84, rightArm = 56, rightSpread = 84, wrist = 0,
                leftLeg = 26, rightLeg = -30, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.26, "smooth", {
                pitch = 6, yaw = 0, drop = 0.3, fore = 0.6, head = -8, headYaw = 0, leftArm = 56, leftSpread = 78, rightArm = 52, rightSpread = 78, wrist = 0,
                leftLeg = 24, rightLeg = -28, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.76, "smooth", EMPTY),
        },
    },

    -- Lifts the pen and strikes the first sign.
    ScribeVerse = { shake = 1,
        wind = {
            key(0.5, "out", {
                pitch = 5, yaw = -20, roll = -6, head = 0, headYaw = 14, leftArm = 60, leftSpread = -14, rightArm = 116, rightSpread = 34, leftLeg = 6, rightLeg = -10,
            }),
            key(0.86, "smooth", {
                pitch = 7, yaw = -26, roll = -8, head = -3, headYaw = 18, leftArm = 62, leftSpread = -12, rightArm = 126, rightSpread = 42, leftLeg = 8, rightLeg = -12,
            }),
            key(1, "in", {
                pitch = -4, yaw = -4, roll = -2, head = 10, headYaw = 2, leftArm = 56, leftSpread = -16, rightArm = 90, rightSpread = 14, leftLeg = 4, rightLeg = -6,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -18, yaw = 24, roll = 5, fore = 0.2, head = 22, headYaw = -16, leftArm = 46, leftSpread = -22, rightArm = 46, rightSpread = -34,
                leftLeg = -8, rightLeg = 8,
            }),
            key(0.22, "smooth", {
                pitch = -16, yaw = 22, roll = 4, fore = 0.2, head = 20, headYaw = -14, leftArm = 48, leftSpread = -22, rightArm = 46, rightSpread = -32,
                leftLeg = -7, rightLeg = 7,
            }),
            key(0.56, "smooth", EMPTY),
        },
    },
    -- Back the other way for the second.
    ScribeVerseAgain = { shake = 1,
        wind = {
            key(0.45, "out", {
                pitch = -4, yaw = 32, roll = 8, head = 10, headYaw = -26, leftArm = 34, leftSpread = 10, rightArm = 84, rightSpread = -46, leftLeg = -12, rightLeg = 10,
            }),
            key(0.86, "smooth", {
                pitch = -4, yaw = 40, roll = 10, head = 10, headYaw = -32, leftArm = 30, leftSpread = 14, rightArm = 90, rightSpread = -56, leftLeg = -14, rightLeg = 12,
            }),
            key(1, "in", {
                pitch = -6, yaw = 8, roll = 2, head = 12, headYaw = -6, leftArm = 42, leftSpread = 0, rightArm = 80, rightSpread = -10, leftLeg = -4, rightLeg = 2,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -8, yaw = -36, roll = -8, fore = 0.2, head = 12, headYaw = 28, leftArm = 60, leftSpread = -28, rightArm = 70, rightSpread = 52,
                leftLeg = 12, rightLeg = -14,
            }),
            key(0.22, "smooth", {
                pitch = -8, yaw = -32, roll = -7, fore = 0.2, head = 12, headYaw = 26, leftArm = 58, leftSpread = -26, rightArm = 66, rightSpread = 46,
                leftLeg = 11, rightLeg = -13,
            }),
            key(0.56, "smooth", EMPTY),
        },
    },
    -- The page and the pen go up together, and the last sign is stamped.
    ScribeVerseLast = { shake = 2,
        wind = {
            key(0.45, "out", { pitch = 14, rise = 0.25, roll = 0, head = -14, headRoll = 0, leftArm = 118, leftSpread = 24, rightArm = 142, rightSpread = 20, leftLeg = -6, rightLeg = -6 }),
            key(0.86, "smooth", { pitch = 18, rise = 0.4, roll = 0, head = -20, headRoll = 0, leftArm = 130, leftSpread = 30, rightArm = 156, rightSpread = 24, leftLeg = -8, rightLeg = -8 }),
            key(1, "in", { pitch = -2, rise = 0, roll = 0, head = 2, headRoll = 0, leftArm = 88, leftSpread = 10, rightArm = 104, rightSpread = 6, leftLeg = 8, rightLeg = -10 }),
        },
        after = {
            key(0.09, "out", {
                pitch = -42, drop = 0.7, fore = 0.3, roll = 0, head = 30, headRoll = 0, leftArm = 14, leftSpread = 40, rightArm = 24, rightSpread = -10,
                leftLeg = 30, rightLeg = -34,
            }),
            key(0.24, "smooth", {
                pitch = -38, drop = 0.65, fore = 0.3, roll = 0, head = 28, headRoll = 0, leftArm = 16, leftSpread = 36, rightArm = 24, rightSpread = -10,
                leftLeg = 28, rightLeg = -32,
            }),
            key(0.56, "smooth", EMPTY),
        },
    },
    -- One long stroke: the pen starts far out to the side and ends straight ahead.
    ScribeLine = { shake = 1.5,
        wind = {
            key(0.5, "out", {
                pitch = -2, yaw = -58, roll = -6, drop = 0.3, head = 6, headYaw = 50, leftArm = 26, leftSpread = 16, rightArm = 66, rightSpread = 62,
                leftLeg = 18, rightLeg = -20, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.86, "smooth", {
                pitch = -2, yaw = -70, roll = -8, drop = 0.4, head = 6, headYaw = 60, leftArm = 22, leftSpread = 22, rightArm = 70, rightSpread = 76,
                leftLeg = 21, rightLeg = -23, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(1, "in", {
                pitch = -6, yaw = -24, roll = -3, drop = 0.3, fore = 0.1, head = 8, headYaw = 20, leftArm = 14, leftSpread = 30, rightArm = 80, rightSpread = 40,
                leftLeg = 10, rightLeg = -12, leftLegSpread = 6, rightLegSpread = 6,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -14, yaw = 30, roll = 3, drop = 0.3, fore = 0.8, head = 10, headYaw = -26, leftArm = -26, leftSpread = 44, rightArm = 94, rightSpread = -12,
                leftLeg = -26, rightLeg = 26, leftLegSpread = 5, rightLegSpread = 5,
            }),
            key(0.24, "smooth", {
                pitch = -13, yaw = 28, roll = 3, drop = 0.3, fore = 0.7, head = 10, headYaw = -24, leftArm = -20, leftSpread = 40, rightArm = 90, rightSpread = -12,
                leftLeg = -23, rightLeg = 23, leftLegSpread = 5, rightLegSpread = 5,
            }),
            key(0.57, "smooth", EMPTY),
        },
    },

    -- Coils up with the censer across its body, then lets it fly all the way around.
    CenserSwing = { shake = 2,
        wind = {
            key(0.5, "out", {
                pitch = -8, yaw = 52, roll = 6, drop = 0.3, head = 6, headYaw = -44, leftArm = 24, leftSpread = 44, rightArm = 66, rightSpread = -44, wrist = 0,
                leftLeg = -12, rightLeg = 14, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.86, "smooth", {
                pitch = -10, yaw = 66, roll = 8, drop = 0.45, head = 6, headYaw = -54, leftArm = 26, leftSpread = 54, rightArm = 70, rightSpread = -54, wrist = 0,
                leftLeg = -15, rightLeg = 17, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1, "in", {
                pitch = -6, yaw = 24, roll = 2, drop = 0.3, head = 4, headYaw = -20, leftArm = 14, leftSpread = 50, rightArm = 78, rightSpread = -8, wrist = 0,
                leftLeg = -4, rightLeg = 6, leftLegSpread = 8, rightLegSpread = 8,
            }),
        },
        after = {
            key(0.1, "out", {
                pitch = 6, yaw = -60, roll = -8, drop = 0.1, head = 0, headYaw = 40, leftArm = -20, leftSpread = 40, rightArm = 84, rightSpread = 84, wrist = 8,
                leftLeg = 20, rightLeg = -22, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.34, "smooth", {
                pitch = 4, yaw = -76, roll = -9, drop = 0.15, head = 0, headYaw = 50, leftArm = -18, leftSpread = 34, rightArm = 74, rightSpread = 92, wrist = 4,
                leftLeg = 22, rightLeg = -24, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.82, "smooth", EMPTY),
        },
    },
    -- Lets the censer fall behind its shoulder and throws it out on the whole chain.
    CenserCast = { shake = 1.5,
        wind = {
            key(0.5, "out", {
                pitch = 14, yaw = -18, fore = -0.4, head = -8, headYaw = 14, leftArm = 58, leftSpread = -4, rightArm = 142, rightSpread = 20, wrist = 34,
                leftLeg = 16, rightLeg = -20,
            }),
            key(0.86, "smooth", {
                pitch = 19, yaw = -24, fore = -0.6, head = -12, headYaw = 18, leftArm = 66, leftSpread = -6, rightArm = 164, rightSpread = 24, wrist = 46,
                leftLeg = 20, rightLeg = -24,
            }),
            key(1, "in", {
                pitch = 0, yaw = -6, head = 0, headYaw = 4, leftArm = 40, leftSpread = 6, rightArm = 124, rightSpread = 14, wrist = 20, leftLeg = 8, rightLeg = -10,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -30, yaw = 22, drop = 0.4, fore = 0.9, head = 20, headYaw = -18, leftArm = -36, leftSpread = 26, rightArm = 82, rightSpread = -4, wrist = 14,
                leftLeg = -28, rightLeg = 28,
            }),
            key(0.24, "smooth", {
                pitch = -28, yaw = 20, drop = 0.4, fore = 0.8, head = 18, headYaw = -16, leftArm = -32, leftSpread = 24, rightArm = 80, rightSpread = -4, wrist = 10,
                leftLeg = -26, rightLeg = 26,
            }),
            key(0.8, "smooth", EMPTY),
        },
    },
    -- Leans in with the chain in both hands and tears it back across you.
    CenserDrag = { shake = 2,
        wind = {
            key(0.45, "out", {
                pitch = -22, yaw = -34, drop = 0.4, fore = 0.4, head = 16, headYaw = 28, leftArm = 62, leftSpread = 0, rightArm = 74, rightSpread = 56, wrist = -10,
                leftLeg = 24, rightLeg = -26, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.86, "smooth", {
                pitch = -26, yaw = -44, drop = 0.5, fore = 0.6, head = 18, headYaw = 36, leftArm = 70, leftSpread = 0, rightArm = 78, rightSpread = 70, wrist = -10,
                leftLeg = 28, rightLeg = -30, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(1, "in", {
                pitch = -8, yaw = -8, drop = 0.4, fore = 0.1, head = 8, headYaw = 6, leftArm = 48, leftSpread = 10, rightArm = 58, rightSpread = 26, wrist = -20,
                leftLeg = 8, rightLeg = -10, leftLegSpread = 9, rightLegSpread = 9,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = 14, yaw = 50, drop = 0.5, fore = -0.5, head = -8, headYaw = -42, leftArm = 4, leftSpread = 52, rightArm = 26, rightSpread = -36, wrist = -44,
                leftLeg = -24, rightLeg = 26, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.26, "smooth", {
                pitch = 11, yaw = 46, drop = 0.45, fore = -0.4, head = -6, headYaw = -38, leftArm = 2, leftSpread = 46, rightArm = 24, rightSpread = -32, wrist = -40,
                leftLeg = -21, rightLeg = 23, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.8, "smooth", EMPTY),
        },
    },

    -- Unfolds its arms low and wide, and lifts the song up with them.
    MenderMend = { shake = 0,
        wind = {
            key(0.5, "smooth", {
                pitch = -8, rise = 0.15, head = 18, headRoll = 0, leftArm = 34, leftSpread = 62, rightArm = 34, rightSpread = 62, leftLeg = -8, rightLeg = -8,
            }),
            key(0.86, "smooth", {
                pitch = -10, rise = 0.25, head = 20, headRoll = 0, leftArm = 32, leftSpread = 78, rightArm = 32, rightSpread = 78, leftLeg = -10, rightLeg = -10,
            }),
            key(1, "in", {
                pitch = 2, rise = 0.5, head = 0, headRoll = 0, leftArm = 70, leftSpread = 74, rightArm = 70, rightSpread = 74, leftLeg = -12, rightLeg = -12,
            }),
        },
        after = {
            key(0.12, "out", {
                pitch = 16, rise = 0.95, head = -26, headRoll = 0, leftArm = 138, leftSpread = 46, rightArm = 138, rightSpread = 46, leftLeg = -18, rightLeg = -12,
            }),
            key(0.36, "smooth", {
                pitch = 14, rise = 0.9, head = -24, headRoll = 0, leftArm = 134, leftSpread = 42, rightArm = 134, rightSpread = 42, leftLeg = -16, rightLeg = -11,
            }),
            key(0.68, "smooth", EMPTY),
        },
    },
    -- Reaches over its shoulder for one string and flings the note away.
    MenderNote = { shake = 1,
        wind = {
            key(0.5, "out", {
                pitch = 0, yaw = 26, roll = 6, head = 4, headYaw = -22, headRoll = -8, leftArm = 44, leftSpread = 10, rightArm = 122, rightSpread = -38,
                leftLeg = -6, rightLeg = 6,
            }),
            key(0.86, "smooth", {
                pitch = 0, yaw = 34, roll = 8, head = 2, headYaw = -28, headRoll = -10, leftArm = 40, leftSpread = 16, rightArm = 134, rightSpread = -50,
                leftLeg = -8, rightLeg = 8,
            }),
            key(1, "in", {
                pitch = -4, yaw = 6, roll = 2, head = 8, headYaw = -6, headRoll = -2, leftArm = 32, leftSpread = 24, rightArm = 112, rightSpread = -4,
                leftLeg = -2, rightLeg = 2,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -12, yaw = -34, roll = -6, fore = 0.3, head = 14, headYaw = 28, headRoll = 6, leftArm = 14, leftSpread = 34, rightArm = 82, rightSpread = 62,
                leftLeg = 14, rightLeg = -16,
            }),
            key(0.24, "smooth", {
                pitch = -11, yaw = -30, roll = -5, fore = 0.25, head = 14, headYaw = 24, headRoll = 5, leftArm = 18, leftSpread = 30, rightArm = 78, rightSpread = 56,
                leftLeg = 12, rightLeg = -14,
            }),
            key(0.66, "smooth", EMPTY),
        },
    },
    -- Draws breath with its elbows back, then screams.
    MenderChord = { shake = 2,
        wind = {
            key(0.5, "out", {
                pitch = 14, rise = 0.1, head = -14, headRoll = 0, leftArm = -34, leftSpread = 26, rightArm = -34, rightSpread = 26, leftLeg = 6, rightLeg = -12,
            }),
            key(0.86, "smooth", {
                pitch = 18, rise = 0.15, head = -20, headRoll = 0, leftArm = -48, leftSpread = 32, rightArm = -48, rightSpread = 32, leftLeg = 8, rightLeg = -14,
            }),
            key(1, "in", {
                pitch = -4, head = 0, headRoll = 0, leftArm = -8, leftSpread = 40, rightArm = -8, rightSpread = 40, leftLeg = 4, rightLeg = -6,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -40, drop = 0.3, fore = 0.6, head = 22, headRoll = 0, leftArm = 44, leftSpread = 64, rightArm = 44, rightSpread = 64, leftLeg = 24, rightLeg = -30,
            }),
            key(0.28, "smooth", {
                pitch = -37, drop = 0.3, fore = 0.5, head = 20, headRoll = 0, leftArm = 40, leftSpread = 58, rightArm = 40, rightSpread = 58, leftLeg = 22, rightLeg = -28,
            }),
            key(0.66, "smooth", EMPTY),
        },
    },

    -- Lays the crozier down flat behind its right side and mows.
    PrecentorSweep = { shake = 2.5,
        wind = {
            key(0.5, "out", {
                pitch = -2, yaw = -48, roll = -5, drop = 0.4, head = 2, headYaw = 40, leftArm = 44, leftSpread = 10, rightArm = 70, rightSpread = 66, wrist = -140,
                leftLeg = 16, rightLeg = -18, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.86, "smooth", {
                pitch = -3, yaw = -62, roll = -7, drop = 0.55, head = 2, headYaw = 52, leftArm = 48, leftSpread = 4, rightArm = 74, rightSpread = 84, wrist = -150,
                leftLeg = 20, rightLeg = -22, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(1, "in", {
                pitch = -10, yaw = -18, roll = -2, drop = 0.5, fore = 0.2, head = 6, headYaw = 14, leftArm = 24, leftSpread = 26, rightArm = 78, rightSpread = 42, wrist = -160,
                leftLeg = 6, rightLeg = -8, leftLegSpread = 10, rightLegSpread = 10,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -18, yaw = 48, roll = 6, drop = 0.5, fore = 0.5, head = 10, headYaw = -40, leftArm = -20, leftSpread = 46, rightArm = 80, rightSpread = -36, wrist = -160,
                leftLeg = -22, rightLeg = 24, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.28, "smooth", {
                pitch = -16, yaw = 52, roll = 6, drop = 0.5, fore = 0.4, head = 9, headYaw = -42, leftArm = -16, leftSpread = 42, rightArm = 78, rightSpread = -42, wrist = -150,
                leftLeg = -21, rightLeg = 23, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.96, "smooth", EMPTY),
        },
    },
    -- And back again.
    PrecentorReturn = { shake = 2.5,
        wind = {
            key(0.45, "out", {
                pitch = -12, yaw = 50, roll = 7, drop = 0.6, head = 8, headYaw = -42, leftArm = -14, leftSpread = 40, rightArm = 82, rightSpread = -48, wrist = -124,
                leftLeg = -20, rightLeg = 22, leftLegSpread = 13, rightLegSpread = 13,
            }),
            key(0.86, "smooth", {
                pitch = -12, yaw = 64, roll = 9, drop = 0.7, head = 8, headYaw = -52, leftArm = -22, leftSpread = 48, rightArm = 86, rightSpread = -62, wrist = -140,
                leftLeg = -24, rightLeg = 26, leftLegSpread = 13, rightLegSpread = 13,
            }),
            key(1, "in", {
                pitch = -8, yaw = 18, roll = 2, drop = 0.5, fore = 0.1, head = 6, headYaw = -14, leftArm = 4, leftSpread = 40, rightArm = 84, rightSpread = -20, wrist = -160,
                leftLeg = -6, rightLeg = 8, leftLegSpread = 13, rightLegSpread = 13,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -4, yaw = -54, roll = -7, drop = 0.4, fore = 0.4, head = 2, headYaw = 44, leftArm = 46, leftSpread = 52, rightArm = 86, rightSpread = 74, wrist = -164,
                leftLeg = 24, rightLeg = -26, leftLegSpread = 13, rightLegSpread = 13,
            }),
            key(0.3, "smooth", {
                pitch = -4, yaw = -60, roll = -8, drop = 0.4, fore = 0.3, head = 2, headYaw = 48, leftArm = 44, leftSpread = 48, rightArm = 82, rightSpread = 78, wrist = -150,
                leftLeg = 23, rightLeg = -25, leftLegSpread = 13, rightLegSpread = 13,
            }),
            key(0.96, "smooth", EMPTY),
        },
    },
    -- Raises the crozier upright over its head. The pipes fill, and it stamps the floor.
    PrecentorOrgan = { shake = 3,
        wind = {
            key(0.55, "out", {
                pitch = 10, rise = 0.15, head = -16, leftArm = 118, leftSpread = 60, rightArm = 128, rightSpread = 10, wrist = -128, leftLeg = 6, rightLeg = -6,
                leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.86, "smooth", {
                pitch = 14, rise = 0.3, head = -22, leftArm = 134, leftSpread = 70, rightArm = 150, rightSpread = 10, wrist = -150, leftLeg = 8, rightLeg = -8,
                leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(1, "in", {
                pitch = 2, rise = 0, head = -8, leftArm = 104, leftSpread = 76, rightArm = 104, rightSpread = 8, wrist = -104, leftLeg = 14, rightLeg = -14,
                leftLegSpread = 9, rightLegSpread = 9,
            }),
        },
        after = {
            key(0.1, "out", {
                pitch = -20, drop = 0.7, fore = 0.2, head = 10, leftArm = 58, leftSpread = 96, rightArm = 50, rightSpread = 4, wrist = -40, leftLeg = 34, rightLeg = -34,
                leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.44, "smooth", {
                pitch = -18, drop = 0.65, fore = 0.2, head = 6, leftArm = 60, leftSpread = 90, rightArm = 48, rightSpread = 4, wrist = -40, leftLeg = 33, rightLeg = -33,
                leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.96, "smooth", EMPTY),
        },
    },
    -- Conducts with the empty hand: up, a breath of silence, and down on you.
    PrecentorSermon = { shake = 1.5,
        wind = {
            key(0.5, "out", {
                pitch = 8, yaw = 18, roll = 3, head = -8, headYaw = -14, leftArm = 134, leftSpread = 24, rightArm = 20, rightSpread = 20, wrist = -20,
                leftLeg = -10, rightLeg = 8,
            }),
            key(0.86, "smooth", {
                pitch = 11, yaw = 24, roll = 4, head = -12, headYaw = -18, leftArm = 158, leftSpread = 26, rightArm = 18, rightSpread = 24, wrist = -18,
                leftLeg = -12, rightLeg = 10,
            }),
            key(1, "in", {
                pitch = -2, yaw = 0, roll = 0, head = 0, headYaw = 0, leftArm = 118, leftSpread = 12, rightArm = 22, rightSpread = 20, wrist = -22,
                leftLeg = 6, rightLeg = -4,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -18, yaw = -30, roll = -4, drop = 0.2, fore = 0.5, head = 12, headYaw = 26, leftArm = 62, leftSpread = -16, rightArm = 12, rightSpread = 32, wrist = -12,
                leftLeg = 30, rightLeg = -26,
            }),
            key(0.32, "smooth", {
                pitch = -16, yaw = -28, roll = -4, drop = 0.2, fore = 0.4, head = 10, headYaw = 24, leftArm = 58, leftSpread = -14, rightArm = 14, rightSpread = 30, wrist = -14,
                leftLeg = 28, rightLeg = -24,
            }),
            key(0.96, "smooth", EMPTY),
        },
    },
}

local GAITS: { [string]: Gait } = {
    -- Bounds: front and hind legs reach and gather. Standing, it sniffs about.
    CinderHound = { speed = 24, strideStuds = 11, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, sniff = math.sin(state.time * TAU / 1.4), math.sin(state.time * TAU / 5.3)
        motion.pitch += breath * 1.4 * still + 7 * math.sin(state.stride * 2) * walk
        motion.rise += 0.35 * math.abs(math.cos(state.stride)) * walk * sway
        motion.head += 5 * math.sin(state.time * TAU / 1.9) * still * sway - 10 * walk
        motion.headYaw += 20 * sniff * still * sway
        motion.roll += 4 * swing * sway
        motion.leftLeg += swing * 48 - 9 * walk
        motion.rightLeg += -swing * 48 + 9 * walk
        motion.dim += still * 0.15 * (1 + breath)
    end },
    -- The flails swing against its steps and pull it from side to side.
    IroncladFlayer = { speed = 7.6, strideStuds = 8.4, heavy = true, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath = math.sin(state.time * TAU / 3.2)
        local stomp = math.abs(math.sin(state.stride)) ^ 6 * walk
        motion.pitch += breath * 1.8 * still - 9 * walk - 3 * stomp
        motion.roll += -swing * 7 * sway
        motion.yaw += swing * 11 * sway
        motion.drop += 0.16 * stomp
        motion.head += 6 * walk
        motion.headYaw += -swing * 8 * sway
        motion.leftArm += breath * 2 * still - swing * 30
        motion.rightArm += breath * 2 * still + swing * 30
        motion.leftSpread += 4 * breath * still + 10 * walk
        motion.rightSpread += 4 * breath * still + 10 * walk
        motion.leftLeg += swing * 32 - 6 * walk
        motion.rightLeg += -swing * 32 + 6 * walk
        motion.dim += still * 0.12 * (1 + breath)
    end },
    -- Short steps under a heavy bell. The bell swings a little after every one.
    AshBellCantor = { speed = 8, strideStuds = 5.6, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, late = math.sin(state.time * TAU / 3.6), math.sin(state.stride - 1) * walk
        motion.pitch += breath * 1.5 * still - 5 * walk
        motion.roll += -swing * 4 * sway
        motion.head += 2 * breath * still - 3 * walk
        motion.headRoll += (10 * late + 6 * math.sin(state.time * TAU / 4.4) * still) * sway
        motion.leftArm += 3 * breath * still - swing * 8
        motion.rightArm += swing * 9 + 6 * walk
        motion.leftLeg += swing * 15
        motion.rightLeg += -swing * 15
        motion.dim += still * 0.18 * (1 + breath)
    end },
    -- A long step, then the leg on the side of the blade comes after. The blade scrapes along.
    SootCleaver = { speed = 10.8, strideStuds = 8, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, tug = math.sin(state.time * TAU / 2.6), math.max(math.sin(state.stride - 0.5), 0) * walk
        motion.pitch += breath * 2 * still - 8 * walk + 4 * tug
        motion.roll += -swing * 6 * sway - 3 * walk
        motion.drop += 0.22 * tug
        motion.head += 6 * walk - 3 * tug
        motion.headRoll += 5 * math.sin(state.time * TAU / 6.1) * still * sway
        motion.leftArm += 3 * breath * still - swing * 26 + 10 * walk
        motion.rightArm += -5 * tug
        motion.rightTwist += 7 * swing * sway
        motion.leftLeg += swing * 36 - 4 * walk
        motion.rightLeg += -swing * 22 + 6 * walk
        motion.dim += still * 0.14 * (1 + breath)
    end },
    -- Small quick steps. The yoke tips from side to side and the body follows it.
    BrazierAcolyte = { speed = 9, strideStuds = 6.8, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, late = math.sin(state.time * TAU / 4), math.sin(state.stride - 0.8) * walk
        motion.pitch += breath * 1.6 * still - 4 * walk
        motion.roll += (7 * late + 2.5 * math.sin(state.time * TAU / 5.2) * still) * sway
        motion.yaw += 5 * swing * sway
        motion.head += -2 * breath * still
        motion.headRoll += -5 * late * sway
        motion.leftArm += 2 * breath * still + 5 * late
        motion.rightArm += 2 * breath * still - 5 * late
        motion.leftLeg += swing * 20
        motion.rightLeg += -swing * 20
        motion.dim += still * 0.2 * (1 + breath)
    end },
    -- One heavy step at a time. The grate stays where it is, whatever the rest does.
    GrateBulwark = { speed = 6.2, strideStuds = 7, heavy = true, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath = math.sin(state.time * TAU / 3.8)
        local stomp = math.abs(math.sin(state.stride)) ^ 6 * walk
        motion.pitch += breath * 1.4 * still - 6 * walk - 2 * stomp
        motion.roll += -swing * 5 * sway
        motion.drop += 0.14 * stomp
        motion.head += 4 * walk
        motion.leftArm += breath * 1.2 * still + 7 * walk - 3 * stomp
        motion.rightArm += breath * 2 * still + swing * 20
        motion.leftLeg += swing * 25 - 5 * walk
        motion.rightLeg += -swing * 25 + 5 * walk
        motion.dim += still * 0.1 * (1 + breath)
    end },
    -- Strides like a farmer: each step swings the ladle and its tank pulls it back.
    SlagSower = { speed = 10.5, strideStuds = 9, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, bob = math.sin(state.time * TAU / 2.9), math.abs(math.sin(state.stride)) * walk
        motion.pitch += breath * 2 * still - 9 * walk + 3 * bob
        motion.yaw += swing * 13 * sway
        motion.roll += swing * 4 * sway
        motion.rise += 0.12 * bob * sway
        motion.head += 5 * walk
        motion.headYaw += -swing * 9 * sway
        motion.leftArm += 4 * breath * still + swing * 24
        motion.rightArm += 3 * breath * still - swing * 10 + 8 * walk
        motion.rightSpread += 6 * walk
        motion.leftLeg += -swing * 33 + 6 * walk
        motion.rightLeg += swing * 33 - 6 * walk
        motion.dim += still * 0.16 * (1 + breath)
    end },
    -- Rolls its shoulders over heavy steps, the fists up all the while.
    KilnReaver = { speed = 8.6, strideStuds = 8, heavy = true, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, bounce = math.sin(state.time * TAU / 1.9), math.abs(math.sin(state.stride)) * walk
        motion.pitch += breath * 1.8 * still - 6 * walk
        motion.yaw += -swing * 9 * sway - 10 * walk
        motion.headYaw += swing * 6 * sway + 9 * walk
        motion.roll += swing * 8 * sway
        motion.drop += 0.08 * (1 + breath) * still + 0.1 * bounce
        motion.head += 4 * walk
        motion.leftArm += 5 * breath * still - swing * 9
        motion.rightArm += -5 * breath * still + swing * 9
        motion.leftLeg += swing * 30 + 5 * walk
        motion.rightLeg += -swing * 30 - 5 * walk
        motion.dim += still * 0.22 * (1 + breath)
    end },
    -- Flies: quick, deep wing beats when it moves, slow ones when it hangs in the air.
    MothVesper = { speed = 16, strideStuds = 9, heavy = false, add = function(motion, walk, state, sway)
        local still = 1 - walk
        local slow, fast = math.sin(state.time * TAU / 1.6), math.sin(state.time * TAU / 0.42)
        local beat = 12 * slow * still + 26 * fast * walk
        motion.leftSpread += beat + 10 * walk
        motion.rightSpread += beat + 10 * walk
        motion.leftArm += -0.3 * beat - 6 * walk
        motion.rightArm += -0.3 * beat - 6 * walk
        motion.rise += (-0.1 * slow * still - 0.14 * fast * walk) * sway + 0.15 * walk
        motion.pitch += 1.6 * slow * still - 20 * walk
        motion.roll += 7 * math.sin(state.time * TAU / 1.3) * walk * sway
        motion.head += 14 * walk
        motion.leftLeg += 1.5 * slow - 14 * walk
        motion.rightLeg += -1.5 * slow - 14 * walk
        motion.dim += still * 0.18 * (1 + slow)
    end },
    -- Marches: short, even steps and nothing else moves.
    RelicPhalanx = { speed = 7.4, strideStuds = 6.6, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, tread = math.sin(state.time * TAU / 3.4), math.abs(math.sin(state.stride)) ^ 4 * walk
        motion.pitch += breath * 1.3 * still - 5 * walk
        motion.roll += swing * 1.6 * sway
        motion.drop += 0.08 * tread
        motion.head += 3 * walk
        motion.leftArm += 1.4 * breath * still + 6 * walk - 3 * tread
        motion.rightArm += 1.4 * breath * still + 3 * tread
        motion.leftLeg += swing * 24 - 5 * walk
        motion.rightLeg += -swing * 24 + 5 * walk
        motion.dim += still * 0.1 * (1 + breath)
    end },
    -- Shuffles after its own page. Only the head goes from line to line.
    CinderScribe = { speed = 8.45, strideStuds = 6.4, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, reading = math.sin(state.time * TAU / 3.7), math.sin(state.time * TAU / 2.3)
        motion.pitch += breath * 1.5 * still - 5 * walk
        motion.roll += swing * 3 * sway
        motion.yaw += -swing * 4 * sway
        motion.headYaw += 9 * reading * sway
        motion.head += 1.5 * breath
        motion.leftArm += 1.5 * breath * still + 3 * swing
        motion.rightArm += 3 * reading * still - 3 * swing
        motion.leftLeg += swing * 22 - 2 * walk
        motion.rightLeg += -swing * 22 + 3 * walk
        motion.dim += still * 0.16 * (1 + breath)
    end },
    -- A procession: the censer swings once with every pair of steps, and lags behind the hand.
    CenserWarden = { speed = 7.8, strideStuds = 8.4, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, idle = math.sin(state.time * TAU / 3.8), math.sin(state.time * TAU / 2.6)
        motion.pitch += breath * 1.2 * still - 4 * walk
        motion.roll += swing * 2.4 * sway
        motion.head += 2 * walk
        motion.rightArm += 3 * idle * still + 16 * swing
        motion.wrist += 9 * math.sin(state.time * TAU / 2.6 - 0.7) * still + 22 * math.sin(state.stride - 0.9) * walk
        motion.leftArm += 1.2 * breath
        motion.leftLeg += swing * 27 - 3 * walk
        motion.rightLeg += -swing * 27 + 3 * walk
        motion.dim += still * 0.14 * (1 + breath)
    end },
    -- Glides on small steps, its head nodding with a song.
    ChoirMender = { speed = 8.6, strideStuds = 6.6, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, song = math.sin(state.time * TAU / 3.1), math.sin(state.time * TAU / 1.9)
        motion.pitch += breath * 1.6 * still - 6 * walk
        motion.roll += 2.5 * song * sway
        motion.rise += (0.06 + 0.06 * breath) * sway
        motion.headRoll += 5 * song * sway
        motion.headYaw += 4 * breath * sway
        motion.leftArm += 1.4 * breath
        motion.rightArm += 1.4 * breath
        motion.leftLeg += swing * 11
        motion.rightLeg += -swing * 11
        motion.dim += still * 0.2 * (1 + song)
    end },
    -- Strides upright and plants the crozier with every second step.
    FurnacePrecentor = { speed = 5.7, strideStuds = 6.8, heavy = true, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, lift = math.sin(state.time * TAU / 4.2), math.max(math.cos(state.stride), 0) * walk
        motion.pitch += breath * 1.4 * still - 4 * walk
        motion.yaw += -swing * 5 * sway
        motion.headYaw += swing * 4 * sway
        motion.roll += swing * 3 * sway
        motion.drop += 0.08 * math.abs(math.sin(state.stride)) * walk
        motion.leftArm += 3 * breath * still - 6 * swing
        motion.leftSpread += 2 * breath * still
        motion.rightArm += breath * still + 24 * lift
        motion.wrist += -breath * still - 24 * lift
        motion.leftLeg += swing * 28 + 3 * walk
        motion.rightLeg += -swing * 28 - 3 * walk
        motion.dim += still * 0.2 * (1 + breath)
    end },
}

return table.freeze({ STANCES = STANCES, CLIPS = CLIPS, GAITS = GAITS })
