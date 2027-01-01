--!strict
-- Bodies and floor markings for the first enemies of Floors 6 to 25, before their models are uploaded.
local BodyPlans = require("../src/server/Enemies/BodyPlans") :: any
local Depths = require("../src/server/Enemies/DepthsTuning") :: any
local LimbRig = require("../src/client/Effects/LimbRig") :: any
local TellShape = require("../src/server/Enemies/TellShape") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end
-- How tall Gemini's models are, and what they stand on.
local BODIES: { [string]: { tall: number, legs: { string }, weaponOn: string? } } = {
    CinderHound = { tall = 3.44, legs = { "FrontLeftLeg", "FrontRightLeg", "BackLeftLeg", "BackRightLeg" } },
    IroncladFlayer = { tall = 8.05, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    AshBellCantor = { tall = 7.17, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    SootCleaver = { tall = 5.84, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    -- Its bowls hang on the yoke across its shoulders.
    BrazierAcolyte = { tall = 6.97, legs = { "LeftLeg", "RightLeg" }, weaponOn = "Torso" },
    GrateBulwark = { tall = 7.18, legs = { "LeftLeg", "RightLeg" } },
    SlagSower = { tall = 6, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    KilnReaver = { tall = 7.01, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    -- Its wings hang on its arms: lifting them spreads the wings.
    MothVesper = { tall = 5.98, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    RelicPhalanx = { tall = 7.28, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    CinderScribe = { tall = 7.12, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    CenserWarden = { tall = 6.95, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    -- Its harp stands on its back.
    ChoirMender = { tall = 7.02, legs = { "LeftLeg", "RightLeg" }, weaponOn = "Torso" },
    FurnacePrecentor = { tall = 9.54, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    MirrorDuelist = { tall = 7.08, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    -- A halo of glass stands behind its shoulders.
    ShardLancer = { tall = 7.5, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    CrimsonVeil = { tall = 5.55, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    PrismAegis = { tall = 7.6, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    -- Its weapon is the fork on its back.
    EchoCantor = { tall = 7.12, legs = { "LeftLeg", "RightLeg" }, weaponOn = "Torso" },
    GlassTribune = { tall = 9.73, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
    PaneShatterer = { tall = 6.89, legs = { "LeftLeg", "RightLeg" }, weaponOn = "RightArm" },
}
for name, want in BODIES do
    local plan = BodyPlans[name]
    check(plan ~= nil and Depths[name] ~= nil, `{name} has a body and attacks`)
    local low: number, high: number = math.huge, -math.huge
    for limb, box in plan.limbs do
        low, high = math.min(low, box.at[2] - box.size[2] / 2) :: number, math.max(high, box.at[2] + box.size[2] / 2) :: number
        local side = if string.find(limb, "Left") then -1 elseif string.find(limb, "Right") then 1 else 0
        check(side == 0 or box.at[1] * side > 0, `{name}: {limb} is on the wrong side`)
        check(side == 0 or LimbRig.swing(limb, setmetatable({}, { __index = function() return 0 end }), 0, false, LimbRig.new()), `{name}: nothing moves {limb}`)
    end
    -- Horns, tails and bells count too.
    for _, piece in plan.decor do
        low, high = math.min(low, piece.at[2] - piece.size[2] / 2), math.max(high, piece.at[2] + piece.size[2] / 2)
    end
    local bottom, top = low :: number, high :: number
    check(math.abs(bottom + plan.height) < 0.1, `{name} stands {bottom + plan.height} studs off the floor`)
    check(math.abs(top - bottom - want.tall) < 0.15, `{name} is {top - bottom} studs tall, its model {want.tall}`)
    for _, leg in want.legs do
        check(plan.limbs[leg] ~= nil and LimbRig.isLeg(leg), `{name} has no {leg}`)
    end
    check(plan.limbs.Torso and plan.limbs.Head and plan.limbs.Chest, `{name} has a torso, a head and a chest`)
    -- They look to -Z, like every enemy.
    -- A crest or a hat may hang over behind, the face is in front.
    check(plan.limbs.Head.at[3] - plan.limbs.Head.size[3] / 2 < 0 and plan.limbs.Chest.at[3] < 0, `{name} looks backwards`)
    for _, piece in plan.decor do
        check(plan.limbs[piece.limb] ~= nil, `{name}: {piece.name} hangs on nothing`)
    end
    if want.weaponOn then
        local found = false
        for _, piece in plan.decor do
            found = found or (piece.name == "WeaponGlow" and piece.limb == want.weaponOn)
        end
        check(found, `{name} has nothing that glows in its hand`)
    end
    -- Yellow warnings were rejected on 2026-12-29.
    local r, g, b = table.unpack(plan.tellColor)
    check(not (r > 180 and g > 150 and b < 110), `{name} warns in yellow`)
end

-- What is drawn on the floor is what hits.
local shapes = 0
for name, info in Depths do
    for _, move in info.moves do
        local area, circle = TellShape.area(move.id), TellShape.circle(move.id)
        if move.shape == "Fan" then
            check(area.reach == move.reach and area.degrees == move.arcDegrees and area.from == 0, `{move.id}: the fan`)
            check(#TellShape.strips(move.id) > 1, `{move.id}: its strips`)
        elseif move.shape == "Line" then
            check(area.reach == move.distance + move.hitRadius and area.width == move.hitRadius * 2 and area.degrees == 0, `{move.id}: the line`)
        elseif move.shape == "Circle" then
            check(circle == move.radius and area == nil, `{move.id}: the circle`)
        else
            check(area == nil and circle == nil, `{move.id} is marked by its own ring`)
        end
        shapes += 1
    end
    check(info.prefix ~= nil, name)
end
check(shapes == 66, `{shapes} attacks`)
-- A warning nobody can see is an unfair hit: each of their attacks is drawn, and so is any attack without a look of its own.
local DepthsTells = require("../src/client/Effects/DepthsTells") :: any
local attacks, rings, plain = DepthsTells.make({})
check(type(plain) == "function", "an attack without a look is marked plainly")
for name in BODIES do
    for _, move in Depths[name].moves do
        check(type(attacks[move.id]) == "function", `{move.id} has no warning on screen`)
        check(move.shape ~= "Circle" or type(rings[move.id]) == "function", `{move.id} has no ring`)
    end
end
print(`Depths body checks passed ({count})`)
