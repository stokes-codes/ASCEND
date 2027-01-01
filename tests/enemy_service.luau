--!strict
-- EnemyService and HollowStalker with a hand-driven clock and in-memory bodies. No Roblox instances.
-- The last section runs them against the real CombatService.
-- Expected values come from docs/SLICE_0_VERTICAL_SLICE.md and C18/C19, not from Tuning.
local CombatService = require("../src/server/Combat/CombatService") :: any
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local StalkerPose = require("../src/server/Enemies/StalkerPose") :: any
local TellShape = require("../src/server/Enemies/TellShape") :: any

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
local function between(actual: any, low: number, high: number, label: string?)
    if type(actual) ~= "number" or actual < low or actual > high then
        error(`{label or "value"}: expected {low} to {high}, got {actual}`, 2)
    end
end

local FRAME = 1 / 60
local FORWARD = vector.create(0, 0, -1)
local FAR = { vector.create(-60, 0, -60), vector.create(60, 0, -60), vector.create(-60, 0, 60), vector.create(60, 0, 60) }

-- Bodies move the way the Roblox layer should: chase walks, lunge dashes, halt stops both.
local function arena(options: any?): any
    local a: any = {
        now = 100, target = vector.zero, points = FAR, pathClear = true, bodies = {}, ids = {}, removed = {},
        tells = {}, poses = {}, hits = {}, clears = {}, onCleared = function() end,
    }
    for key, value in options or {} :: any do
        a[key] = value
    end
    local world = {
        now = function() return a.now end,
        getSpawnPoints = function(_encounterId: string, _floor: number) return a.points end,
        spawnBody = function(enemyId: string, archetypeId: string, position: vector)
            a.bodies[enemyId] = { archetypeId = archetypeId, position = position, spawnedAt = position, facing = FORWARD, speed = 0 }
            table.insert(a.ids, enemyId)
        end,
        removeBody = function(enemyId: string, died: boolean)
            a.bodies[enemyId] = nil
            table.insert(a.removed, { id = enemyId, died = died })
        end,
        getPose = function(enemyId: string)
            local body = a.bodies[enemyId]
            return if body then { position = body.position, facing = body.facing } else nil
        end,
        isPathClear = function(_from: vector, _to: vector) return a.pathClear end,
        chase = function(enemyId: string, position: vector, speed: number)
            a.bodies[enemyId].goal, a.bodies[enemyId].speed = position, speed
        end,
        halt = function(enemyId: string)
            local body = a.bodies[enemyId]
            body.goal, body.speed, body.dash = nil, 0, nil
        end,
        face = function(enemyId: string, direction: vector) a.bodies[enemyId].facing = direction end,
        pose = function(enemyId: string, poseId: string)
            equal(a.bodies[enemyId] ~= nil, true, "posed a body that exists")
            table.insert(a.poses, { source = enemyId, id = poseId, at = a.now })
        end,
        lunge = function(enemyId: string, direction: vector, distance: number, duration: number)
            a.bodies[enemyId].dash = { velocity = direction * (distance / duration), endsAt = a.now + duration }
        end,
        warp = function(enemyId: string, position: vector) a.bodies[enemyId].position = position end,
        shades = function(_enemyId: string, shades: any) a.shades = shades end,
        mark = function(_encounterId: string, _archetypeId: string, marks: { any }) a.marks = #marks end,
    } :: any
    for _, name in { "ring", "moveRing", "scar", "burst", "drop", "bolt", "order", "aura", "wave" } do
        world[name] = function() end
    end
    for _, name in { "isSightClear", "hasFloor", "hasRoom" } do
        world[name] = function() return true end
    end
    a.combat = {
        getTargetPosition = function(_encounterId: string) return a.target end,
        hasTargetActed = function(_encounterId: string) return false end,
        hitTarget = function(encounterId: string, amount: number, sourceId: string)
            table.insert(a.hits, { encounterId = encounterId, amount = amount, sourceId = sourceId, at = a.now })
        end,
    }
    a.service = EnemyService.new(world, {
        getTargetPosition = function(encounterId: string) return a.combat.getTargetPosition(encounterId) end,
        hasTargetActed = function(encounterId: string)
            return a.combat.hasTargetActed(encounterId)
        end,
        hitTarget = function(encounterId: string, amount: number, sourceId: string)
            a.combat.hitTarget(encounterId, amount, sourceId)
        end,
        onTell = function(encounterId: string, tell: any)
            local gone = if a.bodies[tell.sourceId] then nil else true
            table.insert(a.tells, { gone = gone, encounterId = encounterId, id = tell.tellId, source = tell.sourceId, duration = tell.duration, at = tell.startedAt })
        end,
        onCleared = function(encounterId: string)
            table.insert(a.clears, encounterId)
            a.onCleared(encounterId)
        end,
    }, {})
    function a.jump(to: number)
        local dt = to - a.now
        for _, body in a.bodies do
            if body.dash then
                body.position += body.dash.velocity * math.clamp(body.dash.endsAt - a.now, 0, dt)
            elseif body.goal and body.speed > 0 then
                local offset = body.goal - body.position
                local distance = vector.magnitude(offset)
                if distance > 1e-6 then
                    body.position += offset * (math.min(body.speed * dt, distance) / distance)
                end
            end
        end
        a.now = to
        a.service.Step()
    end
    function a.run(to: number)
        while a.now < to - 1e-9 do
            a.jump(math.min(to, a.now + FRAME))
        end
    end
    function a.spawn(seed: number?)
        local result = a.service.SpawnEncounter("run1", 1, seed or 7)
        equal(result.ok, true, "spawned")
    end
    -- One Stalker at `position`. The rest stay outside the 40 stud aggro range.
    function a.solo(position: vector, seed: number?): any
        a.spawn(seed)
        a.bodies[a.ids[1]].position = position
        return a.bodies[a.ids[1]]
    end
    -- Runs until the nth tell with this ID and returns it.
    function a.untilTell(id: string, nth: number?, limit: number?): any
        local deadline = a.now + (limit or 10)
        while true do
            local seen = 0
            for _, tell in a.tells do
                if tell.id == id then
                    seen += 1
                    if seen == (nth or 1) then
                        return tell
                    end
                end
            end
            if a.now >= deadline then
                error(`no {id} tell within {limit or 10} s`, 2)
            end
            a.jump(a.now + FRAME)
        end
    end
    function a.kill(id: string): string
        return a.service.Enemies.damage(id, 1000)
    end
    return a
end

---- Encounters

test("Floor 1 is two Stalkers, then three more once the first pair is dead", function()
    local a = arena()
    a.spawn()
    equal(a.service.GetAliveCount("run1"), 2)
    a.run(101)
    equal(a.service.GetAliveCount("run1"), 2)
    a.kill(a.ids[1])
    a.run(102)
    equal(a.service.GetAliveCount("run1"), 1)
    a.kill(a.ids[2])
    a.run(102.1)
    equal(a.service.GetAliveCount("run1"), 3)
    a.run(130)
    equal(#a.ids, 5)
end)
test("the second wave arrives after 5 s even if the first is alive", function()
    local a = arena()
    a.spawn()
    a.run(104.9)
    equal(a.service.GetAliveCount("run1"), 2)
    a.run(105.05)
    equal(a.service.GetAliveCount("run1"), 5)
end)
test("the encounter clears once, only after the last wave is dead", function()
    local a = arena()
    a.spawn()
    a.kill(a.ids[1])
    a.kill(a.ids[2])
    equal(a.service.GetAliveCount("run1"), 0)
    equal(#a.clears, 0)
    a.run(100.1)
    a.kill(a.ids[3])
    a.kill(a.ids[5])
    equal(#a.clears, 0)
    a.kill(a.ids[4])
    equal(#a.clears, 1)
    equal(a.clears[1], "run1")
    equal(a.kill(a.ids[4]), "Gone")
    a.run(110)
    equal(#a.clears, 1)
    equal(#a.ids, 5)
end)
test("ClearEncounter removes everything without reporting a clear", function()
    local a = arena()
    a.spawn()
    a.service.ClearEncounter("run1")
    equal(a.service.GetAliveCount("run1"), 0)
    equal(next(a.bodies), nil)
    equal(a.removed[1].died, false)
    a.run(110)
    equal(#a.ids, 2)
    equal(#a.clears, 0)
    equal(a.kill(a.ids[1]), "Gone")
    a.service.ClearEncounter("run1")
    a.service.ClearEncounter("unknown")
    equal(a.service.GetAliveCount("unknown"), 0)
    a.spawn()
    equal(a.service.GetAliveCount("run1"), 2)
end)
test("the clear callback may clear or restart the encounter", function()
    local a = arena()
    a.onCleared = function(id: string)
        a.service.ClearEncounter(id)
        equal(a.service.SpawnEncounter("run2", 1, 3).ok, true)
    end
    a.spawn()
    a.kill(a.ids[1])
    a.kill(a.ids[2])
    a.run(100.1)
    a.kill(a.ids[3])
    a.kill(a.ids[4])
    a.kill(a.ids[5])
    a.run(101)
    equal(a.service.GetAliveCount("run2"), 2)
    equal(#a.clears, 1)
end)
test("a hit may end encounters while they are being stepped", function()
    for seed = 1, 20 do
        local a = arena()
        a.spawn(seed)
        a.service.SpawnEncounter("run2", 1, seed + 50)
        for index, id in a.ids do
            a.bodies[id].position = vector.create(index - 2.5, 0, -5)
        end
        a.combat.hitTarget = function()
            a.service.ClearEncounter("run1")
            a.service.ClearEncounter("run2")
        end
        a.run(103)
        equal(#a.ids, 4, "spawned")
        equal(#a.removed, 4, "removed")
        for _, removed in a.removed do
            equal(removed.died, false)
        end
        equal(#a.clears, 0)
    end
end)
test("a hit that ends the encounter is the last thing that Stalker does", function()
    for attack, distance in { StalkerSwipe = 5, StalkerLunge = 12 } :: { [string]: number } do
        local a = arena()
        a.solo(vector.create(0, 0, -distance))
        local tell = a.untilTell(attack)
        a.combat.hitTarget = function(encounterId: string)
            table.insert(a.hits, encounterId)
            a.service.ClearEncounter(encounterId)
        end
        -- One long frame, so a lunge hits and finishes in the same step.
        a.jump(tell.at + tell.duration)
        a.jump(tell.at + tell.duration + 0.4)
        equal(#a.hits, 1, attack)
        for _, sent in a.tells do
            equal(sent.gone, nil, attack .. " tell after the end")
        end
    end
end)
test("SpawnEncounter rejects bad input, unknown floors, repeats and missing spawn points", function()
    local a = arena()
    local function reason(...: any): any
        local result = a.service.SpawnEncounter(...)
        equal(result.ok, false)
        return result.reason
    end
    equal(reason("", 1, 7), "Invalid")
    equal(reason(nil, 1, 7), "Invalid")
    equal(reason("run1", "1", 7), "Invalid")
    equal(reason("run1", 1, 0 / 0), "Invalid")
    equal(reason("run1", 1, math.huge), "Invalid")
    equal(reason("run1", 101, 7), "Unavailable")
    a.spawn()
    equal(reason("run1", 1, 7), "Duplicate")
    a.points = { vector.zero }
    equal(reason("run2", 1, 7), "Unavailable")
    equal(#a.ids, 2)
end)
test("two encounters stay separate", function()
    local a = arena()
    a.spawn()
    equal(a.service.SpawnEncounter("run2", 1, 7).ok, true)
    equal(#a.service.Enemies.getTargets("run1"), 2)
    a.kill(a.ids[3])
    equal(a.service.GetAliveCount("run1"), 2)
    equal(a.service.GetAliveCount("run2"), 1)
    equal(#a.service.Enemies.getTargets("unknown"), 0)
end)
test("Stalkers spawn at different points, never within 16 studs of the player when avoidable", function()
    for seed = 1, 40 do
        local a = arena({
            points = { vector.create(0, 0, 5), vector.create(3, 0, 0), vector.create(20, 0, 0), vector.create(0, 0, -20) },
        })
        a.spawn(seed)
        local first, second = a.bodies[a.ids[1]].spawnedAt, a.bodies[a.ids[2]].spawnedAt
        equal(first ~= second, true, "different points")
        equal(vector.magnitude(first) >= 16 and vector.magnitude(second) >= 16, true, "far enough")
    end
end)
test("a body destroyed by the world counts as dead instead of blocking the clear", function()
    local a = arena()
    a.spawn()
    a.kill(a.ids[1])
    a.kill(a.ids[2])
    a.run(100.1)
    a.bodies[a.ids[3]] = nil
    a.kill(a.ids[4])
    a.kill(a.ids[5])
    a.run(100.2)
    equal(#a.clears, 1)
end)

---- Health and combat access

test("snapshots show 30 health Stalkers and drop dead ones", function()
    local a = arena()
    a.spawn()
    local snapshots = a.service.GetSnapshots("run1")
    equal(#snapshots, 2)
    equal(snapshots[1].enemyId, a.ids[1])
    equal(snapshots[1].archetypeId, "HollowStalker")
    equal(snapshots[1].health, 30)
    equal(snapshots[1].maxHealth, 30)
    equal(snapshots[1].isBoss, false)
    equal(a.service.Enemies.damage(a.ids[1], 22), "Hit")
    equal(a.service.GetSnapshots("run1")[1].health, 8)
    equal(a.service.Enemies.damage(a.ids[1], 8), "Killed")
    equal(a.service.Enemies.damage(a.ids[1], 1), "Gone")
    equal(a.service.Enemies.damage("nobody", 1), "Gone")
    equal(#a.service.GetSnapshots("run1"), 1)
    equal(#a.service.Enemies.getTargets("run1"), 1)
    equal(a.service.Enemies.getTargets("run1")[1].id, a.ids[2])
    equal(a.removed[1].died, true)
    equal(#a.service.GetSnapshots("unknown"), 0)
end)

---- Movement

test("a Stalker ignores a player beyond 40 studs, then hunts at speed 14 and does not give up", function()
    local a = arena()
    local body = a.solo(vector.create(0, 0, -41))
    a.run(102)
    equal(body.position, vector.create(0, 0, -41))
    a.target = vector.create(0, 0, -2)
    a.run(102.1)
    equal(body.speed, 14)
    a.target = vector.create(0, 0, 60)
    a.run(103)
    equal(body.speed, 14)
    equal(#a.tells, 0)
end)
test("a slow reaches a walking Stalker, a short one lies on top, and both end", function()
    local a = arena()
    local body = a.solo(vector.create(0, 0, -39))
    local id, enemies = a.ids[1], a.service.Enemies
    a.run(102)
    a.target = vector.create(0, 0, 400)
    a.run(102.1)
    equal(body.speed, 14)
    enemies.slow(id, 0.5, 4)
    a.run(102.2)
    between(body.speed, 6.99, 7.01, "slowed")
    enemies.slow(id, 0.25, 1)
    a.run(102.3)
    between(body.speed, 3.49, 3.51, "the short one on top")
    a.run(103.4)
    between(body.speed, 6.99, 7.01, "the long one again")
    a.run(106.3)
    equal(body.speed, 14, "over")
    enemies.slow(id, 0.5, 4)
    enemies.slow(id, 1, 0)
    a.run(106.4)
    equal(body.speed, 14, "ended at once")
    enemies.slow("nobody", 0.5, 4)
end)
-- The slow of a teammate, or the end of it, once took the place of one's own.
test("the strongest slow counts, whoever it comes from", function()
    local a = arena()
    local body = a.solo(vector.create(0, 0, -39))
    local id, enemies = a.ids[1], a.service.Enemies
    a.run(102)
    a.target = vector.create(0, 0, 400)
    a.run(102.1)
    local function walksAt(speed: number, label: string)
        a.run(a.now + 0.1)
        between(body.speed, speed - 0.01, speed + 0.01, label)
    end
    enemies.slow(id, 0.5, 4, "ada")
    enemies.slow(id, 0.9, 4.5, "ben")
    walksAt(7, "a weaker one of somebody else")
    enemies.slow(id, 0.25, 1, "ben")
    walksAt(3.5, "a stronger one of somebody else")
    enemies.slow(id, 1, 0, "ben")
    walksAt(7, "theirs is over")
    enemies.slow(id, 0.75, 4, "ada")
    walksAt(10.5, "a new one takes the place of one's own")
    enemies.slow(id, 0.25, 1, "ada")
    enemies.slow(id, 0.5, 5, "ada")
    walksAt(3.5, "one's own short one stays on top of a new long one")
    enemies.slow(id, 1, 0, "ada")
    walksAt(14, "all over")
    enemies.slow(id, 0.5, 4, "ada")
    enemies.slow(id, 0.75, 1, "ada")
    walksAt(7, "a weaker one on top changes nothing")
end)
-- A parry stuns for 0.80 s, Lightning for 0.25 s. The second once woke the enemy up.
test("a short stagger never ends a longer one", function()
    for _, seconds in { 0.25, 0.6 } do
        local a = arena()
        a.solo(vector.create(0, 0, -20))
        local id, enemies = a.ids[1], a.service.Enemies
        a.run(101)
        equal(enemies.stagger(id, 1.25), true)
        a.run(101.2)
        equal(enemies.stagger(id, seconds), true, "it is staggered")
        a.run(102.2)
        equal(a.poses[#a.poses].id, "Stagger", `after {seconds} s more`)
        a.run(102.3)
        equal(a.poses[#a.poses].id ~= "Stagger", true, "awake after its 1.25 s")
        enemies.stagger(id, 0.3)
        a.run(102.4)
        enemies.stagger(id, 0.8)
        a.run(103.15)
        equal(a.poses[#a.poses].id, "Stagger", "a longer one goes on for longer")
    end
end)
test("staggering says whether it worked", function()
    local a = arena()
    a.solo(vector.create(0, 0, -20))
    equal(a.service.Enemies.stagger(a.ids[1], 1), true)
    equal(a.service.Enemies.stagger("nobody", 1), false)
end)
-- How many living Stalkers are walking at the player.
local function chasing(a: any): number
    local total = 0
    for _, body in a.bodies do
        total += if body.speed > 0 then 1 else 0
    end
    return total
end
test("every Stalker hunts from any distance once the player walks", function()
    local a = arena()
    a.spawn()
    a.run(102)
    equal(chasing(a), 0, "player stood still")
    for step = 1, 20 do
        a.target = vector.create(0, 0, step * 0.25)
        a.jump(a.now + FRAME)
    end
    equal(chasing(a), 2, "player walked 5 studs")
end)
test("settling in place or falling to the floor wakes nobody", function()
    local a = arena({ target = vector.create(0, 6, 0) })
    a.spawn()
    for step = 1, 60 do
        a.target = vector.create(0.4 * math.sin(step), math.max(0, 6 - step * 0.2), 0)
        a.jump(a.now + FRAME)
    end
    a.run(103)
    equal(chasing(a), 0)
end)
test("being placed in the arena is not walking", function()
    local a = arena({ target = vector.create(0, 0, 300) })
    a.spawn()
    a.jump(a.now + FRAME)
    a.target = vector.zero
    a.run(103)
    equal(chasing(a), 0, "placed")
    a.target = vector.create(2, 0, 0)
    a.run(103.1)
    equal(chasing(a), 2, "then walked")
end)
test("Stalkers that arrive after the player acted hunt too", function()
    local a = arena()
    a.spawn()
    a.jump(a.now + FRAME)
    a.target = vector.create(2, 0, 0)
    a.run(101)
    for _, id in table.clone(a.ids) do
        a.service.Enemies.damage(id, 60)
    end
    a.jump(a.now + FRAME)
    equal(#a.ids, 5, "second wave")
    a.run(103)
    equal(chasing(a), 3)
end)
test("a new encounter starts calm", function()
    local a = arena()
    a.spawn()
    a.jump(a.now + FRAME)
    a.target = vector.create(2, 0, 0)
    a.run(103)
    a.service.ClearEncounter("run1")
    a.spawn()
    a.run(106)
    equal(chasing(a), 0)
end)
test("between 7 and 8 studs it closes in instead of attacking", function()
    local a = arena()
    local body = a.solo(vector.create(0, 0, -7.6))
    while body.speed == 0 do
        a.jump(a.now + FRAME)
    end
    equal(#a.tells, 0)
    equal(a.untilTell("StalkerSwipe").source, a.ids[1])
    equal(body.speed, 0)
end)
test("without a living player it stands still and starts nothing", function()
    local a = arena()
    local body = a.solo(vector.create(0, 0, -5))
    a.target = nil
    a.run(104)
    equal(#a.tells, 0)
    equal(body.speed, 0)
end)

---- Swipe

test("a swipe is told for 0.55 s, then hits once for 12 within 7 studs", function()
    local a = arena()
    local body = a.solo(vector.create(0, 0, -6.5))
    local tell = a.untilTell("StalkerSwipe")
    equal(tell.source, a.ids[1])
    equal(tell.encounterId, "run1")
    equal(tell.duration, 0.55)
    equal(tell.at, a.now)
    equal(body.speed, 0)
    equal(body.facing, vector.create(0, 0, 1))
    a.run(tell.at + 0.54)
    equal(#a.hits, 0)
    a.run(tell.at + 0.6)
    equal(#a.hits, 1)
    equal(a.hits[1].amount, 12)
    equal(a.hits[1].sourceId, a.ids[1])
    equal(a.hits[1].encounterId, "run1")
end)
test("after an attack it recovers 0.45 s, then waits 0.70 to 1.10 s before the next tell", function()
    local waits: { number } = {}
    for seed = 1, 30 do
        local a = arena()
        a.solo(vector.create(0, 0, -5), seed)
        local first = a.untilTell("StalkerSwipe")
        local recover = a.untilTell("StalkerRecover")
        between(recover.at - first.at, 0.55, 0.55 + 2 * FRAME, "swipe")
        equal(recover.duration, 0.45)
        local wait = a.untilTell("StalkerSwipe", 2).at - recover.at - 0.45
        between(wait, 0.7, 1.1 + 3 * FRAME, "wait")
        table.insert(waits, wait)
    end
    table.sort(waits)
    equal(waits[#waits] - waits[1] > 0.15, true, "waits vary")
end)
test("a swipe keeps the direction it was told in, so stepping aside or back avoids it", function()
    local cases = {
        { vector.create(0, 0, 0.5), 1 }, { vector.create(5, 0, -5), 0 }, { vector.create(0, 0, -10), 0 },
        { vector.create(0, 0, 2.5), 0 }, { vector.create(4, 0, 0), 1 }, { vector.create(-4.6, 0, -0.8), 0 },
    }
    for index, case in cases do
        local a = arena()
        a.solo(vector.create(0, 0, -5))
        local tell = a.untilTell("StalkerSwipe")
        a.target = case[1]
        a.run(tell.at + 0.6)
        equal(#a.hits, case[2], `case {index}`)
    end
end)

---- Lunge

test("a lunge is told for 0.80 s, crosses 14 studs in 0.28 s and hits once for 18", function()
    for _, distance in { 8.5, 11, 13.9 } do
        local a = arena()
        local body = a.solo(vector.create(0, 0, -distance))
        local tell = a.untilTell("StalkerLunge")
        equal(tell.duration, 0.8)
        equal(body.speed, 0)
        local from = body.position
        a.run(tell.at + 0.79)
        equal(body.position, from)
        equal(#a.hits, 0)
        a.run(tell.at + 0.8 + 0.28 + 3 * FRAME)
        equal(#a.hits, 1, `hits at {distance}`)
        equal(a.hits[1].amount, 18)
        between(vector.magnitude(body.position - from), 13.99, 14.01, "travel")
        equal(body.dash, nil)
        equal(a.untilTell("StalkerRecover").duration, 0.45)
    end
end)
test("moving out of the lunge line avoids it", function()
    for _, side in { -4, 4 } do
        local a = arena()
        a.solo(vector.create(0, 0, -11))
        a.untilTell("StalkerLunge")
        a.target = vector.create(side, 0, 0)
        a.untilTell("StalkerRecover")
        equal(#a.hits, 0)
    end
end)
test("stepping into the lunge line behind the Stalker is safe", function()
    local a = arena()
    a.solo(vector.create(0, 0, -12))
    local tell = a.untilTell("StalkerLunge")
    a.target = vector.create(8, 0, -11)
    a.run(tell.at + 0.8 + 0.2)
    a.target = vector.create(0, 0, -11)
    a.run(tell.at + 1.2)
    equal(#a.hits, 0)
end)
test("one long frame during a lunge still hits a player it passed", function()
    local a = arena()
    a.solo(vector.create(0, 0, -9))
    local tell = a.untilTell("StalkerLunge")
    a.run(tell.at + 0.82)
    a.jump(tell.at + 1.3)
    equal(#a.hits, 1)
end)
test("a Stalker lunges at most once every 6 s", function()
    local a = arena()
    local body = a.solo(vector.create(0, 0, -11))
    local first = a.untilTell("StalkerLunge")
    while a.now < first.at + 13 do
        a.jump(a.now + FRAME)
        if not body.dash then
            body.position = vector.create(0, 0, -11)
        end
    end
    local lunges = 0
    local last: number = -math.huge
    for _, tell in a.tells do
        if tell.id == "StalkerLunge" and tell.source == a.ids[1] then
            lunges += 1
            equal(tell.at - last >= 6, true, "gap")
            last = tell.at
        end
    end
    equal(lunges, 3)
end)
test("it does not lunge through cover", function()
    local a = arena({ pathClear = false })
    local body = a.solo(vector.create(0, 0, -11))
    while body.speed == 0 do
        a.jump(a.now + FRAME)
    end
    equal(a.untilTell("StalkerSwipe").source, a.ids[1])
    equal(a.tells[1].id, "StalkerSwipe")
end)

---- Fairness

test("Stalkers never start the same tell within 0.20 s of each other", function()
    for seed = 1, 60 do
        local a = arena()
        a.spawn(seed)
        a.bodies[a.ids[1]].position = vector.create(-2, 0, -5)
        a.bodies[a.ids[2]].position = vector.create(2, 0, -5)
        a.run(107)
        local lastAt: { [string]: number } = {}
        for _, tell in a.tells do
            if tell.id ~= "StalkerRecover" then
                equal(tell.at - (lastAt[tell.id] or -math.huge) >= 0.2, true, `seed {seed} {tell.id}`)
                lastAt[tell.id] = tell.at
            end
        end
        equal(#a.tells > 6, true)
    end
end)
test("one Stalker never has two tells at once", function()
    local a = arena()
    a.solo(vector.create(0, 0, -11))
    a.run(107)
    local endsAt = 0
    for _, tell in a.tells do
        equal(tell.at >= endsAt - 1e-9, true)
        endsAt = tell.at + tell.duration
    end
end)
test("the same seed replays the same fight, another seed differs", function()
    local function times(seed: number): string
        local a = arena()
        a.solo(vector.create(0, 0, -5), seed)
        a.run(107)
        local list = {}
        for _, tell in a.tells do
            table.insert(list, `{tell.id}@{tell.at}`)
        end
        return table.concat(list, " ")
    end
    equal(times(7), times(7))
    equal(times(7) ~= times(8), true)
end)
test("a long stall never skips a tell or stacks hits", function()
    local a = arena()
    a.solo(vector.create(0, 0, -5))
    a.jump(107)
    equal(#a.hits, 0)
    a.untilTell("StalkerSwipe")
    a.jump(a.now + 5)
    equal(#a.hits, 1)
end)

---- Stagger and death

test("stagger cancels the attack and holds the Stalker for 0.80 s", function()
    local a = arena()
    a.solo(vector.create(0, 0, -5))
    local tell = a.untilTell("StalkerSwipe")
    a.run(tell.at + 0.3)
    a.service.Enemies.stagger(a.ids[1], 0.8)
    a.run(tell.at + 0.3 + 0.8 + 0.69)
    equal(#a.hits, 0)
    equal(#a.tells, 1)
    a.untilTell("StalkerSwipe", 2, 1)
    a.service.Enemies.stagger("nobody", 0.8)
end)
test("stagger stops a lunge in progress", function()
    local a = arena()
    local body = a.solo(vector.create(0, 0, -11))
    local tell = a.untilTell("StalkerLunge")
    a.run(tell.at + 0.85)
    a.service.Enemies.stagger(a.ids[1], 0.8)
    local stoppedAt = body.position
    a.run(tell.at + 1.4)
    equal(body.position, stoppedAt)
    equal(#a.hits, 0)
end)
test("a Stalker killed during its wind-up does not hit", function()
    local a = arena()
    a.solo(vector.create(0, 0, -5))
    local tell = a.untilTell("StalkerSwipe")
    a.run(tell.at + 0.3)
    a.kill(a.ids[1])
    a.run(tell.at + 0.7)
    equal(#a.hits, 0)
end)

---- With the real CombatService

local function fight(): any
    local a = arena()
    a.player = { name = "Ada" }
    a.facing = FORWARD
    a.defeats = {}
    local combat = CombatService.new({
        now = function() return a.now end,
        getPose = function(_player: any) return { position = a.target, facing = a.facing } end,
        getPing = function(_player: any) return 0 end,
        dash = function() end,
        setMoveMultiplier = function() end,
        spawnCharacter = function() end,
    }, a.service.Enemies, function(_player: any, encounterId: string) table.insert(a.defeats, encounterId) end)
    a.combat = {
        getTargetPosition = function(encounterId: string)
            return if combat.GetEncounterPlayer(encounterId) then a.target else nil
        end,
        hitTarget = function(encounterId: string, amount: number, sourceId: string)
            combat.ApplyIncomingDamage(combat.GetEncounterPlayer(encounterId), amount, sourceId)
        end,
        hasTargetActed = combat.HasActed,
    }
    combat.SpawnPlayer(a.player)
    equal(combat.GetEncounterPlayer("run1"), nil)
    combat.BindEncounter(a.player, "run1")
    equal(combat.GetEncounterPlayer("run1"), a.player)
    a.real = combat
    function a.play(to: number)
        while a.now < to - 1e-9 do
            a.jump(math.min(to, a.now + FRAME))
            combat.Step()
        end
    end
    function a.act(actionId: string): any
        return combat.HandleAction(a.player, { actionId = actionId, aim = a.facing })
    end
    return a
end
for _, actionId in { "Basic", "Dodge", "Parry", "Block", "Skill1" } do
    test(actionId .. " wakes distant Stalkers even when the player stays in place", function()
        local a = fight()
        a.spawn()
        a.play(102)
        equal(chasing(a), 0, "before")
        equal(a.act(actionId).ok, true, "accepted")
        a.play(102.1)
        equal(chasing(a), 2, "after")
    end)
end
test("a refused action or a released block wakes nobody", function()
    local a = fight()
    a.spawn()
    equal(a.act("Nonsense").ok, false)
    a.real.HandleAction(a.player, { actionId = "Block", aim = a.facing, released = true })
    a.play(102)
    equal(chasing(a), 0)
end)
test("acting in one encounter does not count for the next", function()
    local a = fight()
    equal(a.act("Parry").ok, true)
    equal(a.real.HasActed("run1"), true)
    a.real.UnbindEncounter(a.player, "run1")
    equal(a.real.HasActed("run1"), false)
    a.real.BindEncounter(a.player, "run2")
    equal(a.real.HasActed("run2"), false)
end)
test("a parried swipe costs nothing and staggers the Stalker", function()
    local a = fight()
    a.solo(vector.create(0, 0, -5))
    while #a.tells == 0 do
        a.play(a.now + FRAME)
    end
    a.play(a.tells[1].at + 0.45)
    equal(a.act("Parry").ok, true)
    a.play(a.tells[1].at + 0.55 + 0.8 + 0.6)
    equal(a.real.GetCombatState(a.player).health, 100)
    for _, tell in a.tells do
        equal(tell.source ~= a.ids[1] or tell.at < a.tells[1].at + 0.6, true, "no new tell while staggered")
    end
end)
test("an unanswered swipe costs 12 health", function()
    local a = fight()
    a.solo(vector.create(0, 0, -5))
    while #a.tells == 0 do
        a.play(a.now + FRAME)
    end
    a.play(a.tells[1].at + 0.6)
    equal(a.real.GetCombatState(a.player).health, 88)
end)
test("the last Stalker dying to Burn clears the encounter once", function()
    local a = fight()
    a.spawn()
    a.kill(a.ids[1])
    a.kill(a.ids[2])
    a.play(100.1)
    a.kill(a.ids[3])
    a.kill(a.ids[5])
    a.bodies[a.ids[4]].position = vector.create(0, 0, -15)
    equal(a.service.Enemies.damage(a.ids[4], 4), "Hit")
    equal(a.act("Skill1").ok, true)
    a.play(100.6)
    equal(a.service.GetSnapshots("run1")[1].health, 4)
    equal(#a.clears, 0)
    a.play(101.5)
    equal(#a.clears, 1)
end)
test("Stalkers stop once the player is dead", function()
    local a = fight()
    a.spawn()
    a.bodies[a.ids[1]].position = vector.create(-2, 0, -5)
    a.bodies[a.ids[2]].position = vector.create(2, 0, -5)
    a.play(125)
    equal(#a.defeats, 1)
    equal(a.real.GetEncounterPlayer("run1"), nil)
    local tells = #a.tells
    a.play(130)
    equal(#a.tells, tells)
end)

-- Compares the floor marking with the area that hits, on a 0.25 stud grid around a Stalker facing -Z.
-- `distanceToHit` is 0 inside the hit area, otherwise how far outside it the point is.
local function checkMarking(tellId: string, margin: number, distanceToHit: (x: number, ahead: number) -> number)
    local strips = TellShape.strips(tellId)
    local hits = 0
    for gridX = -40, 40 do
        for gridAhead = -40, 80 do
            local x, ahead = gridX / 4, gridAhead / 4
            local marked = false
            for _, strip in strips do
                local turn = math.rad(strip.degrees)
                local along = ahead * math.cos(turn) - x * math.sin(turn)
                local across = x * math.cos(turn) + ahead * math.sin(turn)
                if along >= strip.from - 1e-6 and along <= strip.to + 1e-6 and math.abs(across) <= strip.width / 2 + 1e-6 then
                    marked = true
                    break
                end
            end
            local outside = distanceToHit(x, ahead)
            if outside == 0 then
                hits += 1
                equal(marked, true, `hit area marked at {x}, {ahead}`)
            elseif marked then
                between(outside, 0, margin, `marking past the hit area at {x}, {ahead}`)
            end
        end
    end
    equal(hits > 100, true, "grid covers the hit area")
end
test("the swipe marking covers its whole 7 stud, 90 degree hit area and little more", function()
    checkMarking("StalkerSwipe", 0.75, function(x, ahead)
        local reach = math.sqrt(x * x + ahead * ahead)
        if reach <= 7 and ahead >= math.abs(x) then
            return 0
        end
        return math.max(reach - 7, (math.abs(x) - ahead) / math.sqrt(2), 0.001)
    end)
end)
test("the lunge marking covers everything within 3 studs of its 14 stud path and little more", function()
    checkMarking("StalkerLunge", 1.25, function(x, ahead)
        local past = ahead - math.clamp(ahead, 0, 14)
        return math.max(math.sqrt(x * x + past * past) - 3, 0)
    end)
end)
test("recovering marks no floor", function()
    equal(#TellShape.strips("StalkerRecover"), 0)
end)

-- Poses
local function posesOf(a: any, enemyId: string): string
    local names: { string } = {}
    for _, pose in a.poses do
        if pose.source == enemyId then
            table.insert(names, pose.id)
        end
    end
    return table.concat(names, " ")
end
test("a swipe is posed with its tell, then overextends, then rests", function()
    local a = arena()
    a.solo(vector.create(0, 0, -5))
    equal(posesOf(a, a.ids[1]), "Idle")
    local tell = a.untilTell("StalkerSwipe")
    equal(posesOf(a, a.ids[1]), "Idle StalkerSwipe")
    equal(a.poses[#a.poses].at, tell.at)
    a.untilTell("StalkerRecover")
    equal(posesOf(a, a.ids[1]), "Idle StalkerSwipe StalkerRecover")
    a.run(a.now + 0.5)
    equal(posesOf(a, a.ids[1]), "Idle StalkerSwipe StalkerRecover Idle")
end)
test("a lunging Stalker stays crouched until it has landed", function()
    local a = arena()
    a.solo(vector.create(0, 0, -12))
    local tell = a.untilTell("StalkerLunge")
    a.run(tell.at + 1.05)
    equal(posesOf(a, a.ids[1]), "Idle StalkerLunge")
    a.run(tell.at + 1.15)
    equal(posesOf(a, a.ids[1]), "Idle StalkerLunge StalkerRecover")
end)
test("a parried Stalker folds, then rests after 0.80 s", function()
    local a = arena()
    a.solo(vector.create(0, 0, -5))
    a.untilTell("StalkerSwipe")
    a.service.Enemies.stagger(a.ids[1], 0.8)
    local at = a.now
    equal(posesOf(a, a.ids[1]), "Idle StalkerSwipe Stagger")
    a.run(at + 0.75)
    equal(posesOf(a, a.ids[1]), "Idle StalkerSwipe Stagger")
    a.run(at + 0.85)
    equal(posesOf(a, a.ids[1]), "Idle StalkerSwipe Stagger Idle")
end)
test("each attack can be told from its silhouette alone, early in its wind-up", function()
    local idle, swipe, lunge = StalkerPose.Idle, StalkerPose.StalkerSwipe, StalkerPose.StalkerLunge
    equal(swipe.lean - idle.lean >= 15, true, "swipe leans back")
    equal(swipe.armSpread - idle.armSpread >= 45, true, "swipe opens both arms")
    equal(lunge.drop - idle.drop >= 1, true, "lunge crouches")
    equal(swipe.drop - idle.drop < 0.5, true, "swipe does not crouch")
    -- Settled within the first half of the 0.55 s and 0.80 s wind-ups.
    between(swipe.blend, 0.05, 0.275, "swipe blend")
    between(lunge.blend, 0.05, 0.40, "lunge blend")
end)
test("a parried Stalker cannot be mistaken for one that is recovering", function()
    local recover, stagger = StalkerPose.StalkerRecover, StalkerPose.Stagger
    equal(stagger.legSpread >= 25, true, "feet plant wide")
    -- Leaning tips the arms too, so the sum is how far they point forward of straight down.
    equal(math.abs(stagger.armRaise + stagger.lean) <= 10, true, "arms drop")
    equal(recover.armRaise + recover.lean >= 30, true, "recovering arms reach forward")
    for _, id in { "Idle", "StalkerSwipe", "StalkerLunge", "StalkerRecover" } do
        equal(StalkerPose[id].legSpread, 0, id .. " feet stay together")
    end
end)
test("a Stalker that is safe to hit bends forward with a dim chest and no arm glow", function()
    for _, id in { "StalkerRecover", "Stagger" } do
        local pose = StalkerPose[id]
        equal(pose.lean <= StalkerPose.Idle.lean - 15, true, id .. " bends forward")
        equal(pose.chestGlow <= StalkerPose.Idle.chestGlow / 2, true, id .. " chest is dim")
        equal(pose.armsGlow, false, id .. " arms")
        between(pose.blend, 0.05, 0.2, id .. " blend")
    end
    equal(StalkerPose.StalkerSwipe.armsGlow, true)
    equal(StalkerPose.Idle.armsGlow, false)
    equal(StalkerPose.StalkerLunge.chestScale < StalkerPose.Idle.chestScale, true, "lunge pulls the chest glow tight")
end)

-- Teams. Joshua, 2026-12-30: twice, three and four times the enemies, and a dead player's part goes "as if they were never
-- there". Every player brings one encounter of their own into the same room; a boss is one enemy with a part for everybody.
test("encounters of one room are hit and shown together, and cleared one by one", function()
    local a = arena()
    equal(a.service.SpawnEncounter("room", 1, 7).ok, true)
    local alone = #a.service.GetSnapshots("room")
    equal(a.service.SpawnEncounter("room#2", 1, 8, { room = "room" }).ok, true)
    equal(#a.service.GetSnapshots("room"), alone * 2, "twice the enemies")
    equal(#a.service.Enemies.getTargets("room"), alone * 2)
    equal(#a.service.GetSnapshots("room#2"), 0, "a part is not a room")
    equal(a.service.GetAliveCount("room#2"), alone)
    a.service.ClearEncounter("room")
    equal(#a.service.GetSnapshots("room"), alone)
    a.service.ClearEncounter("room#2")
    equal(#a.service.GetSnapshots("room"), 0)
    equal(next(a.bodies), nil)
end)
test("two parts of a room do not come up in the same place", function()
    local points = {}
    for number = 1, 8 do
        points[number] = vector.create(number * 20, 0, -60)
    end
    for seed = 1, 30 do
        local a = arena({ points = points })
        for part = 1, 4 do
            equal(a.service.SpawnEncounter("room#" .. part, 1, seed * 10 + part, { room = "room" }).ok, true)
        end
        local used: { [number]: boolean } = {}
        for _, body in a.bodies do
            equal(used[body.position.x], nil, `seed {seed} point`)
            used[body.position.x] = true
        end
    end
end)
test("a boss has a part of its health for every player and loses it with them", function()
    local function boss(strength: number?): any
        local a = arena()
        equal(a.service.SpawnEncounter("room", 25, 7, { strength = strength }).ok, true)
        return a
    end
    local one = boss(nil).service.GetSnapshots("room")[1]
    for strength = 2, 4 do
        local shown = boss(strength).service.GetSnapshots("room")
        equal(#shown, 1, "one boss")
        equal(shown[1].maxHealth, one.maxHealth * strength)
        equal(shown[1].health, one.maxHealth * strength)
    end
    local a = boss(4)
    local id = a.service.GetSnapshots("room")[1].enemyId
    a.run(a.now + 5.2)
    equal(a.service.Enemies.damage(id, one.maxHealth * 2), "Hit")
    -- Some bosses soften a blow, so only the share that is left can be compared.
    local left = a.service.GetSnapshots("room")[1].health / (one.maxHealth * 4)
    between(left, 0.4, 0.95, "share left")
    a.service.SetStrength("room", 3)
    local after = a.service.GetSnapshots("room")[1]
    equal(after.maxHealth, one.maxHealth * 3)
    between(after.health / after.maxHealth, left - 0.001, left + 0.001, "the same share of it is left")
    a.service.SetStrength("room", 4)
    between(a.service.GetSnapshots("room")[1].health / (one.maxHealth * 4), left - 0.001, left + 0.001, "and it is back with them")
    -- The Sentinel takes a blow in full, but only once it has risen.
    local s = arena()
    s.service.SpawnEncounter("room", 5, 7, { strength = 4 })
    s.run(s.now + 5.2)
    local full = s.service.GetSnapshots("room")[1]
    s.service.Enemies.damage(full.enemyId, full.maxHealth - 1)
    equal(s.service.GetSnapshots("room")[1].health, 1)
    s.service.SetStrength("room", 1)
    equal(s.service.GetSnapshots("room")[1].health, 1, "leaving never kills it")
    equal(#a.clears, 0)
end)
test("falling and getting up again and again never changes what a boss has left", function()
    for _, isAway in { false, true } do
        for blow = 1, 40 do
            local a = arena()
            a.service.SpawnEncounter("room", 5, 7, { strength = 4 })
            a.run(a.now + 5.2)
            a.service.Enemies.damage(a.service.GetSnapshots("room")[1].enemyId, blow)
            local before = a.service.GetSnapshots("room")[1]
            for _ = 1, 5 do
                for _, strength in { 3, 2, 1 } do
                    a.service.SetStrength("room", strength)
                end
                if isAway then
                    a.service.Withdraw("room")
                end
                for _, strength in { 2, 3 } do
                    a.service.SetStrength("room", strength)
                end
                if isAway then
                    a.service.Return("room")
                end
                a.service.SetStrength("room", 4)
            end
            local after = a.service.GetSnapshots("room")[1]
            equal(after.health, before.health, `health after a blow of {blow}`)
            equal(after.maxHealth, before.maxHealth)
            if not isAway then
                -- A blow in between still counts. One that just came back has to rise first.
                a.service.SetStrength("room", 3)
                a.service.Enemies.damage(after.enemyId, 1)
                a.service.SetStrength("room", 4)
                equal(a.service.GetSnapshots("room")[1].health < before.health, true, "the blow in between")
            end
        end
    end
end)
test("a boss does not take a teammate's fall or return for a blow", function()
    -- Glasscrown hides among her reflections until somebody hits the real one.
    for _, strength in { 1, 3 } do
        local a = arena()
        a.combat.hasTargetActed = function() return true end
        a.service.SpawnEncounter("room", 50, 7, { strength = 2 })
        a.run(a.now + 5.2)
        local boss = a.service.GetSnapshots("room")[1]
        a.service.Enemies.damage(boss.enemyId, boss.maxHealth * 0.5)
        local deadline = a.now + 120
        while not a.shades and a.now < deadline do
            a.jump(a.now + FRAME)
        end
        equal(a.shades ~= nil, true, "she hides")
        a.service.SetStrength("room", strength)
        a.run(a.now + 2 * FRAME)
        equal(a.shades ~= nil, true, `still hidden with {strength}`)
        a.service.Enemies.damage(boss.enemyId, 10)
        a.run(a.now + 2 * FRAME)
        equal(a.shades, nil, "found by a blow")
    end
end)
test("a boss that was withdrawn comes back with the part of those who are there, and in the phase it had", function()
    local a = arena()
    a.service.SpawnEncounter("room", 50, 7, { strength = 2 })
    a.run(a.now + 5.2)
    local boss = a.service.GetSnapshots("room")[1]
    a.service.Enemies.damage(boss.enemyId, boss.maxHealth * 0.5)
    local hurt = a.service.GetSnapshots("room")[1]
    a.service.Withdraw("room")
    a.service.SetStrength("room", 1)
    a.service.Return("room")
    local back = a.service.GetSnapshots("room")[1]
    equal(back.maxHealth, boss.maxHealth / 2)
    between(back.health, hurt.health / 2 - 1, hurt.health / 2 + 1, "health")
    a.poses = {}
    a.run(a.now + 2)
    local broke = false
    for _, pose in a.poses do
        broke = broke or pose.id == "MirrorBreak"
    end
    equal(broke, true, "it knows that it was hurt")
end)
test("ordinary enemies keep their health whatever the size of the team", function()
    local a, b = arena(), arena()
    a.service.SpawnEncounter("room", 1, 7)
    b.service.SpawnEncounter("room", 1, 7, { strength = 4 })
    b.service.SetStrength("room", 2)
    equal(b.service.GetSnapshots("room")[1].maxHealth, a.service.GetSnapshots("room")[1].maxHealth)
end)
test("a part that is withdrawn is gone, does nothing, and comes back as it was", function()
    local a = arena()
    a.service.SpawnEncounter("room", 1, 7)
    a.service.SpawnEncounter("room#2", 1, 8, { room = "room" })
    local alone = a.service.GetAliveCount("room")
    local hurt = a.ids[alone + 1]
    a.service.Enemies.damage(hurt, 25)
    a.service.Withdraw("room#2")
    a.service.Withdraw("room#2")
    equal(#a.service.GetSnapshots("room"), alone, "as if they were never there")
    equal(a.bodies[hurt], nil)
    equal(a.service.Enemies.damage(hurt, 5), "Gone")
    a.run(a.now + 30)
    equal(#a.clears, 0, "gone is not beaten")
    for _, tell in a.tells do
        equal(tell.encounterId, "room")
    end
    local count = #a.service.GetSnapshots("room")
    a.service.Return("room#2")
    a.service.Return("room#2")
    equal(#a.service.GetSnapshots("room"), count + alone)
    local missing = 0
    for index, snapshot in a.service.GetSnapshots("room") do
        if index > count then
            missing += snapshot.maxHealth - snapshot.health
        end
    end
    equal(missing, 25, "health is kept")
    local before = a.service.GetAliveCount("room#2")
    a.run(a.now + 1)
    equal(a.service.GetAliveCount("room#2"), before, "the time away does not call the next wave")
end)
test("clearing a withdrawn part forgets it", function()
    local a = arena()
    a.service.SpawnEncounter("room", 1, 7)
    a.service.Withdraw("room")
    a.service.ClearEncounter("room")
    a.service.Return("room")
    equal(#a.service.GetSnapshots("room"), 0)
    equal(next(a.bodies), nil)
    a.service.Withdraw("nothing")
    a.service.SetStrength("nothing", 2)
end)

if #failures > 0 then
    error(`{#failures} of {count} enemy checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Enemy checks passed ({count})`)
