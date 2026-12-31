--!strict
-- An attack hits everybody who stands in it, not only the player that the enemy is after. Every monster and boss with the
-- shared fighter, and the five enemies of the first floors.
local Bosses = require("../src/server/Enemies/BossTuning") :: any
local Depths = require("../src/server/Enemies/DepthsTuning") :: any
local Fallen = require("../src/server/Enemies/FallenTuning") :: any
local Fighter = require("../src/server/Enemies/Fighter") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local Shattered = require("../src/server/Enemies/ShatteredTuning") :: any

local FRAME = 1 / 30
local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end

type Fight = { [string]: any }
-- `players` are { who, position }. The first is the prey, unless a test changes f.prey.
local function fight(kind: any, players: { any }, seconds: number, seed: number, each: ((Fight) -> ())?): Fight
    local f: Fight = { now = 0, at = vector.zero, facing = vector.create(0, 0, -1), prey = 1, players = players, taken = {} }
    for _, player in players do
        f.taken[player.who] = {}
    end
    local state = seed * 7919 % 2147483647
    local function nothing() end
    local body = {
        chase = function(_: string, to: vector, speed: number) f.walk = { to = to, speed = speed } end,
        halt = function() f.walk = nil f.dash = nil end,
        face = function(_: string, direction: vector) f.facing = direction end,
        lunge = function(_: string, direction: vector, distance: number, duration: number)
            f.dash = { step = direction * (distance / duration), till = f.now + duration }
        end,
        warp = function(_: string, to: vector) f.at = to end,
        pose = nothing, ring = nothing, moveRing = nothing, scar = nothing, burst = nothing, drop = nothing, shades = nothing, order = nothing, mark = nothing, bolt = nothing,
        isSightClear = function() return true end,
        isPathClear = function() return true end, hasFloor = function() return true end, hasRoom = function() return true end,
    }
    local senses: any
    senses = {
        body = body, velocity = vector.zero, awake = true, pressure = { chain = 0, lead = 0, flank = 0, together = 9 },
        random = function(low: number, high: number): number
            state = state * 48271 % 2147483647
            return low + (high - low) * (state / 2147483647)
        end,
        canTell = function() return true end, sideOf = function() return 1 end, isHurt = function() return false end, hasFriend = function() return false end,
        bond = nothing, unbind = nothing, rally = nothing, mend = nothing, tell = nothing, summon = nothing,
        hit = function(_: string, amount: number, canParry: boolean, who: any)
            table.insert(f.taken[if who == nil then senses.who else who], string.format("%.2f %g %s", f.now, amount, tostring(canParry)))
        end,
    }
    f.brain = kind.new("e1", senses, 0, 51)
    for _ = 1, math.round(seconds / FRAME) do
        f.now += FRAME
        if each then
            each(f)
        end
        senses.others = {}
        for index, player in players do
            if index == f.prey then
                senses.who, senses.target = player.who, player.position
            else
                table.insert(senses.others, { who = player.who, position = player.position, velocity = vector.zero })
            end
        end
        if f.dash then
            f.at += f.dash.step * math.min(FRAME, math.max(f.dash.till - f.now + FRAME, 0))
        elseif f.walk then
            local way = f.walk.to - f.at
            local far = vector.magnitude(way)
            f.at += if far > 1e-3 then way / far * math.min(far, f.walk.speed * FRAME) else vector.zero
        end
        kind.step(f.brain, senses, { position = f.at, facing = f.facing }, f.now)
    end
    return f
end

local infos: { [string]: any } = {}
for _, realm in { Depths, Shattered, Fallen, Bosses } do
    for name, info in realm do
        infos[name] = info
    end
end
local kinds: { [string]: any } = {}
for _, name in { "HollowStalker", "AshCantor", "VaultWarden", "HollowSentinel", "SentinelShardling" } do
    kinds[name] = Kinds[name]
end
-- These reach the whole room: only a safe ring, or doing as told, helps.
local WHOLE_ROOM: { [string]: boolean } = { Haven = true, Decree = true }
local reachesAll: { [string]: boolean } = {}
local moves = 0
for name, info in infos do
    kinds[name] = Fighter.from(info)
    local everything = {}
    for index, move in info.moves do
        -- Whatever the phase that brings it.
        everything[index] = table.clone(move)
        everything[index].from = nil
    end
    for _, move in everything do
        -- One attack at a time, with what follows it, so none is left to luck.
        local alone = table.clone(info)
        alone.moves = { move }
        for _, other in everything do
            if other.id == move.follow then
                table.insert(alone.moves, other)
            end
        end
        reachesAll[name] = reachesAll[name] or WHOLE_ROOM[move.shape]
        for _, one in alone.moves do
            local key = `{name} {move.id}`
            reachesAll[key] = reachesAll[key] or WHOLE_ROOM[one.shape]
        end
        if not move.follows then
            kinds[`{name} {move.id}`] = Fighter.from(alone)
            moves += 1
        end
    end
end
check(moves >= 60, `only {moves} attacks`)

local hurt = 0
for name, kind in kinds do
    for seed, far in { 5, 13 } do
        local spot = vector.create(0, 0, -far)
        local f = fight(kind, { { who = "ada", position = spot }, { who = "bo", position = spot }, { who = "cy", position = vector.create(900, 0, 0) } }, 14, seed)
        local ada, bo = table.concat(f.taken.ada, ", "), table.concat(f.taken.bo, ", ")
        check(ada == bo, `{name} at {far}: one spot, two results\n  prey     {ada}\n  teammate {bo}`)
        check(#f.taken.cy == 0 or reachesAll[name], `{name} hit somebody 900 studs away`)
        hurt += #f.taken.bo
        -- Teammates change nothing for the prey.
        local alone = fight(kind, { { who = "ada", position = spot } }, 14, seed)
        check(table.concat(alone.taken.ada, ", ") == ada, `{name} at {far}: the prey is hit differently alone`)
        -- Turning from one to the other in the middle of an attack hits nobody twice with the same blow.
        local turning = fight(kind, { { who = "ada", position = spot }, { who = "bo", position = spot } }, 14, seed, function(now: Fight)
            now.prey = math.floor(now.now / 0.2) % 2 + 1
        end)
        check(table.concat(turning.taken.ada, ", ") == table.concat(turning.taken.bo, ", "), `{name} at {far}: turning between two on one spot`)
        for _, list in turning.taken do
            local seen: { [string]: boolean } = {}
            for _, hit in list do
                check(not seen[hit], `{name} hit twice at once: {hit}`)
                seen[hit] = true
            end
        end
    end
end
check(hurt > 200, `only {hurt} hits`)
print(`Bystander checks passed ({count})`)
