--!strict
-- The lists of Floors 51 to 100: nobody comes with two helpers, and nobody is forgotten. tests/wave_mix.luau has the rest.
local Climb = require("../src/server/Tower/Climb") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local Realm = require("../src/server/Enemies/RealmWaves") :: any
local RoomPlans = require("../src/server/Tower/RoomPlans") :: any
local WaveMix = require("../src/server/Enemies/WaveMix") :: any

local WEIGHT: { [string]: number } = {
    SeamCutter = 3, PlumblineCaster = 2, ShardStrider = 3, KeystoneGuard = 4, MortarBinder = 2, RiftTiller = 4, SurveyorArchon = 6,
    CrownlessScout = 3, BannerSquire = 2, OathbreakerKnight = 3, DecreeHerald = 3, ThroneWarden = 4, CenserSeneschal = 3, RegentHollow = 6,
}
local HELPS: { [string]: boolean } = { MortarBinder = true, BannerSquire = true }
local count = 0
local function check(condition: boolean, message: string)
    count += 1
    if not condition then
        error(message, 2)
    end
end

for _, lists in { Realm.SHATTERED, Realm.FALLEN } do
    local met: { [string]: number }, times: { [string]: number }, seen: { [string]: number } = {}, {}, {}
    local before: { string } = {}
    for floor = lists.from, lists.to do
        local waves = WaveMix.mix(lists, floor, Climb.extraWaves(floor))
        check(#waves == 2 + Climb.extraWaves(floor), `floor {floor} has {#waves} waves`)
        local names, sums = {}, {}
        for index, wave in waves do
            check(#wave >= 2 and #wave <= #RoomPlans.of(floor).spawns and #wave <= 4, `floor {floor} wave {index}: {#wave} at once`)
            local sum, helpers, strong = 0, 0, 0
            for _, kind in wave do
                check(Kinds[kind] ~= nil and WEIGHT[kind] ~= nil, `floor {floor}: who is {kind}?`)
                met[kind], times[kind] = met[kind] or floor, (times[kind] or 0) + 1
                sum += WEIGHT[kind]
                helpers += if HELPS[kind] then 1 else 0
                strong += if WEIGHT[kind] == 6 then 1 else 0
            end
            check(helpers <= 1 and strong <= 1, `floor {floor} wave {index} has {helpers} helpers and {strong} elites`)
            local sorted = table.clone(wave)
            table.sort(sorted)
            names[index], sums[index] = table.concat(sorted, "+"), sum
            check(names[index] ~= names[index - 1], `floor {floor}: waves {index - 1} and {index} are the same`)
            check(names[index] ~= before[index], `floor {floor} wave {index} is that of the floor before: {names[index]}`)
        end
        check(sums[1] + sums[2] >= 12 and sums[1] + sums[2] <= 14, `floor {floor} weighs {sums[1]} and {sums[2]}`)
        local whole = table.concat(names, " / ")
        check(seen[whole] == nil, `floor {floor} fights like floor {seen[whole]}`)
        seen[whole], before = floor, names
    end
    for kind, floor in lists.debut do
        check(met[kind] == floor, `{kind} shows up first on floor {met[kind]}, not {floor}`)
        check(times[kind] >= 5, `{kind} shows up {times[kind]} times`)
    end
end
print(`Realm waves checks passed ({count})`)
