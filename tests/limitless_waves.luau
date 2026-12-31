--!strict
-- Who comes in Limitless, wave by wave, against the real enemy tables.
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local Waves = require("../src/server/Limitless/Waves") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end
-- Every big enemy that is no boss comes as an elite, and nobody else does.
for kind, info in Kinds do
    check((table.find(Waves.ELITES, kind) ~= nil) == (not info.isBoss and info.maxHealth(1) >= 250), `{kind}: elite or not`)
end

for _, level in { 1, 7, 30, 62, 100 } do
    for seed = 1, 6 do
        local before = 0
        local sizes: { [number]: number } = {}
        for number = 1, 120 do
            local wave = Waves.at(number, level, seed)
            local where = `level {level}, seed {seed}, wave {number}`
            check(wave.strength > before, `{where}: not harder than the one before`)
            before = wave.strength
            check(#wave.kinds >= 1 and #wave.kinds <= Waves.MOST, `{where}: {#wave.kinds} enemies`)
            local bosses, elites = 0, 0
            for _, kind in wave.kinds do
                local info = Kinds[kind]
                check(info ~= nil, `{where}: nobody is called {kind}`)
                bosses += if info.isBoss then 1 else 0
                elites += if table.find(Waves.ELITES, kind) then 1 else 0
                local health = info.maxHealth(wave.strength)
                check(health > 0 and health < math.huge and health == math.round(health), `{where}: {kind} has {health} health`)
            end
            local expected = if number % 10 == 0 then "Boss" elseif number % 5 == 0 then "Elite" else "Wave"
            check(wave.kind == expected, `{where}: a {wave.kind}`)
            check(bosses == (if expected == "Boss" then 1 else 0), `{where}: {bosses} bosses`)
            check(elites == (if expected == "Elite" then 1 else 0), `{where}: {elites} elites`)
            check(expected ~= "Boss" or #wave.kinds == 1, `{where}: a boss is not alone`)
            check(expected ~= "Elite" or #wave.kinds >= 2, `{where}: an elite is alone`)
            sizes[number] = #wave.kinds
            -- The same run is the same for the server that looks ahead.
            local again = Waves.at(number, level, seed)
            check(table.concat(again.kinds, ",") == table.concat(wave.kinds, ","), `{where}: changes when asked twice`)
        end
        check(sizes[1] == 2 and sizes[19] == Waves.MOST, "the first wave is small and later ones are full")
    end
end

-- A stronger player starts further up, but never so far that nothing is left to grow into.
check(Waves.at(1, 1, 1).strength == 1, "a new player meets Floor 1")
check(Waves.at(1, 100, 1).strength > Waves.at(1, 30, 1).strength and Waves.at(1, 100, 1).strength <= 60, "the start follows the level")

-- Joshua, 2026-12-31: "the enemys health should be low for the first waves of limitless and get gradually higher". The same
-- enemy has more health in every later wave, from about a third of what the tower gives it.
for _, level in { 1, 30, 100 } do
    local before = 0
    for number = 1, 60 do
        local wave = Waves.at(number, level, 1)
        local share = Waves.encounter(wave).health or 1
        local health = Kinds.HollowStalker.maxHealth(wave.strength) * share
        check(health > before, `level {level}, wave {number}: {health} health is not more than {before}`)
        before = health
        check(number > 1 or share <= 0.35, "the first wave is not weak")
        check(share <= 1 and (number < 12 or share == 1), `wave {number}: a share of {share}`)
    end
end

-- Two runs are not the same, and one run does not repeat itself.
local function story(seed: number): (string, number)
    local names: { string }, seen: { [string]: boolean }, different = {}, {}, 0
    for number = 1, 30 do
        local text = table.concat(Waves.at(number, 30, seed).kinds, ",")
        table.insert(names, text)
        if not seen[text] then
            seen[text] = true
            different += 1
        end
    end
    return table.concat(names, "|"), different
end
local first, different = story(1)
check(first ~= (story(2)), "two runs are the same")
check(different >= 26, `only {different} different waves of 30`)
local bosses: { [string]: boolean } = {}
for number = 10, 50, 10 do
    bosses[Waves.at(number, 60, 3).kinds[1]] = true
end
check(bosses.Cinderlock and bosses.Glasscrown and bosses.Riftmason and bosses.Uncrowned, "a boss never comes")

-- A run's enemies are all taken by the real service, also far above the tower.
local bodies = 0
local world = setmetatable({
    now = function() return 0 end,
    getPose = function() return { position = vector.zero, facing = vector.create(0, 0, -1) } end,
    getSpawnPoints = function()
        local points = {}
        for index = 1, 8 do
            points[index] = vector.create(math.cos(index * math.pi / 4), 0, math.sin(index * math.pi / 4)) * 38
        end
        return points
    end,
    spawnBody = function() bodies += 1 end,
    removeBody = function() bodies -= 1 end,
}, { __index = function() return function() end end })
local enemies = EnemyService.new(world, {
    getTargetPosition = function() return vector.zero end,
    hitTarget = function() end, onTell = function() end, onCleared = function() end,
    isLearning = function() return true end,
})
for number = 1, 200 do
    local wave = Waves.at(number, 100, number)
    local id = `Limitless:run#{number}`
    local result = enemies.SpawnEncounter(id, wave.strength, number, { room = "Limitless:run", waves = { Waves.encounter(wave) } })
    check(result.ok, `wave {number}: {result.reason}`)
    check(bodies == #wave.kinds, `wave {number}: {bodies} bodies`)
    local snapshots = enemies.GetSnapshots("Limitless:run")
    check(#snapshots == #wave.kinds and snapshots[1].maxHealth > 0, `wave {number}: not in its room`)
    enemies.ClearEncounter(id)
    check(bodies == 0, `wave {number}: bodies stay`)
end
print(`Limitless wave checks passed ({count})`)
