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
        -- Whatever the phase that brings it.
        local move = table.clone(moveOf(Bosses[name], id))
        move.from = nil
        table.insert(info.moves, move)
    end
    return info
end
local function turned(direction: vector, degrees: number): vector
    local cos, sin = math.cos(math.rad(degrees)), math.sin(math.rad(degrees))
    return vector.create(direction.x * cos - direction.z * sin, 0, direction.x * sin + direction.z * cos)
end

-- The attacks alone. How a boss rises and falls and its trials are in boss_trials.luau.
local function fight(whole: any, start: vector, floor: number?): any
    local info = table.clone(whole)
    info.rise, info.poise, info.trials = nil, nil, nil
    local f: any = { now = 0, at = vector.zero, facing = vector.create(0, 0, -1), tells = {}, hits = {}, poses = {}, bursts = 0, drops = {} }
    local state = 7919
    f.senses = {
        body = {
            chase = function(_: string, to: vector, speed: number) f.walk = { to = to, speed = speed } end,
            halt = function() f.walk = nil end,
            face = function(_: string, direction: vector) f.facing = direction end,
            pose = function(_: string, pose: string) table.insert(f.poses, { at = f.now, id = pose }) end,
            lunge = function(_: string, way: vector, far: number, seconds: number) f.lunge = { way = way, far = far, seconds = seconds } end,
            ring = function(_: string, ring: any) f.ring = ring end, moveRing = function() end, warp = function(_: string, to: vector) f.at = to end, scar = function(_: string, scar: any) f.scar = scar end,
            order = function(_: string, order: number) f.order = order end,
            shades = function(_: string, shades: any) f.shades = shades end,
            drop = function(_: string, ring: any) if ring then table.insert(f.drops, { at = f.now, ring = ring }) else f.cleared = true end end,
            burst = function() f.bursts += 1 end, isPathClear = function() return true end, hasFloor = function() return true end, hasRoom = function() return true end,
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

-- Glasscrown, Floor 50. The ray starts beside her, turns like the hand of a clock, and strikes whoever it passes once.
do
    local beam = moveOf(Bosses.Glasscrown, "MirrorBeam")
    local function lit(where: (vector) -> vector, walk: number?): any
        local f = fight(only("Glasscrown", { "MirrorBeam" }), vector.create(0, 0, -12))
        check(f.run(6, function(): boolean? return f.last() == "MirrorBeam" end), "the ray is announced")
        local aim = f.facing
        f.senses.target = where(aim)
        f.run(beam.windup + beam.seconds + 0.2, function(): boolean?
            local age = f.now - f.tells[1].at - beam.windup
            if walk and age > 0 then
                f.senses.target = turned(where(aim), walk * age)
            end
            return nil
        end)
        return f
    end
    local ahead = lit(function(aim: vector) return aim * 12 end)
    check(#ahead.hits == 1 and ahead.hits[1].amount == beam.damage and not ahead.hits[1].canParry, `the ray hits {#ahead.hits} times`)
    local age = ahead.hits[1].at - ahead.tells[1].at - beam.windup
    check(math.abs(age - math.abs(beam.turn / beam.arcDegrees) * beam.seconds) < 0.15, `it gets there after {age} s`)
    local outside = beam.turn - (if beam.arcDegrees > 0 then 1 else -1) * 25
    check(#lit(function(aim: vector) return turned(aim, outside) * 12 end).hits == 0, "behind the ray is safe")
    check(#lit(function(aim: vector) return aim * (beam.reach + 2) end).hits == 0, "it has an end")
    check(math.abs(beam.arcDegrees) + 50 < 360, "it leaves a safe part of the floor")
    -- Walking ahead of it works close to her, and for a while only: it is quicker than somebody further out.
    local speed = math.rad(math.abs(beam.arcDegrees)) / beam.seconds
    check(speed * 6 < 14 and speed * 12 > 14, `the ray moves {speed * 6} studs a second close by`)
end

-- Three thirds of the floor light up in an order, go dark, and strike in the same order.
do
    local echo = moveOf(Bosses.Glasscrown, "MirrorEcho")
    local orders: { [number]: boolean } = {}
    local function heard(follow: boolean, seed: number): any
        local f = fight(only("Glasscrown", { "MirrorEcho" }), vector.create(0, 0, -12))
        for _ = 1, seed do
            f.senses.random(0, 1)
        end
        f.order = nil
        check(f.run(6, function(): boolean? return f.last() == "MirrorEcho" end), "the echo is announced")
        check(f.order ~= nil, "the players' screens learn the order")
        orders[f.order] = true
        local digits = { math.floor(f.order / 100), math.floor(f.order / 10) % 10, f.order % 10 }
        check(digits[1] + digits[2] + digits[3] == 6 and digits[1] * digits[2] * digits[3] == 6, `{f.order} names every third once`)
        local aim, spot = f.facing, f.at
        local function third(number: number): vector
            return spot + turned(aim, (number - 1) * 120) * 12
        end
        -- The last to strike is safe until then, the first one after it struck.
        f.senses.target = third(digits[3])
        f.run(echo.windup + echo.seconds * 2 + 0.3, function(): boolean?
            if follow and f.now - f.tells[1].at > echo.windup + echo.seconds * 1.5 then
                f.senses.target = third(digits[1])
            end
            return nil
        end)
        return f
    end
    for seed = 1, 12 do
        check(#heard(true, seed).hits == 0, "whoever remembers the order is never hit")
        local still = heard(false, seed)
        check(#still.hits == 1 and not still.hits[1].canParry, `standing still costs {#still.hits} blows`)
        check(math.abs(still.hits[1].at - still.tells[1].at - echo.windup - echo.seconds * 2) < 0.1, "the last strikes last")
    end
    local kinds = 0
    for _ in orders do
        kinds += 1
    end
    check(kinds >= 4, `only {kinds} orders`)
    check(echo.windup / 3 >= 0.5 and echo.seconds >= 0.7, "every light is seen, and there is time to step across")
end

-- Three of her stand around the player and only one is real. Hitting that one ends the trick and leaves her open.
do
    local shades = moveOf(Bosses.Glasscrown, "MirrorShades")
    check(shades.minRange == 0, "standing right next to her is no way around it")
    local places: { [string]: boolean } = {}
    local function masked(seed: number): any
        local f = fight(only("Glasscrown", { "MirrorShades", "MirrorReap" }), vector.create(0, 0, -12))
        for _ = 1, seed do
            f.senses.random(0, 1)
        end
        check(f.run(8, function(): boolean? return f.shades ~= nil end), "the shades come")
        return f
    end
    for seed = 1, 12 do
        local f = masked(seed)
        check(f.shades.count == 3 and f.shades.center == f.senses.target, "around the player")
        check(math.abs(vector.magnitude(f.at - f.shades.center) - shades.behind) < 1e-3, "she is one of them")
        places[`{math.round(f.at.x)} {math.round(f.at.z)}`] = true
        check(f.run(3, function(): boolean? return f.last() == "MirrorReap" end), "they all swing")
        f.run(0.2)
        check(f.strike(10) < 1, "her armor holds until then")
        f.run(FRAME * 2)
        check(f.shades == nil and f.last() == "MirrorStuck", "found out")
        check(f.strike(10) == shades.opens and shades.opens > 1, "and open")
        f.run(1.2)
        check(#f.hits == 0, "the swing never comes")
    end
    local kinds = 0
    for _ in places do
        kinds += 1
    end
    check(kinds == 3, `she is always in the same {kinds} places`)
    local late = masked(1)
    late.run(3, function(): boolean? return #late.hits > 0 end)
    check(#late.hits == 1 and late.hits[1].canParry, "nobody found her, and she strikes")
    late.run(0.1)
    check(late.shades == nil, "the shades are gone after the blow")
    -- A new phase ends the trick too.
    local broken = masked(2)
    broken.health = broken.full * (Bosses.Glasscrown.phases[1] - 0.01)
    broken.kind.damaged(broken.brain, broken.health)
    broken.run(FRAME * 2)
    check(broken.shades == nil and broken.last() == "MirrorBreak", "a new phase ends the trick")
end

-- Riftmason, Floor 75. The floor is a chessboard: the squares that light up strike first, the others right after them.
do
    local grid = moveOf(Bosses.Riftmason, "RiftGrid")
    local function stood(place: (vector, vector) -> vector, moves: ((vector, vector) -> vector)?): any
        local f = fight(only("Riftmason", { "RiftGrid" }), vector.create(0, 0, -12))
        check(f.run(6, function(): boolean? return f.last() == "RiftGrid" end), "the grid is announced")
        local aim = f.facing
        local side = turned(aim, 90)
        f.senses.target = place(aim, side)
        f.run(grid.windup + grid.seconds + 0.2, function(): boolean?
            if moves and f.now - f.tells[1].at > grid.windup + grid.seconds / 2 then
                f.senses.target = moves(aim, side)
            end
            return nil
        end)
        return f
    end
    -- He stands on the corner of four squares. The one ahead on his right is lit.
    local size = grid.tile
    local function square(east: number, north: number): (vector, vector) -> vector
        return function(aim: vector, side: vector): vector
            return aim * ((north + 0.5) * size) + side * ((east + 0.5) * size)
        end
    end
    local function landed(f: any): number
        return f.hits[1].at - f.tells[1].at - grid.windup
    end
    for east = -3, 2 do
        for north = -3, 2 do
            local f = stood(square(east, north))
            local first = (east + north) % 2 == 0
            check(#f.hits == 1 and not f.hits[1].canParry and f.hits[1].amount == grid.damage, `square {east} {north} strikes {#f.hits} times`)
            check(math.abs(landed(f) - (if first then 0 else grid.seconds)) < 0.1, `square {east} {north} strikes after {landed(f)} s`)
        end
    end
    check(#stood(square(0, 1), square(0, 0)).hits == 0, "from a dark square onto one that has struck")
    check(#stood(square(0, math.ceil(grid.radius / size) + 1)).hits == 0, "the board has an end")
    check(size / 14 < grid.seconds, "there is time for one square")
end

-- The well pulls towards its middle until it goes off. The players' screens do the pulling, the server only asks where they are.
do
    local well = moveOf(Bosses.Riftmason, "RiftWell")
    check(well.shape == "Ring" and well.pulls.speed < 14, "whoever walks gets away")
    check(well.radius / (14 - well.pulls.speed) < well.windup, "from the very middle, too")
    check(well.pulls.radius > well.radius, "it pulls from further away than it hurts")
    local f = fight(only("Riftmason", { "RiftWell" }), vector.create(0, 0, -12))
    check(f.run(6, function(): boolean? return f.ring ~= nil end), "the well opens")
    check(f.ring.pulls == well.pulls and f.ring.move == "RiftWell" and vector.magnitude(f.ring.center - f.senses.target) < 1, "under the player")
    f.run(well.windup + 0.1)
    check(#f.hits == 1 and f.ring == nil, "whoever stays is crushed")
end

-- In at one gate, out of the other, and through the player in one go.
do
    local gate, charge = moveOf(Bosses.Riftmason, "RiftGate"), moveOf(Bosses.Riftmason, "RiftCharge")
    local f = fight(only("Riftmason", { "RiftGate", "RiftCharge" }), vector.create(0, 0, -20))
    check(f.run(6, function(): boolean? return f.last() == "RiftGate" end), "he opens the gates")
    local out = f.ring.center
    check(math.abs(vector.magnitude(out - f.senses.target) - gate.behind) < 1e-3, "one near the player")
    check(f.run(4, function(): boolean? return f.last() == "RiftCharge" end), "he comes out")
    check(vector.magnitude(f.at - out) < 1e-3, "where the second gate was")
    f.run(charge.windup + 0.1)
    check(f.lunge.far > gate.behind + 4, "and charges past the player")
    local close = fight(only("Riftmason", { "RiftGate", "RiftCharge" }), vector.create(0, 0, -3))
    check(close.run(6, function(): boolean? return close.last() == "RiftGate" end), "also from right beside the player")
end

-- Ground that he broke stays broken for a while, and one patch at a time.
do
    local crumble = moveOf(Bosses.Riftmason, "RiftCrumble")
    local f = fight(only("Riftmason", { "RiftCrumble" }), vector.create(0, 0, -12))
    check(f.run(8, function(): boolean? return f.scar ~= nil end), "the floor breaks")
    check(crumble.lingers.seconds >= 4 and crumble.radius <= 10, "for long enough to matter, and never the whole floor")
end

-- The Uncrowned, Floor 100. His sword comes three times, and the third takes its time.
do
    local f = fight(only("Uncrowned", { "CrownCut", "CrownReturn", "CrownFall" }), NEAR)
    f.run(12, function(): boolean? return f.last() == "CrownStuck" end)
    local order = {}
    for _, tell in f.tells do
        table.insert(order, tell.id)
    end
    check(table.concat(order, " ") == "CrownCut CrownReturn CrownFall", `one after the other: {table.concat(order, " ")}`)
    check(f.tells[2].seconds < f.tells[1].seconds and f.tells[3].seconds > f.tells[1].seconds, "quick, quicker, slow")
    check(f.strike(1) == 1.6, "his sword sticks in the floor")
end

-- Swords fall one after the other, each where the player stands as it is let go. Whoever keeps walking is never hit.
do
    local rain = moveOf(Bosses.Uncrowned, "CrownBlades")
    local function under(walks: boolean): any
        local f = fight(only("Uncrowned", { "CrownBlades" }), vector.create(0, 0, -12))
        check(f.run(6, function(): boolean? return f.last() == "CrownBlades" end), "the swords are called")
        f.run(rain.windup + rain.beats * rain.seconds + rain.fall + 0.2, function(): boolean?
            f.senses.target += if walks then vector.create(14 * FRAME, 0, 0) else vector.zero
            return nil
        end)
        return f
    end
    local still, walking = under(false), under(true)
    check(#still.drops == rain.beats and #still.hits == rain.beats, `{#still.drops} fall and {#still.hits} hit whoever stands`)
    check(#walking.drops == rain.beats and #walking.hits == 0, `whoever walks is hit {#walking.hits} times`)
    for index, drop in still.drops do
        check(drop.ring.radius == rain.radius and drop.ring.duration == rain.fall and drop.ring.move == "CrownBlades", "each is shown")
        check(math.abs(still.hits[index].at - drop.at - rain.fall) < 0.05 and not still.hits[index].canParry, "and lands when it says")
    end
    -- He does not wait for the last of them.
    check(rain.beats * rain.seconds + rain.fall > Bosses.Uncrowned.recover + Bosses.Uncrowned.idle.max, "he comes at the player while they fall")
    local broken = fight(only("Uncrowned", { "CrownBlades" }), vector.create(0, 0, -12))
    broken.run(8, function(): boolean? return #broken.drops == 1 end)
    broken.health = broken.full * 0.6
    broken.kind.damaged(broken.brain, broken.health)
    broken.run(rain.beats * rain.seconds)
    check(broken.cleared and #broken.hits == 0, "a new phase ends them")
end

-- First everything far from him, then everything near him.
do
    local eclipse, pulse = moveOf(Bosses.Uncrowned, "CrownEclipse"), moveOf(Bosses.Uncrowned, "CrownPulse")
    local function stood(first: number, second: number): any
        local f = fight(only("Uncrowned", { "CrownEclipse" }), vector.create(0, 0, -12))
        check(f.run(6, function(): boolean? return f.last() == "CrownEclipse" end), "the eclipse begins")
        f.senses.target = vector.create(0, 0, -first)
        f.run(eclipse.windup + eclipse.seconds + 0.2, function(): boolean?
            if f.now - f.tells[1].at > eclipse.windup + eclipse.seconds / 2 then
                f.senses.target = vector.create(0, 0, -second)
            end
            return nil
        end)
        return f
    end
    local near, far = eclipse.inner - 1, eclipse.inner + 1
    check(#stood(near, far).hits == 0, "in, then out")
    check(#stood(far, far).hits == 1 and #stood(near, near).hits == 1 and #stood(far, near).hits == 2, "nowhere is safe for both")
    check(#stood(eclipse.radius + 1, far).hits == 0, "it has an end")
    check(eclipse.inner / 14 < eclipse.seconds, "there is time to get out from under him")
    check(pulse.from == 3 and pulse.beats == 3 and eclipse.follow == "CrownPulse", "it goes on in the last phase")
end

-- Everything goes, but for one circle of light.
do
    local judgment, verdict = moveOf(Bosses.Uncrowned, "CrownJudgment"), moveOf(Bosses.Uncrowned, "CrownVerdict")
    local function judged(ids: { string }, goes: boolean): any
        local f = fight(only("Uncrowned", ids), vector.create(0, 0, -12))
        check(f.run(6, function(): boolean? return f.last() == "CrownJudgment" end), "he judges")
        f.run(0.1)
        f.first = f.ring
        f.run(judgment.windup + verdict.windup + 0.8, function(): boolean?
            if goes and f.ring then
                f.senses.target = f.ring.center + vector.create(f.ring.radius - 0.5, 0, 0)
            end
            return f.last() == "CrownStuck"
        end)
        return f
    end
    local stays, goes = judged({ "CrownJudgment" }, false), judged({ "CrownJudgment", "CrownVerdict" }, true)
    check(#stays.hits >= 1 and stays.hits[1].amount == judgment.damage and not stays.hits[1].canParry, "whoever stays is hit")
    check(#goes.hits == 0, "whoever stands in the light is not")
    check(vector.magnitude(stays.first.center - vector.create(0, 0, -12)) > judgment.radius + 4, "it takes a walk to get there")
    check(judgment.behind / 14 + 0.5 < judgment.windup and verdict.behind / 14 < verdict.windup, "and there is time for it")
    check(goes.last() == "CrownStuck" and goes.strike(1) == verdict.opens and verdict.recover >= 2.5, "then he has nothing left for a while")
    local walled = fight(only("Uncrowned", { "CrownJudgment" }), vector.create(0, 0, -12))
    walled.senses.body.hasRoom = function() return false end
    check(walled.run(6, function(): boolean? return walled.ring ~= nil end), "there is always a light")
    check(vector.magnitude(walled.ring.center - walled.senses.target) < 1, "at the worst right here")
end
-- A turning ray stays on somebody for several frames and still hits them once.
do
    local beam = moveOf(Bosses.Glasscrown, "MirrorBeam")
    local f = fight(only("Glasscrown", { "MirrorBeam" }), vector.create(0, 0, -5))
    f.run(60)
    local rays = 0
    for _, tell in f.tells do
        if tell.at + beam.windup + beam.seconds < f.now then
            rays += 1
            local hits = 0
            for _, hit in f.hits do
                hits += if hit.at > tell.at and hit.at <= tell.at + beam.windup + beam.seconds + 0.1 then 1 else 0
            end
            check(hits == 1, `one ray hit {hits} times`)
        end
    end
    check(rays >= 3, `{rays} rays`)
end

-- The broken floor burns every 0.6 s for 6 s, and then it is whole again.
do
    local crumble = moveOf(Bosses.Riftmason, "RiftCrumble")
    local f = fight(only("Riftmason", { "RiftCrumble" }), NEAR)
    check(f.run(10, function(): boolean? return f.scar ~= nil end), "the floor breaks")
    f.senses.canTell = function() return false end
    f.hits = {}
    f.run(crumble.lingers.seconds + 0.7)
    check(f.scar == nil, "whole again")
    check(#f.hits >= 9 and #f.hits <= 10, `it burned {#f.hits} times`)
    local burned = #f.hits
    f.run(3)
    check(#f.hits == burned, "and no more")
end

-- Where in the room a fight happens changes nothing about it.
for name, info in Bosses do
    local function hits(at: vector): string
        local f = fight(info, at + NEAR)
        f.at = at
        f.health = f.full * 0.1
        f.kind.damaged(f.brain, f.health)
        f.run(90)
        local list = {}
        for _, hit in f.hits do
            table.insert(list, `{math.round(hit.at * 30)}:{hit.amount}`)
        end
        return table.concat(list, " ")
    end
    local here = hits(vector.zero)
    check(#here > 60, `{name} hits somebody who stands still`)
    check(hits(vector.create(64, 0, -32)) == here, `{name} fights the same at the other end`)
end
print(`Boss fight checks passed ({count})`)
