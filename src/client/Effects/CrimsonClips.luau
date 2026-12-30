--!strict
-- How the enemies of Floors 26 to 50 stand, walk and attack. EnemyClips explains the numbers, StalkerMotion the gaits.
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
    -- Side-on, blade out, the other hand up behind it.
    MirrorDuelist = {
        pitch = 2, yaw = 34, drop = 0.15, head = 0, headYaw = -30, leftArm = -20, leftSpread = 30, rightArm = 8, rightSpread = 28, leftLeg = -12, rightLeg = 12, leftLegSpread = 4, rightLegSpread = 4,
    },
    -- The lance couched under its arm, its head low behind it.
    ShardLancer = {
        pitch = -10, yaw = -16, drop = 0.1, head = 10, headYaw = 14, leftArm = 34, leftSpread = -14, rightArm = 8, rightSpread = 12, wrist = 4, leftLeg = 14, rightLeg = -14, leftLegSpread = 4, rightLegSpread = 4,
    },
    -- Crouched under its hat, both daggers held back.
    CrimsonVeil = {
        pitch = -20, drop = 0.35, head = 14, leftArm = -26, leftSpread = 32, rightArm = -26, rightSpread = 32, leftLeg = 16, rightLeg = -16, leftLegSpread = 6, rightLegSpread = 6,
    },
    -- Hunched over its maul, legs wide.
    PaneShatterer = {
        pitch = -7, roll = 5, drop = 0.2, head = -4, leftArm = 16, leftSpread = 14, rightArm = -4, rightSpread = 12, leftLeg = 4, rightLeg = -4, leftLegSpread = 12, rightLegSpread = 12,
    },
    -- Half turned behind its shield, the baton held out beside it.
    PrismAegis = {
        pitch = -2, yaw = -24, drop = 0.2, head = 0, headYaw = 22, leftArm = 14, leftSpread = -10, rightArm = 34, rightSpread = 26, wrist = -20, leftLeg = 8, rightLeg = -8, leftLegSpread = 8, rightLegSpread = 8,
    },
    -- Hands up like somebody who conducts.
    EchoCantor = {
        pitch = 2, yaw = 0, drop = 0, head = -6, leftArm = 36, leftSpread = 20, rightArm = 36, rightSpread = 20, leftLeg = 3, rightLeg = -3,
    },
    -- Upright. The glaive stands beside it like a staff.
    GlassTribune = {
        pitch = 3, yaw = -14, drop = 0, head = -4, headYaw = 12, leftArm = -12, leftSpread = 24, rightArm = 6, rightSpread = 16, wrist = -4, leftLeg = 6, rightLeg = -6, leftLegSpread = 6, rightLegSpread = 6,
    },
}

local CLIPS: { [string]: Clip } = {
    -- Draws the blade back to its hip and flies after its point.
    DuelistLunge = { shake = 1.5,
        wind = {
            key(0.5, "out", {
                pitch = 10, yaw = 46, drop = 0.35, fore = -0.5, head = -4, headYaw = -40, leftArm = -54, leftSpread = 44,
                rightArm = -10, rightSpread = 44, wrist = 12, leftLeg = 20, rightLeg = -18, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.86, "smooth", {
                pitch = 13, yaw = 54, drop = 0.45, fore = -0.7, head = -6, headYaw = -46, leftArm = -68, leftSpread = 50,
                rightArm = -14, rightSpread = 50, wrist = 14, leftLeg = 24, rightLeg = -22, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(1, "in", {
                pitch = 0, yaw = 36, drop = 0.4, fore = 0.2, head = 2, headYaw = -30, leftArm = -40, leftSpread = 40,
                rightArm = 4, rightSpread = 32, wrist = 4, leftLeg = -4, rightLeg = 8, leftLegSpread = 6, rightLegSpread = 6,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -22, yaw = 20, drop = 0.5, fore = 1.4, head = 16, headYaw = -16, leftArm = -76, leftSpread = 26,
                rightArm = 22, rightSpread = 14, wrist = 0, leftLeg = -44, rightLeg = 46, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.3, "smooth", {
                pitch = -20, yaw = 20, drop = 0.5, fore = 1.2, head = 15, headYaw = -16, leftArm = -72, leftSpread = 26,
                rightArm = 20, rightSpread = 14, wrist = 0, leftLeg = -42, rightLeg = 44, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.8, "smooth", EMPTY),
        },
    },
    -- Turns its wrist over and cuts back across.
    DuelistFlick = { shake = 1,
        wind = {
            key(0.5, "smooth", {
                pitch = 6, yaw = 54, roll = -10, drop = 0.1, head = 0, headYaw = -46, leftArm = -4, leftSpread = 50,
                rightArm = 76, rightSpread = -32, wrist = -34, leftLeg = -8, rightLeg = 14, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(0.86, "smooth", {
                pitch = 8, yaw = 62, roll = -13, drop = 0.1, head = -1, headYaw = -52, leftArm = -4, leftSpread = 58,
                rightArm = 88, rightSpread = -44, wrist = -44, leftLeg = -10, rightLeg = 16, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(1, "in", {
                pitch = -4, yaw = 28, drop = 0.2, head = 4, headYaw = -24, leftArm = -10, leftSpread = 50,
                rightArm = 70, rightSpread = -4, wrist = -24, leftLeg = -4, rightLeg = 8, leftLegSpread = 4, rightLegSpread = 4,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -10, yaw = -24, roll = -8, drop = 0.2, fore = 0.4, head = 6, headYaw = 22, leftArm = -30,
                leftSpread = 54, rightArm = 50, rightSpread = 74, wrist = 6, leftLeg = 18, rightLeg = -16, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(0.24, "smooth", {
                pitch = -9, yaw = -28, roll = -8, drop = 0.2, fore = 0.3, head = 6, headYaw = 26, leftArm = -28,
                leftSpread = 50, rightArm = 46, rightSpread = 78, wrist = 6, leftLeg = 17, rightLeg = -15, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(0.56, "smooth", EMPTY),
        },
    },
    -- The blade goes up in front of its mask and stays there. If nobody hits it, it lowers it with a bow.
    DuelistGuard = { shake = 0,
        wind = {
            key(0.3, "out", {
                pitch = 5, yaw = 8, drop = 0.25, head = -4, headYaw = -6, leftArm = 78, leftSpread = -26,
                rightArm = 88, rightSpread = -20, wrist = 0, leftLeg = 10, rightLeg = -10, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.86, "smooth", {
                pitch = 6, yaw = 8, drop = 0.3, head = -5, headYaw = -6, leftArm = 80, leftSpread = -28,
                rightArm = 90, rightSpread = -22, wrist = 0, leftLeg = 11, rightLeg = -11, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1, "in", {
                pitch = 2, yaw = 10, drop = 0.2, head = 0, headYaw = -8, leftArm = 62, leftSpread = -10,
                rightArm = 70, rightSpread = 0, wrist = 0, leftLeg = 8, rightLeg = -8, leftLegSpread = 8, rightLegSpread = 8,
            }),
        },
        after = {
            key(0.1, "out", {
                pitch = -14, yaw = 16, drop = 0.1, head = 14, headYaw = -10, leftArm = 24, leftSpread = 20,
                rightArm = 22, rightSpread = 46, wrist = -20, leftLeg = 2, rightLeg = -2, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.3, "smooth", {
                pitch = -16, yaw = 18, drop = 0.1, head = 16, headYaw = -10, leftArm = 10, leftSpread = 26,
                rightArm = -8, rightSpread = 54, wrist = -24, leftLeg = 0, rightLeg = 0, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.58, "smooth", EMPTY),
        },
    },
    -- Rolls the hit off its blade, over its head, and throws itself after the point.
    DuelistRiposte = { shake = 1.5,
        wind = {
            key(0.5, "smooth", {
                pitch = 14, yaw = 34, roll = 10, drop = 0.5, fore = -0.4, head = -10, headYaw = -26, leftArm = 40,
                leftSpread = 56, rightArm = 92, rightSpread = 44, wrist = -60, leftLeg = 24, rightLeg = -20, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.86, "smooth", {
                pitch = 17, yaw = 40, roll = 13, drop = 0.6, fore = -0.5, head = -12, headYaw = -32, leftArm = 46,
                leftSpread = 64, rightArm = 102, rightSpread = 50, wrist = -76, leftLeg = 28, rightLeg = -24, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(1, "in", {
                pitch = 2, yaw = 18, roll = 4, drop = 0.5, fore = 0.4, head = 0, headYaw = -14, leftArm = 10,
                leftSpread = 54, rightArm = 84, rightSpread = 26, wrist = -56, leftLeg = 0, rightLeg = 6, leftLegSpread = 9, rightLegSpread = 9,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -32, yaw = -16, roll = -6, drop = 0.7, fore = 1.7, head = 26, headYaw = 14, leftArm = -40,
                leftSpread = 64, rightArm = 62, rightSpread = -8, wrist = -26, leftLeg = -50, rightLeg = 48, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.28, "smooth", {
                pitch = -29, yaw = -15, roll = -5, drop = 0.65, fore = 1.5, head = 24, headYaw = 13, leftArm = -38,
                leftSpread = 58, rightArm = 58, rightSpread = -8, wrist = -26, leftLeg = -47, rightLeg = 45, leftLegSpread = 9, rightLegSpread = 9,
            }),
            key(0.78, "smooth", EMPTY),
        },
    },
    -- Sinks behind the lance until it lies level, scrapes once with its foot, and goes.
    LancerCharge = { shake = 2.5,
        wind = {
            key(0.5, "out", {
                pitch = -22, yaw = -30, drop = 0.55, fore = -0.4, head = 22, headYaw = 28, leftArm = 60, leftSpread = -22,
                rightArm = -30, rightSpread = 12, wrist = 50, leftLeg = 34, rightLeg = -32, leftLegSpread = 7, rightLegSpread = 7,
            }),
            key(0.86, "smooth", {
                pitch = -26, yaw = -38, drop = 0.7, fore = -0.6, head = 25, headYaw = 35, leftArm = 68, leftSpread = -26,
                rightArm = -36, rightSpread = 12, wrist = 60, leftLeg = 40, rightLeg = -38, leftLegSpread = 7, rightLegSpread = 7,
            }),
            key(1, "in", {
                pitch = -24, yaw = -14, drop = 0.5, fore = 0.3, head = 22, headYaw = 12, leftArm = 30, leftSpread = -4,
                rightArm = -4, rightSpread = 10, wrist = 28, leftLeg = 8, rightLeg = -10, leftLegSpread = 7, rightLegSpread = 7,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -32, yaw = 14, drop = 0.4, fore = 1.5, head = 30, headYaw = -12, leftArm = -46, leftSpread = 22,
                rightArm = 30, rightSpread = 6, wrist = 2, leftLeg = -44, rightLeg = 40, leftLegSpread = 5, rightLegSpread = 5,
            }),
            key(0.42, "smooth", {
                pitch = -30, yaw = 12, drop = 0.4, fore = 1.3, head = 28, headYaw = -10, leftArm = -42, leftSpread = 20,
                rightArm = 28, rightSpread = 6, wrist = 2, leftLeg = -40, rightLeg = 36, leftLegSpread = 5, rightLegSpread = 5,
            }),
            key(0.7, "out", {
                pitch = 10, yaw = -6, drop = 0.4, head = -6, headYaw = 6, leftArm = 30, leftSpread = 20,
                rightArm = 20, rightSpread = 16, wrist = -8, leftLeg = 22, rightLeg = -22, leftLegSpread = 7, rightLegSpread = 7,
            }),
            key(1.2, "smooth", EMPTY),
        },
    },
    -- Swings the lance up over its shoulder as it turns.
    LancerReturn = { shake = 2,
        wind = {
            key(0.5, "smooth", {
                pitch = 8, yaw = -20, roll = -6, drop = 0.2, head = -4, headYaw = 18, leftArm = 60, leftSpread = 24,
                rightArm = 96, rightSpread = 26, wrist = -84, leftLeg = -14, rightLeg = 18, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.86, "smooth", {
                pitch = 11, yaw = -26, roll = -8, drop = 0.25, fore = -0.4, head = -6, headYaw = 24, leftArm = 70,
                leftSpread = 28, rightArm = 108, rightSpread = 32, wrist = -94, leftLeg = -18, rightLeg = 22, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1, "in", {
                pitch = -6, yaw = -2, drop = 0.2, fore = 0.3, head = 6, headYaw = 2, leftArm = 30, leftSpread = 26,
                rightArm = 92, rightSpread = 18, wrist = -80, leftLeg = -2, rightLeg = 4, leftLegSpread = 8, rightLegSpread = 8,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -30, yaw = 32, roll = 6, drop = 0.3, fore = 1.4, head = 24, headYaw = -28, leftArm = -34,
                leftSpread = 46, rightArm = 76, rightSpread = -6, wrist = -46, leftLeg = 42, rightLeg = -42, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.38, "smooth", {
                pitch = -28, yaw = 30, roll = 5, drop = 0.3, fore = 1.2, head = 22, headYaw = -26, leftArm = -30,
                leftSpread = 42, rightArm = 72, rightSpread = -6, wrist = -46, leftLeg = 38, rightLeg = -38, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.64, "out", {
                pitch = 8, yaw = 4, drop = 0.4, head = -4, headYaw = -4, leftArm = 26, leftSpread = 22,
                rightArm = 30, rightSpread = 14, wrist = -20, leftLeg = -16, rightLeg = 18, leftLegSpread = 7, rightLegSpread = 7,
            }),
            key(1.14, "smooth", EMPTY),
        },
    },
    -- Turns side-on, the lance far back at its hip, and drives it home.
    LancerPierce = { shake = 1.5,
        wind = {
            key(0.5, "out", {
                pitch = 8, yaw = -50, roll = 9, drop = 0.2, head = -2, headYaw = 44, leftArm = 62, leftSpread = 36,
                rightArm = -24, rightSpread = 36, wrist = 16, leftLeg = 20, rightLeg = -20, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.86, "smooth", {
                pitch = 11, yaw = -60, roll = 13, drop = 0.3, fore = -0.4, head = -3, headYaw = 54, leftArm = 66,
                leftSpread = 48, rightArm = -30, rightSpread = 44, wrist = 18, leftLeg = 24, rightLeg = -24, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(1, "in", {
                pitch = -2, yaw = -18, roll = 3, drop = 0.3, fore = 0.2, head = 2, headYaw = 16, leftArm = 36,
                leftSpread = 30, rightArm = -4, rightSpread = 16, wrist = 4, leftLeg = 4, rightLeg = -4, leftLegSpread = 6, rightLegSpread = 6,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -14, yaw = 46, drop = 0.4, fore = 1, head = 10, headYaw = -40, leftArm = -34, leftSpread = 20,
                rightArm = 38, rightSpread = -18, wrist = -24, leftLeg = -26, rightLeg = 32, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.3, "smooth", {
                pitch = -13, yaw = 42, drop = 0.4, fore = 0.9, head = 9, headYaw = -36, leftArm = -30, leftSpread = 18,
                rightArm = 36, rightSpread = -16, wrist = -24, leftLeg = -24, rightLeg = 30, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.74, "smooth", EMPTY),
        },
    },
    -- Folds up around the lance while the halo fills, then throws its chest out.
    LancerHalo = { shake = 2.5,
        wind = {
            key(0.5, "out", {
                pitch = -24, yaw = 0, drop = 0.4, head = 26, headYaw = 0, leftArm = 78, leftSpread = -44,
                rightArm = 62, rightSpread = -36, wrist = 40, leftLeg = 6, rightLeg = -6, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(0.86, "smooth", {
                pitch = -30, yaw = 0, drop = 0.55, head = 32, headYaw = 0, leftArm = 86, leftSpread = -52,
                rightArm = 68, rightSpread = -42, wrist = 48, leftLeg = 8, rightLeg = -8, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(1, "in", {
                pitch = -8, yaw = 0, drop = 0.2, head = 8, headYaw = 0, leftArm = 60, leftSpread = 0,
                rightArm = 44, rightSpread = 6, wrist = 40, leftLeg = 4, rightLeg = -4, leftLegSpread = 4, rightLegSpread = 4,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = 24, yaw = 0, rise = 0.5, head = -28, headYaw = 0, leftArm = 28, leftSpread = 86,
                rightArm = 14, rightSpread = 76, wrist = 56, leftLeg = -14, rightLeg = -20, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.34, "smooth", {
                pitch = 21, yaw = 0, rise = 0.4, head = -25, headYaw = 0, leftArm = 26, leftSpread = 80,
                rightArm = 12, rightSpread = 70, wrist = 52, leftLeg = -12, rightLeg = -17, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.76, "smooth", EMPTY),
        },
    },
    -- Goes down until its hat hides it, blades crossed, and is gone.
    VeilPass = { shake = 1.5,
        wind = {
            key(0.5, "out", {
                pitch = -32, drop = 0.75, fore = -0.4, head = 30, leftArm = 46, leftSpread = -30,
                rightArm = 46, rightSpread = -30, leftLeg = 36, rightLeg = -38, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.86, "smooth", {
                pitch = -37, drop = 0.9, fore = -0.6, head = 35, leftArm = 54, leftSpread = -38,
                rightArm = 54, rightSpread = -38, leftLeg = 42, rightLeg = -44, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(1, "in", {
                pitch = -30, drop = 0.5, fore = 0.4, head = 26, leftArm = 20, leftSpread = 0,
                rightArm = 20, rightSpread = 0, leftLeg = 8, rightLeg = -10, leftLegSpread = 8, rightLegSpread = 8,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -44, drop = 0.2, fore = 1.6, head = 38, leftArm = -58, leftSpread = 58,
                rightArm = -58, rightSpread = 58, leftLeg = -50, rightLeg = 46, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(0.28, "smooth", {
                pitch = -41, drop = 0.2, fore = 1.3, head = 36, leftArm = -54, leftSpread = 54,
                rightArm = -54, rightSpread = 54, leftLeg = -46, rightLeg = 42, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(0.44, "out", {
                pitch = -6, drop = 0.6, head = 8, leftArm = 10, leftSpread = 40, rightArm = 10,
                rightSpread = 40, leftLeg = 26, rightLeg = -28, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.76, "smooth", EMPTY),
        },
    },
    -- Already turned around, one dagger high.
    VeilBackstab = { shake = 1,
        wind = {
            key(0.55, "smooth", {
                pitch = 7, yaw = -38, roll = -9, drop = 0.1, head = -3, headYaw = 33, leftArm = 52,
                leftSpread = -7, rightArm = 106, rightSpread = 17, leftLeg = 18, rightLeg = -14, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.86, "smooth", {
                pitch = 8, yaw = -42, roll = -10, drop = 0.1, head = -4, headYaw = 36, leftArm = 56,
                leftSpread = -8, rightArm = 114, rightSpread = 18, leftLeg = 22, rightLeg = -18, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(1, "in", {
                pitch = -10, yaw = -8, roll = 0, drop = 0.2, fore = 0.3, head = 8, headYaw = 8, leftArm = 24,
                leftSpread = 8, rightArm = 92, rightSpread = 2, leftLeg = 4, rightLeg = 0, leftLegSpread = 6, rightLegSpread = 6,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -34, yaw = 38, roll = 10, drop = 0.4, fore = 1, head = 26, headYaw = -32, leftArm = -32,
                leftSpread = 34, rightArm = 36, rightSpread = -34, leftLeg = -26, rightLeg = 34, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.2, "smooth", {
                pitch = -32, yaw = 35, roll = 9, drop = 0.4, fore = 0.9, head = 25, headYaw = -30, leftArm = -30,
                leftSpread = 32, rightArm = 32, rightSpread = -32, leftLeg = -24, rightLeg = 32, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.47, "smooth", EMPTY),
        },
    },
    -- Opens both arms like wings and shuts them on you.
    VeilCross = { shake = 1,
        wind = {
            key(0.5, "smooth", {
                pitch = 8, drop = 0, head = -6, leftArm = 54, leftSpread = 66, rightArm = 54,
                rightSpread = 66, leftLeg = 6, rightLeg = -8, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.86, "smooth", {
                pitch = 12, rise = 0.1, head = -10, leftArm = 62, leftSpread = 80, rightArm = 62,
                rightSpread = 80, leftLeg = 8, rightLeg = -10, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(1, "in", {
                pitch = -6, drop = 0.2, fore = 0.3, head = 4, leftArm = 60, leftSpread = 24,
                rightArm = 60, rightSpread = 24, leftLeg = 2, rightLeg = -2, leftLegSpread = 6, rightLegSpread = 6,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -28, drop = 0.5, fore = 0.9, head = 22, leftArm = 52, leftSpread = -44,
                rightArm = 52, rightSpread = -44, leftLeg = -24, rightLeg = 26, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.22, "smooth", {
                pitch = -26, drop = 0.5, fore = 0.8, head = 21, leftArm = 46, leftSpread = -40,
                rightArm = 46, rightSpread = -40, leftLeg = -22, rightLeg = 24, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.47, "smooth", EMPTY),
        },
    },
    -- Heaves the maul up and over with both hands, and falls with it.
    PaneCrush = { shake = 4,
        wind = {
            key(0.55, "out", {
                pitch = 16, rise = 0.1, head = -14, leftArm = 116, leftSpread = -20, rightArm = 134,
                rightSpread = -8, wrist = 10, leftLeg = 10, rightLeg = -10, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.86, "smooth", {
                pitch = 21, rise = 0.25, head = -18, leftArm = 128, leftSpread = -24, rightArm = 152,
                rightSpread = -10, wrist = 18, leftLeg = 13, rightLeg = -13, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(1, "in", {
                pitch = 2, drop = 0.1, fore = 0.2, head = -4, leftArm = 100, leftSpread = -20, rightArm = 112,
                rightSpread = -8, wrist = 6, leftLeg = 4, rightLeg = -4, leftLegSpread = 12, rightLegSpread = 12,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -38, drop = 0.9, fore = 0.6, head = 22, leftArm = 40, leftSpread = -20, rightArm = 24,
                rightSpread = -8, wrist = -14, leftLeg = -24, rightLeg = 26, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(0.4, "smooth", {
                pitch = -36, drop = 0.85, fore = 0.5, head = 20, leftArm = 38, leftSpread = -18, rightArm = 22,
                rightSpread = -8, wrist = -14, leftLeg = -22, rightLeg = 24, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },
    -- Leaves the maul down in the broken glass and rakes it sideways.
    PaneShards = { shake = 2,
        wind = {
            key(0.5, "smooth", {
                pitch = -24, yaw = -40, roll = -8, drop = 0.6, head = 16, headYaw = 34, leftArm = 44, leftSpread = -22,
                rightArm = 10, rightSpread = 48, wrist = -10, leftLeg = 20, rightLeg = -18, leftLegSpread = 15, rightLegSpread = 15,
            }),
            key(0.86, "smooth", {
                pitch = -28, yaw = -50, roll = -10, drop = 0.75, head = 18, headYaw = 42, leftArm = 50, leftSpread = -28,
                rightArm = 10, rightSpread = 58, wrist = -12, leftLeg = 24, rightLeg = -22, leftLegSpread = 15, rightLegSpread = 15,
            }),
            key(1, "in", {
                pitch = -14, yaw = -10, roll = -2, drop = 0.6, head = 10, headYaw = 8, leftArm = 30, leftSpread = 0,
                rightArm = 26, rightSpread = 20, wrist = -6, leftLeg = 6, rightLeg = -6, leftLegSpread = 15, rightLegSpread = 15,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = 4, yaw = 46, roll = 9, drop = 0.4, head = -2, headYaw = -38, leftArm = -18, leftSpread = 40,
                rightArm = 66, rightSpread = -26, wrist = 8, leftLeg = -24, rightLeg = 24, leftLegSpread = 15, rightLegSpread = 15,
            }),
            key(0.3, "smooth", {
                pitch = 3, yaw = 50, roll = 9, drop = 0.4, head = -2, headYaw = -41, leftArm = -18, leftSpread = 38,
                rightArm = 60, rightSpread = -30, wrist = 8, leftLeg = -23, rightLeg = 23, leftLegSpread = 15, rightLegSpread = 15,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },
    -- Winds itself up like a spring with the maul far behind, and lets go.
    PaneSpin = { shake = 3,
        wind = {
            key(0.5, "out", {
                pitch = 2, yaw = -56, roll = -9, drop = 0.5, head = 0, headYaw = 48, leftArm = 54, leftSpread = -34,
                rightArm = 26, rightSpread = 74, wrist = 0, leftLeg = -18, rightLeg = 18, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(0.86, "smooth", {
                pitch = 3, yaw = -72, roll = -12, drop = 0.65, head = 0, headYaw = 58, leftArm = 60, leftSpread = -40,
                rightArm = 28, rightSpread = 92, wrist = 0, leftLeg = -23, rightLeg = 23, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(1, "in", {
                pitch = -2, yaw = -26, roll = -4, drop = 0.5, head = 2, headYaw = 20, leftArm = 40, leftSpread = 0,
                rightArm = 40, rightSpread = 54, wrist = 0, leftLeg = -6, rightLeg = 6, leftLegSpread = 14, rightLegSpread = 14,
            }),
        },
        after = {
            key(0.1, "out", {
                pitch = -10, yaw = 62, roll = 11, drop = 0.3, head = 4, headYaw = -46, leftArm = 22, leftSpread = 70,
                rightArm = 52, rightSpread = -22, wrist = 0, leftLeg = 26, rightLeg = -26, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(0.34, "smooth", {
                pitch = -8, yaw = 84, roll = 12, drop = 0.3, head = 4, headYaw = -58, leftArm = 20, leftSpread = 74,
                rightArm = 46, rightSpread = -34, wrist = 0, leftLeg = 27, rightLeg = -27, leftLegSpread = 14, rightLegSpread = 14,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },
    -- Reaches over its shoulder, pulls a pane out of the rack and hurls it.
    PaneThrow = { shake = 2,
        wind = {
            key(0.5, "out", {
                pitch = 10, yaw = 30, roll = 12, drop = 0.2, head = -6, headYaw = -26, leftArm = 140, leftSpread = 6,
                rightArm = -34, rightSpread = 30, wrist = 0, leftLeg = -20, rightLeg = 18, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.86, "smooth", {
                pitch = 14, yaw = 38, roll = 16, drop = 0.3, head = -9, headYaw = -32, leftArm = 162, leftSpread = 8,
                rightArm = -42, rightSpread = 36, wrist = 0, leftLeg = -26, rightLeg = 24, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(1, "in", {
                pitch = -4, yaw = 6, roll = 4, drop = 0.3, fore = 0.2, head = 4, headYaw = -4, leftArm = 116,
                leftSpread = 4, rightArm = -26, rightSpread = 28, wrist = 0, leftLeg = 0, rightLeg = 0, leftLegSpread = 12, rightLegSpread = 12,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -32, yaw = -48, roll = -10, drop = 0.5, fore = 0.8, head = 20, headYaw = 42, leftArm = 54,
                leftSpread = 12, rightArm = -52, rightSpread = 20, wrist = 0, leftLeg = 30, rightLeg = -30, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.32, "smooth", {
                pitch = -30, yaw = -45, roll = -9, drop = 0.5, fore = 0.7, head = 19, headYaw = 40, leftArm = 46,
                leftSpread = 12, rightArm = -48, rightSpread = 20, wrist = 0, leftLeg = 28, rightLeg = -28, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },
    -- Pulls the shield in and rams it forward.
    AegisBash = { shake = 2,
        wind = {
            key(0.5, "out", {
                pitch = 9, yaw = 28, drop = 0.35, fore = -0.5, head = -4, headYaw = -24, leftArm = -22, leftSpread = 14,
                rightArm = -34, rightSpread = 34, wrist = 0, leftLeg = -22, rightLeg = 20, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.86, "smooth", {
                pitch = 12, yaw = 36, drop = 0.45, fore = -0.7, head = -6, headYaw = -30, leftArm = -30, leftSpread = 18,
                rightArm = -42, rightSpread = 40, wrist = 0, leftLeg = -26, rightLeg = 24, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(1, "in", {
                pitch = 0, yaw = 6, drop = 0.4, fore = 0.2, head = 2, headYaw = -4, leftArm = 0, leftSpread = 4,
                rightArm = -32, rightSpread = 34, wrist = 0, leftLeg = 0, rightLeg = 0, leftLegSpread = 10, rightLegSpread = 10,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -14, yaw = -58, roll = -10, drop = 0.4, fore = 1.3, head = 8, headYaw = 50, leftArm = 48,
                leftSpread = 14, rightArm = -50, rightSpread = 62, wrist = 20, leftLeg = 40, rightLeg = -40, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.3, "smooth", {
                pitch = -13, yaw = -54, roll = -9, drop = 0.4, fore = 1.1, head = 8, headYaw = 46, leftArm = 44,
                leftSpread = 13, rightArm = -46, rightSpread = 58, wrist = 18, leftLeg = 37, rightLeg = -37, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(1.1, "smooth", EMPTY),
        },
    },
    -- Lays the baton over the rim of its shield and takes aim.
    AegisBeam = { shake = 1,
        wind = {
            key(0.5, "out", {
                pitch = 6, yaw = -46, drop = 0.4, head = -2, headYaw = 42, leftArm = 34, leftSpread = 8,
                rightArm = 38, rightSpread = -34, wrist = -84, leftLeg = 20, rightLeg = -20, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.86, "smooth", {
                pitch = 8, yaw = -52, drop = 0.5, head = -3, headYaw = 48, leftArm = 38, leftSpread = 10,
                rightArm = 44, rightSpread = -42, wrist = -98, leftLeg = 24, rightLeg = -24, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(1, "in", {
                pitch = 2, yaw = -34, drop = 0.45, head = 0, headYaw = 30, leftArm = 22, leftSpread = 22,
                rightArm = 52, rightSpread = -28, wrist = -112, leftLeg = 16, rightLeg = -16, leftLegSpread = 10, rightLegSpread = 10,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = 18, yaw = 2, drop = 0.3, fore = -0.8, head = -12, headYaw = 0, leftArm = -10, leftSpread = 52,
                rightArm = 74, rightSpread = 4, wrist = -146, leftLeg = -10, rightLeg = 8, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.3, "smooth", {
                pitch = 16, yaw = 0, drop = 0.3, fore = -0.7, head = -11, headYaw = 0, leftArm = -8, leftSpread = 48,
                rightArm = 70, rightSpread = 2, wrist = -140, leftLeg = -9, rightLeg = 7, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(1, "smooth", EMPTY),
        },
    },
    -- Swings the baton up, and wipes the light across the room.
    AegisSplit = { shake = 1,
        wind = {
            key(0.5, "smooth", {
                pitch = 8, yaw = -30, roll = -8, drop = 0.2, head = -4, headYaw = 26, leftArm = 42, leftSpread = 44,
                rightArm = 92, rightSpread = 40, wrist = -60, leftLeg = 12, rightLeg = -10, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.86, "smooth", {
                pitch = 10, yaw = -40, roll = -11, drop = 0.2, head = -6, headYaw = 34, leftArm = 48, leftSpread = 52,
                rightArm = 100, rightSpread = 52, wrist = -60, leftLeg = 14, rightLeg = -12, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1, "in", {
                pitch = 0, yaw = -10, roll = -2, drop = 0.2, head = 0, headYaw = 8, leftArm = 24, leftSpread = 50,
                rightArm = 86, rightSpread = 20, wrist = -90, leftLeg = 4, rightLeg = -2, leftLegSpread = 8, rightLegSpread = 8,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -10, yaw = 50, roll = 8, drop = 0.3, fore = 0.5, head = 6, headYaw = -42, leftArm = -28,
                leftSpread = 46, rightArm = 54, rightSpread = -44, wrist = -128, leftLeg = -24, rightLeg = 26, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.3, "smooth", {
                pitch = -9, yaw = 54, roll = 8, drop = 0.3, fore = 0.4, head = 6, headYaw = -45, leftArm = -26,
                leftSpread = 44, rightArm = 50, rightSpread = -48, wrist = -124, leftLeg = -22, rightLeg = 24, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1, "smooth", EMPTY),
        },
    },
    -- Goes down on one knee under the shield and drives its rim into the floor.
    AegisDome = { shake = 3,
        wind = {
            key(0.5, "out", {
                pitch = -10, yaw = 0, drop = 0.7, head = -8, headYaw = 0, leftArm = 96, leftSpread = -20,
                rightArm = 74, rightSpread = -24, wrist = 0, leftLeg = 40, rightLeg = -34, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.86, "smooth", {
                pitch = -6, yaw = 0, drop = 0.8, head = -16, headYaw = 0, leftArm = 122, leftSpread = -26,
                rightArm = 88, rightSpread = -30, wrist = 0, leftLeg = 46, rightLeg = -40, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1, "in", {
                pitch = -14, yaw = 0, drop = 0.8, head = 0, headYaw = 0, leftArm = 80, leftSpread = -20,
                rightArm = 50, rightSpread = 0, wrist = 0, leftLeg = 44, rightLeg = -38, leftLegSpread = 8, rightLegSpread = 8,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -36, yaw = 0, drop = 1.1, head = 26, headYaw = 0, leftArm = 26, leftSpread = -16,
                rightArm = -30, rightSpread = 54, wrist = 0, leftLeg = 54, rightLeg = -46, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.34, "smooth", {
                pitch = -34, yaw = 0, drop = 1.05, head = 24, headYaw = 0, leftArm = 24, leftSpread = -14,
                rightArm = -28, rightSpread = 50, wrist = 0, leftLeg = 52, rightLeg = -44, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },
    -- One hand to its ear, the other draws the note out of the air.
    EchoNote = { shake = 1,
        wind = {
            key(0.5, "out", {
                pitch = 6, yaw = -14, roll = -10, head = -10, headYaw = 12, headRoll = -12,
                leftArm = 66, leftSpread = -34, rightArm = 112, rightSpread = 14, leftLeg = 6, rightLeg = -4,
            }),
            key(0.86, "smooth", {
                pitch = 8, yaw = -20, roll = -14, rise = 0.15, head = -14, headYaw = 16, headRoll = -16,
                leftArm = 72, leftSpread = -42, rightArm = 130, rightSpread = 18, leftLeg = 8, rightLeg = -6,
            }),
            key(1, "in", {
                pitch = 0, yaw = 0, roll = -4, head = -4, headYaw = 2, headRoll = -4,
                leftArm = 40, leftSpread = -6, rightArm = 104, rightSpread = 28, leftLeg = 2, rightLeg = -2,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -16, yaw = 28, roll = 10, drop = 0.2, fore = 0.3, head = 10, headYaw = -22,
                headRoll = 10, leftArm = -26, leftSpread = 34, rightArm = 48, rightSpread = 50, leftLeg = -14, rightLeg = 14,
            }),
            key(0.3, "smooth", {
                pitch = -14, yaw = 26, roll = 9, drop = 0.2, fore = 0.3, head = 9, headYaw = -20,
                headRoll = 9, leftArm = -24, leftSpread = 32, rightArm = 46, rightSpread = 46, leftLeg = -12, rightLeg = 12,
            }),
            key(0.86, "smooth", EMPTY),
        },
    },
    -- The same again with its hands changed, as in a mirror.
    EchoAnswer = { shake = 1,
        wind = {
            key(0.5, "smooth", {
                pitch = 6, yaw = 14, roll = 10, head = -10, headYaw = -12, headRoll = 12,
                leftArm = 104, leftSpread = 14, rightArm = 64, rightSpread = -34, leftLeg = -4, rightLeg = 6,
            }),
            key(0.86, "smooth", {
                pitch = 8, yaw = 20, roll = 14, rise = 0.15, head = -14, headYaw = -16, headRoll = 16,
                leftArm = 126, leftSpread = 18, rightArm = 72, rightSpread = -42, leftLeg = -6, rightLeg = 8,
            }),
            key(1, "in", {
                pitch = 0, yaw = 0, roll = 4, head = -4, headYaw = -2, headRoll = 4,
                leftArm = 100, leftSpread = 28, rightArm = 40, rightSpread = -6, leftLeg = -2, rightLeg = 2,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -16, yaw = -28, roll = -10, drop = 0.2, fore = 0.3, head = 10, headYaw = 22,
                headRoll = -10, leftArm = 48, leftSpread = 50, rightArm = -26, rightSpread = 34, leftLeg = 14, rightLeg = -14,
            }),
            key(0.3, "smooth", {
                pitch = -14, yaw = -26, roll = -9, drop = 0.2, fore = 0.3, head = 9, headYaw = 20,
                headRoll = -9, leftArm = 46, leftSpread = 46, rightArm = -24, rightSpread = 32, leftLeg = 12, rightLeg = -12,
            }),
            key(0.86, "smooth", EMPTY),
        },
    },
    -- Bows over its folded hands, then opens them.
    EchoPulse = { shake = 1.5,
        wind = {
            key(0.5, "out", {
                pitch = -20, drop = 0.3, head = 22, leftArm = 58,
                leftSpread = -40, rightArm = 58, rightSpread = -40,
            }),
            key(0.86, "smooth", {
                pitch = -26, drop = 0.4, head = 28, leftArm = 60,
                leftSpread = -52, rightArm = 60, rightSpread = -52,
            }),
            key(1, "in", { pitch = -6, drop = 0.2, head = 6, leftArm = 66, leftSpread = 0, rightArm = 66, rightSpread = 0 }),
        },
        after = {
            key(0.08, "out", {
                pitch = 16, rise = 0.4, head = -20, leftArm = 78, leftSpread = 74,
                rightArm = 78, rightSpread = 74, leftLeg = -6, rightLeg = -6,
            }),
            key(0.3, "smooth", {
                pitch = 14, rise = 0.3, head = -18, leftArm = 74, leftSpread = 70,
                rightArm = 74, rightSpread = 70, leftLeg = -5, rightLeg = -5,
            }),
            key(0.86, "smooth", EMPTY),
        },
    },
    -- Hugs itself, leans back and throws both hands to the ceiling.
    EchoReturn = { shake = 1.5,
        wind = {
            key(0.5, "smooth", {
                pitch = 10, drop = 0.1, head = -10, leftArm = 36, leftSpread = -52,
                rightArm = 36, rightSpread = -52, leftLeg = 8, rightLeg = -8,
            }),
            key(0.86, "smooth", {
                pitch = 15, drop = 0.2, head = -16, leftArm = 30, leftSpread = -64,
                rightArm = 30, rightSpread = -64, leftLeg = 10, rightLeg = -10,
            }),
            key(1, "in", {
                pitch = 4, head = -4, leftArm = 70, leftSpread = -30,
                rightArm = 70, rightSpread = -30, leftLeg = 4, rightLeg = -4,
            }),
        },
        after = {
            key(0.1, "out", {
                pitch = -14, rise = 0.4, head = 14, leftArm = 136, leftSpread = 22,
                rightArm = 136, rightSpread = 22, leftLeg = -12, rightLeg = -12,
            }),
            key(0.3, "smooth", {
                pitch = -13, rise = 0.3, head = 13, leftArm = 140, leftSpread = 18,
                rightArm = 140, rightSpread = 18, leftLeg = -10, rightLeg = -10,
            }),
            key(0.86, "smooth", EMPTY),
        },
    },
    -- Lowers the glaive far out to its side and mows.
    TribuneSweep = { shake = 2.5,
        wind = {
            key(0.5, "out", {
                pitch = 4, yaw = -52, roll = -6, drop = 0.35, head = 0, headYaw = 44, leftArm = 44, leftSpread = -26,
                rightArm = 30, rightSpread = 60, wrist = -84, leftLeg = -14, rightLeg = 14, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.86, "smooth", {
                pitch = 5, yaw = -66, roll = -9, drop = 0.45, head = 0, headYaw = 54, leftArm = 50, leftSpread = -32,
                rightArm = 32, rightSpread = 74, wrist = -104, leftLeg = -18, rightLeg = 18, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(1, "in", {
                pitch = -2, yaw = -24, roll = -3, drop = 0.4, head = 2, headYaw = 20, leftArm = 20, leftSpread = 6,
                rightArm = 38, rightSpread = 40, wrist = -114, leftLeg = -6, rightLeg = 6, leftLegSpread = 12, rightLegSpread = 12,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -10, yaw = 58, roll = 9, drop = 0.4, fore = 0.5, head = 6, headYaw = -46, leftArm = -34,
                leftSpread = 62, rightArm = 46, rightSpread = -34, wrist = -126, leftLeg = 26, rightLeg = -26, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(0.32, "smooth", {
                pitch = -9, yaw = 66, roll = 9, drop = 0.4, fore = 0.4, head = 6, headYaw = -50, leftArm = -32,
                leftSpread = 60, rightArm = 42, rightSpread = -42, wrist = -126, leftLeg = 25, rightLeg = -25, leftLegSpread = 12, rightLegSpread = 12,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },
    -- Steps back behind the point and puts its weight into it.
    TribuneThrust = { shake = 2,
        wind = {
            key(0.5, "smooth", {
                pitch = 10, yaw = -24, roll = 0, drop = 0.3, fore = -0.6, head = -6, headYaw = 20, leftArm = 54,
                leftSpread = 24, rightArm = 24, rightSpread = 12, wrist = -112, leftLeg = -24, rightLeg = 24, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.86, "smooth", {
                pitch = 13, yaw = -36, roll = 0, drop = 0.35, fore = -0.9, head = -8, headYaw = 30, leftArm = 66,
                leftSpread = 28, rightArm = 18, rightSpread = 16, wrist = -108, leftLeg = -30, rightLeg = 30, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1, "in", {
                pitch = 0, yaw = -4, roll = 0, drop = 0.3, fore = 0.1, head = 0, headYaw = 4, leftArm = 20,
                leftSpread = 34, rightArm = 44, rightSpread = 6, wrist = -130, leftLeg = -4, rightLeg = 4, leftLegSpread = 8, rightLegSpread = 8,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -28, yaw = 32, roll = 0, drop = 0.5, fore = 1.5, head = 22, headYaw = -28, leftArm = -54,
                leftSpread = 34, rightArm = 80, rightSpread = -10, wrist = -152, leftLeg = 40, rightLeg = -40, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(0.3, "smooth", {
                pitch = -26, yaw = 30, roll = 0, drop = 0.5, fore = 1.3, head = 20, headYaw = -26, leftArm = -50,
                leftSpread = 32, rightArm = 76, rightSpread = -10, wrist = -148, leftLeg = 38, rightLeg = -38, leftLegSpread = 8, rightLegSpread = 8,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },
    -- Salutes with the glaive before its face. Then it comes.
    TribuneMarch = { shake = 2.5,
        wind = {
            key(0.5, "out", {
                pitch = 8, yaw = 0, rise = 0.05, head = -8, headYaw = 0, leftArm = -34, leftSpread = 10,
                rightArm = 74, rightSpread = -22, wrist = -74, leftLeg = 26, rightLeg = -6, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(0.86, "smooth", {
                pitch = 11, yaw = 0, rise = 0.1, head = -12, headYaw = 0, leftArm = -44, leftSpread = 8,
                rightArm = 88, rightSpread = -28, wrist = -88, leftLeg = 36, rightLeg = -8, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(1, "in", {
                pitch = -4, yaw = 0, head = 2, headYaw = 0, leftArm = -30, leftSpread = 20, rightArm = 74,
                rightSpread = -16, wrist = -112, leftLeg = 0, rightLeg = 0, leftLegSpread = 4, rightLegSpread = 4,
            }),
        },
        after = {
            key(0.08, "out", {
                pitch = -30, yaw = 4, drop = 0.3, fore = 1.4, head = 26, headYaw = -4, leftArm = -70, leftSpread = 44,
                rightArm = 52, rightSpread = 0, wrist = -134, leftLeg = -46, rightLeg = 46, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(0.38, "smooth", {
                pitch = -28, yaw = 4, drop = 0.3, fore = 1.2, head = 24, headYaw = -4, leftArm = -66, leftSpread = 42,
                rightArm = 50, rightSpread = 0, wrist = -130, leftLeg = -42, rightLeg = 42, leftLegSpread = 4, rightLegSpread = 4,
            }),
            key(0.68, "out", {
                pitch = 8, yaw = -8, drop = 0.35, head = -6, headYaw = 6, leftArm = 24, leftSpread = 30,
                rightArm = 30, rightSpread = 22, wrist = -40, leftLeg = 22, rightLeg = -22, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(1.35, "smooth", EMPTY),
        },
    },
    -- Opens its arms, rises, and every fin behind it lights up.
    TribuneCrown = { shake = 4,
        wind = {
            key(0.5, "out", {
                pitch = 12, rise = 0.25, head = -16, headYaw = 0, yaw = 0,
                leftArm = 78, leftSpread = 58, rightArm = 78, rightSpread = 54, wrist = -60,
            }),
            key(0.86, "smooth", {
                pitch = 16, rise = 0.4, head = -22, headYaw = 0, yaw = 0,
                leftArm = 96, leftSpread = 76, rightArm = 96, rightSpread = 70, wrist = -80,
            }),
            key(1, "in", {
                pitch = 4, rise = 0.2, head = -8, headYaw = 0, yaw = 0,
                leftArm = 80, leftSpread = 50, rightArm = 90, rightSpread = 40, wrist = -76,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -26, drop = 0.7, head = 22, headYaw = 0, yaw = 0, leftArm = 20, leftSpread = 44,
                rightArm = 26, rightSpread = 8, wrist = -22, leftLeg = 30, rightLeg = -30, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(0.36, "smooth", {
                pitch = -24, drop = 0.65, head = 20, headYaw = 0, yaw = 0, leftArm = 20, leftSpread = 42,
                rightArm = 24, rightSpread = 8, wrist = -20, leftLeg = 28, rightLeg = -28, leftLegSpread = 10, rightLegSpread = 10,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },
    -- Points at the ceiling, then at you.
    TribuneRain = { shake = 2,
        wind = {
            key(0.5, "out", {
                pitch = 10, yaw = 12, roll = 0, head = -20, headYaw = 0, leftArm = 132, leftSpread = 14,
                rightArm = 6, rightSpread = 36, wrist = -6, leftLeg = -6, rightLeg = 6, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.86, "smooth", {
                pitch = 13, yaw = 16, roll = 0, head = -26, headYaw = 0, leftArm = 164, leftSpread = 18,
                rightArm = 4, rightSpread = 44, wrist = -8, leftLeg = -8, rightLeg = 8, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(1, "in", {
                pitch = 2, yaw = -4, roll = 0, head = -8, headYaw = 0, leftArm = 128, leftSpread = 6,
                rightArm = 4, rightSpread = 38, wrist = -6, leftLeg = -2, rightLeg = 2, leftLegSpread = 6, rightLegSpread = 6,
            }),
        },
        after = {
            key(0.09, "out", {
                pitch = -18, yaw = -44, roll = -10, drop = 0.2, fore = 0.5, head = 12, headYaw = 38, leftArm = 84,
                leftSpread = -26, rightArm = -30, rightSpread = 34, wrist = 14, leftLeg = 26, rightLeg = -26, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(0.32, "smooth", {
                pitch = -17, yaw = -41, roll = -9, drop = 0.2, fore = 0.4, head = 11, headYaw = 35, leftArm = 80,
                leftSpread = -24, rightArm = -28, rightSpread = 33, wrist = 13, leftLeg = 24, rightLeg = -24, leftLegSpread = 6, rightLegSpread = 6,
            }),
            key(1.05, "smooth", EMPTY),
        },
    },
}

local GAITS: { [string]: Gait } = {
    -- Never crosses its feet and never lowers its point.
    MirrorDuelist = { speed = 11, strideStuds = 7.4, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, bounce = math.sin(state.time * TAU / 2.2), math.abs(math.sin(state.stride)) * walk
        motion.pitch += breath * 1.4 * still - 5 * walk
        motion.rise += 0.16 * bounce * sway
        motion.yaw += 2 * breath * still * sway
        motion.leftArm += 4 * breath * still + 6 * swing
        motion.rightArm += 3 * breath * still + 2 * swing
        motion.wrist += 5 * math.sin(state.time * TAU / 1.5) * still
        motion.leftLeg += swing * 26 + 8 * walk
        motion.rightLeg += -swing * 26 - 8 * walk
        motion.dim += still * 0.18 * (1 + breath)
    end },
    -- Runs like a horse carries a knight: the body rocks, the lance does not.
    ShardLancer = { speed = 10.2, strideStuds = 9.4, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, rock = math.sin(state.time * TAU / 2.8), math.sin(state.stride * 2) * walk
        motion.pitch += breath * 1.6 * still - 8 * walk + 4 * rock * sway
        motion.rise += 0.18 * math.abs(math.sin(state.stride)) * walk * sway
        motion.head += 6 * walk - 3 * rock * sway
        motion.leftArm += 3 * breath * still - 24 * swing - 16 * walk
        motion.rightArm += 2 * breath * still + 5 * walk - 4 * rock * sway
        motion.leftLeg += swing * 38 - 14 * walk
        motion.rightLeg += -swing * 38 + 14 * walk
        motion.dim += still * 0.2 * (1 + breath)
    end },
    -- Runs almost lying down. Only the hat stays level.
    CrimsonVeil = { speed = 18.4, strideStuds = 11, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, tilt = math.sin(state.time * TAU / 1.7), math.sin(state.time * TAU / 4.3)
        motion.pitch += breath * 1.6 * still - 20 * walk
        motion.head += 18 * walk
        motion.headRoll += 4 * tilt * still * sway
        motion.roll += swing * 6 * sway
        motion.drop += 0.06 * (1 + breath) * still + 0.15 * walk
        motion.leftArm += 3 * breath * still - 28 * walk + 5 * swing
        motion.rightArm += 3 * breath * still - 28 * walk - 5 * swing
        motion.leftSpread += -14 * walk
        motion.rightSpread += -14 * walk
        motion.leftLeg += swing * 46 - 16 * walk
        motion.rightLeg += -swing * 46 + 16 * walk
        motion.dim += still * 0.2 * (1 + breath)
    end },
    -- Every step tips it over the maul and back. The glass on its back shakes after.
    PaneShatterer = { speed = 7.8, strideStuds = 7.6, heavy = true, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, stomp = math.sin(state.time * TAU / 3.2), math.abs(math.sin(state.stride)) ^ 5 * walk
        motion.pitch += breath * 2 * still - 8 * walk - 3 * stomp
        motion.roll += swing * 8 * sway
        motion.yaw += -swing * 6 * sway
        motion.drop += 0.16 * stomp
        motion.head += 6 * walk
        motion.leftArm += 3 * breath * still - 16 * swing
        motion.rightArm += 2 * breath * still + 9 * swing + 6 * walk
        motion.leftLeg += swing * 28
        motion.rightLeg += -swing * 28
        motion.dim += still * 0.16 * (1 + breath)
    end },
    -- Pushes its shield ahead. Only the legs and the baton know that it walks.
    PrismAegis = { speed = 6.3, strideStuds = 6.6, heavy = true, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, stomp = math.sin(state.time * TAU / 3.5), math.abs(math.sin(state.stride)) ^ 6 * walk
        motion.pitch += breath * 1.5 * still - 5 * walk - 2 * stomp
        motion.roll += -swing * 3 * sway
        motion.drop += 0.12 * stomp
        motion.head += 4 * walk
        motion.leftArm += 1.5 * breath * still + 8 * walk - 2 * stomp
        motion.rightArm += 3 * breath * still + 16 * swing
        motion.leftLeg += swing * 25 - 6 * walk
        motion.rightLeg += -swing * 25 + 6 * walk
        motion.dim += still * 0.15 * (1 + breath)
    end },
    -- Glides, and swings from side to side like the arm of a metronome.
    EchoCantor = { speed = 9.5, strideStuds = 6.8, heavy = false, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, beat = math.sin(state.time * TAU / 2.4), math.sin(state.time * TAU / 1.6)
        motion.pitch += breath * 1.2 * still - 6 * walk
        motion.rise += 0.12 * (1 + breath) * sway
        motion.roll += (2.5 * still * beat + 4 * swing) * sway
        motion.headRoll += -5 * beat * still * sway
        motion.leftArm += 5 * beat * still + 6 * swing
        motion.rightArm += -5 * beat * still - 6 * swing
        motion.leftLeg += swing * 18 - 3 * walk
        motion.rightLeg += -swing * 18 + 3 * walk
        motion.dim += still * 0.2 * (1 + breath)
    end },
    -- Never bends for anybody. The glaive goes along like a staff.
    GlassTribune = { speed = 6.9, strideStuds = 7.2, heavy = true, add = function(motion, walk, state, sway)
        local swing, still = math.sin(state.stride) * walk, 1 - walk
        local breath, stomp = math.sin(state.time * TAU / 4), math.abs(math.sin(state.stride)) ^ 5 * walk
        motion.pitch += breath * 1.2 * still - 2 * walk - 1.5 * stomp
        motion.yaw += -swing * 5 * sway
        motion.drop += 0.1 * stomp
        motion.head += 2 * breath * still
        motion.leftArm += 3 * breath * still - 14 * swing
        motion.rightArm += 1.5 * breath * still + 3 * swing
        motion.leftLeg += swing * 27 - 6 * walk
        motion.rightLeg += -swing * 27 + 6 * walk
        motion.dim += still * 0.18 * (1 + breath)
    end },
}

return table.freeze({ STANCES = STANCES, CLIPS = CLIPS, GAITS = GAITS })
