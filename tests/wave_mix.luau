--!strict
-- Who waits on Floors 6 to 100. Joshua, 2026-12-30: no floor may feel like the one before. Weight stands for difficulty:
-- the fights of Floors 2 to 4, which these replace, weigh 12 to 14.
local Climb = require("../src/server/Tower/Climb") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local RoomPlans = require("../src/server/Tower/RoomPlans") :: any
local Tuning = require("../src/server/Enemies/Tuning") :: any

local Models = (require("../src/client/Art/ModelLayout") :: any).enemies

local WEIGHT: { [string]: number } = {
    HollowStalker = 2, AshCantor = 2, VaultWarden = 4, CinderHound = 2, AshBellCantor = 2, IroncladFlayer = 6, SootCleaver = 3,
    MothVesper = 2, KilnReaver = 4, SlagSower = 2, GrateBulwark = 4, RelicPhalanx = 4, CinderScribe = 2, ChoirMender = 2,
    BrazierAcolyte = 2, CenserWarden = 4, FurnacePrecentor = 6,
    MirrorDuelist = 3, ShardLancer = 3, CrimsonVeil = 2, PaneShatterer = 4, PrismAegis = 4, EchoCantor = 2, GlassTribune = 6,
    SeamCutter = 3, PlumblineCaster = 2, ShardStrider = 3, KeystoneGuard = 4, MortarBinder = 2, RiftTiller = 4, SurveyorArchon = 6,
    CrownlessScout = 3, BannerSquire = 2, OathbreakerKnight = 3, DecreeHerald = 3, ThroneWarden = 4, CenserSeneschal = 3, RegentHollow = 6,
}
-- The floor where each of the new ones shows up first. Never two on one floor, except where a new part of the tower begins.
local FIRST: { [string]: number } = {
    CinderHound = 6, SootCleaver = 7, AshBellCantor = 8, MothVesper = 9, IroncladFlayer = 10, KilnReaver = 11, SlagSower = 12,
    GrateBulwark = 13, RelicPhalanx = 14, CinderScribe = 15, ChoirMender = 17, BrazierAcolyte = 18, CenserWarden = 20,
    FurnacePrecentor = 22,
    CrimsonVeil = 26, MirrorDuelist = 27, ShardLancer = 28, EchoCantor = 29, PaneShatterer = 30, PrismAegis = 31, GlassTribune = 33,
    SeamCutter = 51, PlumblineCaster = 51, ShardStrider = 53, KeystoneGuard = 54, MortarBinder = 55, RiftTiller = 56, SurveyorArchon = 58,
    CrownlessScout = 76, BannerSquire = 76, OathbreakerKnight = 77, DecreeHerald = 78, ThroneWarden = 79, CenserSeneschal = 80, RegentHollow = 82,
}
-- Every part of the tower has its own monsters and nobody else. Their warning colors are too close to those of the others.
local REALMS = {
    { from = 26, to = 50, own = require("../src/server/Enemies/CrimsonTuning") :: any },
    { from = 51, to = 75, own = require("../src/server/Enemies/ShatteredTuning") :: any },
    { from = 76, to = 100, own = require("../src/server/Enemies/FallenTuning") :: any },
}
local count = 0
local function check(condition: boolean, message: string)
    count += 1
    if not condition then
        error(message, 2)
    end
end
local function name(wave: any): string
    local kinds = {}
    for _, slot in wave.slots do
        table.insert(kinds, slot.kind)
    end
    table.sort(kinds)
    return table.concat(kinds, "+")
end
local function weigh(wave: any): number
    local sum = 0
    for _, slot in wave.slots do
        sum += WEIGHT[slot.kind]
    end
    return sum
end

for floor = 2, 4 do
    local waves = Tuning.encounterAt(floor).waves
    local sum = weigh(waves[1]) + weigh(waves[2])
    check(sum >= 12 and sum <= 14, `floor {floor} weighs {sum}`)
end

local seen: { [string]: number }, openers: { [string]: boolean } = {}, {}
local before: { string } = {}
local met: { [string]: number } = {}
-- A floor with a boss has nobody else. None of them shares a floor.
local BOSSES = { [25] = "Cinderlock", [50] = "Glasscrown", [75] = "Riftmason", [100] = "Uncrowned" }
for floor, boss in BOSSES do
    local waves = Tuning.encounterAt(floor).waves
    check(#waves == 1 and waves[1].spawnAfter == 0 and waves[1].count == 1 and #waves[1].slots == 1, `floor {floor} is the boss alone`)
    check(waves[1].slots[1].kind == boss and Kinds[boss].isBoss, `floor {floor} belongs to {boss}`)
    check(Models[boss] ~= nil, `{boss} is still made of blocks`)
    check(RoomPlans.of(floor) ~= nil and #RoomPlans.of(floor).spawns >= 1, `floor {floor}: a place for the boss`)
end
for floor = Climb.BUILT + 1, Climb.TOP do
    if BOSSES[floor] then
        continue
    end
    local waves = Tuning.encounterAt(floor).waves
    check(#waves == 2 + Climb.extraWaves(floor), `floor {floor} has {#waves} waves`)
    local names, last = {}, -1
    for index, wave in waves do
        names[index] = name(wave)
        check(wave.count == #wave.slots and wave.count >= 2 and wave.count <= 4, `floor {floor} wave {index}: {wave.count} at once`)
        check(wave.count <= #RoomPlans.of(floor).spawns, `floor {floor}: a place for each`)
        check(wave.spawnAfter > last, `floor {floor} wave {index} comes later than the one before`)
        last = wave.spawnAfter
        local new, elites, menders = 0, 0, 0
        for _, slot in wave.slots do
            if FIRST[slot.kind] then
                met[slot.kind] = met[slot.kind] or floor
                new += 1
            end
            for _, realm in REALMS do
                check((realm.own[slot.kind] ~= nil) == (floor >= realm.from and floor <= realm.to), `floor {floor}: {slot.kind} is in the wrong realm`)
            end
            elites += if WEIGHT[slot.kind] == 6 then 1 else 0
            menders += if slot.kind == "ChoirMender" then 1 else 0
            check(Models[slot.kind] ~= nil, `floor {floor}: {slot.kind} is still made of blocks`)
            check(Kinds[slot.kind] ~= nil and not Kinds[slot.kind].isBoss, `floor {floor}: {slot.kind}`)
        end
        check(new >= 1, `floor {floor} wave {index} has nobody new: {names[index]}`)
        check(elites <= 1, `floor {floor} wave {index} has {elites} elites`)
        check(menders <= 1, `floor {floor} wave {index} has {menders} healers`)
        check(names[index] ~= names[index - 1], `floor {floor}: waves {index - 1} and {index} are the same`)
        check(names[index] ~= before[index], `floor {floor} wave {index} is that of the floor before: {names[index]}`)
    end
    check(waves[1].spawnAfter == 0, `floor {floor} starts at once`)
    local sum = weigh(waves[1]) + weigh(waves[2])
    check(sum >= 12 and sum <= 14, `floor {floor} weighs {sum}`)
    local whole = table.concat(names, " / ")
    check(seen[whole] == nil or floor - seen[whole] > 25, `floor {floor} fights like floor {seen[whole]}: {whole}`)
    seen[whole], before = floor, names
    openers[names[1]] = true
    check(name(Tuning.encounterAt(floor).waves[1]) == names[1], `floor {floor} is the same every time`)
end
for kind, floor in FIRST do
    check(met[kind] == floor, `{kind} shows up first on floor {met[kind]}`)
end
-- All of them come back in their part of the tower. The elites of Floors 6 to 25 start late, so they come twice.
local later: { [string]: number } = {}
for floor = Climb.BUILT + 1, Climb.TOP do
    for _, wave in Tuning.encounterAt(floor).waves do
        for _, slot in wave.slots do
            later[slot.kind] = (later[slot.kind] or 0) + 1
        end
    end
end
for kind in FIRST do
    check((later[kind] or 0) >= 2, `{kind} shows up {later[kind]} times`)
end
local kinds = 0
for _ in openers do
    kinds += 1
end
check(kinds >= 12, `only {kinds} ways to start a fight`)
print(`Wave mix checks passed ({count})`)
