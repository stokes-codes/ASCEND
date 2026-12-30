--!strict
-- Greybox poses for the enemies of Floors 26 to 50, by attack. Players see the clips in CrimsonClips; these stay readable
-- when the clips are off.
local Shape = require("./PoseShape")
local pose, arm = Shape.pose, Shape.arm
local WEAPON, SECOND, BOTH = { "WeaponGlow" }, { "SecondGlow" }, { "WeaponGlow", "SecondGlow" }

local poses: { [string]: any } = {
    DuelistLunge = pose(10, 0.3, 0.22, arm(-40, 40), arm(-6, 30), WEAPON, 10),
    DuelistFlick = pose(4, 0.2, 0.16, arm(20, 30), arm(50, -50), WEAPON, 10),
    DuelistGuard = pose(4, 0.3, 0.18, arm(70, -20), arm(84, -22), WEAPON, 8),
    DuelistRiposte = pose(12, 0.4, 0.14, arm(40, 50), arm(60, -46), WEAPON, 12),
    DuelistRecover = pose(-14, 0.2, 0.14, arm(-16, 26), arm(-14, 20)),

    LancerCharge = pose(-22, 0.5, 0.25, arm(60, -20), arm(20, 10), WEAPON, 10),
    LancerReturn = pose(6, 0.2, 0.18, arm(40, 26), arm(80, 14), WEAPON, 10),
    LancerPierce = pose(6, 0.1, 0.22, arm(70, 0), arm(-10, 20), WEAPON, 10),
    LancerHalo = pose(-18, 0.4, 0.28, arm(80, -40), arm(60, -46), SECOND),
    LancerRecover = pose(-16, 0.3, 0.16, arm(10, 14), arm(8, 14)),

    VeilPass = pose(-32, 0.7, 0.2, arm(50, -34), arm(50, -34), BOTH, 12),
    VeilBackstab = pose(8, 0.2, 0.14, arm(50, 0), arm(110, 20), WEAPON),
    VeilCross = pose(10, 0, 0.2, arm(70, 70), arm(70, 70), BOTH, 8),
    VeilRecover = pose(-22, 0.4, 0.14, arm(-20, 26), arm(-20, 26)),

    PaneCrush = pose(18, -0.2, 0.3, arm(130, -20), arm(150, -8), WEAPON, 12),
    PaneShards = pose(-26, 0.7, 0.18, arm(40, -26), arm(8, 40), WEAPON, 14),
    PaneSpin = pose(-6, 0.5, 0.3, arm(50, -36), arm(20, 84), WEAPON, 16),
    PaneThrow = pose(12, 0.2, 0.28, arm(160, 14), arm(-24, 24), WEAPON, 12),
    PaneRecover = pose(-26, 0.5, 0.16, arm(20, 10), arm(10, 10), nil, 14),
}
return table.freeze(poses)
