--!strict
-- Greybox poses for the enemies of Floors 76 to 100, by attack. Players see the clips in FallenClips; these stay readable when
-- the clips are off, and are taken from the wind-up of each clip.
local Shape = require("./PoseShape")
local pose, arm = Shape.pose, Shape.arm
local WEAPON, SHIELD, BOTH = { "WeaponGlow" }, { "ShieldGlow" }, { "WeaponGlow", "SecondGlow" }

local poses: { [string]: any } = {
    OathCut = pose(-7, 0.2, 0.18, arm(66, -28), arm(70, 92), WEAPON),
    OathReversal = pose(8, 0, 0.13, arm(-30, 56), arm(96, -60), WEAPON),
    OathBreak = pose(10, 0.5, 0.15, arm(86, 6), arm(-34, 20), WEAPON),
    OathCharge = pose(-28, 0.4, 0.21, arm(70, -34), arm(-44, 44), WEAPON),
    OathRecover = pose(-7, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    DecreeStill = pose(4, -0.2, 0.3, arm(92, 4), arm(30, 30), WEAPON),
    DecreeSigil = pose(9, 0, 0.25, arm(60, 45), arm(156, 12), WEAPON),
    DecreeArch = pose(-14, 0.3, 0.24, arm(80, -34), arm(80, -34), WEAPON),
    DecreeRecover = pose(0, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    ScoutScissor = pose(10, 0.3, 0.14, arm(60, 82), arm(60, 82), BOTH),
    ScoutVanish = pose(-40, 1, 0.16, arm(-30, 40), arm(100, -50), BOTH),
    ScoutAmbush = pose(14, -0.3, 0.11, arm(138, 14), arm(138, 14), BOTH),
    ScoutRecover = pose(-19, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    ThroneThrust = pose(6, 0, 0.21, arm(74, 17), arm(-36, 22), WEAPON),
    ThroneWall = pose(-20, 0.6, 0.19, arm(88, -20), arm(-10, 21), SHIELD),
    ThroneReap = pose(3, 0, 0.15, arm(14, 60), arm(40, 104), WEAPON),
    ThroneRecover = pose(3, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    BannerCadence = pose(10, -0.3, 0.28, arm(80, -30), arm(166, 10), BOTH),
    BannerStake = pose(16, 0, 0.24, arm(120, -20), arm(120, -20), BOTH),
    BannerSweep = pose(-13, 0.3, 0.16, arm(34, 76), arm(40, -44), BOTH),
    BannerRecover = pose(-13, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    SeneschalOrbit = pose(8, 0.2, 0.3, arm(-10, 50), arm(100, 70), WEAPON),
    SeneschalSmoke = pose(18, -0.2, 0.24, arm(118, -30), arm(150, -20), WEAPON),
    SeneschalCast = pose(10, 0, 0.2, arm(96, 34), arm(-66, 16), WEAPON),
    SeneschalRecover = pose(-11, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    RegentSentence = pose(10, 0, 0.23, arm(104, -40), arm(118, 70), WEAPON),
    RegentAppeal = pose(-24, 0.6, 0.14, arm(10, 40), arm(20, -50), WEAPON),
    RegentEdict = pose(4, 0, 0.3, arm(96, -20), arm(96, -30), WEAPON),
    RegentPursuit = pose(-6, 0, 0.3, arm(-20, 40), arm(88, 10), WEAPON),
    RegentCrown = pose(16, -0.2, 0.3, arm(128, 54), arm(128, 54), WEAPON),
    RegentMarch = pose(10, 0.4, 0.21, arm(40, 50), arm(-50, 50), WEAPON),
    RegentRecover = pose(0, 0.3, 0.16, arm(10, 18), arm(8, 18)),
}
return table.freeze(poses)
