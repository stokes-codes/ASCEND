--!strict
-- Greybox poses for the bosses, by attack. Players see the clips in BossClips; these stay readable when the clips are off.
local Shape = require("./PoseShape")
local pose, arm = Shape.pose, Shape.arm
local WEAPON = { "WeaponGlow" }

local poses: { [string]: any } = {
    ForgeCrescent = pose(-6, 0.2, 0.25, arm(40, -10), arm(70, 88), WEAPON),
    ForgeBackhand = pose(6, 0, 0.18, arm(-26, 40), arm(88, -56), WEAPON),
    ForgeLunge = pose(-24, 0.6, 0.26, arm(60, 10), arm(-40, 34), WEAPON),
    ForgeBreaker = pose(16, -0.2, 0.34, arm(158, -14), arm(166, -10), WEAPON),
    ForgeEmbers = pose(12, -0.2, 0.3, arm(100, 70), arm(100, 70), WEAPON),
    ForgeFlare = pose(-14, 0.4, 0.22, arm(70, 86), arm(70, 86), WEAPON),
    ForgeRecover = pose(-8, 0.3, 0.2, arm(14, 18), arm(18, 18)),
    -- Bent over the hammer that will not come loose, the furnace wide open.
    ForgeStuck = pose(-30, 0.9, 0.1, arm(62, -12), arm(56, -6)),
    ForgeBreak = pose(18, 0.6, 0.3, arm(80, 84), arm(80, 84)),

    MirrorSweep = pose(-4, 0.1, 0.22, arm(30, 26), arm(66, 92), WEAPON),
    MirrorThrust = pose(-18, 0.4, 0.22, arm(76, -8), arm(-30, 26), WEAPON),
    MirrorStep = pose(4, 0, 0.2, arm(22, 60), arm(110, 12), { "CrownGlow" }),
    MirrorShades = pose(8, -0.2, 0.26, arm(58, 82), arm(58, 82), { "CrownGlow" }),
    MirrorReap = pose(12, -0.1, 0.24, arm(120, 14), arm(150, 30), { "WeaponGlow", "CrownGlow" }),
    MirrorBeam = pose(2, 0, 0.24, arm(-10, 24), arm(92, 4), WEAPON),
    MirrorReturn = pose(-2, 0.1, 0.22, arm(94, 6), arm(82, -30), WEAPON),
    MirrorEcho = pose(14, -0.3, 0.3, arm(150, 24), arm(24, 8), { "CrownGlow" }),
    MirrorRecover = pose(-4, 0.2, 0.2, arm(20, 20), arm(8, 8)),
    -- The images are gone and she holds her face: the glass over her heart is cracked open.
    MirrorStuck = pose(-22, 0.8, 0.12, arm(112, -20), arm(20, 14)),
    MirrorBreak = pose(16, 0.2, 0.3, arm(60, 96), arm(60, 96)),
}
poses.ForgeStuck.chestGlow, poses.ForgeStuck.chestScale = 1, 1.5
poses.ForgeBreak.sealed, poses.ForgeBreak.chestGlow, poses.ForgeBreak.chestScale = true, 0.4, 0.8
poses.MirrorStuck.chestGlow, poses.MirrorStuck.chestScale = 1, 1.5
poses.MirrorBreak.sealed, poses.MirrorBreak.chestGlow, poses.MirrorBreak.chestScale = true, 0.4, 0.8
return table.freeze(poses)
