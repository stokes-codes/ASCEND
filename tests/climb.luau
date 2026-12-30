--!strict
-- Run: luau tests/climb.luau
-- The tower above Floor 5 and the level cap.
-- Joshua, 2026-12-29: "Make a hard cap when it comes to experience at like 100, keep the game fast pace but don't stop
-- making it harder at the higher stages, by room 60-70 there should be a real real challenge."
local Climb = require("../src/server/Tower/Climb") :: any
local CombatTuning = require("../src/server/Combat/Tuning") :: any
local DataService = require("../src/server/Data/DataService") :: any
local DataTuning = require("../src/server/Data/Tuning") :: any
local EnemyTuning = require("../src/server/Enemies/Tuning") :: any
local FloorPlans = require("../src/server/Tower/FloorPlans") :: any
local RoomPlans = require("../src/server/Tower/RoomPlans") :: any
local Gates = require("../src/server/Tower/Gates") :: any
local Gear = require("../src/shared/Gear") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local PlayerCombat = require("../src/server/Combat/PlayerCombat") :: any
local ProgressionService = require("../src/server/Progression/ProgressionService") :: any
local TowerTuning = require("../src/server/Tower/Tuning") :: any

local count, failures = 0, {}
local function test(name: string, run: () -> ())
    count += 1
    local ok, message = pcall(run)
    if not ok then
        table.insert(failures, `{name}\n    {message}`)
    end
end
local function check(condition: boolean, message: string)
    if not condition then
        error(message, 3)
    end
end
local function newPlayer(): (any, any, any)
    local store = DataService.new()
    local player = { UserId = 1 }
    local progression = ProgressionService.new(store.applyGrant)
    return progression, player, function() return store.service.GetProfile(player) end
end

test("Floors 1 to 5 keep their own fights, and those above go through 2, 3 and 4 in rooms of their own", function()
    for floor = 1, 5 do
        check(Climb.fightOf(floor) == floor and RoomPlans.of(floor) == nil, `{floor}`)
    end
    for floor = 6, Climb.TOP do
        local fight = Climb.fightOf(floor)
        check(fight >= 2 and fight <= 4, `floor {floor} has fight {fight}`)
        check(fight ~= Climb.fightOf(floor - 1), `floor {floor} fights like the one before`)
        check(RoomPlans.of(floor) ~= nil, `floor {floor} has no room`)
    end
    for floor = 1, Climb.TOP do
        check(Gates.of(floor) ~= nil, `no way up out of floor {floor}`)
    end
end)
test("every floor has enemies that fit its room and a reward", function()
    for floor = 1, Climb.TOP do
        local encounter, reward = EnemyTuning.encounterAt(floor), TowerTuning.floorAt(floor)
        check(encounter ~= nil and #encounter.waves >= 1, `floor {floor} is empty`)
        check(reward.xp <= DataTuning.maxGrant, `floor {floor} pays {reward.xp} XP, more than one grant may hold`)
        check(reward.xp > 0 and reward.gold > 0 and #reward.encounter > 0, `floor {floor} pays nothing`)
        local plan = FloorPlans[floor] or RoomPlans.of(floor)
        local before = -1
        for _, wave in encounter.waves do
            check(wave.spawnAfter > before, "waves come one after the other")
            before = wave.spawnAfter
            check(not plan or wave.count <= #plan.spawns, `floor {floor}: {wave.count} at once`)
            for _, slot in wave.slots or {} do
                check(Kinds[slot.kind] ~= nil, slot.kind)
                for _, place in slot.places or {} do
                    check(plan.spawns[place] ~= nil, `floor {floor} place {place}`)
                end
            end
        end
    end
    check(EnemyTuning.encounterAt(Climb.TOP + 1) == nil and EnemyTuning.encounterAt(0) == nil, "nothing outside the tower")
end)
test("the approved floors are untouched", function()
    for floor = 1, 5 do
        check(EnemyTuning.encounterAt(floor) == EnemyTuning.encounters[floor], `floor {floor}`)
        check(EnemyTuning.pressureAt(floor) == (EnemyTuning.pressure[floor] or EnemyTuning.calm), `pressure {floor}`)
        check(TowerTuning.floorAt(floor) == TowerTuning.floors[floor], `reward {floor}`)
        check(PlayerCombat.maxHealthAt(floor) == 100, `health at level {floor}`)
    end
end)
test("it never gets easier on the way up", function()
    local waves = 0
    for floor = 7, Climb.TOP do
        local below, here = EnemyTuning.pressureAt(floor - 1), EnemyTuning.pressureAt(floor)
        check(here.idle.max <= below.idle.max and here.chain >= below.chain and here.lead >= below.lead
            and here.together >= below.together and here.lungeCooldown <= below.lungeCooldown, `pressure {floor}`)
        check((here.warning or 1) == 1, "warnings keep their length on every floor")
        check(here.stalkerSpeed <= CombatTuning.Player.walkSpeed + 2, "nobody can walk away")
        -- A boss comes alone, whatever its floor.
        if not Kinds[EnemyTuning.encounterAt(floor).waves[1].slots[1].kind].isBoss then
            check(#EnemyTuning.encounterAt(floor).waves >= waves, `waves {floor}`)
            waves = #EnemyTuning.encounterAt(floor).waves
        end
    end
end)
test("100 is the last level, and XP after it is dropped", function()
    local progression, player, profile = newPlayer()
    for part = 1, 200 do
        check(progression.GrantExperience(player, 1000, `part{part}`).ok, "granted")
    end
    check(profile().level == 100 and profile().xp == 0, `level {profile().level}, {profile().xp} XP`)
    check(progression.GetXpToNextLevel(100) == 0, "nothing left to earn")
    check(progression.GrantExperience(player, 500, "more").ok, "a reward is still settled")
    check(profile().level == 100 and profile().xp == 0, "stays")
end)
test("one climb gives about a level per floor, all the way", function()
    local progression, player, profile = newPlayer()
    for floor = 1, Climb.TOP do
        progression.GrantExperience(player, TowerTuning.floorAt(floor).xp, `f{floor}`)
        local ahead = profile().level - floor
        check(ahead >= -1 and ahead <= 3, `level {profile().level} after floor {floor}`)
    end
    check(profile().level >= 98, `level {profile().level} at the top`)
end)
test("a player keeps getting stronger up to level 100", function()
    for level = 6, 100 do
        check(PlayerCombat.maxHealthAt(level) > PlayerCombat.maxHealthAt(level - 1), `health {level}`)
        check(Gear.levelPower(level) > Gear.levelPower(level - 1), `damage {level}`)
    end
    check(math.abs(Gear.levelPower(6) - 0.15) < 1e-9, "level 6 is worth what it was")
    check(Gear.levelPower(101) == Gear.levelPower(100) and PlayerCombat.maxHealthAt(101) == PlayerCombat.maxHealthAt(100), "and no further")
end)

if #failures > 0 then
    error(`{#failures} of {count} climb checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Climb checks passed ({count})`)
