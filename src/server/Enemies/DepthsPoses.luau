--!strict
-- Greybox poses for the first enemies of Floors 6 to 25, by attack. StalkerPose explains the fields. Players see the clips
-- in DepthsClips; these stay readable when the clips are off.
type Arm = { raise: number, spread: number }

local function pose(lean: number, drop: number, blend: number, left: Arm, right: Arm, glow: { string }?, legSpread: number?): any
    return {
        lean = lean, drop = drop, armRaise = 0, armSpread = 0, legSpread = legSpread or 6, left = left, right = right, glow = glow,
        armsGlow = false, chestGlow = if glow then 1 else 0.2, chestScale = if glow then 1.2 else 1, blend = blend,
    }
end
local function arm(raise: number, spread: number): Arm
    return { raise = raise, spread = spread }
end
local NONE = arm(0, 0)
local SHIELD = { "ShieldGlow" }
local PIPES = { "SecondGlow", "LeftPipeGlow", "RightPipeGlow" }
local WEAPON, SECOND, BOTH = { "WeaponGlow" }, { "SecondGlow" }, { "WeaponGlow", "SecondGlow" }

local poses: { [string]: any } = {
    HoundPounce = pose(22, 0.4, 0.2, NONE, NONE, WEAPON),
    HoundBite = pose(8, 0.2, 0.18, NONE, NONE, WEAPON),
    HoundRecover = pose(-6, 0.2, 0.14, NONE, NONE),

    FlayerLeft = pose(8, 0.3, 0.25, arm(70, 90), arm(44, 0), SECOND, 12),
    FlayerRight = pose(16, 0, 0.18, arm(-18, 34), arm(150, 36), WEAPON, 12),
    FlayerWhirl = pose(-10, 0.7, 0.3, arm(20, 84), arm(20, 84), BOTH, 22),
    FlayerCharge = pose(-24, 0.5, 0.25, arm(-44, 12), arm(-48, 12), BOTH, 10),
    FlayerRecover = pose(-28, 0.5, 0.16, arm(16, 20), arm(16, 20), nil, 12),

    BellToll = pose(22, 0, 0.3, arm(62, 70), arm(16, 16), WEAPON),
    BellKnell = pose(8, 0, 0.3, arm(92, -18), arm(90, -8), WEAPON),
    BellRecover = pose(-26, 0.3, 0.16, arm(20, 10), arm(16, 8)),

    CleaverChop = pose(12, 0, 0.28, arm(60, -10), arm(150, 4), WEAPON, 10),
    CleaverDrag = pose(-14, 0.5, 0.24, arm(40, 10), arm(24, 60), WEAPON, 14),
    CleaverRecover = pose(-30, 0.5, 0.16, arm(-10, 20), arm(20, 6), nil, 10),

    AcolyteCoals = pose(8, 0, 0.28, arm(24, 24), arm(-16, 24), WEAPON),
    AcolyteCoalsAgain = pose(8, 0, 0.2, arm(-16, 24), arm(24, 24), SECOND),
    AcolytePour = pose(20, 0, 0.3, arm(40, 46), arm(40, 46), BOTH),
    AcolyteRecover = pose(-24, 0.3, 0.16, arm(10, 14), arm(10, 14)),

    BulwarkShove = pose(10, 0.4, 0.25, arm(-18, 8), arm(-30, 20), SHIELD, 12),
    BulwarkSlam = pose(16, 0, 0.28, arm(118, -10), arm(70, 0), SHIELD, 12),
    BulwarkRecover = pose(-24, 0.6, 0.18, arm(20, 0), arm(-20, 24), nil, 14),

    SowerSlag = pose(6, 0.2, 0.3, arm(30, 20), arm(-16, 14), WEAPON),
    SowerScoop = pose(-10, 0.4, 0.2, arm(-10, 30), arm(34, -24), WEAPON, 12),
    SowerRecover = pose(-18, 0.3, 0.14, arm(-6, 20), arm(24, 8)),

    KilnJab = pose(8, 0.4, 0.25, arm(50, 0), arm(-28, 14), WEAPON, 12),
    KilnHook = pose(4, 0.3, 0.18, arm(50, 80), arm(20, 10), SECOND, 12),
    KilnErupt = pose(16, 0, 0.3, arm(156, 20), arm(156, 20), BOTH, 14),
    KilnRecover = pose(-24, 0.6, 0.16, arm(30, 14), arm(30, 14), nil, 14),

    MothDive = pose(20, -0.8, 0.25, arm(10, 104), arm(10, 104), BOTH),
    MothDust = pose(-16, 0, 0.25, arm(70, -24), arm(70, -24), BOTH),
    MothRecover = pose(-20, 0, 0.16, arm(-10, 30), arm(-10, 30)),

    PhalanxThrust = pose(4, 0.2, 0.25, arm(62, -10), arm(-24, 8), WEAPON, 12),
    PhalanxBash = pose(-20, 0.9, 0.2, arm(70, -30), arm(60, -28), WEAPON, 14),
    PhalanxRecover = pose(-16, 0.4, 0.16, arm(50, -10), arm(20, 6), nil, 12),

    ScribeVerse = pose(8, 0, 0.28, arm(48, -18), arm(118, 22), WEAPON),
    ScribeVerseAgain = pose(4, 0, 0.18, arm(48, -18), arm(94, -40), WEAPON),
    ScribeVerseLast = pose(14, -0.2, 0.2, arm(96, 26), arm(150, 26), WEAPON),
    ScribeLine = pose(0, 0.2, 0.28, arm(40, 0), arm(60, 64), WEAPON),
    CenserSwing = pose(-6, 0.4, 0.28, arm(20, 40), arm(70, -46), WEAPON, 12),
    CenserCast = pose(14, 0, 0.25, arm(60, -8), arm(160, 12), WEAPON, 10),
    CenserDrag = pose(-20, 0.4, 0.18, arm(56, 10), arm(74, 60), WEAPON, 12),
    CenserRecover = pose(-14, 0.2, 0.16, arm(-10, 12), arm(30, 10)),

    MenderMend = pose(-6, 0, 0.3, arm(36, 74), arm(36, 74), WEAPON),
    MenderNote = pose(2, 0, 0.28, arm(40, 0), arm(120, -34), WEAPON),
    MenderChord = pose(14, 0, 0.2, arm(-46, 26), arm(-46, 26), WEAPON),
    MenderRecover = pose(-16, 0.1, 0.16, arm(48, -20), arm(48, -20)),

    PrecentorSweep = pose(0, 0.4, 0.28, arm(30, 30), arm(76, 80), WEAPON, 14),
    PrecentorReturn = pose(-6, 0.4, 0.2, arm(-20, 40), arm(80, -50), WEAPON, 14),
    PrecentorOrgan = pose(12, -0.2, 0.3, arm(146, 44), arm(140, 16), PIPES, 12),
    PrecentorSermon = pose(8, 0, 0.28, arm(150, 12), arm(22, 14), PIPES),
    PrecentorRecover = pose(-14, 0.4, 0.16, arm(24, 24), arm(36, 12), nil, 12),

    ScribeRecover = pose(-18, 0.2, 0.16, arm(48, -16), arm(36, 0)),
}
return table.freeze(poses)
