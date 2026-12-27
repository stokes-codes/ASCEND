--!strict
-- How the arms and torso move during each combat action. Plain angles in degrees, no Roblox instances.
-- Pitch 90 points an arm forward. Positive yaw turns left. A negative Waist pitch leans forward.
export type Joint = { pitch: number, yaw: number }
export type Pose = { [string]: Joint }
type Move = { from: Pose, to: Pose }

local MOVES: { [string]: Move } = {
    -- Right to left, left to right, then both hands from above.
    Basic1 = {
        from = { RightShoulder = { pitch = 95, yaw = -75 }, Waist = { pitch = 0, yaw = -30 } },
        to = { RightShoulder = { pitch = 80, yaw = 65 }, Waist = { pitch = -8, yaw = 30 } },
    },
    Basic2 = {
        from = { LeftShoulder = { pitch = 95, yaw = 75 }, Waist = { pitch = 0, yaw = 30 } },
        to = { LeftShoulder = { pitch = 80, yaw = -65 }, Waist = { pitch = -8, yaw = -30 } },
    },
    Basic3 = {
        from = {
            RightShoulder = { pitch = 165, yaw = -10 }, LeftShoulder = { pitch = 165, yaw = 10 },
            Waist = { pitch = 14, yaw = 0 },
        },
        to = {
            RightShoulder = { pitch = 45, yaw = -30 }, LeftShoulder = { pitch = 45, yaw = 30 },
            Waist = { pitch = -28, yaw = 0 },
        },
    },
    Skill1 = {
        from = {
            RightShoulder = { pitch = 90, yaw = -80 }, LeftShoulder = { pitch = 90, yaw = -40 },
            Waist = { pitch = 6, yaw = -40 },
        },
        to = {
            RightShoulder = { pitch = 90, yaw = 40 }, LeftShoulder = { pitch = 90, yaw = 80 },
            Waist = { pitch = -14, yaw = 40 },
        },
    },
}
local HOLDS: { [string]: Pose } = {
    Dodge = {
        RightShoulder = { pitch = -45, yaw = 0 }, LeftShoulder = { pitch = -45, yaw = 0 },
        Waist = { pitch = -38, yaw = 0 },
    },
    Parry = { LeftShoulder = { pitch = 105, yaw = -35 }, Waist = { pitch = 0, yaw = -18 } },
    Block = {
        RightShoulder = { pitch = 95, yaw = 35 }, LeftShoulder = { pitch = 95, yaw = -35 },
        Waist = { pitch = -6, yaw = 0 },
    },
}

local function mix(a: number, b: number, part: number): number
    return a + (b - a) * part
end

-- `progress` runs from 0 to 1. The second value says how strongly the pose replaces the normal animation.
local function sample(name: string, progress: number): (Pose, number)
    local part = math.clamp(progress, 0, 1)
    local weight = math.min(part / 0.12, (1 - part) / 0.25, 1)
    local hold = HOLDS[name]
    if hold then
        return hold, weight
    end
    local move = MOVES[name]
    if not move then
        return {}, 0
    end
    local eased = 1 - (1 - part) * (1 - part)
    local pose: Pose = {}
    for joint, from in move.from do
        local to = move.to[joint]
        pose[joint] = { pitch = mix(from.pitch, to.pitch, eased), yaw = mix(from.yaw, to.yaw, eased) }
    end
    return pose, weight
end

return table.freeze({ sample = sample })
