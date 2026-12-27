--!strict
-- Greybox poses for each thing a Stalker does, from docs/SLICE_0_VISUAL_AND_TELEGRAPH_BRIEF.md.
-- The brief describes them in words. The numbers here are placeholders until real animation exists.
export type PoseId = "Idle" | "StalkerSwipe" | "StalkerLunge" | "StalkerRecover" | "Stagger"
export type Pose = {
    -- Upper body tilt in degrees. Positive leans back, negative bends forward.
    lean: number,
    -- Studs the upper body sinks toward the floor.
    drop: number,
    -- Degrees each arm swings forward and out to its side.
    armRaise: number,
    armSpread: number,
    -- Degrees each leg swings out to its side. The feet stay on the floor.
    legSpread: number,
    armsGlow: boolean,
    -- 1 is the resting chest light, 0 is out.
    chestGlow: number,
    chestScale: number,
    -- Seconds to move into the pose.
    blend: number,
}

local poses: { [PoseId]: Pose } = {
    Idle = {
        lean = -4, drop = 0, armRaise = 4, armSpread = 4, legSpread = 0,
        armsGlow = false, chestGlow = 0.8, chestScale = 1, blend = 0.25,
    },
    StalkerSwipe = {
        lean = 22, drop = 0, armRaise = 15, armSpread = 70, legSpread = 0,
        armsGlow = true, chestGlow = 1, chestScale = 1, blend = 0.2,
    },
    StalkerLunge = {
        lean = -35, drop = 1.3, armRaise = -30, armSpread = 10, legSpread = 0,
        armsGlow = false, chestGlow = 1, chestScale = 0.6, blend = 0.25,
    },
    -- Moving here from a swipe or lunge is also the visible strike, so it is quick.
    StalkerRecover = {
        lean = -40, drop = 0.5, armRaise = 80, armSpread = -10, legSpread = 0,
        armsGlow = false, chestGlow = 0.2, chestScale = 1, blend = 0.12,
    },
    -- armRaise cancels the lean, so the arms hang straight down. The wide feet lower the hips by the same 0.4.
    Stagger = {
        lean = -30, drop = 0.4, armRaise = 30, armSpread = 0, legSpread = 37,
        armsGlow = false, chestGlow = 0.3, chestScale = 0.8, blend = 0.1,
    },
}
for _, pose in poses do
    table.freeze(pose)
end

return table.freeze(poses)
