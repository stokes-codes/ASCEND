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
local FOUR_LEGS = { "Torso", "Head", "Chest", "FrontLeftLeg", "FrontRightLeg", "BackLeftLeg", "BackRightLeg" }
local POSES = {
    HollowStalker = { "Idle", "StalkerSwipe", "StalkerLunge", "StalkerRecover", "Stagger" },
    AshCantor = { "Idle", "CantorBolt", "CantorHymn", "CantorRetreat", "CantorRecover", "Stagger" },
    VaultWarden = { "Idle", "WardenSlam", "WardenSweep", "WardenGuard", "WardenRecover" },
    HollowSentinel = {
        "Idle", "SentinelCleave", "SentinelPulse", "SentinelGlyph", "SentinelRush", "SentinelRecover", "SentinelKneel",
        "SentinelRise",
    },
    SentinelShardling = { "Idle", "ShardlingSwipe", "ShardlingRecover", "Stagger" },
    CinderHound = { "Idle", "HoundPounce", "HoundBite", "HoundRecover", "Stagger" },
    IroncladFlayer = { "Idle", "FlayerLeft", "FlayerRight", "FlayerWhirl", "FlayerCharge", "FlayerRecover" },
    AshBellCantor = { "Idle", "BellKnell", "BellToll", "BellRecover", "Stagger" },
    SootCleaver = { "Idle", "CleaverChop", "CleaverDrag", "CleaverRecover", "Stagger" },
    BrazierAcolyte = { "Idle", "AcolyteCoals", "AcolyteCoalsAgain", "AcolytePour", "AcolyteRecover", "Stagger" },
    GrateBulwark = { "Idle", "BulwarkShove", "BulwarkSlam", "BulwarkRecover" },
    SlagSower = { "Idle", "SowerSlag", "SowerScoop", "SowerRecover", "Stagger" },
    KilnReaver = { "Idle", "KilnJab", "KilnHook", "KilnErupt", "KilnRecover" },
    MothVesper = { "Idle", "MothDive", "MothDust", "MothRecover", "Stagger" },
    RelicPhalanx = { "Idle", "PhalanxThrust", "PhalanxBash", "PhalanxRecover", "Stagger" },
    CenserWarden = { "Idle", "CenserSwing", "CenserCast", "CenserDrag", "CenserRecover", "Stagger" },
    ChoirMender = { "Idle", "MenderMend", "MenderNote", "MenderChord", "MenderRecover", "Stagger" },
    FurnacePrecentor = { "Idle", "PrecentorSweep", "PrecentorReturn", "PrecentorOrgan", "PrecentorSermon", "PrecentorRecover" },
    MirrorDuelist = { "Idle", "DuelistLunge", "DuelistFlick", "DuelistGuard", "DuelistRiposte", "DuelistRecover", "Stagger" },
    ShardLancer = { "Idle", "LancerCharge", "LancerReturn", "LancerPierce", "LancerHalo", "LancerRecover", "Stagger" },
    CrimsonVeil = { "Idle", "VeilPass", "VeilBackstab", "VeilCross", "VeilRecover", "Stagger" },
    PrismAegis = { "Idle", "AegisBash", "AegisBeam", "AegisSplit", "AegisDome", "AegisRecover" },
    EchoCantor = { "Idle", "EchoNote", "EchoAnswer", "EchoPulse", "EchoReturn", "EchoRecover", "Stagger" },
    GlassTribune = { "Idle", "TribuneSweep", "TribuneThrust", "TribuneMarch", "TribuneCrown", "TribuneRain", "TribuneRecover" },
    PaneShatterer = { "Idle", "PaneCrush", "PaneShards", "PaneSpin", "PaneThrow", "PaneRecover" },
    CinderScribe = { "Idle", "ScribeVerse", "ScribeVerseAgain", "ScribeVerseLast", "ScribeLine", "ScribeRecover", "Stagger" },
}
local HEIGHT = { HollowStalker = 5.9, AshCantor = 6.6, VaultWarden = 7.2, HollowSentinel = 9.6, SentinelShardling = 2.9, CinderHound = 3.1, IroncladFlayer = 8.05, AshBellCantor = 7.17,
    SootCleaver = 5.84, BrazierAcolyte = 6.97, GrateBulwark = 7.18, SlagSower = 6,
    KilnReaver = 6.48, MothVesper = 5.98, RelicPhalanx = 7.28, CinderScribe = 6.47,
    CenserWarden = 6.95, ChoirMender = 6.5, FurnacePrecentor = 8.62,
    MirrorDuelist = 7.08, ShardLancer = 7.09, CrimsonVeil = 5.55, PaneShatterer = 6.18,
    PrismAegis = 7.6, EchoCantor = 6.94, GlassTribune = 8.74 } -- To the top of the head.

-- The enemies of Floors 51 to 100: their attacks from the tables, their heights from Gemini's models.
local REALMS = { require("../src/server/Enemies/ShatteredTuning") :: any, require("../src/server/Enemies/FallenTuning") :: any, require("../src/server/Enemies/BossTuning") :: any }
for _, realm in REALMS do
    for kind, info in realm do
        local list = { "Idle", info.prefix .. "Recover" }
        for _, move in info.moves do
            table.insert(list, move.id)
        end
        if info.staggers then
            table.insert(list, "Stagger")
        end
        (POSES :: any)[kind] = list
    end
end
for kind, tall in {
    SeamCutter = 6.96, PlumblineCaster = 6.72, ShardStrider = 6.2, KeystoneGuard = 6.95, MortarBinder = 6.18, RiftTiller = 6.22,
    SurveyorArchon = 7.98, OathbreakerKnight = 7.24, DecreeHerald = 7.02, CrownlessScout = 5.62, ThroneWarden = 7.63, BannerSquire = 6.51,
    CenserSeneschal = 6.72, RegentHollow = 8.64, Cinderlock = 11.4, Glasscrown = 12.5, Riftmason = 13.18, Uncrowned = 13.05,
} :: { [string]: number } do
    (HEIGHT :: any)[kind] = tall
end

for kind in Kinds do
    local plan = BodyPlans[kind]
    assert(plan, `{kind} has no body`)
    for _, name in if kind == "CinderHound" then FOUR_LEGS else LIMBS do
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
for _, poseId in { "CantorBolt", "CantorHymn", "WardenSlam", "WardenSweep", "WardenGuard", "SentinelCleave", "SentinelPulse", "SentinelGlyph", "SentinelRush", "ShardlingSwipe" } do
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
fan("ShardlingSwipe", 5, 80)
local rush = TellShape.strips("SentinelRush")
assert(#rush == 1 and rush[1].from == -3 and rush[1].to == 21 and rush[1].width == 6, "the rush line")
assert(TellShape.circle("WardenSlam") == 10 and TellShape.circle("SentinelPulse") == 14)
for _, tellId in { "CantorBolt", "CantorHymn", "SentinelGlyph", "WardenGuard", "WardenSweep", "StalkerSwipe" } do
    assert(TellShape.circle(tellId) == nil, `{tellId} has no circle around the enemy`)
end
assert(#TellShape.strips("WardenGuard") == 0 and #TellShape.strips("CantorHymn") == 0)
-- The player's screen draws the same area from these numbers, so what is shown is what hits.
for tellId, reach in { StalkerSwipe = 7, WardenSweep = 9, SentinelCleave = 12, ShardlingSwipe = 5 } :: { [string]: number } do
    local area = TellShape.area(tellId)
    assert(area.reach == reach and area.from == 0, `{tellId} area`)
    local widest = 0
    for _, strip in TellShape.strips(tellId) do
        widest = math.max(widest, strip.degrees + math.deg(math.atan(strip.width / 2 / reach)))
    end
    near(area.degrees / 2, widest, 0.01, `{tellId} area width`)
end
for _, tellId in { "StalkerLunge", "SentinelRush" } do
    local area, strip = TellShape.area(tellId), TellShape.strips(tellId)[1]
    assert(area.degrees == 0 and area.from == strip.from and area.reach == strip.to and area.width == strip.width, `{tellId} area`)
end
assert(TellShape.area("WardenSlam") == nil and TellShape.area("CantorBolt") == nil)

-- Every enemy warns in its own color. None is yellow, and each stands out from the floor. Those of Floors 26 to 50, 51 to 75
-- and 76 to 100 keep to themselves, so they only have to differ from each other.
local Crimson = require("../src/server/Enemies/CrimsonBodies") :: any
local Theme = require("../src/server/Art/Theme") :: any
local function hue(color: { number }): number
    local r, g, b = color[1], color[2], color[3]
    local high, low = math.max(r, g, b), math.min(r, g, b)
    if high == low then
        return 0
    end
    local part = if high == r then ((g - b) / (high - low)) % 6 elseif high == g then (b - r) / (high - low) + 2 else (r - g) / (high - low) + 4
    return part * 60
end
local function realmOf(kind: string): number
    for index, realm in { Crimson, table.unpack(REALMS) } do
        if realm[kind] then
            return index
        end
    end
    return 0
end
local colors: { [string]: { number } } = {}
for kind, plan in BodyPlans do
    local main, core = plan.tellColor, plan.tellCore
    assert(hue(main) < 20 or hue(main) > 90, `{kind} warns in yellow, at hue {hue(main)}`)
    assert(hue(core) < 20 or hue(core) > 90, `{kind} has a yellow core, at hue {hue(core)}`)
    local contrast = Theme.contrast({ r = core[1], g = core[2], b = core[3] }, Theme.palette.arenaFloor)
    assert(contrast >= 4.5, `{kind} edge contrast of {contrast}`)
    for other, color in colors do
        local apart = math.abs(main[1] - color[1]) + math.abs(main[2] - color[2]) + math.abs(main[3] - color[3])
        -- A shardling is a piece of the Sentinel and warns in its color.
        local family = (kind == "SentinelShardling" and other == "HollowSentinel") or (kind == "HollowSentinel" and other == "SentinelShardling")
        local meet = realmOf(kind) == realmOf(other)
        assert(not meet or family == (apart == 0) and (family or apart > 150), `{kind} and {other} look alike`)
    end
    colors[kind] = main
end

-- On the player's screen a warning is full at the moment it lands.
local TellTiming = require("../src/client/Effects/TellTiming") :: any
near(TellTiming.fill(0, 1.6), 0, 1e-9, "ring at the start")
near(TellTiming.fill(0.8, 1.6), 0.5, 1e-9, "ring half way")
near(TellTiming.fill(1.6, 1.6), 1, 1e-9, "ring when it goes off")
near(TellTiming.fill(-0.1, 1.6), 0, 1e-9, "ring from a clock that runs ahead")
print("enemy bodies passed")
