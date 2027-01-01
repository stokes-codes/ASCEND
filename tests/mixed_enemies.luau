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
        bursts = {}, marks = {}, sight = true, acted = false, onHit = function() end, onCleared = function() end,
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
        hasFloor = function() return true end, hasRoom = function() return true end,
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
        mark = function(encounterId: string, _kind: string, marks: any) a.marks[encounterId] = marks end,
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
    equal(health(two).HollowStalker, 60)
    two.run(8.1)
    equal(health(two).AshCantor, 45)
    local three = arena(3)
    equal(health(three).AshCantor, 50)
    three.run(8.1)
    equal(health(three).VaultWarden, 157)
    equal(health(arena(5)).HollowSentinel, 900)
    equal(health(arena(1, { points = { FAR, FAR, FAR, FAR } })).HollowStalker, 30)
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
    equal(left(), 153, "not guarding yet")
    a.untilTell("WardenGuard")
    a.run(0.6)
    a.service.Enemies.damage(id, 20, a.target)
    equal(left(), 145, "front")
    a.service.Enemies.damage(id, 20, body.position - vector.create(0, 0, 5))
    equal(left(), 125, "behind")
    a.service.Enemies.damage(id, 4)
    equal(left(), 121, "Burn")
    a.run(1.3)
    a.service.Enemies.damage(id, 20, a.target)
    equal(left(), 101, "guard over")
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
    equal(a.bodies[id].pose, "SentinelRise")
    equal(a.service.Enemies.damage(id, 50, a.target), "Hit")
    equal(left(), 900, "getting up")
    a.run(5.1)
    a.target = a.bodies[id].position + vector.create(0, 0, 8)
    for _, health in { 590, 290 } do
        equal(a.service.Enemies.damage(id, left() - health, a.target), "Hit")
        equal(a.service.Enemies.damage(id, 50, a.target), "Hit", "from the moment the kneel is due")
        a.run(0.1)
        equal(a.bodies[id].pose, "SentinelKneel")
        a.service.Enemies.damage(id, 50, a.target)
        a.service.Enemies.damage(id, 4)
        a.run(3)
        a.service.Enemies.damage(id, 50, a.target)
        equal(left(), health, "its shardlings hold it")
        for _, helper in table.clone(a.ids) do
            if a.bodies[helper] and helper ~= id then a.service.Enemies.damage(helper, 20) end
        end
        a.run(0.1)
        equal(a.bodies[id].pose, "SentinelDown", "without them it falls")
        a.service.Enemies.damage(id, 10, a.target)
        equal(left(), health - 16, "and is open")
        a.run(4)
    end
    equal(a.service.Enemies.damage(id, 1000, a.target), "Killed")
    equal(#a.clears, 1)
end)

test("one blow cannot skip a phase of the Sentinel", function()
    local a = arena(5)
    local id = a.ids[1]
    a.run(5.1)
    equal(a.service.Enemies.damage(id, 890, vector.zero), "Hit")
    local kneels, last = 0, nil
    a.run(4, function()
        local pose = a.bodies[id].pose
        if pose == "SentinelKneel" and last ~= pose then kneels += 1 end
        last = pose
        equal(a.service.Enemies.damage(id, 5000), "Hit", "protected")
        return a.now > 108
    end)
    equal(kneels >= 1, true, "kneels")
    -- Nobody beats the shardlings, and no kneel lasts forever.
    a.run(30)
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

-- Everybody stands within reach of a player who does not move, so nothing but the others keeps an enemy from attacking.
test("in a crowd everybody gets a turn", function()
    for _, far in { 5, 8 } do
        for _, floor in { 7, 10, 12, 15, 18, 20, 22, 24 } do
            local points = {}
            for index = 1, 24 do
                table.insert(points, vector.create(math.cos(index * 2.4) * far, 3, math.sin(index * 2.4) * far))
            end
            local a = arena(floor, { points = points, target = vector.create(0, 3, 0), seed = 1, acted = true })
            a.run(6)
            local last: { [string]: number }, seen = {}, #a.tells
            a.run(60, function(): boolean
                while seen < #a.tells do
                    seen += 1
                    last[a.tells[seen].sourceId] = a.now
                end
                for id, body in a.bodies do
                    last[id] = last[id] or a.now
                    if a.now - last[id] > 10 then
                        error(`floor {floor}, {far} studs away: {body.kind} waits for more than 10 s`)
                    end
                end
                return false
            end)
        end
    end
end)

-- The player is near one of them for a second at a time and near the others all the time.
test("who has waited keeps that when the player steps away for a moment", function()
    for _, floor in { 12, 15, 18, 22 } do
        local points = {}
        for index = 1, 24 do
            table.insert(points, vector.create(math.cos(index * 2.4) * 6, 3, math.sin(index * 2.4) * 6))
        end
        local a = arena(floor, { points = points, target = vector.create(0, 3, 0), seed = 1, acted = true })
        a.run(6)
        for id, body in table.clone(a.bodies) do
            local home, near, told, seen = body.position, 0, 0, #a.tells
            a.run(60, function(): boolean
                local isNear = a.now % 3 < 1
                body.position = if isNear then home else home * 20
                near += if isNear then FRAME else 0
                while seen < #a.tells do
                    seen += 1
                    told += if a.tells[seen].sourceId == id then 1 else 0
                end
                return false
            end)
            body.position = home
            equal(told >= 4, true, `floor {floor}: {body.kind} near for {math.round(near)} s attacks {told} times, at least 4`)
        end
    end
end)

-- Joshua approved these on 2026-12-29: two come up at each kneel, about a second after their marks, never more than two at once.
local function shardlings(a: any): { string }
    local found = {}
    for _, id in a.ids do
        if a.bodies[id] and a.bodies[id].kind == "SentinelShardling" then table.insert(found, id) end
    end
    return found
end
local function boss(a: any): any
    for _, snapshot in a.service.GetSnapshots("run1") do
        if snapshot.isBoss then return snapshot end
    end
    error("no boss is alive", 2)
end
-- Brings the Sentinel down to `health` and runs until it kneels.
local function kneelAt(a: any, health: number)
    local before = boss(a)
    -- It takes no damage while it gets up.
    a.run(6, function() return a.bodies[before.enemyId].pose ~= "SentinelRise" end)
    a.service.Enemies.damage(before.enemyId, before.health - health, a.target)
    a.run(FRAME * 2)
    equal(a.bodies[before.enemyId].pose, "SentinelKneel")
end

test("two shardlings come up at a kneel, a second after their marks", function()
    local a = arena(5)
    a.target = vector.create(0, 0, 0)
    a.run(0.5)
    equal(a.marks.run1, nil, "no marks before the kneel")
    kneelAt(a, 590)
    local marks = a.marks.run1
    equal(marks and #marks, 2, "marks")
    equal(#shardlings(a), 0, "nobody is up yet")
    equal(a.service.GetAliveCount("run1"), 1, "alive while marked")
    equal(marks[1].duration, 1, "seconds marked")
    a.run(0.9)
    equal(#shardlings(a), 0, "still nobody")
    a.run(0.2)
    local up = shardlings(a)
    equal(#up, 2, "shardlings")
    equal(#a.marks.run1, 0, "marks left")
    for index, id in up do
        equal(a.bodies[id].spawnedAt, marks[index].center, "it comes up where it was marked")
    end
    for _, snapshot in a.service.GetSnapshots("run1") do
        if snapshot.archetypeId == "SentinelShardling" then
            equal(snapshot.maxHealth, 20)
            equal(snapshot.isBoss, false)
        end
    end
end)

test("shardlings come up apart from each other, the player and the Sentinel", function()
    for seed = 1, 40 do
        local a = arena(5, { seed = seed })
        local sentinel = a.bodies[a.ids[1]]
        a.target = vector.create((seed * 7) % 30 - 15, 0, (seed * 11) % 30 - 15)
        sentinel.position = a.points[seed % 5 + 1]
        kneelAt(a, 590)
        local marks = a.marks.run1
        local apart = vector.magnitude(marks[1].center - marks[2].center)
        equal(apart >= 6, true, `seed {seed}: {apart} studs apart`)
        for _, mark in marks do
            equal(vector.magnitude(mark.center - sentinel.position) >= 6, true, `seed {seed}: clear of the Sentinel`)
            equal(vector.magnitude(mark.center - a.target) >= 8, true, `seed {seed}: clear of the player`)
        end
    end
end)

test("there are never more than two shardlings, and four in a whole fight", function()
    local a = arena(5)
    a.target = vector.create(0, 0, 30)
    kneelAt(a, 590)
    a.run(3)
    equal(#shardlings(a), 2)
    -- One is left when the Sentinel kneels again, so only one more comes.
    a.service.Enemies.damage(shardlings(a)[1], 20)
    a.run(12)
    kneelAt(a, 290)
    equal(#a.marks.run1, 1, "marks at the second kneel")
    a.run(3)
    equal(#shardlings(a), 2)
    local b = arena(5)
    b.target = vector.create(0, 0, 30)
    -- One blow through both phases kneels twice in a row.
    kneelAt(b, 100)
    b.run(6)
    equal(#shardlings(b), 2, "after two kneels in a row")
    local c = arena(5)
    c.target = vector.create(0, 0, 30)
    for _, health in { 590, 290 } do
        kneelAt(c, health)
        c.run(3)
        for _, id in shardlings(c) do equal(c.service.Enemies.damage(id, 20), "Killed") end
        equal(#c.clears, 0, "the floor is not won while the Sentinel stands")
    end
    c.run(20)
    equal(#c.ids, 5, "the Sentinel and four shardlings")
end)

test("the Sentinel takes its shardlings along, and the floor is won once", function()
    local a = arena(5)
    a.target = vector.create(0, 0, 30)
    kneelAt(a, 590)
    a.run(3)
    equal(#shardlings(a), 2)
    a.run(12)
    a.onCleared = function() equal(a.service.GetAliveCount("run1"), 0, "alive when the floor is won") end
    equal(a.service.Enemies.damage(boss(a).enemyId, 10000), "Killed")
    equal(#a.clears, 1)
    equal(#shardlings(a), 0)
    equal(next(a.bodies), nil, "bodies left")
    a.run(3)
    equal(#a.clears, 1, "won once")
    -- In the second between the marks and the shardlings.
    local b = arena(5)
    b.target = vector.create(0, 0, 30)
    kneelAt(b, 590)
    b.bodies[b.ids[1]].lost = true
    b.run(3)
    equal(#b.clears, 1)
    equal(#b.ids, 1, "nobody comes up after the end")
    equal(#b.marks.run1, 0, "marks left")
end)

test("leaving takes the marks and the shardlings along", function()
    for _, wait in { 0.3, 3 } do
        local a = arena(5)
        a.target = vector.create(0, 0, 30)
        kneelAt(a, 590)
        a.run(wait)
        a.service.ClearEncounter("run1")
        equal(next(a.bodies), nil, "bodies left")
        equal(#a.marks.run1, 0, "marks left")
        local seen = #a.ids
        a.run(3)
        equal(#a.ids, seen, "nobody comes up afterwards")
        equal(#a.clears, 0)
    end
end)

test("a shardling warns for long, hits lightly, and never at the moment of the other one", function()
    local a = arena(5)
    a.target = vector.create(0, 0, 0)
    kneelAt(a, 590)
    a.run(1.2)
    local up = shardlings(a)
    -- Only the two of them, next to the player.
    a.bodies[a.ids[1]].position = vector.create(0, 0, -600)
    a.bodies[up[1]].position, a.bodies[up[2]].position = vector.create(3, 0, 0), vector.create(-3, 0, 0)
    local from = #a.tells
    a.run(12)
    local last, seen = {}, 0
    for index = from + 1, #a.tells do
        local tell = a.tells[index]
        if tell.tellId == "ShardlingSwipe" then
            seen += 1
            equal(tell.duration >= 0.9, true, `a warning of {tell.duration} s`)
            for source, at in last do
                equal(source == tell.sourceId or tell.startedAt - at >= 0.2, true, "the two strike apart")
            end
            last[tell.sourceId] = tell.startedAt
        end
    end
    equal(seen >= 6, true, `{seen} attacks in 12 s`)
    local hits = 0
    for _, hit in a.hits do
        if table.find(up, hit.source) then
            hits += 1
            equal(hit.amount, 8, "damage")
            equal(hit.canParry, true, "can be parried")
        end
    end
    equal(hits >= 5, true, `{hits} hits on a player who stands still`)
    -- A step back is enough.
    a.untilTell("ShardlingSwipe")
    local before = #a.hits
    a.target = vector.create(0, 0, 9)
    a.run(0.95)
    equal(#a.hits, before, "hits after a step back")
end)

-- Nobody can parry two blows at once, so a chop and a blow of the Sentinel never land together.
test("a shardling and the Sentinel never land a blow together", function()
    local chops, blows = 0, 0
    for seed = 1, 30 do
        local a = arena(5, { seed = seed })
        a.target = vector.create(0, 0, 0)
        kneelAt(a, 590)
        -- It fights beside them once its kneel is over.
        a.run(14.2)
        if seed % 2 == 0 then kneelAt(a, 290) a.run(14.2) end
        local up = shardlings(a)
        a.bodies[a.ids[1]].position = vector.create(0, 0, 6)
        a.bodies[up[1]].position, a.bodies[up[2]].position = vector.create(3, 0, 0), vector.create(-3, 0, 0)
        local from = #a.hits
        a.run(30)
        for index = from + 2, #a.hits do
            local before, hit = a.hits[index - 1], a.hits[index]
            local gap = hit.at - before.at
            equal(hit.source == before.source or gap >= 0.4, true, `seed {seed}: {before.source} and {hit.source} land {gap} s apart`)
            if hit.source == a.ids[1] then blows += 1 else chops += 1 end
        end
    end
    -- Neither of them waits for the other forever.
    equal(blows >= 30 * 10, true, `{blows} blows of the Sentinel in 900 s`)
    equal(chops >= 30 * 12, true, `{chops} chops in 900 s`)
end)

test("a parry staggers a shardling", function()
    local a = arena(5)
    a.target = vector.create(0, 0, 30)
    kneelAt(a, 590)
    a.run(1.2)
    local id = shardlings(a)[1]
    a.service.Enemies.stagger(id, 0.8)
    equal(a.bodies[id].pose, "Stagger")
    a.run(1)
    equal(a.bodies[id].pose ~= "Stagger", true, "gets over it")
end)

test("the Sentinel and the Vault Warden cannot be frozen, everybody else can", function()
    local seen: { [string]: boolean } = {}
    for floor = 2, 5 do
        local a = arena(floor)
        a.run(13)
        for id, body in a.bodies do
            seen[body.kind] = a.service.Enemies.stagger(id, 1)
        end
    end
    equal(seen.HollowSentinel, false)
    equal(seen.VaultWarden, false)
    equal(seen.HollowStalker, true)
    equal(seen.AshCantor, true)
end)

if #failures > 0 then
    error(`{#failures} of {count} mixed enemy tests failed:\n{table.concat(failures, "\n")}`, 0)
end
print(`Mixed enemy tests passed: {count}`)
