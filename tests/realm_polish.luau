--!strict
local shattered = require("../src/client/Effects/ShatteredClips")
local fallen = require("../src/client/Effects/FallenClips")

-- Sample the gait layer independently from the rig's bind pose.
local function sample(kind: string, stride: number, sway: number)
    local gait = shattered.GAITS[kind] or fallen.GAITS[kind]
    local pose: {[string]: number} = setmetatable({}, {__index = function() return 0 end}) :: any
    gait.add(pose, 1, {stride = stride, time = 0}, sway)
    return pose
end

local peak = math.pi / 2
for index = 0, 120 do
    local phase = index * math.pi / 60
    local binder = sample("MortarBinder", phase, 1)
    local squire = sample("BannerSquire", phase, 1)
    assert(binder.leftSpread == binder.rightSpread and binder.leftArm == binder.rightArm)
    assert(math.abs(squire.yaw + squire.headYaw) < 0.01)
    assert(math.abs(sample("KeystoneGuard", phase, 1).leftArm) <= 4)
    assert(math.abs(sample("PlumblineCaster", phase, 1).roll) < 2)
    assert(sample("DecreeHerald", phase, 1).rightArm == 0)
    for _, kind in {"MortarBinder", "BannerSquire", "KeystoneGuard", "PlumblineCaster", "DecreeHerald", "CenserSeneschal"} do
        local reduced = sample(kind, phase, 0)
        assert(reduced.leftLeg == sample(kind, phase, 1).leftLeg)
        assert(reduced.side == 0 and reduced.yaw == 0 and reduced.roll == 0)
    end
end
assert(sample("MortarBinder", peak, 1).leftSpread > 4)
assert(sample("BannerSquire", peak, 1).yaw > 3)
assert(sample("CenserSeneschal", 0, 1).rightArm < -3)
assert(sample("CenserSeneschal", math.pi, 1).rightArm > 3)
for _, clip in {shattered.CLIPS.MortarSeal, fallen.CLIPS.BannerCadence} do
    assert(clip.after[1].pose.rightArm > clip.after[2].pose.rightArm)
    assert(next(clip.after[3].pose) == nil)
end
print("Six realm walks and both support recoveries passed")
