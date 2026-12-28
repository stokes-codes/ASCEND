--!strict
-- The bodies, poses and floor markings of every enemy, as plain data. No Roblox instances.
-- Shapes come from docs/MILESTONE_1_FIVE_FLOOR.md, model sizes from Gemini's ART-03 and ART-04 files.
local BodyPlans = require("../src/server/Enemies/BodyPlans") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local StalkerPose = require("../src/server/Enemies/StalkerPose") :: any
local TellShape = require("../src/server/Enemies/TellShape") :: any

local function near(actual: any, expected: number, slack: number, label: string)
    assert(math.abs(actual - expected) <= slack, `{label}: expected {expected}, got {actual}`)
end

local LIMBS = { "Torso", "Head", "Chest", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }
local POSES = {
    HollowStalker = { "Idle", "StalkerSwipe", "StalkerLunge", "StalkerRecover", "Stagger" },
    AshCantor = { "Idle", "CantorBolt", "CantorHymn", "CantorRetreat", "CantorRecover", "Stagger" },
    VaultWarden = { "Idle", "WardenSlam", "WardenSweep", "WardenGuard", "WardenRecover" },
    HollowSentinel = {
        "Idle", "SentinelCleave", "SentinelPulse", "SentinelGlyph", "SentinelRush", "SentinelRecover", "SentinelKneel",
    },
}
local HEIGHT = { HollowStalker = 5.9, AshCantor = 6.6, VaultWarden = 7.2, HollowSentinel = 9.6 }

for kind in Kinds do
    local plan = BodyPlans[kind]
    assert(plan, `{kind} has no body`)
    for _, name in LIMBS do
        assert(plan.limbs[name], `{kind} has no {name}`)
    end
    -- Feet on the ground, and a hip where the legs begin.
    near(plan.hip - plan.legLength, -plan.height, 1e-6, `{kind} feet`)
    local head = plan.limbs.Head
    near(plan.height + head.at[2] + head.size[2] / 2, HEIGHT[kind], 0.25, `{kind} is as tall as its model`)
    -- The hidden body that walks stays inside the visible one.
    assert(plan.root[2] / 2 <= plan.height, `{kind} root is below the floor`)

    local parts = {}
    for name in plan.limbs do parts[name] = true end
    for _, piece in plan.decor do
        assert(plan.limbs[piece.limb], `{kind} {piece.name} hangs on nothing`)
        assert(not parts[piece.name], `{kind} has two parts called {piece.name}`)
        parts[piece.name] = true
    end
    for _, poseId in POSES[kind] do
        local pose = StalkerPose[poseId]
        assert(pose, `{kind} has no pose for {poseId}`)
        assert(pose.blend > 0 and pose.blend <= 0.4, `{poseId} blends in {pose.blend} s`)
        for _, name in pose.glow or {} do
            assert(parts[name], `{poseId} lights {name}, which {kind} does not have`)
        end
    end
end

-- The Stalker is exactly the approved one.
local stalker = BodyPlans.HollowStalker
assert(stalker.height == 3 and stalker.hip == -1 and stalker.armLength == 3 and stalker.legLength == 2)
assert(stalker.shoulder[1] == 1.45 and stalker.shoulder[2] == 1.1 and stalker.legOffset == 0.43)

-- A warning has to be on before the attack lands: each one either lights something or raises the arms.
for _, poseId in { "CantorBolt", "CantorHymn", "WardenSlam", "WardenSweep", "WardenGuard", "SentinelCleave", "SentinelPulse", "SentinelGlyph", "SentinelRush" } do
    assert(StalkerPose[poseId].armsGlow or StalkerPose[poseId].glow, `{poseId} lights nothing`)
end

-- The marked floor is the floor that hits.
local function fan(tellId: string, reach: number, degrees: number)
    local strips = TellShape.strips(tellId)
    assert(#strips > 0, `{tellId} marks nothing`)
    local low, high = math.huge, -math.huge
    for _, strip in strips do
        assert(strip.from == 0 and strip.to == reach, `{tellId} reaches {strip.to}`)
        local half = math.deg(math.atan(strip.width / 2 / reach))
        low, high = math.min(low, strip.degrees - half), math.max(high, strip.degrees + half)
    end
    near(low, -degrees / 2, 0.01, `{tellId} left edge`)
    near(high, degrees / 2, 0.01, `{tellId} right edge`)
end
fan("StalkerSwipe", 7, 90)
fan("WardenSweep", 9, 140)
fan("SentinelCleave", 12, 120)
local rush = TellShape.strips("SentinelRush")
assert(#rush == 1 and rush[1].from == -3 and rush[1].to == 21 and rush[1].width == 6, "the rush line")
assert(TellShape.circle("WardenSlam") == 10 and TellShape.circle("SentinelPulse") == 14)
for _, tellId in { "CantorBolt", "CantorHymn", "SentinelGlyph", "WardenGuard", "WardenSweep", "StalkerSwipe" } do
    assert(TellShape.circle(tellId) == nil, `{tellId} has no circle around the enemy`)
end
assert(#TellShape.strips("WardenGuard") == 0 and #TellShape.strips("CantorHymn") == 0)
-- On the player's screen the ring is full at the moment it goes off, and the burst is gone when the server removes it.
local TellTiming = require("../src/client/Effects/TellTiming") :: any
near(TellTiming.fill(0, 1.6), 0, 1e-9, "ring at the start")
near(TellTiming.fill(0.8, 1.6), 0.5, 1e-9, "ring half way")
near(TellTiming.fill(1.6, 1.6), 1, 1e-9, "ring when it goes off")
near(TellTiming.fill(-0.1, 1.6), 0, 1e-9, "ring from a clock that runs ahead")
for _, reduced in { false, true } do
    local width, transparency = TellTiming.burst(0.69, reduced)
    near(width, 1, 1e-9, "burst width")
    near(transparency, 1, 1e-9, "burst faded")
end
local still = TellTiming.burst(0, true)
near(still, 1, 1e-9, "reduced motion does not grow")
print("enemy bodies passed")
