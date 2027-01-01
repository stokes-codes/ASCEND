--!strict
-- What makes a boss more than a big enemy: it rises first, parries bring it down, and every break is a trial of its own.
local Bosses = require("../src/server/Enemies/BossTuning") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local Sentinel = require("../src/server/Enemies/FutureTuning").HollowSentinel :: any

local FRAME = 1 / 30
local function check(passed: boolean, label: string)
    if not passed then
        error(label, 2)
    end
end

local function fight(name: string, start: vector, strength: number?): any
    local f: any = { now = 0, at = vector.zero, facing = vector.create(0, 0, -1), hits = {}, poses = {}, tells = {}, shown = {}, called = {}, alive = 0 }
    local state = 7919
    f.senses = {
        body = {
            chase = function() end, halt = function() end, face = function(_: string, way: vector) f.facing = way end,
            pose = function(_: string, pose: string) table.insert(f.poses, pose) end, lunge = function() end,
            ring = function(_: string, ring: any) f.ring = ring end, moveRing = function() end, scar = function() end, order = function() end,
            warp = function(_: string, to: vector) f.at = to end, shades = function(_: string, shades: any) f.shades = shades end,
            drop = function() end, burst = function() end, show = function(_: string, what: string, value: any) f.shown[what] = value end,
            isPathClear = function() return true end, hasFloor = function() return true end, hasRoom = function() return true end,
        },
        target = start, velocity = vector.zero, awake = true, pressure = { chain = 0, lead = 0, flank = 0, together = 9 },
        random = function(low: number, high: number): number
            state = state * 48271 % 2147483647
            return low + (high - low) * (state / 2147483647)
        end,
        canTell = function() return true end, isHurt = function() return false end, hasFriend = function() return false end,
        strengthOf = function() return strength or 1 end,
        summon = function(_: string, kind: string, count: number)
            table.insert(f.called, kind)
            f.alive += count
        end,
        helpersOf = function() return f.alive end,
        tell = function(_: string, id: string) table.insert(f.tells, id) end,
        hit = function(_: string, amount: number) table.insert(f.hits, amount) end,
    }
    f.kind = Kinds[name]
    f.brain = f.kind.new("boss", f.senses, 0, 1)
    f.health = f.kind.maxHealth(1)
    f.full = f.health
    f.run = function(seconds: number, each: (() -> boolean?)?): boolean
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
    f.taken = function(): number return f.kind.damageTaken(f.brain, f.at, f.senses.target) end
    f.strike = function(amount: number): number
        local share = f.taken()
        f.health = math.max(1, f.health - amount * share)
        f.kind.damaged(f.brain, f.health)
        return share
    end
    f.last = function(): string return f.poses[#f.poses] end
    -- Its next break.
    f.breaks = function()
        local phase = f.kind.phase and f.kind.phase(f.brain) or f.brain.phase
        local at = (if name == "HollowSentinel" then Sentinel.phaseAt else Bosses[name].phases)[phase]
        f.health = f.full * (at - 0.005)
        f.kind.damaged(f.brain, f.health)
        f.run(FRAME * 2)
    end
    return f
end

local PREFIX = { HollowSentinel = "Sentinel", Cinderlock = "Forge", Glasscrown = "Mirror", Riftmason = "Rift", Uncrowned = "Crown" }
local FAR = vector.create(0, 0, -12)
local words: { [string]: boolean } = {}

for name, prefix in PREFIX do
    -- It rises. Nothing hurts it and it hurts nobody, whatever stands beside it.
    local f = fight(name, vector.create(0, 0, -5))
    check(f.last() == prefix .. "Rise", `{name} begins with {f.last()}`)
    f.run(4.9, function(): boolean?
        check(f.strike(50) == 0, `{name} is hurt while it rises`)
        return nil
    end)
    check(#f.tells == 0 and #f.hits == 0 and f.health == f.full, `{name} fights while it rises`)
    f.run(0.3)
    check(f.taken() > 0, `{name} never stands`)

    -- Parries bring it down, and it takes more there than ever while it fights. Then it gets up again.
    local parries = 0
    while f.last() ~= prefix .. "Down" and parries < 12 do
        parries += 1
        check(f.kind.stagger(f.brain, f.senses.body, 0.8, f.now) == false, "a parry alone never stops it")
        f.run(0.5)
    end
    check(parries >= 4 and parries <= 7, `{name} falls after {parries} parries`)
    check(f.taken() >= 1.5, `{name} lets {f.taken()} through on the floor`)
    local since, hits = f.now, #f.hits
    f.run(9, function(): boolean? return f.last() ~= prefix .. "Down" end)
    check(f.now - since >= 2.3 and f.now - since < 5, `{name} lies there for {f.now - since} s`)
    check(#f.hits == hits, `{name} hits from the floor`)
    check((f.shown.Poise or 0) < 0.3, "the bar starts again")

    -- Who never parries gets there with blows, later. A team needs more of both.
    local slow = fight(name, FAR)
    slow.run(5.1)
    for _ = 1, 3 do slow.strike(slow.full * 0.1) slow.run(0.1) end
    check(slow.shown.Poise > 0.2 and slow.shown.Poise < 0.8, `{name}: blows fill {slow.shown.Poise}`)
    local pair = fight(name, FAR, 2)
    pair.run(5.1)
    for _ = 1, parries do pair.kind.stagger(pair.brain, pair.senses.body, 0.8, pair.now) pair.run(0.5) end
    check(pair.last() ~= prefix .. "Down" and pair.shown.Poise > 0.4, `{name} falls as soon for two`)

    -- Each break is a trial. It is announced, nothing hurts the boss for as long, and it always ends.
    local boss = fight(name, FAR)
    boss.run(5.1)
    for number = 1, 2 do
        boss.breaks()
        local word = boss.shown.Trial
        check(type(word) == "string", `{name}: break {number} is no trial`)
        words[word] = true
        local began = boss.now
        boss.run(60, function(): boolean?
            -- Everybody does nothing: the helpers live, and nobody finds the real one.
            check(boss.shown.Trial == nil or boss.taken() == 0, `{name} can be hurt in a trial`)
            return boss.shown.Trial == nil
        end)
        check(boss.now - began > 4 and boss.now - began < 32, `{name}: trial {number} lasts {boss.now - began} s`)
        check((boss.last() == prefix .. "Down") == (word == "Endure"), `{name}: {word} ends in {boss.last()}`)
        boss.run(6)
        boss.alive = 0
    end

    -- What was asked brings it down at once.
    local good = fight(name, FAR)
    good.run(5.1)
    for number = 1, 2 do
        good.breaks()
        local word = good.shown.Trial
        good.run(40, function(): boolean?
            if word == "Helpers" and good.now > 8 then
                good.alive = 0
            elseif word == "Find" and good.shades then
                good.strike(10)
            end
            return good.shown.Trial == nil
        end)
        check(good.last() == prefix .. "Down", `{name}: {word} {number} done, and it is {good.last()}`)
        good.run(6)
    end
end
check(words.Endure and words.Find and words.Helpers, "three kinds of trials")
for name, info in Bosses do
    for _, trial in info.trials do
        check(not trial.helpers or (Kinds[trial.helpers.kind] ~= nil and not Kinds[trial.helpers.kind].isBoss), `{name}: who helps`)
    end
end
-- Every pose has a body on the server, a picture on the screen and words for what is asked.
local EnemyClips = require("../src/client/Effects/EnemyClips") :: any
local StalkerPose = require("../src/server/Enemies/StalkerPose") :: any
local BossTrial = require("../src/client/UI/BossTrial") :: any
local Foes = require("../src/server/Tower/Foes") :: any
for name, prefix in PREFIX do
    local rise = EnemyClips.ENTRANCES[prefix .. "Rise"]
    local lasts = if name == "HollowSentinel" then Sentinel.rise else Bosses[name].rise
    check(rise and rise.seconds == lasts and rise.keys[#rise.keys].at == lasts, `{name}: its rise is shown for as long as it lasts`)
    check(EnemyClips.HELD[prefix .. "Down"] ~= nil, `{name}: no picture on the floor`)
    for _, pose in { "Rise", "Down" } do
        check(StalkerPose[prefix .. pose] ~= nil, `{name}: no body for {pose}`)
    end
end
for word in words do
    check(type(BossTrial.WORDS[word]) == "string", `nobody is told what {word} means`)
end
for floor, name in { [75] = "PlumblineCaster", [100] = "CrownlessScout" } do
    check(string.find(Foes.ahead(floor, floor), name) ~= nil, `{name} has to be there when it is called`)
end
print("boss trials: passed")
