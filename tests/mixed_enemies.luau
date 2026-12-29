--!strict
-- EnemyService with every enemy of Floors 1 to 5, a hand-driven clock and in-memory bodies. No Roblox instances.
-- Waves come from tests/solo/Catalog, numbers from docs/MILESTONE_1_FIVE_FLOOR.md, not from Tuning.
local Catalog = require("./solo/Catalog") :: any
local CombatService = require("../src/server/Combat/CombatService") :: any
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local FloorPlans = require("../src/server/Tower/FloorPlans") :: any
local Tuning = require("../src/server/Enemies/Tuning") :: any

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
    count += 1
    local ok, err = pcall(body)
    if not ok then
        table.insert(failures, name .. "\n    " .. tostring(err))
    end
end
local function equal(actual: any, expected: any, label: string?)
    if actual ~= expected then
        error(`{label or "value"}: expected {expected}, got {actual}`, 2)
    end
end

local FRAME = 1 / 60
local FAR = vector.create(0, 0, 200)

local function toVector(p: { number }): vector
    return vector.create(p[1], p[2], p[3])
end

local function arena(floor: number, options: any?): any
    local a: any = {
        now = 100, target = FAR, bodies = {}, ids = {}, tells = {}, hits = {}, clears = {}, rings = {}, bolts = {},
        bursts = {}, sight = true, acted = false, onHit = function() end, onCleared = function() end,
    }
    for key, value in options or {} :: any do
        a[key] = value
    end
    if not a.points then
        a.points = {}
        for _, spawn in FloorPlans[floor].spawns do
            table.insert(a.points, toVector(spawn))
        end
    end
    local function alive(enemyId: string): any
        equal(a.bodies[enemyId] ~= nil, true, `{enemyId} has a body`)
        return a.bodies[enemyId]
    end
    local world = {
        now = function() return a.now end,
        getSpawnPoints = function() return a.points end,
        spawnBody = function(enemyId: string, archetypeId: string, position: vector)
            a.bodies[enemyId] = { kind = archetypeId, position = position, spawnedAt = position, facing = vector.create(0, 0, -1) }
            table.insert(a.ids, enemyId)
        end,
        -- The real one takes the ring and bolt along with the body.
        removeBody = function(enemyId: string)
            a.bodies[enemyId], a.rings[enemyId], a.bolts[enemyId] = nil, nil, nil
        end,
        getPose = function(enemyId: string)
            local body = a.bodies[enemyId]
            return if body and not body.lost then { position = body.position, facing = body.facing } else nil
        end,
        isPathClear = function() return true end,
        isSightClear = function() return a.sight end,
        hasFloor = function() return true end,
        chase = function(enemyId: string, goal: vector) alive(enemyId).goal = goal end,
        halt = function(enemyId: string) alive(enemyId).goal = nil end,
        face = function(enemyId: string, direction: vector) alive(enemyId).facing = direction end,
        pose = function(enemyId: string, poseId: string) alive(enemyId).pose = poseId end,
        lunge = function(enemyId: string) alive(enemyId) end,
        bolt = function(enemyId: string, bolt: any)
            alive(enemyId)
            a.bolts[enemyId] = bolt
        end,
        ring = function(enemyId: string, ring: any)
            alive(enemyId)
            a.rings[enemyId] = ring
        end,
        burst = function(enemyId: string, center: vector, radius: number)
            table.insert(a.bursts, { id = enemyId, center = center, radius = radius })
        end,
    }
    a.service = EnemyService.new(world, {
        getTargetPosition = function() return a.target end,
        hasTargetActed = function() return a.acted end,
        hitTarget = function(encounterId: string, amount: number, sourceId: string, canParry: boolean)
            table.insert(a.hits, { encounterId = encounterId, amount = amount, source = sourceId, canParry = canParry, at = a.now })
            a.onHit()
        end,
        onTell = function(_encounterId: string, tell: any) table.insert(a.tells, tell) end,
        onCleared = function(encounterId: string)
            table.insert(a.clears, encounterId)
            a.onCleared()
        end,
    }, {})
    function a.run(seconds: number, done: (() -> boolean)?): boolean
        for _ = 1, math.round(seconds / FRAME) do
            a.now += FRAME
            a.service.Step()
            if done and done() then return true end
        end
        return false
    end
    function a.untilTell(tellId: string, limit: number?): any
        local seen = #a.tells
        local found = a.run(limit or 20, function() return #a.tells > seen and a.tells[#a.tells].tellId == tellId end)
        equal(found, true, `saw {tellId}`)
        return a.tells[#a.tells]
    end
    function a.find(kind: string): string
        for _, id in a.ids do
            if a.bodies[id] and a.bodies[id].kind == kind then return id end
        end
        error(`no {kind} is alive`, 2)
    end
    function a.killAll()
        for _, id in table.clone(a.ids) do
            while a.bodies[id] do
                if a.service.Enemies.damage(id, 10000) == "Gone" then break end
                a.run(FRAME * 2)
            end
        end
    end
    -- Leaves only the first enemy of one kind.
    function a.only(kind: string): string
        a.run(13)
        local keep = a.find(kind)
        for _, id in table.clone(a.ids) do
            if id ~= keep and a.bodies[id] then a.service.Enemies.damage(id, 10000) end
        end
        table.clear(a.hits)
        return keep
    end
    equal(a.service.SpawnEncounter("run1", floor, options and options.seed or 7).ok, true, "spawned")
    return a
end

local function health(a: any): { [string]: number }
    local found = {}
    for _, snapshot in a.service.GetSnapshots("run1") do
        found[snapshot.archetypeId] = snapshot.maxHealth
        equal(snapshot.health, snapshot.maxHealth, "full health")
        equal(snapshot.isBoss, snapshot.archetypeId == "HollowSentinel", "isBoss")
    end
    return found
end

test("every floor brings its own enemies, wave by wave", function()
    for floor, room in Catalog.floors do
        local a = arena(floor, if floor == 1 then { points = { FAR, FAR, FAR, FAR } } else nil)
        local expected = 0
        for index, wave in room.waves do
            if index > 1 then a.run(Tuning.encounters[floor].waves[index].spawnAfter + 0.1) end
            for slot, kind in wave do
                expected += 1
                local id = a.ids[expected]
                equal(id and a.bodies[id].kind, kind, `floor {floor}, wave {index}, enemy {slot}`)
            end
            equal(#a.ids, expected, `enemies on floor {floor} after wave {index}`)
        end
        a.killAll()
        equal(#a.clears, 1, `floor {floor} clears once`)
        equal(#a.ids, expected, `floor {floor} brings nobody else`)
    end
end)

test("health follows the floor, and the Sentinel's does not", function()
    local two = arena(2)
    equal(health(two).HollowStalker, 67)
    two.run(8.1)
    equal(health(two).AshCantor, 50)
    local three = arena(3)
    equal(health(three).AshCantor, 56)
    three.run(8.1)
    equal(health(three).VaultWarden, 174)
    equal(health(arena(5)).HollowSentinel, 900)
    equal(health(arena(1, { points = { FAR, FAR, FAR, FAR } })).HollowStalker, 60)
end)

test("a Stalker hits harder higher up, and just as before on Floor 1", function()
    for floor, damage in { [1] = 12, [2] = 13, [4] = 15 } do
        local a = arena(floor, { points = if floor == 1 then { FAR, FAR, FAR, FAR } else nil })
        local id = a.only("HollowStalker")
        a.target = a.bodies[id].position + vector.create(0, 0, 4)
        equal(a.run(6, function() return #a.hits > 0 end), true, "hits")
        equal(a.hits[1].amount, damage, `damage on floor {floor}`)
        equal(a.hits[1].canParry, true)
    end
end)

test("Cantors of Floor 4 appear on the galleries and nobody else does", function()
    for seed = 1, 12 do
        local a = arena(4, { seed = seed })
        a.run(12.1)
        equal(#a.ids, 6)
        local taken = {}
        for _, id in a.ids do
            local body = a.bodies[id]
            equal(body.spawnedAt.y == 3, body.kind == "AshCantor", `{body.kind} at height {body.spawnedAt.y}`)
        end
        for _, id in { a.ids[4], a.ids[5], a.ids[6] } do
            local key = tostring(a.bodies[id].spawnedAt)
            equal(taken[key], nil, "one place each")
            taken[key] = true
        end
    end
end)

test("Floor 3 puts its Cantors on the side arms and the Warden ahead", function()
    local a = arena(3)
    a.run(8.1)
    for _, id in a.ids do
        local body = a.bodies[id]
        equal(math.abs(body.spawnedAt.x) == 26, body.kind == "AshCantor", body.kind)
    end
    equal(a.bodies[a.find("VaultWarden")].spawnedAt, vector.create(0, 0, -28))
end)

test("a hymn reports its center and cannot be parried, a bolt can", function()
    local a = arena(3)
    local id = a.only("AshCantor")
    a.target = a.bodies[id].position + vector.create(0, 0, 20)
    local tell = a.untilTell("CantorHymn")
    a.run(0.5)
    table.clear(a.hits)
    equal(tell.center, a.target)
    equal(a.rings[id].center, a.target)
    equal(a.run(2, function() return #a.hits > 0 end), true, "the hymn hits")
    equal(a.hits[1].canParry, false)
    equal(a.hits[1].amount, 23)
    equal(a.rings[id], nil, "the ring is gone")
    a.untilTell("CantorBolt")
    equal(a.run(3, function() return #a.hits > 1 end), true, "the bolt hits")
    equal(a.hits[2].canParry, true)
    equal(a.hits[2].amount, 16)
end)

test("a Cantor shoots over a gap that it cannot walk over", function()
    local a = arena(3, { sight = false })
    local id = a.only("AshCantor")
    a.target = a.bodies[id].position + vector.create(0, 0, 20)
    a.run(8)
    for _, tell in a.tells do equal(tell.tellId == "CantorBolt", false, "a bolt without sight") end
    a.sight = true
    a.untilTell("CantorBolt")
end)

test("a caster that dies takes its ring and bolt along", function()
    for _, tellId in { "CantorHymn", "CantorBolt" } do
        local a = arena(3)
        local id = a.only("AshCantor")
        a.target = a.bodies[id].position + vector.create(0, 0, 20)
        a.untilTell(tellId)
        a.run(if tellId == "CantorBolt" then 0.75 else 1.1)
        equal((if tellId == "CantorBolt" then a.bolts else a.rings)[id] ~= nil, true, "in the air")
        local before = #a.hits
        equal(a.service.Enemies.damage(id, 1000), "Killed")
        equal(next(a.rings) or next(a.bolts), nil, "nothing left")
        a.run(3)
        equal(#a.hits, before, `hits after death, {tellId}`)
        equal(#a.clears, 1)
    end
end)

test("nothing reaches the player after the encounter is gone", function()
    local a = arena(3)
    local id = a.only("AshCantor")
    a.target = a.bodies[id].position + vector.create(0, 0, 20)
    a.untilTell("CantorHymn")
    a.run(0.5)
    table.clear(a.hits)
    a.run(0.6)
    a.service.ClearEncounter("run1")
    equal(next(a.bodies) or next(a.rings) or next(a.bolts), nil, "nothing left")
    a.run(3)
    equal(#a.hits, 0)
    equal(#a.clears, 0)
end)

test("a hit that ends the encounter is the last one", function()
    for seed = 1, 6 do
        local a = arena(3, { seed = seed })
        a.target = vector.create(0, 0, -20)
        a.onHit = function() a.service.ClearEncounter("run1") end
        a.run(12)
        equal(#a.hits, 1, "hits")
        equal(next(a.bodies), nil)
    end
end)

test("a guarding Warden takes 0.40 from the front, all from behind and all of a Burn", function()
    local a = arena(3)
    local id = a.only("VaultWarden")
    local body = a.bodies[id]
    a.target = body.position + vector.create(0, 0, 12)
    local function left(): number return a.service.GetSnapshots("run1")[1].health end
    a.service.Enemies.damage(id, 4, a.target)
    equal(left(), 170, "not guarding yet")
    a.untilTell("WardenGuard")
    a.run(0.6)
    a.service.Enemies.damage(id, 20, a.target)
    equal(left(), 162, "front")
    a.service.Enemies.damage(id, 20, body.position - vector.create(0, 0, 5))
    equal(left(), 142, "behind")
    a.service.Enemies.damage(id, 4)
    equal(left(), 138, "Burn")
    a.run(1.3)
    a.service.Enemies.damage(id, 20, a.target)
    equal(left(), 118, "guard over")
end)

test("a parry never staggers a Warden or a Sentinel, and still staggers a Cantor", function()
    for _, row in { { 3, "VaultWarden", false }, { 5, "HollowSentinel", false }, { 3, "AshCantor", true } } :: { any } do
        local a = arena(row[1])
        local id = a.only(row[2])
        a.service.Enemies.stagger(id, 0.8)
        equal(a.bodies[id].pose == "Stagger", row[3], row[2])
    end
end)

test("the Sentinel kneels twice and takes nothing while it does", function()
    local a = arena(5)
    local id = a.ids[1]
    local function left(): number return a.service.GetSnapshots("run1")[1].health end
    a.target = a.bodies[id].position + vector.create(0, 0, 8)
    for _, health in { 590, 290 } do
        equal(a.service.Enemies.damage(id, left() - health, a.target), "Hit")
        equal(a.service.Enemies.damage(id, 50, a.target), "Hit", "from the moment the kneel is due")
        a.run(0.1)
        equal(a.bodies[id].pose, "SentinelKneel")
        a.service.Enemies.damage(id, 50, a.target)
        a.service.Enemies.damage(id, 4)
        equal(left(), health, "kneeling")
        a.run(1.6)
        a.service.Enemies.damage(id, 10, a.target)
        equal(left(), health - 10, "after the kneel")
    end
    equal(a.service.Enemies.damage(id, 1000, a.target), "Killed")
    equal(#a.clears, 1)
end)

test("one blow cannot skip a phase of the Sentinel", function()
    local a = arena(5)
    local id = a.ids[1]
    equal(a.service.Enemies.damage(id, 890, vector.zero), "Hit")
    local kneels, last = 0, nil
    a.run(4, function()
        local pose = a.bodies[id].pose
        if pose == "SentinelKneel" and last ~= pose then kneels += 1 end
        last = pose
        equal(a.service.Enemies.damage(id, 5000), "Hit", "protected")
        return a.now > 102.9
    end)
    equal(kneels >= 1, true, "kneels")
    a.run(1)
    equal(a.service.Enemies.damage(id, 5000), "Killed")
end)

test("a body that is lost never blocks the clear", function()
    local a = arena(3)
    a.run(8.1)
    for _, id in a.ids do a.bodies[id].lost = true end
    a.run(0.1)
    equal(#a.clears, 1)
end)

test("a floor without enough places for its enemies does not start", function()
    local world = { now = function() return 0 end, getSpawnPoints = function() return { FAR, FAR, FAR, FAR, FAR } end }
    local service = EnemyService.new(world, {})
    local result = service.SpawnEncounter("run1", 4, 1)
    equal(result.ok, false)
    equal(result.reason, "Unavailable")
end)

-- Every wave can be placed, whatever the draw.
test("every slot has a place in its room", function()
    for floor = 2, 5 do
        for _, wave in Tuning.encounters[floor].waves do
            equal(#wave.slots, wave.count, `floor {floor} count`)
            for _, slot in wave.slots do
                for _, place in slot.places or {} do
                    equal(FloorPlans[floor].spawns[place] ~= nil, true, `floor {floor} place {place}`)
                end
            end
        end
    end
end)

test("the last blow wins even when a hymn would have killed in the same step", function()
    local a: any
    local player, defeats = {}, 0
    local combat
    a = arena(3)
    local id = a.only("AshCantor")
    a.target = a.bodies[id].position + vector.create(0, 0, 5)
    combat = CombatService.new({
        now = function() return a.now end,
        getPose = function() return { position = a.target, facing = vector.create(0, 0, -1) } end,
        getPing = function() return 0 end,
        dash = function() end, setMoveMultiplier = function() end, spawnCharacter = function() end,
    }, a.service.Enemies, function() defeats += 1 end)
    combat.SpawnPlayer(player)
    combat.BindEncounter(player, "run1")
    a.onCleared = function() combat.UnbindEncounter(player, "run1") end
    a.service.Enemies.damage(id, 50)
    combat.HandleAction(player, { actionId = "Basic", aim = vector.create(0, 0, -1) })
    combat.ApplyIncomingDamage(player, 500, id, false)
    -- Both are settled by this one step.
    a.now += 0.5
    combat.Step()
    equal(#a.clears, 1, "clears")
    equal(defeats, 0, "defeats")
end)

if #failures > 0 then
    error(`{#failures} of {count} mixed enemy tests failed:\n{table.concat(failures, "\n")}`, 0)
end
print(`Mixed enemy tests passed: {count}`)
