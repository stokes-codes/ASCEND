--!strict
local Boss = require("../src/client/Effects/BossClips")
local Clips = require("../src/client/Effects/EnemyClips")
local channels: {[string]: boolean} = {}
for _, key in Clips.CHANNELS do channels[key] = true end

local function sample(kind: string, phase: number, walk: number, sway: number)
    local pose: {[string]: number} = {}
    for key in channels do pose[key] = Boss.STANCES[kind][key] or 0 end
    Boss.GAITS[kind].add(pose, walk, {stride=phase, time=phase}, sway)
    return pose
end

local count = 0
for _, kind in {"Cinderlock", "Glasscrown", "Riftmason", "Uncrowned"} do
    local gait = Boss.GAITS[kind]
    assert(gait.speed > 0 and gait.strideStuds >= 6.3 and gait.strideStuds <= 18)
    for key in Boss.STANCES[kind] do assert(channels[key], key) end
    local low: number = math.huge
    local high: number = -math.huge
    for i = 0, 240 do
        local phase = i * math.pi / 120
        local idle = sample(kind, phase, 0, 1)
        low = math.min(low, idle.pitch)
        high = math.max(high, idle.pitch)
        assert(idle.leftLeg == 0 and idle.rightLeg == 0)
        for _, walk in {0, 0.5, 1} do
            local normal = sample(kind, phase, walk, 1)
            local reduced = sample(kind, phase, walk, 0)
            assert(normal.leftLeg * normal.rightLeg <= 0)
            assert(normal.leftLeg == reduced.leftLeg and normal.rightLeg == reduced.rightLeg)
            assert(reduced.side == 0 and reduced.rise == 0 and reduced.drop == 0)
            assert(math.abs(normal.rightArm - Boss.STANCES[kind].rightArm) <= 8, kind)
            for key, value in normal do
                assert(channels[key] and math.abs(value) < 180, key)
            end
            count += 2
        end
    end
    assert(high-low > 0.5 and high-low < 8)
    assert(sample(kind, math.pi/2, 1, 0).rightLeg > 0)
    assert(sample(kind, -math.pi/2, 1, 0).rightLeg < 0)
end
print("Boss gait samples passed", count)
