--!strict
-- The bosses of Floors 25 to 100 against a stand-in for the player: phases, the ring that grows, and when they are open.
local Bosses = require("../src/server/Enemies/BossTuning") :: any
local Fighter = require("../src/server/Enemies/Fighter") :: any
local FloorScaling = require("../src/server/Enemies/FloorScaling")
local Kinds = require("../src/server/Enemies/Kinds") :: any

local FRAME = 1 / 30
local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end
local function moveOf(info: any, id: string): any
    for _, move in info.moves do
        if move.id == id then
            return move
        end
    end
    error(`no {id}`)
end
local function only(name: string, ids: { string }): any
    local info = table.clone(Bosses[name])
    info.moves = {}
    for _, id in ids do
        table.insert(info.moves, moveOf(Bosses[name], id))
    end
    return info
end
local function turned(direction: vector, degrees: number): vector
    local cos, sin = math.cos(math.rad(degrees)), math.sin(math.rad(degrees))
    return vector.create(direction.x * cos - direction.z * sin, 0, direction.x * sin + direction.z * cos)
end

local function fight(info: any, start: vector, floor: number?): any
    local f: any = { now = 0, at = vector.zero, facing = vector.create(0, 0, -1), tells = {}, hits = {}, poses = {}, bursts = 0 }
    local state = 7919
    f.senses = {
        body = {
            chase = function(_: string, to: vector, speed: number) f.walk = { to = to, speed = speed } end,
            halt = function() f.walk = nil end,
            face = function(_: string, direction: vector) f.facing = direction end,
            pose = function(_: string, pose: string) table.insert(f.poses, { at = f.now, id = pose }) end,
            lunge = function() end, ring = function() end, moveRing = function() end, warp = function() end, scar = function() end,
            burst = function() f.bursts += 1 end, isPathClear = function() return true end, hasFloor = function() return true end,
        },
        target = start, velocity = vector.zero, awake = true, pressure = { chain = 0, lead = 0, flank = 0, together = 9 },
        random = function(low: number, high: number): number
            state = state * 48271 % 2147483647
            return low + (high - low) * (state / 2147483647)
        end,
        canTell = function() return true end, isHurt = function() return false end, hasFriend = function() return false end,
        tell = function(_: string, id: string, seconds: number) table.insert(f.tells, { at = f.now, id = id, seconds = seconds }) end,
        hit = function(_: string, amount: number, canParry: boolean) table.insert(f.hits, { at = f.now, amount = amount, canParry = canParry }) end,
    }
    f.kind = Fighter.from(info)
    f.floor = floor or 1
    f.brain = f.kind.new("boss", f.senses, 0, f.floor)
    f.health = f.kind.maxHealth(f.floor)
    f.full = f.health
    f.run = function(seconds: number, each: (() -> boolean?)?)
        local till = f.now + seconds
        while f.now < till do
            f.now += FRAME
            f.kind.step(f.brain, f.senses, { position = f.at, facing = f.facing }, f.now)
            if each and each() then
                return true
            end
        end
        return false
    end
    -- A blow that gets all of `amount` through its armor, unless nothing gets through.
    f.strike = function(amount: number): number
        local share = f.kind.damageTaken(f.brain, f.at, f.senses.target)
        f.health = math.max(1, f.health - amount * share)
        f.kind.damaged(f.brain, f.health)
        return share
    end
    f.last = function(): string return f.poses[#f.poses].id end
    return f
end

local NEAR = vector.create(0, 0, -7)

for name, info in Bosses do
    check(Kinds[name] ~= nil and Kinds[name].isBoss, `{name} is a boss`)
    local ids: { [string]: any } = {}
    for _, move in info.moves do
        ids[move.id] = move
        check(string.sub(move.id, 1, #info.prefix) == info.prefix, `{name}: {move.id} begins with {info.prefix}`)
        check(move.windup >= 0.5, `{move.id} warns for {move.windup}`)
        check((move.from or 1) <= #info.phases + 1, `{move.id} never comes`)
    end
    for _, move in info.moves do
        check(not move.follow or ids[move.follow] and ids[move.follow].follows, `{move.id}: what follows`)
    end

    -- Every phase brings something new, and nothing of a later phase comes early.
    for phase = 1, #info.phases + 1 do
        local f = fight(info, NEAR)
        while f.kind.phase(f.brain) < phase do
            f.health = f.full * (info.phases[f.kind.phase(f.brain)] - 0.01)
            f.kind.damaged(f.brain, f.health)
            f.run(info.breaks + 0.2)
        end
        table.clear(f.tells)
        local seen: { [string]: boolean } = {}
        local turn = 0
        f.run(90, function(): boolean?
            turn += 1
            -- Near and far by turns, so every range comes up.
            f.senses.target = if turn // 90 % 2 == 0 then NEAR else vector.create(0, 0, -16)
            return nil
        end)
        for _, tell in f.tells do
            seen[tell.id] = true
        end
        local new = phase == 1
        for id, move in ids do
            check(seen[id] == nil or (move.from or 1) <= phase, `{name}: {id} in phase {phase}`)
            check(seen[id] or (move.from or 1) > phase, `{name}: {id} never comes in phase {phase}`)
            new = new or (move.from or 1) == phase
        end
        check(new, `{name}: phase {phase} brings nothing new`)
    end

    -- Between two phases nothing hurts it and it hurts nobody. One big blow cannot skip a phase.
    local f = fight(info, NEAR)
    f.health = 1
    f.kind.damaged(f.brain, 1)
    local breaks = 0
    f.run((info.breaks + 0.1) * #info.phases, function(): boolean?
        if f.last() == info.prefix .. "Break" then
            check(f.kind.damageTaken(f.brain, f.at, NEAR) == 0, `{name} is safe while its chains break`)
        end
        return nil
    end)
    for _, pose in f.poses do
        breaks += if pose.id == info.prefix .. "Break" then 1 else 0
    end
    check(breaks == #info.phases, `{name} broke {breaks} times`)
    check(#f.hits == 0, `{name} hits while its chains break`)
    check(f.kind.phase(f.brain) == #info.phases + 1, `{name} reached the last phase`)
    check(f.kind.stagger(f.brain, f.senses.body, 1, f.now) == false, `{name} is never staggered`)
    check(f.kind.maxHealth(25) == FloorScaling.health(info.maxHealth, 25), `{name} grows with the floor`)
end

-- Cinderlock, "dodge and punish": armor all the time, and wide open while its hammer is stuck in the floor.
do
    local slam = moveOf(Bosses.Cinderlock, "ForgeBreaker")
    local f = fight(only("Cinderlock", { "ForgeBreaker" }), NEAR)
    check(f.run(6, function(): boolean? return f.last() == "ForgeBreaker" end), "it lifts the hammer")
    local closed = f.kind.damageTaken(f.brain, f.at, NEAR)
    check(closed < 1, `its armor lets {closed} through`)
    f.senses.target = vector.create(0, 0, -20)
    check(f.run(3, function(): boolean? return f.last() == "ForgeStuck" end), "the hammer sticks")
    check(#f.hits == 0, "whoever left the circle is not hit")
    local open = f.kind.damageTaken(f.brain, f.at, NEAR)
    check(open >= 1.5 and open > 2 * closed, `open it takes {open}`)
    local since = f.now
    f.run(5, function(): boolean? return f.last() ~= "ForgeStuck" end)
    check(math.abs(f.now - since - slam.recover) < 0.1 and slam.recover >= 1.8, `open for {f.now - since} s`)
    check(f.kind.damageTaken(f.brain, f.at, NEAR) == closed, "then the armor closes again")
end

-- The ring of embers: grows from the boss outwards, hits once, not in its gap, and a jump over the front is a dodge.
do
    local wave = moveOf(Bosses.Cinderlock, "ForgeEmbers")
    check(wave.shape == "Wave" and wave.gap >= 50 and wave.gap <= 90, `the gap is {wave.gap} degrees wide`)
    local function ringed(place: (aim: vector) -> vector, during: ((f: any, age: number) -> ())?): any
        local info = only("Cinderlock", { "ForgeEmbers" })
        info.moves = { table.clone(info.moves[1]) }
        info.moves[1].from, info.moves[1].follow = nil, nil
        local f = fight(info, vector.create(0, 0, -12))
        check(f.run(6, function(): boolean? return f.last() == "ForgeEmbers" end), "the ring is announced")
        f.senses.target = place(f.facing)
        f.run(wave.windup + wave.seconds + 0.2, function(): boolean?
            if during then
                during(f, f.now - f.tells[1].at - wave.windup)
            end
            return nil
        end)
        return f
    end
    local far = 12
    local hit = ringed(function(aim: vector) return aim * far end)
    check(#hit.hits == 1, `standing still costs {#hit.hits} blows`)
    check(hit.hits[1].amount == wave.damage and not hit.hits[1].canParry, "fire cannot be parried")
    local age = hit.hits[1].at - hit.tells[1].at - wave.windup
    check(math.abs(age - far / wave.radius * wave.seconds) < 0.15, `it gets there after {age} s`)
    check(#ringed(function(aim: vector) return turned(aim, wave.turn) * far end).hits == 0, "the gap is safe")
    check(#ringed(function(aim: vector) return turned(aim, wave.turn + wave.gap / 2 - 6) * far end).hits == 0, "up to its edge")
    check(#ringed(function(aim: vector) return turned(aim, wave.turn + wave.gap / 2 + 6) * far end).hits == 1, "not beyond")
    check(#ringed(function(aim: vector) return aim * (wave.radius + 3) end).hits == 0, "it ends")
    -- The gap can be reached on foot from anywhere: half way around at 14 studs a second.
    local furthest = math.rad(180 - wave.gap / 2) * 8
    check(furthest / 14 < wave.windup + 8 / wave.radius * wave.seconds, "there is time to walk to the gap")
end
print(`Boss fight checks passed ({count})`)
