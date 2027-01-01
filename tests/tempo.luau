--!strict
-- Measures the pace of Floors 1 to 4: the real enemies against a beginner who walks up to the nearest one, hits it, and avoids
-- a fixed share of what comes. No Roblox instances, so these are numbers to compare versions with, not what a person feels.
-- Run: luau tests/tempo.luau   (more fights per floor: -a 400)
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local Combat = require("../src/server/Combat/Tuning") :: any

local FIGHTS = tonumber((...)) or 120
local FRAME, LIMIT = 1 / 30, 240
-- A beginner avoids half of it, and every dodge or parry costs the time of one blow.
local AVOIDS, AVOID_SECONDS = 0.5, 0.35
local NEAR = Combat.Basic.combo[1].reach - 1.5
local SPAWNS = {
    vector.create(0, 3, -30), vector.create(-7, 3, -30), vector.create(7, 3, -30), vector.create(-14, 3, -30),
    vector.create(14, 3, -30), vector.create(-21, 3, -30), vector.create(21, 3, -30),
}
local NO_BLOW = { StalkerRecover = true, CantorRetreat = true, CantorRecover = true, WardenRecover = true, WardenGuard = true }

export type Tempo = { first: number, clear: number, damage: number, won: number, quiet: number }

local function dice(seed: number): () -> number
    local state = seed * 7919 % 2147483646 + 1
    return function(): number
        state = state * 48271 % 2147483647
        return state / 2147483647
    end
end
local function level(way: vector): vector
    return vector.create(way.x, 0, way.z)
end

local function fight(floor: number, seed: number): (number, number, number, number)
    local now, player, random = 100, vector.create(0, 3, 0), dice(seed)
    local bodies: { [string]: any } = {}
    local first: number?, cleared: number?, damage, quiet = nil, nil, 0, 0
    local nextBlow, blow, safeUntil, busyUntil = 0, 1, 0, 0
    local service: any
    local world = {
        now = function() return now end,
        getSpawnPoints = function() return SPAWNS end,
        spawnBody = function(id: string, _kind: string, at: vector) bodies[id] = { at = at, facing = vector.create(0, 0, 1), speed = 0 } end,
        removeBody = function(id: string) bodies[id] = nil end,
        getPose = function(id: string)
            local body = bodies[id]
            return if body then { position = body.at, facing = body.facing } else nil
        end,
        isPathClear = function() return true end,
        isSightClear = function() return true end,
        hasFloor = function() return true end,
        chase = function(id: string, goal: vector, speed: number) bodies[id].goal, bodies[id].speed = goal, speed end,
        halt = function(id: string) bodies[id].goal, bodies[id].dash = nil, nil end,
        face = function(id: string, direction: vector) bodies[id].facing = direction end,
        pose = function() end,
        lunge = function(id: string, direction: vector, distance: number, duration: number)
            bodies[id].dash, bodies[id].dashEnds = direction * (distance / duration), now + duration
        end,
        bolt = function() end, ring = function() end, burst = function() end,
    }
    service = EnemyService.new(world, {
        getTargetPosition = function() return player end,
        hasTargetActed = function() return true end,
        hitTarget = function(_encounter: string, amount: number)
            first = first or now
            if now < safeUntil then
                return
            elseif random() < AVOIDS then
                nextBlow = math.max(nextBlow, now + AVOID_SECONDS)
            else
                damage += amount
            end
            safeUntil = now + Combat.Player.hitInvulnerability
        end,
        onTell = function(_encounter: string, tell: any)
            if not NO_BLOW[tell.tellId] then
                first = first or now
                busyUntil = math.max(busyUntil, now + tell.duration)
            end
        end,
        onCleared = function() cleared = now end,
    })
    assert(service.SpawnEncounter("run", floor, seed).ok, "spawned")
    while not cleared and now < 100 + LIMIT do
        now += FRAME
        local nearest: string?, far = nil, math.huge
        for id, body in bodies do
            if body.dash and now < body.dashEnds then
                body.at += body.dash * FRAME
            elseif body.goal then
                local way = level(body.goal - body.at)
                local size = vector.magnitude(way)
                body.at += if size > 0.01 then way / size * math.min(body.speed * FRAME, size) else vector.zero
            end
            local distance = vector.magnitude(level(body.at - player))
            if distance < far then
                nearest, far = id, distance
            end
        end
        if nearest and far > NEAR then
            player += level(bodies[nearest].at - player) / far * math.min(Combat.Player.walkSpeed * FRAME, far - NEAR)
        end
        if far > NEAR + 1 and now >= busyUntil then
            quiet += FRAME
        elseif nearest and far <= NEAR + 1 and now >= nextBlow then
            local attack = Combat.Basic.combo[blow]
            blow = blow % #Combat.Basic.combo + 1
            nextBlow = now + attack.windup + attack.active + Combat.Basic.cooldown
            service.Enemies.damage(nearest, attack.damage, player)
        end
        service.Step()
    end
    assert(cleared, `floor {floor} seed {seed} never ends`)
    return (first or now) - 100, now - 100, damage, quiet
end

local function measure(floor: number, fights: number): Tempo
    local tempo: Tempo = { first = 0, clear = 0, damage = 0, won = 0, quiet = 0 }
    for seed = 1, fights do
        local first, clear, damage, quiet = fight(floor, seed)
        tempo.first += first / fights
        tempo.clear += clear / fights
        tempo.damage += damage / fights
        tempo.quiet += quiet / fights
        tempo.won += (if damage < Combat.Player.maxHealth then 1 else 0) / fights
    end
    return tempo
end

-- What the floors measured before Joshua asked for a slightly easier start (c381a78): seconds to clear, and damage taken.
local BEFORE = { { 14.4, 83 }, { 19.2, 142 }, { 21.3, 131 }, { 27.9, 213 } }
-- The most of that damage a floor may still deal. Floor 4 was a steep step after Floor 3: "Make it easier" (Joshua, 2027-01-01).
-- Floor 1 is a tutorial ("make level one super easy", the same day), the others are still a fight.
local MOST = { 0.5, 0.9, 0.9, 0.66 }
local LEAST = { 0, 0.6, 0.6, 0.6 }
local problems: { string } = {}
for floor = 1, 4 do
    local t = measure(floor, FIGHTS)
    local clear, damage = t.clear / BEFORE[floor][1], t.damage / BEFORE[floor][2]
    if clear > 1.02 then
        table.insert(problems, string.format("Floor %d takes %.0f %% of the time it took", floor, clear * 100))
    end
    -- Slightly easier: an introduction, and still a fight.
    if damage > MOST[floor] or damage < LEAST[floor] then
        table.insert(problems, string.format("Floor %d deals %.0f %% of the damage it dealt", floor, damage * 100))
    end
    if t.first > 2 then
        table.insert(problems, string.format("Floor %d starts with %.1f s of nothing", floor, t.first))
    end
    print(string.format("Floor %d: first attack %.1f s, cleared %.1f s, quiet %.1f s, damage %.0f, won %.0f %%", floor, t.first, t.clear, t.quiet, t.damage, t.won * 100))
end
if #problems > 0 then
    error("\n" .. table.concat(problems, "\n"), 0)
end
print("Tempo checks passed")
