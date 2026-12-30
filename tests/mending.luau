--!strict
-- A Choir Mender in a real fight of EnemyService: the others get health back, itself and other Menders do not.
local EnemyService = require("../src/server/Enemies/EnemyService") :: any

local function near(actual: number, expected: number, label: string)
    assert(math.abs(actual - expected) <= 1, `{label}: expected {expected}, got {actual}`)
end
local places = { vector.create(0, 0, -20), vector.create(8, 0, -20), vector.create(-8, 0, -20), vector.create(0, 0, -90) }
-- Runs until the first heal is over, or for `seconds`. `prepare` may hurt them first.
local function fight(kinds: { string }, seconds: number, prepare: (any, { any }) -> (), during: ((any, { any }, string?) -> ())?): (any, { any }, number)
    local now, poses, tells, places_ = 100, {} :: { [string]: string }, 0, {} :: { [string]: vector }
    local slots = {}
    for index, kind in kinds do
        table.insert(slots, { kind = kind, places = { index } })
    end
    local world = {
        now = function() return now end, getSpawnPoints = function() return places end,
        spawnBody = function(id: string, _: string, at: vector) places_[id] = at end,
        removeBody = function() end, getPose = function(id: string) return { position = places_[id], facing = vector.create(0, 0, 1) } end,
        isPathClear = function() return true end, isSightClear = function() return true end, hasFloor = function() return true end, hasRoom = function() return true end,
        chase = function() end, halt = function() end, face = function() end, lunge = function() end, bolt = function() end,
        pose = function(id: string, pose: string) poses[id] = pose end, ring = function() end, burst = function() end, mark = function() end,
    }
    local hooks = {
        getTargetPosition = function() return vector.zero end, hitTarget = function() end, onCleared = function() end,
        onTell = function(_: string, tell: any) tells += if tell.tellId == "MenderMend" then 1 else 0 end,
    }
    local service = EnemyService.new(world, hooks, nil, { { count = #kinds, spawnAfter = 0, slots = slots } })
    assert(service.SpawnEncounter("e", 8, 5).ok, "the fight starts")
    local all = service.GetSnapshots("e")
    prepare(service, all)
    for _ = 1, seconds * 60 do
        now += 1 / 60
        service.Step()
        if during then
            during(service, all, poses[all[1].enemyId])
        end
    end
    return service, service.GetSnapshots("e"), tells
end

local function hurt(share: number): (any, { any }) -> ()
    return function(service, all)
        for _, enemy in all do
            service.Enemies.damage(enemy.enemyId, math.floor(enemy.maxHealth * share), nil)
        end
    end
end
-- Three heals of a quarter fill what is missing, and never more than that.
local _, after, sung = fight({ "ChoirMender", "SootCleaver", "ChoirMender", "SootCleaver" }, 60, hurt(0.5))
assert(sung >= 1, "nobody sings")
near(after[1].health, after[1].maxHealth - math.floor(after[1].maxHealth * 0.5), "a Mender does not heal itself or another one")
near(after[3].health, after[3].maxHealth - math.floor(after[3].maxHealth * 0.5), "nor does the other")
assert(after[2].health == after[2].maxHealth, `the Cleaver is back at {after[2].health} of {after[2].maxHealth}`)
near(after[4].health, after[4].maxHealth - math.floor(after[4].maxHealth * 0.5), "one that is far away stays hurt")

-- Nobody hurt, no song.
local _, _, idle = fight({ "ChoirMender", "SootCleaver" }, 20, function() end)
assert(idle == 0, "it sings for nobody")

local _, _, scratched = fight({ "ChoirMender", "SootCleaver" }, 20, hurt(0.05))
assert(scratched == 0, "it wastes a song on a scratch")

-- One heal is a quarter of the full health.
local before, once
fight({ "ChoirMender", "GrateBulwark" }, 20, hurt(0.8), function(service)
    local health = service.GetSnapshots("e")[2].health
    before = before or health
    if not once and health ~= before then
        once = health
    end
end)
assert(before and once, "it heals")
local _, full = fight({ "ChoirMender", "GrateBulwark" }, 0, function() end)
near(once - before, full[2].maxHealth * 0.25, "one heal")

-- Staggered in the middle of its song, it heals nobody.
local _, stopped, songs = fight({ "ChoirMender", "SootCleaver" }, 30, hurt(0.5), function(service, all, pose)
    if pose == "MenderMend" then
        service.Enemies.stagger(all[1].enemyId, 0.5)
    end
end)
assert(songs >= 1 and stopped[2].health < stopped[2].maxHealth * 0.6, "a stagger does not stop the song")
print("Mending checks passed")
