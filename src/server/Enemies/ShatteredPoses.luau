--!strict
-- Greybox poses for the enemies of Floors 51 to 75, by attack. Players see the clips in ShatteredClips; these stay readable when
-- the clips are off, and are taken from the wind-up of each clip.
local Shape = require("./PoseShape")
local pose, arm = Shape.pose, Shape.arm
local WEAPON, SHIELD, BOTH = { "WeaponGlow" }, { "ShieldGlow" }, { "WeaponGlow", "SecondGlow" }

local poses: { [string]: any } = {
    SeamChop = pose(17, 0, 0.21, arm(118, -20), arm(150, 20), WEAPON),
    SeamRip = pose(-34, 0.7, 0.14, arm(40, 40), arm(-30, 24), WEAPON),
    SeamDrag = pose(-9, 0.4, 0.18, arm(60, -30), arm(34, 104), WEAPON),
    SeamRecover = pose(-9, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    PlumbBeam = pose(9, -0.2, 0.25, arm(58, 40), arm(128, 18), WEAPON),
    PlumbDrop = pose(12, -0.4, 0.3, arm(150, 6), arm(36, 46), WEAPON),
    PlumbRecover = pose(0, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    ShardBlink = pose(-26, 0.8, 0.18, arm(86, -44), arm(86, -44), BOTH),
    ShardReturn = pose(-24, 0.3, 0.13, arm(40, 80), arm(-30, 64), BOTH),
    ShardRush = pose(14, 0.5, 0.15, arm(-64, 20), arm(-64, 20), BOTH),
    ShardRecover = pose(-24, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    KeystoneBash = pose(14, 0.5, 0.18, arm(10, 4), arm(-20, 30), SHIELD),
    KeystoneSlam = pose(14, 0, 0.24, arm(36, 50), arm(162, 12), WEAPON),
    KeystoneFall = pose(20, -0.2, 0.29, arm(150, -14), arm(140, -20), SHIELD),
    KeystoneRecover = pose(-4, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    MortarSeal = pose(12, -0.3, 0.3, arm(112, -30), arm(112, -30), BOTH),
    MortarCast = pose(12, 0, 0.25, arm(84, 10), arm(-58, 34), BOTH),
    MortarSpill = pose(16, -0.2, 0.23, arm(30, 104), arm(30, 104), BOTH),
    MortarRecover = pose(0, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    TillerFracture = pose(22, 0, 0.28, arm(126, -30), arm(160, 6), WEAPON),
    TillerScoop = pose(-26, 0.5, 0.19, arm(34, -24), arm(-16, 60), WEAPON),
    TillerFling = pose(14, 0, 0.14, arm(60, 26), arm(70, -44), WEAPON),
    TillerRecover = pose(-18, 0.3, 0.16, arm(10, 18), arm(8, 18)),

    ArchonVerdict = pose(10, 0, 0.3, arm(20, 70), arm(150, 20), WEAPON),
    ArchonRevision = pose(0, 0, 0.21, arm(104, -30), arm(74, 92), WEAPON),
    ArchonRule = pose(0, 0.2, 0.21, arm(-24, 50), arm(60, -50), WEAPON),
    ArchonPlumb = pose(16, -0.2, 0.3, arm(158, 12), arm(-26, 60), WEAPON),
    ArchonRecover = pose(0, 0.3, 0.16, arm(10, 18), arm(8, 18)),
}
return table.freeze(poses)
