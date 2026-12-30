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
}

return table.freeze({ STANCES = STANCES, CLIPS = CLIPS, GAITS = GAITS })
