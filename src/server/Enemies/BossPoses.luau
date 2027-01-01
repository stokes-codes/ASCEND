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

    RiftSwing = pose(-6, 0.3, 0.24, arm(52, 20), arm(48, 94), WEAPON),
    RiftMaul = pose(14, -0.3, 0.34, arm(150, -20), arm(170, -6), WEAPON),
    RiftGate = pose(-10, 0.4, 0.22, arm(96, 40), arm(20, 10), { "PlumbGlow" }),
    RiftCharge = pose(-28, 0.8, 0.2, arm(80, -20), arm(40, -14), WEAPON),
    RiftGrid = pose(-16, 0.7, 0.28, arm(40, 30), arm(100, 0), WEAPON),
    RiftRelay = pose(6, 0, 0.24, arm(100, -10), arm(120, 40), WEAPON),
    RiftWell = pose(8, -0.1, 0.3, arm(140, 40), arm(10, 20), { "PlumbGlow" }),
    RiftCrumble = pose(-8, 0.2, 0.24, arm(110, 0), arm(-20, 30), { "PlumbGlow" }),
    RiftRecover = pose(-6, 0.3, 0.2, arm(24, 14), arm(16, 16)),
    -- The maul went through the floor and holds him by both hands.
    RiftStuck = pose(-34, 1, 0.12, arm(66, -20), arm(70, -10)),
    RiftBreak = pose(18, 0.4, 0.3, arm(96, 70), arm(96, 70)),

    CrownCut = pose(-4, 0, 0.24, arm(60, 70), arm(-20, 16), WEAPON),
    CrownReturn = pose(-8, 0.1, 0.16, arm(70, -60), arm(-10, 40), WEAPON),
    CrownFall = pose(10, -0.2, 0.34, arm(172, 0), arm(172, 0), WEAPON),
    CrownLunge = pose(-12, 0.4, 0.26, arm(-20, 20), arm(90, 0), WEAPON),
    CrownBlades = pose(4, 0, 0.3, arm(20, 20), arm(178, 10), { "CrestGlow" }),
    CrownEclipse = pose(8, -0.1, 0.34, arm(130, 70), arm(130, 70), { "CrestGlow" }),
    CrownPulse = pose(-6, 0.1, 0.24, arm(60, 80), arm(60, 80), { "CrestGlow" }),
    CrownJudgment = pose(6, -0.2, 0.4, arm(178, 0), arm(-10, 20), WEAPON),
    CrownVerdict = pose(-2, 0, 0.3, arm(100, 60), arm(120, 40), WEAPON),
    CrownRecover = pose(0, 0.1, 0.24, arm(20, 20), arm(-8, 14)),
    -- Down on one knee, held up by his own sword.
    CrownStuck = pose(-24, 1.4, 0.2, arm(80, -20), arm(76, -20)),
    CrownBreak = pose(16, 0.2, 0.3, arm(60, 80), arm(60, 80)),

    -- How they get up as the fight begins, and how they lie when they were brought down.
    ForgeRise = pose(-34, 1, 0.3, arm(66, -12), arm(60, -6)),
    ForgeDown = pose(-40, 1.6, 0.12, arm(20, 20), arm(30, 24)),
    MirrorRise = pose(-16, 0.8, 0.35, arm(112, -20), arm(20, 14)),
    MirrorDown = pose(-34, 1.4, 0.12, arm(60, -10), arm(10, 30)),
    RiftRise = pose(-20, 0.6, 0.35, arm(50, 80), arm(50, 80)),
    RiftDown = pose(-44, 1.6, 0.12, arm(70, 10), arm(60, 16)),
    CrownRise = pose(-26, 1.5, 0.35, arm(80, -20), arm(76, -20)),
    CrownDown = pose(-40, 1.7, 0.12, arm(64, 14), arm(20, 40)),
}
for _, prefix in { "Forge", "Mirror", "Rift", "Crown" } do
    poses[prefix .. "Rise"].chestGlow = 0.5
    poses[prefix .. "Down"].chestGlow, poses[prefix .. "Down"].chestScale = 1, 1.5
end
poses.ForgeStuck.chestGlow, poses.ForgeStuck.chestScale = 1, 1.5
poses.ForgeBreak.sealed, poses.ForgeBreak.chestGlow, poses.ForgeBreak.chestScale = true, 0.4, 0.8
poses.MirrorStuck.chestGlow, poses.MirrorStuck.chestScale = 1, 1.5
poses.MirrorBreak.sealed, poses.MirrorBreak.chestGlow, poses.MirrorBreak.chestScale = true, 0.4, 0.8
poses.RiftStuck.chestGlow, poses.RiftStuck.chestScale = 1, 1.5
poses.RiftBreak.sealed, poses.RiftBreak.chestGlow, poses.RiftBreak.chestScale = true, 0.4, 0.8
poses.CrownStuck.chestGlow, poses.CrownStuck.chestScale = 1, 1.5
poses.CrownBreak.sealed, poses.CrownBreak.chestGlow, poses.CrownBreak.chestScale = true, 0.4, 0.8
return table.freeze(poses)
