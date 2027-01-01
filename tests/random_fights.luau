--!strict
-- Plays the fight of every floor with the real enemy code against a player who does random things: walks anywhere in the real
-- room, dashes, stands still, hits, staggers, slows, vanishes for a moment. No Roblox instances.
-- It looks for what no single test asks: an error in the middle of a fight, a number that is none, an enemy that steps out of the
-- air into a wall, one that never does anything, a fight that never ends, and something left behind when it does.
-- Run: luau --codegen tests/random_fights.luau   (one floor: -a 63, more seeds: -a 63 5)
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local BodyPlans = require("../src/server/Enemies/BodyPlans") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local RoomPlans = require("../src/server/Tower/RoomPlans") :: any

local STEP, HIP = 1 / 30, 3
-- An enemy that is awake and does nothing for this long is broken.
local LAZY, LIMIT = 25, 400
local FROM, SEEDS, TO = tonumber((...)), tonumber((select(2, ...))) or 1, tonumber((select(3, ...)))

type Solid = { cos: number, sin: number, x: number, z: number, halfX: number, halfZ: number, low: number, height: number, top: number, ramp: boolean, walk: boolean, sizeZ: number }

local function solidsOf(plan: any): { Solid }
    local solids: { Solid } = {}
    for _, s in plan.solids do
        local turn = math.rad(s.turn)
        local low = s.at[2] - s.size[2] / 2
        table.insert(solids, {
            cos = math.cos(turn), sin = math.sin(turn), x = s.at[1], z = s.at[3], halfX = s.size[1] / 2, halfZ = s.size[3] / 2,
            low = low, height = s.size[2], top = low + s.size[2], ramp = s.ramp == true, sizeZ = s.size[3],
            walk = (s.ground or s.ramp) == true,
        })
    end
    return solids
end
local function groundAt(solids: { Solid }, x: number, z: number): number?
    local best: number? = nil
    for _, s in solids do
        if s.walk then
            local dx, dz = x - s.x, z - s.z
            local side, along = dx * s.cos - dz * s.sin, dx * s.sin + dz * s.cos
            if math.abs(side) <= s.halfX and math.abs(along) <= s.halfZ then
                local top = if s.ramp then s.low + s.height * math.clamp(along / s.sizeZ + 0.5, 0, 1) else s.top
                if top <= 6 and (not best or top > best) then
                    best = top
                end
            end
        end
    end
    return best
end
-- Whether a body as wide as `room` on both sides fits where its feet are at y.
local function fits(solids: { Solid }, x: number, y: number, z: number, room: number): boolean
    for _, s in solids do
        if s.top > y + 1.3 and s.low < y + 7 then
            local dx, dz = x - s.x, z - s.z
            local side, along = dx * s.cos - dz * s.sin, dx * s.sin + dz * s.cos
            local outX, outZ = math.max(math.abs(side) - s.halfX, 0), math.max(math.abs(along) - s.halfZ, 0)
            local top = if s.ramp then s.low + s.height * math.clamp(along / s.sizeZ + 0.5, 0, 1) else s.top
            if outX * outX + outZ * outZ < room * room and top > y + 1.3 then
                return false
            end
        end
    end
    return true
end
-- Whether a straight line hits nothing. Ramps are left out: the line runs well above the feet.
local function lineClear(solids: { Solid }, from: vector, to: vector): boolean
    for _, s in solids do
        if not s.ramp then
            local ax, az = from.x - s.x, from.z - s.z
            local bx, bz = to.x - from.x, to.z - from.z
            local px, pz = ax * s.cos - az * s.sin, ax * s.sin + az * s.cos
            local dx, dz = bx * s.cos - bz * s.sin, bx * s.sin + bz * s.cos
            local enter, leave = 0, 1
            local function slab(p: number, d: number, low: number, high: number): boolean
                if math.abs(d) < 1e-9 then
                    return p >= low and p <= high
                end
                local a, b = (low - p) / d, (high - p) / d
                enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
                return enter <= leave
            end
            if slab(px, dx, -s.halfX, s.halfX) and slab(from.y, to.y - from.y, s.low, s.top) and slab(pz, dz, -s.halfZ, s.halfZ) then
                return false
            end
        end
    end
    return true
end

local CELL = 2
local function key(x: number, z: number): number
    return (math.round(x / CELL) + 200) * 1000 + math.round(z / CELL) + 200
end
-- Every place a body can walk to from `x, z`, and the next cell on the way back there.
local function flood(solids: { Solid }, heights: { [number]: number }, x: number, z: number): ({ [number]: vector }, { vector })
    local start = vector.create(math.round(x / CELL) * CELL, 0, math.round(z / CELL) * CELL)
    local back: { [number]: vector } = { [key(start.x, start.z)] = start }
    local queue, at = { start }, 1
    while queue[at] do
        local from = queue[at]
        local y = heights[key(from.x, from.z)] or 0
        at += 1
        for _, step in { vector.create(CELL, 0, 0), vector.create(-CELL, 0, 0), vector.create(0, 0, CELL), vector.create(0, 0, -CELL) } do
            local to = from + step
            local k = key(to.x, to.z)
            local height = heights[k]
            if not back[k] and height and math.abs(height - y) <= 1.3 then
                back[k] = from
                table.insert(queue, to)
            end
        end
    end
    return back, queue
end

local OPEN = { entry = { 0, 0, 24 }, spawns = {}, solids = {
    { at = { 0, -0.5, 0 }, size = { 70, 1, 70 }, turn = 0, ground = true }, { at = { 0, 12, 35 }, size = { 70, 24, 2 }, turn = 0 },
    { at = { 0, 12, -35 }, size = { 70, 24, 2 }, turn = 0 }, { at = { 35, 12, 0 }, size = { 2, 24, 70 }, turn = 0 }, { at = { -35, 12, 0 }, size = { 2, 24, 70 }, turn = 0 },
} } :: any
for _, at in { { 0, -8 }, { -14, -4 }, { 14, -4 }, { -20, -16 }, { 20, -16 }, { -12, -24 }, { 12, -24 } } do
    table.insert(OPEN.spawns, { at[1], 0, at[2] })
end

-- The places where The Uncrowned's light does not reach. The player has to be able to stand there.
local SAFE: { [string]: boolean } = { CrownJudgment = true, CrownVerdict = true }
local tellsOf: { [string]: { [string]: number } } = {}
local function isNumber(value: any): boolean
    return type(value) == "number" and value == value and math.abs(value) < 1e5
end
local function isPlace(value: any): boolean
    return type(value) == "vector" and isNumber(value.x) and isNumber(value.y) and isNumber(value.z)
end

local function dice(seed: number): (number, number) -> number
    local state = seed * 7919 % 2147483646 + 1
    return function(low: number, high: number): number
        state = state * 48271 % 2147483647
        return low + (high - low) * state / 2147483647
    end
end

type Body = {
    kind: string, at: vector, facing: vector, goal: vector?, speed: number, dash: vector?, dashLeft: number, lazy: number,
    held: { [string]: any },
}

local function play(floor: number, seed: number): number
    local plan = RoomPlans.of(floor) or OPEN
    local solids, random = solidsOf(plan), dice(seed * 1009 + floor)
    -- Where a body fits, and how high the floor is there.
    local heights: { [number]: number } = {}
    for x = -80, 80, CELL do
        for z = -80, 80, CELL do
            local y = groundAt(solids, x, z)
            if y and fits(solids, x, y, z, 1.5) then
                heights[key(x, z)] = y
            end
        end
    end
    local _, places = flood(solids, heights, plan.entry[1], plan.entry[3])
    assert(#places > 100, "no room to walk in")

    local now, clearedAt = 1000, nil :: number?
    local bodies: { [string]: Body } = {}
    local player: vector? = vector.create(plan.entry[1], plan.entry[2] + HIP, plan.entry[3])
    local seen = player :: vector
    local acted, hits = false, 0
    local problem = ""
    local function wrong(text: string)
        if problem == "" then
            problem = string.format("floor %d seed %d at %.1f s: %s", floor, seed, now - 1000, text)
        end
    end
    local function finite(who: string, what: string, value: any)
        if not isPlace(value) then
            wrong(`{who} {what}: {value}`)
        end
    end
    local function stand(at: vector): vector
        local y = groundAt(solids, at.x, at.z)
        return vector.create(at.x, (y or at.y - HIP) + HIP, at.z)
    end
    -- Goes as far as a body can.
    local function walk(from: vector, by: vector): vector
        local to = from + by
        local height, y = heights[key(from.x, from.z)] or from.y - HIP, heights[key(to.x, to.z)]
        return if y and math.abs(y - height) <= 1.3 then stand(to) else from
    end

    local function hold(name: string)
        return function(id: string, value: any)
            local body = bodies[id]
            if body then
                body.held[name] = value
                if value and value.center then
                    finite(body.kind, name, value.center)
                    local y = groundAt(solids, value.center.x, value.center.z)
                    if SAFE[value.move] and not (y and fits(solids, value.center.x, y, value.center.z, 1)) then
                        wrong(`{body.kind} {value.move}: nobody can stand in the safe place at {value.center}`)
                    end
                    if value.count then
                        if not isNumber(value.count) or value.count < 1 then
                            wrong(`{body.kind} seems to be {value.count}`)
                        end
                    elseif not isNumber(value.radius) or value.radius <= 0 or not isNumber(value.duration) or value.duration < 0 then
                        wrong(`{body.kind} {name} {value.move}: radius {value.radius}, {value.duration} s`)
                    end
                end
            end
        end
    end
    -- How high the floor is at the end of a way, or nil when there is a drop, a step or a hole in it.
    local function floorAt(from: vector, to: vector): number?
        local steps = math.max(math.ceil(vector.magnitude(to - from)), 1)
        local height = groundAt(solids, from.x, from.z)
        for step = 1, steps do
            local at = from + (to - from) * (step / steps)
            local y = groundAt(solids, at.x, at.z)
            if not y or not height or math.abs(y - height) > 1.3 then
                return nil
            end
            height = y
        end
        return height
    end
    local marks: { any } = {}
    local world = {
        now = function() return now end,
        getSpawnPoints = function()
            local points = {}
            for index, at in plan.spawns do
                points[index] = vector.create(at[1], at[2] + HIP, at[3])
            end
            return points
        end,
        spawnBody = function(id: string, kind: string, at: vector)
            finite(kind, "place", at)
            bodies[id] = { kind = kind, at = at, facing = vector.create(0, 0, 1), goal = nil, speed = 0, dash = nil, dashLeft = 0, lazy = now, held = {} }
        end,
        removeBody = function(id: string) bodies[id] = nil end,
        getPose = function(id: string)
            local body = bodies[id]
            return if body then { position = body.at, facing = body.facing } else nil
        end,
        isPathClear = function(from: vector, to: vector) return lineClear(solids, from, to) end,
        isSightClear = function(from: vector, to: vector) return lineClear(solids, from, to) end,
        hasFloor = function(from: vector, to: vector) return floorAt(from, to) ~= nil end,
        hasRoom = function(id: string, from: vector, to: vector): boolean
            local y = floorAt(from, to)
            return y ~= nil and fits(solids, to.x, y, to.z, BodyPlans[bodies[id].kind].agentRadius)
        end,
        chase = function(id: string, goal: vector, speed: number)
            local body = bodies[id]
            if body then
                finite(body.kind, "way", goal)
                if not isNumber(speed) or speed < 0 then
                    wrong(`{body.kind} walks {speed}`)
                end
                body.goal, body.speed = goal, speed
            end
        end,
        halt = function(id: string)
            local body = bodies[id]
            if body then
                body.goal, body.dash = nil, nil
            end
        end,
        face = function(id: string, way: vector)
            local body = bodies[id]
            if body then
                finite(body.kind, "look", way)
                if vector.magnitude(way) < 1e-3 or math.abs(way.y) > 0.01 then
                    wrong(`{body.kind} looks {way}`)
                end
                body.facing = way
            end
        end,
        lunge = function(id: string, way: vector, distance: number, seconds: number)
            local body = bodies[id]
            if body then
                finite(body.kind, "dash", way)
                if not isNumber(distance) or not isNumber(seconds) or seconds <= 0 then
                    wrong(`{body.kind} dashes {distance} in {seconds}`)
                end
                body.dash, body.dashLeft = way * (distance / seconds), seconds
            end
        end,
        pose = function(id: string, pose: string)
            if type(pose) ~= "string" then
                wrong(`{id} takes the pose {pose}`)
            end
        end,
        warp = function(id: string, at: vector)
            local body = bodies[id]
            if body then
                finite(body.kind, "step", at)
                local y = groundAt(solids, at.x, at.z)
                if not y then
                    wrong(`{body.kind} steps out where there is no floor: {at}`)
                elseif not fits(solids, at.x, y, at.z, BodyPlans[body.kind].agentRadius - 0.01) then
                    wrong(`{body.kind} steps out {if fits(solids, at.x, y, at.z, 0.01) then "against" else "inside"} a wall: {at}`)
                end
                body.at, body.goal, body.dash = stand(at), nil, nil
                local kinds: { [string]: number } = tellsOf[body.kind] or {}
                kinds["(steps)"] = (kinds["(steps)"] or 0) + 1
            end
        end,
        ring = hold("ring"), scar = hold("scar"), bolt = hold("bolt"), drop = hold("drop"), shades = hold("shades"),
        moveRing = function(id: string, center: vector) finite(id, "ring", center) end,
        order = function() end,
        aura = function(id: string, name: string, endsAt: number?)
            local body = bodies[id]
            if body then
                body.held[name] = endsAt
            end
        end,
        burst = function(id: string, center: vector, radius: number)
            finite(id, "burst", center)
            if not isNumber(radius) then
                wrong(`{id} bursts {radius}`)
            end
        end,
        mark = function(_id: string, _kind: string, list: { any }) marks = list end,
    }
    local service
    service = EnemyService.new(world, {
        getTargetPosition = function() return player end,
        hasTargetActed = function() return acted end,
        hitTarget = function(_id: string, amount: number, source: string, canParry: boolean)
            hits += 1
            local body = bodies[source]
            if not isNumber(amount) or amount <= 0 or amount > 1500 or amount % 1 ~= 0 then
                wrong(`{body and body.kind} hits for {amount}`)
            elseif type(canParry) ~= "boolean" then
                wrong(`{body and body.kind} says {canParry} about the parry`)
            elseif not player then
                wrong(`{body and body.kind} hits somebody who is not there`)
            end
        end,
        onTell = function(_id: string, tell: any)
            local body = bodies[tell.sourceId]
            if not body then
                wrong(`{tell.tellId} comes from somebody who is gone`)
                return
            end
            body.lazy = now
            local kinds = tellsOf[body.kind] or {}
            tellsOf[body.kind] = kinds
            kinds[tell.tellId] = (kinds[tell.tellId] or 0) + 1
            if not isNumber(tell.duration) or tell.duration <= 0 then
                wrong(`{tell.tellId} takes {tell.duration} s`)
            end
        end,
        onCleared = function(id: string)
            if clearedAt then
                wrong("cleared twice")
            end
            clearedAt = now
            service.ClearEncounter(id)
        end,
    })
    local started = service.SpawnEncounter("e", floor, seed)
    assert(started.ok, `floor {floor}: {started.reason}`)

    -- The player: a plan for a while, then another.
    local goal, planEnds, goneUntil, nextBlow = seen, 0, 0, now + 3
    local fields: { [number]: { [number]: vector } } = {}
    local function fieldTo(at: vector): { [number]: vector }
        local k = key(at.x, at.z)
        local field = fields[k]
        if not field then
            field = flood(solids, heights, at.x, at.z)
            fields[k] = field
        end
        return field
    end
    local function toward(at: vector, target: vector, speed: number, straight: boolean): vector
        local flat = vector.create(target.x - at.x, 0, target.z - at.z)
        local far = vector.magnitude(flat)
        if far < 0.3 then
            return at
        end
        if straight and lineClear(solids, at - vector.create(0, 2, 0), vector.create(target.x, at.y - 2, target.z)) then
            local to = walk(at, flat * math.min(speed * STEP / far, 1))
            if to ~= at then
                return to
            end
        end
        local nextCell = fieldTo(target)[key(at.x, at.z)]
        if not nextCell then
            return walk(at, flat * math.min(speed * STEP / far, 1))
        end
        local by = vector.create(nextCell.x - at.x, 0, nextCell.z - at.z)
        local size = vector.magnitude(by)
        return if size < 0.01 then walk(at, flat * math.min(speed * STEP / far, 1)) else walk(at, by * math.min(speed * STEP / size, 1))
    end
    local longest = 0
    while not clearedAt and problem == "" do
        now += STEP
        if now - 1000 > LIMIT then
            local left = {}
            for id, body in bodies do
                table.insert(left, `{body.kind} {id}`)
            end
            wrong(`still going: {table.concat(left, ", ")}`)
            break
        end
        if player and now >= planEnds then
            planEnds = now + random(0.4, 2.5)
            local what = random(0, 1)
            if what < 0.45 then
                goal = places[math.floor(random(1, #places + 0.99))]
            elseif what < 0.7 then
                goal = player
            else
                for _, body in bodies do
                    goal = body.at
                    break
                end
            end
            if random(0, 1) < 0.03 then
                seen, player, goneUntil = player, nil, now + random(0.2, 2)
            elseif random(0, 1) < 0.2 then
                local turn = random(0, math.pi * 2)
                for _ = 1, 8 do
                    player = walk(player :: vector, vector.create(math.cos(turn), 0, math.sin(turn)) * 1.5)
                end
            end
        elseif not player and now >= goneUntil then
            player = seen
        end
        if player then
            player = toward(player, goal, 16, true)
        end
        for _, body in bodies do
            if body.dash and body.dashLeft > 0 then
                body.dashLeft -= STEP
                body.at = walk(body.at, body.dash * STEP)
            elseif body.goal and body.speed > 0 then
                body.at = toward(body.at, body.goal, body.speed, true)
            end
            if not player or not acted then
                body.lazy = now
            end
            longest = math.max(longest, now - body.lazy)
            if now - body.lazy > LAZY then
                wrong(`{body.kind} did nothing for {LAZY} s at {body.at}, player at {player}, goal {body.goal}`)
            end
        end
        local ran, err = xpcall(service.Step, function(message: any) return tostring(message) .. "\n" .. debug.traceback() end)
        if not ran then
            wrong(err :: any)
            break
        end
        if player and now >= nextBlow and not clearedAt then
            nextBlow = now + random(0.3, 1.2)
            acted = true
            local targets = service.Enemies.getTargets("e")
            local at = player
            for _, target in targets do
                if vector.magnitude(target.position - at) < 11 and not clearedAt then
                    local most = 0
                    for _, snapshot in service.GetSnapshots("e") do
                        if snapshot.enemyId == target.id then
                            most = snapshot.maxHealth
                            if not (snapshot.health > 0 and snapshot.health <= most) then
                                wrong(`{snapshot.archetypeId} has {snapshot.health} of {most}`)
                            end
                        end
                    end
                    local boss = Kinds[bodies[target.id].kind].isBoss
                    service.Enemies.damage(target.id, math.max(1, math.round(most * random(0.02, if boss then 0.05 else 0.25))), at)
                    local roll = random(0, 1)
                    if roll < 0.15 then
                        service.Enemies.stagger(target.id, random(0.2, 1.5))
                    elseif roll < 0.35 then
                        service.Enemies.slow(target.id, random(0.3, 0.9), random(0.5, 4))
                    elseif roll < 0.38 and not boss and not clearedAt and bodies[target.id] then
                        -- Falls out of the world.
                        bodies[target.id] = nil
                    end
                end
            end
        end
    end
    if problem ~= "" then
        error(problem, 0)
    end
    if next(bodies) or #marks > 0 or service.GetAliveCount("e") ~= 0 then
        error(`floor {floor} seed {seed}: something is left behind`, 0)
    end
    return now - 1000
end

local failures: { string }, fights = {}, 0
for floor = FROM or 1, TO or FROM or 100 do
    for seed = 1, SEEDS do
        fights += 1
        local ok, answer = pcall(play, floor, seed)
        if not ok then
            table.insert(failures, tostring(answer))
        end
    end
end
if select("#", ...) > 0 then
    for kind, tells in tellsOf do
        local line = {}
        for tell, times in tells do
            table.insert(line, `{tell} {times}`)
        end
        print(kind, table.concat(line, ", "))
    end
end
if #failures > 0 then
    error(`{#failures} of {fights} random fights went wrong:\n{table.concat(failures, "\n")}`, 0)
end
print(`Random fights passed: {fights}`)
