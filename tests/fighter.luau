--!strict
-- The enemies of Floors 6 to 10, played against a stand-in for the player. No bodies yet: this is only what they decide.
local Depths = require("../src/server/Enemies/DepthsTuning") :: any
local Fighter = require("../src/server/Enemies/Fighter") :: any

local FRAME = 1 / 30
local RUN = 14 -- Slower than the player really runs.
local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end

type Fight = { [string]: any }
-- `player(fight)` may move fight.target. The enemy walks, dashes and turns as the server would make it.
local function fight(name: string, seconds: number, start: vector, player: ((Fight) -> ())?, floor: number?, seed: number?): Fight
    local f: Fight = {
        now = 0, at = vector.zero, facing = vector.create(0, 0, -1), target = start, tells = {}, hits = {}, poses = {}, rings = {}, bursts = 0,
        walk = nil, dash = nil, blocked = false, hurt = true, mends = {},
    }
    local state = (seed or 7) * 7919 % 2147483647
    local body = {
        chase = function(_: string, to: vector, speed: number) f.walk = { to = to, speed = speed } end,
        halt = function() f.walk = nil f.dash = nil end,
        face = function(_: string, direction: vector) f.facing = direction end,
        pose = function(_: string, pose: string) table.insert(f.poses, { id = pose, at = f.now }) end,
        lunge = function(_: string, direction: vector, distance: number, duration: number)
            f.dash = { step = direction * (distance / duration), till = f.now + duration }
        end,
        ring = function(_: string, ring: any) f.ring = ring if ring then table.insert(f.rings, ring) end end,
        burst = function() f.bursts += 1 end,
        isPathClear = function() return not f.blocked end,
        hasFloor = function() return true end, hasRoom = function() return true end,
    }
    f.senses = {
        body = body, target = start, velocity = vector.zero, awake = true, pressure = { chain = 0, lead = 0, flank = 0, together = 9 },
        random = function(low: number, high: number): number
            state = state * 48271 % 2147483647
            return low + (high - low) * (state / 2147483647)
        end,
        canTell = function() return f.refuse ~= true end,
        isHurt = function(): boolean return f.hurt end,
        mend = function(_: string, radius: number, share: number)
            table.insert(f.mends, { at = f.now, radius = radius, share = share })
        end,
        tell = function(_: string, id: string, duration: number, center: vector?)
            table.insert(f.tells, { id = id, at = f.now, duration = duration, center = center, from = f.at, facing = f.facing })
        end,
        hit = function(_: string, amount: number, canParry: boolean)
            table.insert(f.hits, { at = f.now, amount = amount, canParry = canParry, tell = f.tells[#f.tells], target = f.target, from = f.at })
        end,
    }
    f.kind = Fighter.kind(name)
    f.brain = f.kind.new("e1", f.senses, 0, floor or 6)
    f.run = function(more: number, moves: ((Fight) -> ())?)
        for _ = 1, math.round(more / FRAME) do
            f.now += FRAME
            local before: any = f.target
            if moves then
                moves(f)
            end
            f.senses.target = f.target
            f.senses.velocity = if f.target and before then ((f.target :: any) - before) / FRAME else vector.zero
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
    f.run(seconds, player)
    return f
end
local function each(body: (string, any) -> ())
    for name, info in Depths do
        body(name, info)
    end
end
local function moveOf(info: any, id: string): any
    for _, move in info.moves do
        if move.id == id then
            return move
        end
    end
    return nil
end

local names = 0
each(function(name, info)
    names += 1
    local ids: { [string]: boolean } = {}
    check(#info.moves >= 2, `{name} needs two attacks or more`)
    for _, move in info.moves do
        check(string.sub(move.id, 1, #info.prefix) == info.prefix and not ids[move.id], `{move.id}: its own name`)
        ids[move.id] = true
        -- Joshua's fights: 0.55 s is the shortest warning so far. A second blow may come sooner, never under 0.4 s.
        check(move.windup >= (if move.follows then 0.4 else 0.55), `{move.id} warns for {move.windup} s`)
        check(move.follow == nil or moveOf(info, move.follow) ~= nil, `{move.id} is followed by nothing`)
        check(if move.shape == "Mend" or move.shape == "Guard" then move.damage == 0 else move.damage >= 8 and move.damage <= 26, `{move.id} deals {move.damage}`)
        -- Somebody in the middle can walk out in the time there is, or parry it.
        local time = move.windup + (move.hold or 0)
        if move.shape == "Ring" then
            check(move.radius <= RUN * time, `nobody gets out of {move.id}`)
        end
    end
end)
check(names == 21, `{names} enemies, not 21`)

each(function(name, info)
    -- Somebody who stands still, near and far.
    local used: { [string]: boolean } = {}
    for seed, far in { 4, 12, 24, 7 } do
        local f = fight(name, 40, vector.create(0, 0, -far), nil, 6, seed)
        check(#f.hits > 0, `{name} never hits somebody who stands still {far} studs away`)
        local last: any = nil
        for _, tell in f.tells do
            local move = moveOf(info, tell.id)
            if move then
                used[tell.id] = true
                check(last == nil or tell.at >= last.at + last.duration - 1e-6, `{name}: {tell.id} warns during {last and last.id}`)
                last = tell
            end
        end
        for _, hit in f.hits do
            local move = moveOf(info, hit.tell.id)
            check(move ~= nil, `{name} hits without a warning`)
            check(hit.at >= hit.tell.at + move.windup - 1e-6, `{hit.tell.id} hits {hit.at - hit.tell.at} s after its warning`)
            check(hit.canParry == (move.shape ~= "Ring"), `{hit.tell.id}: only what lies on the floor cannot be parried`)
        end
        -- One blow for each warning at most.
        check(#f.hits <= #f.tells, `{name}: {#f.hits} hits`)
    end
    -- With its back to a wall it uses what it has for close by.
    local cornered = fight(name, 0, vector.create(0, 0, -4))
    cornered.blocked = true
    cornered.run(30)
    for _, tell in cornered.tells do
        used[tell.id] = true
    end
    -- And its answer, when somebody hits it while it waits for that.
    for _, move in info.moves do
        if move.shape == "Guard" then
            local f = fight(name, 0, vector.create(0, 0, -5))
            Fighter.begin(f.brain, f.senses, { position = f.at, facing = f.facing }, 0, move)
            f.run(0.3)
            f.kind.damaged(f.brain, 1)
            f.run(0.1)
            used[f.tells[#f.tells].id] = true
        end
    end
    for _, move in info.moves do
        check(used[move.id] == true, `{name} never uses {move.id}`)
    end
end)

each(function(name, info)
    -- Every blow hits where its shape is and nowhere else.
    for _, move in info.moves do
        local f = fight(name, 0, vector.create(0, 0, -5))
        Fighter.begin(f.brain, f.senses, { position = f.at, facing = f.facing }, 0, move)
        local aside = if move.shape == "Ring" or move.shape == "Circle" then vector.create(0, 0, move.radius + 6)
            else vector.create(0, 0, 9)
        f.run(move.windup + (move.hold or 0) + 0.3, function(now)
            now.target = aside
        end)
        check(#f.hits == 0 or f.hits[1].tell.id ~= move.id, `{move.id} hits somebody who left`)
    end
    -- A stagger ends the attack, also the ring on the floor.
    local f = fight(name, 0, vector.create(0, 0, -5))
    if info.staggers then
        for _, move in info.moves do
            Fighter.begin(f.brain, f.senses, { position = f.at, facing = f.facing }, f.now, move)
            f.run(move.windup / 2)
            local before = #f.hits
            check(f.kind.stagger(f.brain, f.senses.body, 1.2, f.now) == true, `{name} can be staggered`)
            f.run(1.1)
            check(#f.hits == before and f.ring == nil, `{move.id} goes on after a stagger`)
        end
    else
        check(f.kind.stagger(f.brain, f.senses.body, 1.2, 0) == false, `{name} cannot be staggered`)
    end
    -- Refused by the others, it waits. Without a player it stands.
    f = fight(name, 0, vector.create(0, 0, -5))
    f.refuse = true
    f.run(6)
    check(#f.tells == 0 and #f.hits == 0, `{name} attacks out of turn`)
    f = fight(name, 0, vector.create(0, 0, -5))
    f.target = nil
    f.run(4)
    check(#f.hits == 0 and f.walk == nil, `{name} walks after nobody`)
    -- Higher floors hurt more, and it is the same fight every time.
    check(f.kind.maxHealth(10) > f.kind.maxHealth(6), `{name} has more health higher up`)
    local low, high = fight(name, 20, vector.create(0, 0, -4), nil, 6), fight(name, 20, vector.create(0, 0, -4), nil, 10)
    check(high.hits[1].amount > low.hits[1].amount, `{name} hurts more higher up`)
    local again = fight(name, 20, vector.create(0, 0, -4), nil, 6)
    check(#again.tells == #low.tells and #again.hits == #low.hits, `{name} fights differently with the same seed`)
end)

-- What makes each one itself --
do
    -- The hound never stands still in front of you: between its attacks it goes around.
    local f = fight("CinderHound", 0, vector.create(0, 0, -8))
    local around: number, last: number? = 0, nil
    f.run(20, function(now: any)
        local way: any = (now.at :: any) - (now.target :: any)
        local angle: number = math.atan2(way.x, way.z)
        if last then
            around += math.abs((angle - last + math.pi) % (2 * math.pi) - math.pi)
        end
        last = angle
    end)
    check(around > math.pi, `the hound went around by {math.deg(around)} degrees`)
end
for _, name in { "BrazierAcolyte", "AshBellCantor", "SlagSower", "CinderScribe", "ChoirMender" } do
    -- These keep away from you.
    local f = fight(name, 0, vector.create(0, 0, -5))
    f.run(12)
    local far = vector.magnitude(f.at - f.target)
    check(far > 8, `{name} stays {far} studs away`)
    -- With a wall behind it, it fights where it is.
    f = fight(name, 0, vector.create(0, 0, -5))
    f.blocked = true
    f.run(15)
    check(#f.tells > 1, `{name} in a corner does nothing`)
end
do
    -- The shield holds from the front only, and not while it attacks.
    local f = fight("GrateBulwark", 0, vector.create(0, 0, -30))
    local front, behind = vector.create(0, 0, -5), vector.create(0, 0, 5)
    check(f.kind.damageTaken(f.brain, f.at, front) < 1, "the grate holds from the front")
    check(f.kind.damageTaken(f.brain, f.at, behind) == 1, "not from behind")
    check(f.kind.damageTaken(f.brain, f.at, nil) == 1, "and burning ignores it")
    Fighter.begin(f.brain, f.senses, { position = f.at, facing = f.facing }, 0, moveOf(Depths.GrateBulwark, "BulwarkSlam"))
    check(f.kind.damageTaken(f.brain, f.at, front) == 1, "it is open while it attacks")
    -- The elite swings one flail after the other.
    f = fight("IroncladFlayer", 30, vector.create(0, 0, -5))
    local pairs_ = 0
    for index, tell in f.tells do
        local move = moveOf(Depths.IroncladFlayer, tell.id)
        if move and move.follow then
            check(f.tells[index + 1] == nil or f.tells[index + 1].id == move.follow, `{tell.id} then {f.tells[index + 1] and f.tells[index + 1].id}`)
            pairs_ += 1
        end
    end
    check(pairs_ > 0, "the flails come in pairs")
    -- The Scribe writes three rings in a row, the last one the widest.
    f = fight("CinderScribe", 30, vector.create(0, 0, -12))
    local verses = 0
    for index, tell in f.tells do
        if tell.id == "ScribeVerse" and f.tells[index + 2] then
            check(f.tells[index + 1].id == "ScribeVerseAgain" and f.tells[index + 2].id == "ScribeVerseLast", "a verse breaks off")
            verses += 1
        end
    end
    check(verses > 0 and f.rings[3].radius > f.rings[1].radius, "it writes no verse")
    -- The Phalanx turns its two shields faster than the Bulwark its grate, but more gets through them.
    local wall, grate = Depths.RelicPhalanx.shield, Depths.GrateBulwark.shield
    check(wall.share > grate.share and wall.turn > grate.turn and wall.arcDegrees > grate.arcDegrees, "two shields are not one grate")
    f = fight("RelicPhalanx", 0, vector.create(0, 0, -30))
    check(f.kind.damageTaken(f.brain, f.at, front) < 1 and f.kind.damageTaken(f.brain, f.at, behind) == 1, "the shields hold from the front only")
    for far, id in { [4] = "PhalanxBash", [11] = "PhalanxThrust" } do
        f = fight("RelicPhalanx", 12, vector.create(0, 0, -far))
        check(#f.tells > 2, "it fights")
        for _, tell in f.tells do
            check(tell.id == id, `{tell.id} at {far} studs`)
        end
    end
    -- The Reaver hits twice up close and only burns the floor under somebody who stays away.
    f = fight("KilnReaver", 30, vector.create(0, 0, -5))
    local jabs = 0
    for index, tell in f.tells do
        if tell.id == "KilnJab" and f.tells[index + 1] then
            check(f.tells[index + 1].id == "KilnHook", "the hook follows the jab")
            jabs += 1
        end
    end
    check(jabs > 0, "it never jabs")
end
do
    -- The moth circles wider than the hound and dives from there.
    local f = fight("MothVesper", 25, vector.create(0, 0, -10))
    local dives = 0
    for _, tell in f.tells do
        dives += if tell.id == "MothDive" then 1 else 0
    end
    check(Depths.MothVesper.prowl > Depths.CinderHound.prowl and dives > 1, "the moth does not dive")
end
do
    -- The Mender heals when somebody is hurt, three times and no more. Nobody hurt, nobody healed.
    local f = fight("ChoirMender", 60, vector.create(0, 0, -20))
    check(#f.mends == 3, `it healed {#f.mends} times`)
    check(f.mends[2].at - f.mends[1].at >= 6, "it heals without a break")
    check(f.mends[1].share <= 0.3, "it heals too much")
    for _, tell in f.tells do
        for _, hit in f.hits do
            check(tell.id ~= "MenderMend" or hit.tell.id ~= "MenderMend", "healing hurts the player")
        end
    end
    f = fight("ChoirMender", 0, vector.create(0, 0, -20))
    f.hurt = false
    f.run(20)
    check(#f.mends == 0 and #f.hits > 0, "it sings to the healthy")
    -- A stagger stops it. That is the answer to it.
    f = fight("ChoirMender", 0, vector.create(0, 0, -5))
    local mend = moveOf(Depths.ChoirMender, "MenderMend")
    check(mend.windup >= 1.2, "nobody gets there in time")
    Fighter.begin(f.brain, f.senses, { position = f.at, facing = f.facing }, 0, mend)
    f.run(mend.windup * 0.8)
    f.kind.stagger(f.brain, f.senses.body, 1.2, f.now)
    f.run(1)
    check(#f.mends == 0, "it heals after a stagger")
    -- The Warden's censer goes out and comes back.
    f = fight("CenserWarden", 30, vector.create(0, 0, -11))
    local casts = 0
    for index, tell in f.tells do
        if tell.id == "CenserCast" and f.tells[index + 1] then
            check(f.tells[index + 1].id == "CenserDrag", "the censer stays away")
            casts += 1
        end
    end
    check(casts > 0, "it never throws its censer")
    f = fight("CenserWarden", 30, vector.create(0, 0, -4))
    local closeBy: { [string]: number } = {}
    for _, tell in f.tells do
        closeBy[tell.id] = (closeBy[tell.id] or 0) + 1
    end
    check((closeBy.CenserSwing or 0) > 1 and (closeBy.CenserCast or 0) > 1, "it does one thing only when you stand close")
    -- Those that burn the floor from afar walk most of the time, or nobody ever fights them.
    for _, name in { "KilnReaver", "FurnacePrecentor" } do
        f = fight(name, 20, vector.create(0, 0, -60), function(now)
            now.target = now.at + vector.create(0, 0, -20)
        end)
        f.senses.awake = true
        check(#f.tells >= 2 and #f.tells <= 4, `{name} attacks {#f.tells} times in 20 s from afar`)
    end
    -- The Precentor is the hardest of them, and its crozier swings both ways.
    for name, info in Depths do
        check(name == "FurnacePrecentor" or info.maxHealth <= Depths.FurnacePrecentor.maxHealth, `{name} has more health`)
    end
    check(moveOf(Depths.FurnacePrecentor, "PrecentorSweep").follow == "PrecentorReturn", "it swings once")
end
do
    -- The Duelist holds up its blade. Hit into it, and little gets through and it answers. Leave it alone, and it does nothing.
    local guard = moveOf(Depths.MirrorDuelist, "DuelistGuard")
    local function guarding(): Fight
        local f = fight("MirrorDuelist", 0, vector.create(0, 0, -5))
        Fighter.begin(f.brain, f.senses, { position = f.at, facing = f.facing }, 0, guard)
        f.run(0.4)
        return f
    end
    local front, behind = vector.create(0, 0, -5), vector.create(0, 0, 5)
    local f = guarding()
    check(f.kind.damageTaken(f.brain, f.at, front) <= 0.35, "its blade stops little")
    check(f.kind.damageTaken(f.brain, f.at, behind) == 1, "it guards its back")
    f.kind.damaged(f.brain, 50)
    f.run(1)
    check(#f.tells == 2 and f.tells[2].id == "DuelistRiposte" and #f.hits == 1, "it does not answer a hit")
    check(f.hits[1].at - f.tells[2].at >= 0.4 and f.hits[1].canParry, "nobody can parry the answer")
    f = guarding()
    f.run(guard.windup)
    check(#f.tells == 1 and #f.hits == 0, "it strikes at somebody who waits")
    check(f.kind.damageTaken(f.brain, f.at, front) == 1, "it is open after its guard")
    -- Hit at any other time, it does not answer.
    f = fight("MirrorDuelist", 0, vector.create(0, 0, -5))
    f.kind.damaged(f.brain, 50)
    f.run(0.3)
    check(#f.tells == 0, "it answers without a guard")
    -- A skill that staggers goes through.
    f = guarding()
    f.kind.damaged(f.brain, 50)
    f.kind.stagger(f.brain, f.senses.body, 1.2, f.now)
    f.run(1)
    check(#f.tells == 1, "it answers from a stagger")

    -- The Veil runs through you and strikes from the other side.
    f = fight("CrimsonVeil", 0, vector.create(0, 0, -8))
    Fighter.begin(f.brain, f.senses, { position = f.at, facing = f.facing }, 0, moveOf(Depths.CrimsonVeil, "VeilPass"))
    f.run(1.3)
    check(f.at.z < -10, "it stops in front of you")
    check(f.tells[2].id == "VeilBackstab" and f.facing.z > 0.9, "it does not turn around")
    -- However near they were when they began, the second blow reaches you.
    for name, second in { CrimsonVeil = "VeilBackstab", MirrorDuelist = "DuelistFlick" } :: { [string]: string } do
        for _, far in { 4, 6, 8, 10 } do
            f = fight(name, 30, vector.create(0, 0, -far))
            local tried, landed = 0, 0
            for _, tell in f.tells do
                tried += if tell.id == second then 1 else 0
            end
            for _, hit in f.hits do
                landed += if hit.tell.id == second then 1 else 0
            end
            check(tried > 0 and landed >= tried - 1, `from {far} studs {landed} of {tried} {second} reach somebody who stands still`)
        end
    end
    -- Somebody who stays close to the Lancer gets to see all it can do up close.
    f = fight("ShardLancer", 30, vector.create(0, 0, -5), function(now)
        now.target = now.at + vector.create(0, 0, -3)
    end)
    local close: { [string]: number } = {}
    for _, tell in f.tells do
        close[tell.id] = (close[tell.id] or 0) + 1
    end
    check((close.LancerHalo or 0) >= 2 and (close.LancerPierce or 0) >= 2, "the Lancer does one thing only up close")
    -- The Lancer comes back the way it went.
    f = fight("ShardLancer", 0, vector.create(0, 0, -12))
    Fighter.begin(f.brain, f.senses, { position = f.at, facing = f.facing }, 0, moveOf(Depths.ShardLancer, "LancerCharge"))
    f.run(2.6)
    check(f.tells[2].id == "LancerReturn" and #f.hits == 2, "it charges once")
    -- What the Shatterer breaks flies much farther than its maul.
    local crush, shards = moveOf(Depths.PaneShatterer, "PaneCrush"), moveOf(Depths.PaneShatterer, "PaneShards")
    check(crush.follow == "PaneShards" and shards.reach >= crush.reach * 1.5 and shards.damage < crush.damage, "the shards")
end
do
    -- The Aegis breaks light: one thin ray that reaches far, then a wide spread that does not.
    local beam, split = moveOf(Depths.PrismAegis, "AegisBeam"), moveOf(Depths.PrismAegis, "AegisSplit")
    check(beam.follow == "AegisSplit" and beam.reach > split.reach and beam.arcDegrees * 4 < split.arcDegrees, "one ray, then many")
    local f = fight("PrismAegis", 0, vector.create(0, 0, -30))
    local front, behind = vector.create(0, 0, -5), vector.create(0, 0, 5)
    check(f.kind.damageTaken(f.brain, f.at, front) <= 0.35 and f.kind.damageTaken(f.brain, f.at, behind) == 1, "its shield holds from the front only")
    Fighter.begin(f.brain, f.senses, { position = f.at, facing = f.facing }, 0, beam)
    check(f.kind.damageTaken(f.brain, f.at, front) == 1, "it is open while it attacks")

    -- Whatever the Echo Cantor does comes back once, weaker. Its second ring goes where you ran.
    for _, move in Depths.EchoCantor.moves do
        if not move.follows then
            local echo = moveOf(Depths.EchoCantor, move.follow)
            check(echo.shape == move.shape and echo.damage < move.damage and echo.radius > move.radius, move.id .. " has no echo")
        end
    end
    f = fight("EchoCantor", 0, vector.create(0, 0, -16))
    Fighter.begin(f.brain, f.senses, { position = f.at, facing = f.facing }, 0, moveOf(Depths.EchoCantor, "EchoNote"))
    f.target = vector.create(12, 0, -16)
    f.run(2.4)
    check(#f.tells == 2 and f.tells[2].id == "EchoAnswer" and f.tells[2].at - f.tells[1].at < 1.7, "the echo comes at once")
    check(vector.magnitude(f.tells[2].center - f.target) < 3, "the echo goes where you ran")
    check(#f.hits == 1 and f.hits[1].tell.id == "EchoAnswer", "you can outrun the first ring, and the echo finds you if you stop")

    -- The Tribune is the elite of the Abyss, and has something for every distance.
    local tribune = Depths.GlassTribune
    check(tribune.maxHealth >= 300 and not tribune.staggers and moveOf(tribune, "TribuneSweep").follow == "TribuneThrust", "the elite")
    for _, far in { 3, 10, 16, 22 } do
        local ways = 0
        for _, move in tribune.moves do
            ways += if not move.follows and far >= move.minRange and far <= move.maxRange then 1 else 0
        end
        check(ways >= 1 and (far > 12 or ways >= 2), `the Tribune has {ways} attacks at {far} studs`)
    end
end
-- A shield follows the player only so fast. Whoever runs around it gets a moment to strike, from either side.
do
    local carriers = 0
    each(function(name, info)
        if not info.shield then
            return
        end
        carriers += 1
        for _, side in { -1, 1 } do
            local f = fight(name, 0, vector.create(0, 0, -3.5))
            f.refuse = true
            f.run(0.5)
            local angle = math.rad(170) * side
            f.target = f.at + vector.create(math.sin(angle), 0, -math.cos(angle)) * 3.5
            local needs = (170 - info.shield.arcDegrees / 2) / info.shield.turn
            f.run(needs - 0.1)
            check(f.kind.damageTaken(f.brain, f.at, f.target) == 1, `{name} is open from behind for {needs} s`)
            f.run(0.2)
            check(f.kind.damageTaken(f.brain, f.at, f.target) == info.shield.share, `then {name} has turned its shield`)
        end
    end)
    check(carriers == 3, `{carriers} carry a shield`)
end

-- Between two attacks some go around the player, and turn back where there is a wall or no floor.
do
    for _, closed in { "none", "isPathClear", "hasFloor" } do
        local f = fight("CinderHound", 0, vector.create(0, 0, -12))
        if closed ~= "none" then
            f.senses.body[closed] = function() return false end
        end
        local walks, sides = 0, {}
        f.run(40, function()
            if f.brain.stage == "Waiting" and f.brain.stageEndsAt > f.now + FRAME and f.walk then
                walks += 1
            end
            sides[f.brain.side] = true
        end)
        if closed == "none" then
            check(walks > 60, `it goes around: {walks}`)
        else
            check(sides[1] and sides[-1], `it tries the other way without {closed}`)
            check(walks <= 40, `it does not walk into it without {closed}: {walks}`)
        end
    end
end

-- The others keep their blows apart by when each lands. A dash lands on its way.
do
    local told: { [string]: number } = {}
    local f = fight("CinderHound", 0, vector.create(0, 0, -12))
    f.senses.canTell = function(id: string, _: string, landsIn: number)
        told[id] = landsIn
        return true
    end
    f.run(40)
    local lines = 0
    for id, landsIn in told do
        local move = moveOf(Depths.CinderHound, id)
        check(math.abs(landsIn - move.windup - (if move.shape == "Line" then move.duration / 2 else 0)) < 1e-6, `{id} lands after {landsIn}`)
        lines += if move.shape == "Line" then 1 else 0
    end
    check(lines > 0, "a dash was among them")
end
print(`Fighter checks passed ({count})`)
