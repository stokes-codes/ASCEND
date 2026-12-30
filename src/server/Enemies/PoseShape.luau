--!strict
-- How the greybox poses of the enemies Fighter plays are written down. StalkerPose explains the fields.
export type Arm = { raise: number, spread: number }

local function pose(lean: number, drop: number, blend: number, left: Arm, right: Arm, glow: { string }?, legSpread: number?): any
    return {
        lean = lean, drop = drop, armRaise = 0, armSpread = 0, legSpread = legSpread or 6, left = left, right = right, glow = glow,
        armsGlow = false, chestGlow = if glow then 1 else 0.2, chestScale = if glow then 1.2 else 1, blend = blend,
    }
end
local function arm(raise: number, spread: number): Arm
    return { raise = raise, spread = spread }
end

return table.freeze({ pose = pose, arm = arm })
