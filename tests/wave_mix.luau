--!strict
-- Who waits on Floors 6 to 100. Joshua, 2026-12-30: no floor may feel like the one before. Weight stands for difficulty:
-- the fights of Floors 2 to 4, which these replace, weigh 12 to 14.
local Climb = require("../src/server/Tower/Climb") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local RoomPlans = require("../src/server/Tower/RoomPlans") :: any
local Tuning = require("../src/server/Enemies/Tuning") :: any

local WEIGHT: { [string]: number } = { HollowStalker = 2, AshCantor = 2, VaultWarden = 4, CinderHound = 2, AshBellCantor = 2, IroncladFlayer = 6 }
-- The floor where each of the new ones shows up first.
local FIRST: { [string]: number } = { CinderHound = 6, AshBellCantor = 8, IroncladFlayer = 10 }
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
for floor = Climb.BUILT + 1, Climb.TOP do
    local waves = Tuning.encounterAt(floor).waves
    check(#waves == 2 + Climb.extraWaves(floor), `floor {floor} has {#waves} waves`)
    local names, last = {}, -1
    for index, wave in waves do
        names[index] = name(wave)
        check(wave.count == #wave.slots and wave.count >= 2 and wave.count <= 4, `floor {floor} wave {index}: {wave.count} at once`)
        check(wave.count <= #RoomPlans.of(floor).spawns, `floor {floor}: a place for each`)
        check(wave.spawnAfter > last, `floor {floor} wave {index} comes later than the one before`)
        last = wave.spawnAfter
        local new, flayers = 0, 0
        for _, slot in wave.slots do
            if FIRST[slot.kind] then
                met[slot.kind] = met[slot.kind] or floor
                new += 1
            end
            flayers += if slot.kind == "IroncladFlayer" then 1 else 0
            check(Kinds[slot.kind] ~= nil and not Kinds[slot.kind].isBoss, `floor {floor}: {slot.kind}`)
        end
        check(new >= 1, `floor {floor} wave {index} has nobody new: {names[index]}`)
        check(flayers <= 1, `floor {floor} wave {index} has {flayers} Flayers`)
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
local kinds = 0
for _ in openers do
    kinds += 1
end
check(kinds >= 5, `only {kinds} ways to start a fight`)
print(`Wave mix checks passed ({count})`)
