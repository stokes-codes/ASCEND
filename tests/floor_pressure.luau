--!strict
-- What makes Floors 1 to 4 hard: flanking, follow-ups, leading and fuller waves. No Roblox instances.
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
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
local function check(ok: boolean, message: string)
    if not ok then
        error(message, 2)
    end
end

local FRAME = 1 / 60
local CALM = {
    idle = nil, chain = 0, lead = 0, flank = 0, together = math.huge, stalkerSpeed = 14, lungeCooldown = 6,
}
local function with(changes: any): any
    local pressure = table.clone(CALM) :: any
    for key, value in changes do
        pressure[key] = value
    end
    return pressure
end

-- One floor with a player who stands or walks. Enemies really move here.
local function arena(floor: number, pressure: any?, seed: number?, waves: { any }?): any
    local a: any = { now = 100, target = vector.create(0, 3, 0), walk = vector.zero, bodies = {}, tells = {}, bolts = {}, rings = {}, most = 0, parry = function(_id: string) end }
    local world = {
        now = function() return a.now end,
        getSpawnPoints = function()
            return {
                vector.create(0, 3, -30), vector.create(-7, 3, -30), vector.create(7, 3, -30), vector.create(-14, 3, -30),
                vector.create(14, 3, -30), vector.create(-21, 3, -30), vector.create(21, 3, -30),
            }
        end,
        spawnBody = function(id: string, kind: string, at: vector) a.bodies[id] = { kind = kind, at = at, facing = vector.create(0, 0, 1) } end,
        removeBody = function(id: string) a.bodies[id] = nil end,
        getPose = function(id: string)
            local body = a.bodies[id]
            return if body then { position = body.at, facing = body.facing } else nil
        end,
        isPathClear = function() return true end,
        isSightClear = function() return true end,
        hasFloor = function(_from: vector, to: vector) return a.ledge == nil or math.abs(to.x) < a.ledge end,
        chase = function(id: string, goal: vector, speed: number)
            a.bodies[id].goal, a.bodies[id].speed = goal, speed
        end,
        halt = function(id: string) a.bodies[id].goal = nil end,
        face = function(id: string, direction: vector) a.bodies[id].facing = direction end,
        pose = function() end,
        lunge = function() end,
        bolt = function(id: string, bolt: any) if bolt then table.insert(a.bolts, { id = id, bolt = bolt, target = a.target }) end end,
        ring = function(_id: string, ring: any) if ring then table.insert(a.rings, { ring = ring, target = a.target }) end end,
        burst = function() end, hasRoom = function() return true end, scar = function() end, aura = function() end,
        moveRing = function() end, warp = function() end, shades = function() end, order = function() end, drop = function() end, mark = function() end,
    }
    a.service = EnemyService.new(world, {
        getTargetPosition = function() return a.target end,
        hasTargetActed = function() return true end,
        hitTarget = function(_encounter: string, _amount: number, id: string)
            a.parry(id)
        end,
        onTell = function(_encounter: string, tell: any)
            table.insert(a.tells, tell)
            local pending = 0
            for _, other in a.tells do
                if a.bodies[other.sourceId] and other.startedAt + other.duration > a.now
                    and other.tellId ~= "StalkerRecover" and other.tellId ~= "WardenGuard" and other.tellId ~= "CantorRetreat"
                then
                    pending += 1
                end
            end
            a.most = math.max(a.most, pending)
        end,
        onCleared = function() end,
    }, if pressure then { [floor] = pressure } else nil, waves)
    function a.run(seconds: number, done: (() -> boolean)?): boolean
        for _ = 1, math.round(seconds / FRAME) do
            a.now += FRAME
            a.target += a.walk * FRAME
            for _, body in a.bodies do
                if body.goal then
                    local way = vector.create(body.goal.x - body.at.x, 0, body.goal.z - body.at.z)
                    local far = vector.magnitude(way)
                    if far > 0.01 then
                        body.at += way / far * math.min(body.speed * FRAME, far)
                    end
                end
            end
            a.service.Step()
            if done ~= nil and done() then return true end
        end
        return false
    end
    -- Leaves one enemy of this kind, and returns it.
    function a.only(kind: string): string
        local kept: string? = nil
        for id, body in table.clone(a.bodies) do
            if body.kind == kind and not kept then
                kept = id
            else
                a.service.Enemies.damage(id, 10000)
            end
        end
        assert(kept, `no {kind}`)
        return kept
    end
    assert(a.service.SpawnEncounter("run1", floor, seed or 7).ok, "spawned")
    return a
end

local function first(a: any, tellId: string): any
    check(a.run(20, function() return #a.tells > 0 and a.tells[#a.tells].tellId == tellId end), `saw {tellId}`)
    return a.tells[#a.tells]
end

test("a Stalker follows a swipe with a second one, after a beat that shows the first", function()
    local a = arena(2, with({ chain = 1 }))
    a.only("HollowStalker")
    local swipe = first(a, "StalkerSwipe")
    local before = #a.tells
    a.run(1.2, function() return #a.tells > before end)
    local follow = a.tells[before + 1]
    check(follow ~= nil and follow.tellId == "StalkerSwipe", `then {follow and follow.tellId}`)
    local gap = follow.startedAt - (swipe.startedAt + swipe.duration)
    check(gap > 0.15 and gap < 0.4, `a beat of {gap}`)
    check(follow.duration == swipe.duration, "the second warning is as long as the first")
end)

test("a chain is two swipes, then the opening", function()
    local a = arena(2, with({ chain = 1 }))
    a.only("HollowStalker")
    first(a, "StalkerSwipe")
    first(a, "StalkerRecover")
    local swipes = 0
    for _, tell in a.tells do
        swipes += if tell.tellId == "StalkerSwipe" then 1 else 0
    end
    check(swipes == 2, `{swipes} swipes`)
end)

test("a parry ends the chain", function()
    local a = arena(2, with({ chain = 1 }))
    a.only("HollowStalker")
    local parriedAt: number? = nil
    a.parry = function(id: string)
        a.service.Enemies.stagger(id, 0.8)
        parriedAt = parriedAt or a.now
    end
    a.run(20, function() return parriedAt ~= nil end)
    local before = #a.tells
    a.run(0.79)
    for index = before + 1, #a.tells do
        check(a.tells[index].tellId == "StalkerRecover", `{a.tells[index].tellId} while staggered`)
    end
end)

test("a player who left gets no second swipe", function()
    local a = arena(2, with({ chain = 1 }))
    a.only("HollowStalker")
    first(a, "StalkerSwipe")
    local before = #a.tells
    a.target += vector.create(0, 0, 25)
    a.run(1.0)
    check(a.tells[before + 1] ~= nil and a.tells[before + 1].tellId == "StalkerRecover", "the opening came at once")
end)

test("two Stalkers come from two sides", function()
    local function spread(pressure: any): number
        local a = arena(1, pressure)
        a.run(5, function() return #a.tells >= 2 end)
        local ways = {}
        for _, body in a.bodies do
            table.insert(ways, vector.normalize(vector.create(body.at.x - a.target.x, 0, body.at.z - a.target.z)))
        end
        return math.deg(math.acos(math.clamp(vector.dot(ways[1], ways[2]), -1, 1)))
    end
    local straight, wide = spread(with({})), spread(with({ flank = 1 }))
    check(wide > 75 and wide > straight + 40, `{wide} degrees apart, {straight} without`)
end)

test("a Stalker does not flank over a ledge", function()
    local a = arena(1, with({ flank = 1 }))
    a.ledge = 3
    for _ = 1, 100 do
        a.run(0.03)
        for _, body in a.bodies do
            check(body.goal == nil or math.abs(body.goal.x) < 3.01, "walks straight")
        end
    end
end)

test("a bolt meets a player who keeps running, and not one who turns", function()
    local function miss(turns: boolean): number
        local a = arena(2, with({ lead = 1 }))
        a.run(9)
        a.only("AshCantor")
        table.clear(a.bolts)
        a.walk = vector.create(12, 0, 0)
        check(a.run(25, function() return #a.bolts > 0 end), "cast a bolt")
        local bolt = a.bolts[1].bolt
        a.walk = if turns then -a.walk else a.walk
        local closest, at = math.huge, bolt.position
        for _ = 1, 90 do
            a.target += a.walk * FRAME
            at += bolt.direction * bolt.speed * FRAME
            closest = math.min(closest, vector.magnitude(at - a.target))
        end
        return closest
    end
    check(miss(false) < 1.5, `passes {miss(false)} studs from a runner`)
    check(miss(true) > 4, `passes {miss(true)} studs from one who turned`)
end)

test("a hymn cuts off a runner and lies under one who stands", function()
    local a = arena(2, with({ lead = 1 }))
    a.run(9)
    a.only("AshCantor")
    table.clear(a.rings)
    check(a.run(25, function() return #a.rings > 0 end), "sang")
    check(vector.magnitude(a.rings[1].ring.center - a.rings[1].target) < 0.01, "under the player")
    table.clear(a.rings)
    local turned = 0
    check(a.run(40, function()
        turned += FRAME * 0.6
        a.walk = vector.create(math.cos(turned) * 10, 0, math.sin(turned) * 10)
        return #a.rings > 0
    end), "sang again")
    local ahead = vector.dot(a.rings[1].ring.center - a.rings[1].target, vector.normalize(a.walk))
    check(ahead > 3 and ahead < 8, `{ahead} studs ahead, inside its radius`)
end)

test("being moved by the game does not count as running", function()
    local a = arena(2, with({ lead = 1 }))
    a.run(9)
    a.only("AshCantor")
    table.clear(a.rings)
    for _ = 1, 2000 do
        a.run(FRAME)
        if #a.rings > 0 then break end
        a.target = if a.target.x > 0 then vector.create(0, 3, 0) else vector.create(10, 3, 0)
    end
    check(#a.rings > 0, "sang")
    check(math.abs(a.rings[1].ring.center.x - a.rings[1].target.x) < 0.01, "stays under the player")
end)

test("a Warden can follow one blow with the other", function()
    local a = arena(4, with({ chain = 1 }))
    a.run(13)
    a.only("VaultWarden")
    table.clear(a.tells)
    a.run(25, function() return #a.tells >= 2 end)
    local one, two = a.tells[1], a.tells[2]
    check(two.tellId ~= one.tellId and (two.tellId == "WardenSlam" or two.tellId == "WardenSweep"), `{one.tellId} then {two.tellId}`)
    local gap = two.startedAt - (one.startedAt + one.duration)
    check(gap > 0.15 and gap < 0.5, `a beat of {gap}`)
end)

test("there are never more attacks in the air than the floor allows", function()
    for floor = 1, 4 do
        for seed = 1, 12 do
            local a = arena(floor, nil, seed)
            a.run(40)
            local most = Tuning.pressure[floor].together
            check(a.most <= most, `floor {floor}: {a.most} attacks at once, not {most}`)
            -- Floor 1 only teaches: one attack at a time.
            check(a.most >= (if floor == 1 then 1 else 2), `floor {floor}: attacks overlap`)
        end
    end
end)

test("no floor up to the boss pushes less than the one before", function()
    for floor = 2, 4 do
        local before, now = Tuning.pressure[floor - 1], Tuning.pressure[floor]
        for _, key in { "chain", "lead", "flank", "together", "stalkerSpeed" } do
            check(now[key] >= before[key], `floor {floor} {key}`)
        end
    end
    check(Tuning.pressure[5] == nil, "the boss floor keeps its own rules")
end)

---- Floors 6 and up: enemies that work together

-- One room with the monsters of the climb. Everybody asks for a turn, and one attack is in the air at a time.
local function band(kinds: { string }, craft: number, seed: number?): any
    local slots: { any } = {}
    for _, kind in kinds do
        table.insert(slots, { kind = kind })
    end
    local pressure = with({ craft = craft, flank = 1, together = 1 })
    return arena(6, pressure, seed, { { count = #slots, spawnAfter = 0, slots = slots } })
end
local function waysOf(a: any): { vector }
    local ways: { vector } = {}
    for _, body in a.bodies do
        table.insert(ways, vector.normalize(vector.create(body.at.x - a.target.x, 0, body.at.z - a.target.z)))
    end
    return ways
end
local function widest(a: any): number
    local most = 0
    local ways = waysOf(a)
    for index, way in ways do
        for other = index + 1, #ways do
            most = math.max(most, math.deg(math.acos(math.clamp(vector.dot(way, ways[other]), -1, 1))))
        end
    end
    return most
end

test("monsters of the climb come from different sides", function()
    -- The widest gap between two of them while they fight, over ten fights.
    local function spread(craft: number): number
        local sum = 0
        for seed = 1, 10 do
            local a = band({ "SootCleaver", "SootCleaver", "RelicPhalanx" }, craft, seed)
            a.run(4)
            for _ = 1, 10 do
                a.run(0.3)
                sum += widest(a) / 100
            end
        end
        return sum
    end
    local straight, some, wide = spread(0), spread(0.3), spread(1)
    check(wide > straight + 30, `{wide} degrees apart, {straight} without`)
    check(some > straight and some < wide, `{some} at the lowest floor, {straight} without, {wide} at the top`)
end)

test("a shield comes straight and stays in front of the player", function()
    local a = band({ "RelicPhalanx", "RelicPhalanx" }, 1)
    for _ = 1, 300 do
        a.run(0.03)
        for id, body in a.bodies do
            check(body.goal == nil or vector.magnitude(body.goal - a.target) < 0.01, `{id} heads for {body.goal}`)
            check(vector.magnitude(body.at - a.target) > 5, `{id} walks into the player while it waits`)
        end
    end
end)

test("who waits for its turn walks around the player, and keeps its distance", function()
    local function walks(craft: number): number
        local a = band({ "SootCleaver", "SootCleaver", "SootCleaver" }, craft)
        a.run(8)
        local way, before = 0, {} :: { [string]: vector }
        for _ = 1, 300 do
            for id, body in a.bodies do before[id] = body.at end
            a.run(FRAME)
            for id, body in a.bodies do
                local far = vector.magnitude(vector.create(body.at.x - a.target.x, 0, body.at.z - a.target.z))
                check(far < 12 and (craft == 0 or far > 2), `{far} studs away`)
                way += vector.magnitude(body.at - before[id])
            end
        end
        return way
    end
    local still, moving = walks(0), walks(1)
    check(moving > still + 15, `{moving} studs walked, {still} without`)
end)

test("on the way in the first goes right, the second left and the third straight", function()
    local a = band({ "SootCleaver", "SootCleaver", "SootCleaver" }, 1)
    a.run(1.5)
    local sides: { number } = {}
    for index = 1, 3 do
        local body = a.bodies[`run1:{index}`]
        local way = vector.normalize(a.target - body.at)
        local off = body.goal - a.target
        check(math.abs(vector.dot(off, way)) < 0.6, "beside the player, not behind or before")
        table.insert(sides, math.round(off.z * way.x - off.x * way.z))
    end
    table.sort(sides)
    check(sides[1] == -10 and sides[2] == 0 and sides[3] == 10, table.concat(sides, ", "))
    -- Close by there is no detour left.
    local near = band({ "SootCleaver" }, 1)
    near.run(1)
    for _ = 1, 20 do
        near.bodies["run1:1"].at = vector.create(0, 3, -9.5)
        near.run(FRAME)
    end
    local wide = math.abs(near.bodies["run1:1"].goal.x)
    check(wide > 6 and wide < 8, `{wide} studs aside from 9.5 away`)
end)

test("in the pause after an attack it walks around a player who is near, and only then", function()
    local function walked(far: number, craft: number): number
        local a = band({ "SootCleaver" }, craft)
        local way = 0
        for _ = 1, 4 do
            local before = #a.tells
            check(a.run(20, function() return #a.tells > before end), "attacks")
            -- The warning and the time it lies open.
            a.run(a.tells[#a.tells].duration + 0.9 + 0.05)
            local body = a.bodies["run1:1"]
            a.target = body.at + vector.create(far, 0, 0)
            local at = body.at
            a.run(0.3)
            way += vector.magnitude(body.at - at)
            local now = vector.magnitude(vector.create(body.at.x - a.target.x, 0, body.at.z - a.target.z))
            check(math.abs(now - far) < 1, `{now} studs away, {far} before`)
            a.target = body.at + vector.create(7, 0, 0)
        end
        return way
    end
    check(walked(8, 1) > 5, "stands still beside the player")
    check(walked(8, 0) == 0, "moves without craft")
    check(walked(25, 1) < 1, "circles somebody far away")
end)

test("the one that waits walks away from its partner, on either side", function()
    for _, x in { -3, 3 } do
        local a = band({ "SootCleaver", "SootCleaver" }, 1)
        a.target = vector.create(40, 3, 40)
        a.bodies["run1:1"].at = a.target + vector.create(0, 0, -7)
        a.bodies["run1:2"].at = a.target + vector.create(x, 0, -7)
        a.run(3, function() return #a.tells > 0 end)
        local waits = if a.tells[1].sourceId == "run1:1" then "run1:2" else "run1:1"
        local other = a.bodies[a.tells[1].sourceId].at
        local before = vector.magnitude(a.bodies[waits].at - other)
        a.run(0.8)
        check(vector.magnitude(a.bodies[waits].at - other) > before + 1, `partner at {x}: {before} studs apart before`)
    end
end)

test("nobody walks around over an edge", function()
    local a = band({ "SootCleaver", "SootCleaver", "SootCleaver" }, 1)
    a.ledge = 3
    for _ = 1, 400 do
        a.run(0.03)
        for _, body in a.bodies do
            check(body.goal == nil or math.abs(body.goal.x) < 3.01, `heads for {body.goal}`)
        end
    end
end)

test("walking around never keeps anybody from attacking", function()
    for seed = 1, 10 do
        local a = band({ "SootCleaver", "SootCleaver", "SootCleaver", "RelicPhalanx" }, 1, seed)
        a.run(40)
        local told: { [string]: number } = {}
        for _, tell in a.tells do told[tell.sourceId] = (told[tell.sourceId] or 0) + 1 end
        for id in a.bodies do
            check((told[id] or 0) >= 3, `{id} attacked {told[id] or 0} times in 40 s`)
        end
    end
end)

test("a monster with a single attack goes on using it", function()
    local a = band({ "AshBellCantor" }, 1)
    a.run(40)
    check(#a.tells >= 3, `{#a.tells} attacks`)
end)

test("craft grows with the floor, and the first five have none", function()
    for floor = 1, 5 do
        check((Tuning.pressureAt(floor).craft or 0) == 0, `floor {floor}`)
    end
    local last = 0
    for floor = 6, 100 do
        local craft = Tuning.pressureAt(floor).craft
        check(craft >= last and craft >= 0.3 and craft <= 1, `floor {floor}: {craft}`)
        last = craft
    end
    check(last == 1, `{last} at the top`)
end)

test("an easier start leaves Floors 6 and up as they were", function()
    for floor, want in { [6] = { 0.3977, 0.6962, 0.3538, 0.8031, 2, 16.0154, 4.9769 }, [70] = { 0.25, 0.45, 0.6, 1, 3, 17, 3.5 } } :: { [number]: { number } } do
        local now = Tuning.pressureAt(floor)
        for index, value in { now.idle.min, now.idle.max, now.chain, now.lead, now.together, now.stalkerSpeed, now.lungeCooldown } do
            check(math.abs(value - want[index]) < 0.001, `floor {floor}, number {index}: {value}, not {want[index]}`)
        end
    end
end)

if #failures > 0 then
    error("\n" .. table.concat(failures, "\n"))
end
print(`Floor pressure checks passed ({count})`)
