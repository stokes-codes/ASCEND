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

    BellKnell = pose(22, 0, 0.3, arm(62, 70), arm(16, 16), WEAPON),
    BellToll = pose(8, 0, 0.3, arm(92, -18), arm(90, -8), WEAPON),
    BellRecover = pose(-26, 0.3, 0.16, arm(20, 10), arm(16, 8)),
}
return table.freeze(poses)
