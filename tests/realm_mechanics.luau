--!strict
-- The enemies of Floors 51 to 100 against a stand-in for the player, above all what no enemy below them can do.
local Fallen = require("../src/server/Enemies/FallenTuning") :: any
local Fighter = require("../src/server/Enemies/Fighter") :: any
local Shattered = require("../src/server/Enemies/ShatteredTuning") :: any

local FRAME = 1 / 30
local RUN = 14 -- Slower than the player really runs.
local HARMLESS: { [string]: boolean } = { Bond = true, Rally = true, Blink = true }
local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end

local infos: { [string]: any } = {}
for _, realm in { Shattered, Fallen } do
    for name, info in realm do
        infos[name] = info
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
-- The same enemy with only these attacks, so a test does not wait for luck.
local function only(name: string, ids: { string }): any
    local info = table.clone(infos[name])
    info.moves = {}
    for _, id in ids do
        table.insert(info.moves, moveOf(infos[name], id))
    end
    return info
end

type Fight = { [string]: any }
local function fight(info: any, start: vector, seed: number?): Fight
    local f: Fight = {
        now = 0, at = vector.zero, facing = vector.create(0, 0, -1), target = start, tells = {}, hits = {}, warps = {}, scars = {}, bonds = {},
        rallies = {}, bursts = {}, ring = nil, scar = nil, friends = true, blocked = function(_: vector, _: vector): boolean return false end,
    }
    local state = (seed or 7) * 7919 % 2147483647
    local body = {
        chase = function(_: string, to: vector, speed: number) f.walk = { to = to, speed = speed } end,
        halt = function() f.walk = nil f.dash = nil end,
        face = function(_: string, direction: vector) f.facing = direction end,
        pose = function() end,
        lunge = function(_: string, direction: vector, distance: number, duration: number)
            f.dash = { step = direction * (distance / duration), till = f.now + duration }
        end,
        ring = function(_: string, ring: any) f.ring = ring end,
        moveRing = function(_: string, center: vector) f.ring = { center = center, radius = f.ring.radius } end,
        warp = function(_: string, to: vector) f.at = to table.insert(f.warps, { at = f.now, to = to }) end,
        scar = function(_: string, scar: any) f.scar = scar if scar then table.insert(f.scars, { at = f.now, scar = scar }) end end,
        burst = function(_: string, center: vector) table.insert(f.bursts, center) end,
        isPathClear = function(from: vector, to: vector) return not f.blocked(from, to) end,
        hasFloor = function() return true end, hasRoom = function() return true end,
    }
    f.senses = {
        body = body, target = start, velocity = vector.zero, awake = true, pressure = { chain = 0, lead = 0, flank = 0, together = 9 },
        random = function(low: number, high: number): number
            state = state * 48271 % 2147483647
            return low + (high - low) * (state / 2147483647)
        end,
        canTell = function() return true end,
        isHurt = function() return false end,
        hasFriend = function(): boolean return f.friends end,
        bond = function(_: string, radius: number, share: number, seconds: number) table.insert(f.bonds, { at = f.now, share = share, seconds = seconds, radius = radius }) end,
        unbind = function() f.unbound = (f.unbound or 0) + 1 end,
        rally = function(_: string, _: number, seconds: number, speed: number, force: number) table.insert(f.rallies, { at = f.now, seconds = seconds, speed = speed, force = force }) end,
        tell = function(_: string, id: string, duration: number, center: vector?)
            table.insert(f.tells, { id = id, at = f.now, duration = duration, center = center, facing = f.facing, from = f.at })
        end,
        hit = function(_: string, amount: number, canParry: boolean)
            table.insert(f.hits, { at = f.now, amount = amount, canParry = canParry, id = f.tells[#f.tells].id })
        end,
    }
    f.kind = Fighter.from(info)
    f.brain = f.kind.new("e1", f.senses, 0, 51)
    f.run = function(seconds: number, player: ((Fight) -> ())?)
        for _ = 1, math.round(seconds / FRAME) do
            f.now += FRAME
            local before = f.target
            if player then
                player(f)
            end
            f.senses.target, f.senses.velocity = f.target, (f.target - before) / FRAME
            if f.dash then
                f.at += f.dash.step * math.min(FRAME, math.max(f.dash.till - f.now + FRAME, 0))
            elseif f.walk then
                local way = f.walk.to - f.at
                local far = vector.magnitude(way)
                if far > 1e-3 then
                    f.at += way / far * math.min(far, f.walk.speed * FRAME)
                end
            end
            f.kind.step(f.brain, f.senses, { position = f.at, facing = f.facing }, f.now)
        end
    end
    -- Until this attack is on its way.
    f.untilTell = function(id: string, player: ((Fight) -> ())?)
        local before = #f.tells
        for _ = 1, 900 do
            f.run(FRAME, player)
            if #f.tells > before and f.tells[#f.tells].id == id then
                return f.tells[#f.tells]
            end
            before = #f.tells
        end
        error(`{id} never comes`)
    end
    return f
end
local function south(studs: number): vector
    return vector.create(0, 0, -studs)
end

-- What holds for every one of them.
local names, ids = 0, {} :: { [string]: boolean }
for name, info in infos do
    names += 1
    local first = 0
    for _, move in info.moves do
        check(string.sub(move.id, 1, #info.prefix) == info.prefix and not ids[move.id], `{move.id}: its own name`)
        ids[move.id] = true
        first += if move.follows then 0 else 1
        check(move.windup >= (if move.follows then 0.45 else 0.55), `{move.id} warns for {move.windup} s`)
        check(if HARMLESS[move.shape] then move.damage == 0 else move.damage >= 12 and move.damage <= 24, `{move.id} deals {move.damage}`)
        if move.follow then
            check(moveOf(info, move.follow).follows == true, `{move.follow} comes on its own`)
        end
        if move.shape == "Ring" then
            check(move.radius <= RUN * (move.tracks or move.windup), `nobody gets out of {move.id}`)
        end
    end
    check(first >= 2, `{name} opens with one attack only`)
    local hit = 0
    for seed, far in { 4, 8, 14, 20 } do
        local f = fight(info, south(far), seed)
        -- Orders to stand still never touch somebody who does, so this one wanders a little.
        f.run(40, function(g: Fight) g.target = south(far) + vector.create(math.sin(g.now * 2) * 4, 0, 0) end)
        hit += #f.hits
        for _, blow in f.hits do
            check(blow.amount == blow.amount and blow.amount > 0, `{name} deals nothing`)
        end
    end
    check(hit > 4, `{name} hits only {hit} times`)
end
check(names == 14, `{names} enemies, not 14`)

-- The weight follows, then stays: whoever leaves in the last moment is safe, whoever waits is not.
do
    local info = only("PlumblineCaster", { "PlumbDrop" })
    local drop = info.moves[1]
    local f = fight(info, south(16))
    f.untilTell("PlumbDrop")
    f.run(drop.windup - drop.tracks - 0.1, function(g: Fight) g.target += vector.create(RUN * FRAME, 0, 0) end)
    check(vector.magnitude(f.ring.center - f.target) < 1.5, "the weight does not follow")
    f.run(drop.tracks + 0.2, function(g: Fight) g.target += vector.create(RUN * FRAME, 0, 0) end)
    check(#f.hits == 0, "it still follows as it drops")
    check(f.ring == nil and #f.bursts == 1, "it does not drop")
    local still = fight(info, south(16))
    still.untilTell("PlumbDrop")
    still.run(drop.windup + 0.1)
    check(#still.hits == 1 and still.hits[1].canParry == false, "it misses somebody who waits")
end

-- Behind you, where the mark was, and only after the warning.
for name, blinkId in { ShardStrider = "ShardBlink", CrownlessScout = "ScoutVanish" } :: { [string]: string } do
    local blink = moveOf(infos[name], blinkId)
    local info = only(name, { blinkId, blink.follow })
    local f = fight(info, south(14))
    f.untilTell(blinkId)
    check(f.ring ~= nil and #f.warps == 0, `{name} leaves no mark`)
    local mark = f.ring.center
    check(mark.z < f.target.z - 2, `{name} does not come up behind you`)
    f.run(blink.windup + 0.1)
    check(#f.warps == 1 and f.warps[1].to == mark and f.ring == nil, `{name} comes up somewhere else`)
    check(#f.hits == 0, `{name} hits as it comes up`)
    f.untilTell(blink.follow)
    check(f.facing.z > 0.9, `{name} looks the wrong way`)
    f.run(1)
    check(#f.hits == 1, `{name} misses somebody who waits`)
    -- With a wall behind the player it comes up on another side, and never inside the wall.
    local wall = fight(info, south(14))
    wall.blocked = function(_: vector, to: vector): boolean return to.z < -15 end
    wall.untilTell(blinkId)
    check(wall.ring.center.z >= -15, `{name} goes into the wall`)
    -- Running straight on does not leave it behind: the mark is where the way leads. A sudden leap does not throw it far away.
    for _, speed in { RUN, 60 } do
        local run, angle, way = fight(info, south(14)), 0, vector.zero
        run.untilTell(blinkId, function(g: Fight)
            angle += speed * FRAME / 14
            local to = g.at + vector.create(math.sin(angle), 0, -math.cos(angle)) * 14
            way = vector.normalize(to - g.target)
            g.target = to
        end)
        local gone = vector.dot(run.ring.center - run.target, way)
        check(gone > RUN * blink.windup * 0.6 and gone < 12, `{name} comes up {gone} studs along the way at {speed}`)
    end
    -- And stays where it is when there is no room at all.
    local cell = fight(info, south(14))
    cell.blocked = function(): boolean return true end
    cell.untilTell(blinkId)
    local stood = cell.at
    cell.run(blink.windup + 0.05)
    check(cell.at == stood, `{name} leaves through a wall`)
end

-- The crack hurts for as long as you stand in it, and closes.
do
    local info = only("RiftTiller", { "TillerFracture" })
    local move = info.moves[1]
    local open = move.lingers
    local f = fight(info, south(16))
    f.untilTell("TillerFracture")
    f.run(move.windup + 0.1)
    check(#f.hits == 1 and #f.scars == 1, "the floor does not break")
    f.run(open.every * 2 + 0.05)
    check(#f.hits == 3 and f.hits[2].amount < f.hits[1].amount / 2, `it burns {#f.hits - 1} times, not twice`)
    check(f.hits[2].canParry == false, "somebody parries a hole")
    f.target += vector.create(open.seconds + move.radius, 0, 0)
    local hits = #f.hits
    f.run(1)
    check(#f.hits == hits, "it burns outside")
    check(move.cooldown >= open.seconds, "two cracks at once")
    f.kind.stagger(f.brain, f.senses.body, 0.5, f.now)
    check(f.scar ~= nil, "a stagger closes the crack")
    f.run(open.seconds)
    check(f.scars[2] == nil or f.scars[2].at - f.scars[1].at >= open.seconds, "it opens the next one too soon")
end

-- Four arms, then four between them.
do
    local info = only("SurveyorArchon", { "ArchonVerdict", "ArchonRevision" })
    local first, second = info.moves[1], info.moves[2]
    check(first.follow == second.id and math.abs(second.turn - first.turn) == 45, "both crosses lie the same way")
    local function hitsAt(angle: number): { string }
        local f = fight(info, south(12))
        f.untilTell("ArchonVerdict")
        local aim = f.facing
        local cos, sin = math.cos(math.rad(angle)), math.sin(math.rad(angle))
        f.target = f.at + vector.create(aim.x * cos - aim.z * sin, 0, aim.x * sin + aim.z * cos) * 12
        f.run(first.windup + 0.1)
        local found = {}
        for _, hit in f.hits do
            table.insert(found, hit.id)
        end
        return found
    end
    for _, angle in { 0, 90, 180, 270 } do
        check(#hitsAt(angle) == 1, `no arm at {angle} degrees`)
    end
    for _, angle in { 45, 135, 225, 315 } do
        check(#hitsAt(angle) == 0, `nowhere to stand at {angle} degrees`)
    end
    -- The second one lies between the arms of the first, wherever the player went. So the first gap is no place to stay.
    local stays = fight(info, south(12))
    stays.untilTell("ArchonVerdict")
    stays.target = stays.at + (vector.normalize(vector.create(1, 0, -1)) * 12)
    stays.run(first.windup + 0.25 + second.windup + 0.2)
    check(#stays.hits == 1 and stays.hits[1].id == second.id, "the second cross turns to the player")
    -- Stand between the arms, then step aside: neither hits. The way there takes less than the second warning.
    check(12 * math.rad(22.5) < RUN * second.windup, "nobody gets from one gap to the next")
end

-- Safe beside it, then beside it is the only place that is not.
do
    local info = only("CenserSeneschal", { "SeneschalOrbit", "SeneschalSmoke" })
    local orbit, smoke = info.moves[1], info.moves[2]
    for far, expected in { [3] = 0, [10] = 1, [orbit.radius + 2] = 0 } do
        local f = fight(info, south(10))
        f.untilTell("SeneschalOrbit")
        f.target = f.at + south(far)
        f.run(orbit.windup + 0.1)
        check(#f.hits == expected, `the censer hits {#f.hits} times at {far} studs`)
    end
    local f = fight(info, south(3))
    f.untilTell("SeneschalOrbit")
    f.run(orbit.windup + 0.25 + smoke.windup + 0.2)
    check(#f.hits == 1 and f.hits[1].id == "SeneschalSmoke", "whoever stays beside it gets away")
    check(smoke.radius < RUN * smoke.windup and orbit.radius - orbit.inner <= RUN * orbit.windup, "nobody gets in or out in time")
end

-- An order counts at the moment it ends, and not a moment before.
do
    local still = only("DecreeHerald", { "DecreeStill" })
    local wait = still.moves[1].windup
    local function walk(g: Fight) g.target += vector.create(RUN * FRAME, 0, 0) end
    local obeys = fight(still, south(16))
    obeys.untilTell("DecreeStill", walk)
    obeys.run(wait - 0.4, walk)
    obeys.run(0.5)
    check(#obeys.hits == 0, "it punishes somebody who stands")
    local walks = fight(still, south(16))
    walks.untilTell("DecreeStill", walk)
    walks.run(wait + 0.1, walk)
    check(#walks.hits == 1 and walks.hits[1].canParry == false, "it lets somebody walk away")
    -- The Regent says it, and then the opposite.
    local regent = only("RegentHollow", { "RegentEdict", "RegentPursuit" })
    check(regent.moves[1].rule == "Still" and regent.moves[2].rule == "Move", "its orders agree")
    local stands = fight(regent, south(12))
    stands.untilTell("RegentPursuit")
    check(#stands.hits == 0, "the first order hits somebody who stands")
    stands.run(regent.moves[2].windup + 0.1)
    check(#stands.hits == 1, "the second order lets somebody stand")
    local both = fight(regent, south(12))
    both.untilTell("RegentPursuit")
    both.run(regent.moves[2].windup + 0.1, walk)
    check(#both.hits == 0, "whoever does both is hit")
end

-- They help others, so alone they fight. A hit on the Binder breaks its bond.
do
    for name, id in { MortarBinder = "MortarSeal", BannerSquire = "BannerCadence" } :: { [string]: string } do
        local f = fight(infos[name], south(20))
        f.friends = false
        f.run(30)
        check(#f.bonds == 0 and #f.rallies == 0 and #f.tells > 0, `{name} helps nobody`)
        local g = fight(infos[name], south(20))
        g.run(45)
        local given = if name == "MortarBinder" then g.bonds else g.rallies
        local move = moveOf(infos[name], id)
        check(#given >= 2 and given[2].at - given[1].at >= move.cooldown - 0.1, `{name} helps {#given} times`)
        check(move.cooldown > move.seconds, `{name} never lets go`)
    end
    local f = fight(infos.MortarBinder, south(20))
    f.untilTell("MortarSeal")
    f.run(1.3)
    check(#f.bonds == 1 and f.unbound == nil, "no bond")
    f.kind.damaged(f.brain, 10)
    f.run(FRAME)
    check(f.unbound == 1, "a hit does not break the bond")
    -- A stagger in the middle of the song, and nothing comes of it.
    local g = fight(infos.BannerSquire, south(20))
    g.untilTell("BannerCadence")
    g.kind.stagger(g.brain, g.senses.body, 1.2, g.now)
    g.run(1.4)
    check(#g.rallies == 0, "it cheers in its sleep")
end

print(`Realm mechanics checks passed ({count})`)
