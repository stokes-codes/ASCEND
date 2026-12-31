--!strict
-- AshCantor, VaultWarden and HollowSentinel with a hand-driven clock. The game spawns none of them yet.
-- Expected values come from docs/MILESTONE_1_FIVE_FLOOR.md and the telegraph brief, not from FutureTuning.
local AshCantor = require("../src/server/Enemies/AshCantor") :: any
local FloorScaling = require("../src/server/Enemies/FloorScaling") :: any
local HollowSentinel = require("../src/server/Enemies/HollowSentinel") :: any
local HollowStalker = require("../src/server/Enemies/HollowStalker") :: any
local SentinelShardling = require("../src/server/Enemies/SentinelShardling") :: any
local VaultWarden = require("../src/server/Enemies/VaultWarden") :: any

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
local function near(actual: number, expected: number, slack: number, label: string?)
    if math.abs(actual - expected) > slack then
        error(`{label or "value"}: expected {expected} within {slack}, got {actual}`, 2)
    end
end

local FRAME = 1 / 60
local function at(x: number, z: number): vector
    return vector.create(x, 0, z)
end

-- One enemy at the origin. `roll` answers every random choice as a share from 0 to 1.
local function stage(kind: any, target: vector?, options: any?): any
    local s: any = { now = 100, target = target, position = vector.zero, facing = at(0, -1), clear = true, roll = 0, floor = 1,
        tells = {}, hits = {}, bolts = {}, rings = {}, bursts = {}, summons = {}, dash = nil, speed = 0, goal = nil }
    for key, value in options or {} :: any do s[key] = value end
    local body = {
        isPathClear = function(from: vector, to: vector) return if type(s.clear) == "function" then (s.clear :: any)(from, to) else s.clear end,
        chase = function(_id: string, goal: vector, speed: number) s.goal, s.speed = goal, speed end,
        halt = function() s.goal, s.dash = nil, nil end,
        face = function(_id: string, direction: vector) s.facing = direction end,
        lunge = function(_id: string, direction: vector, distance: number, duration: number)
            s.dash = { velocity = direction * (distance / duration), endsAt = s.now + duration }
        end,
        pose = function(_id: string, pose: string) s.pose = pose end,
        bolt = function(_id: string, bolt: any) table.insert(s.bolts, bolt or "gone") end,
        hasFloor = s.hasFloor,
        ring = function(_id: string, ring: any) table.insert(s.rings, ring or "gone") end,
        burst = function(_id: string, center: vector, radius: number) table.insert(s.bursts, { center = center, radius = radius, at = s.now }) end,
    }
    local senses: any = { body = body, awake = s.awake == true,
        random = function(low: number, high: number) return low + (high - low) * s.roll end,
        canTell = function() return s.held ~= true end,
        summon = function(_id: string, kind: string, count: number) table.insert(s.summons, { kind = kind, count = count, at = s.now }) end,
        tell = function(_id: string, tellId: string, duration: number, center: vector?)
            table.insert(s.tells, { id = tellId, duration = duration, at = s.now, center = center })
        end,
        hit = function(_id: string, amount: number, canParry: boolean)
            table.insert(s.hits, { amount = amount, canParry = canParry, at = s.now })
        end }
    s.body, s.senses = body, senses
    s.enemy = kind.new("E1", senses, s.now, s.floor)
    function s.run(seconds: number, done: (() -> boolean)?)
        for _ = 1, math.round(seconds / FRAME) do
            s.now += FRAME
            if s.dash then
                -- Only the part of the frame the dash lasts, so it covers its distance and no more.
                local overshoot = math.max(s.now - s.dash.endsAt, 0)
                s.position += s.dash.velocity * math.max(FRAME - overshoot, 0)
                if overshoot > 0 then s.dash = nil end
            elseif s.goal then
                local offset = s.goal - s.position
                local length = vector.magnitude(offset)
                if length > 1e-3 then s.position += offset / length * math.min(length, s.speed * FRAME) end
            end
            senses.target = s.target
            kind.step(s.enemy, senses, { position = s.position, facing = s.facing }, s.now)
            if done and done() then return true end
        end
        return false
    end
    function s.untilTell(tellId: string, limit: number?): any
        local from = #s.tells
        local found = s.run(limit or 8, function()
            return #s.tells > from and s.tells[#s.tells].id == tellId
        end)
        equal(found, true, `saw {tellId}`)
        return s.tells[#s.tells]
    end
    senses.target = target
    -- Every other test begins when the Sentinel has got up.
    if kind == HollowSentinel and not s.kneeling then
        senses.target = nil
        s.target = nil
        s.run(5 + FRAME)
        s.target, senses.target = target, target
    end
    return s
end

-- Joshua approved this for the Stalkers: whoever moves or acts is hunted from any distance.
test("a player who moved or acted wakes a distant Cantor and Warden", function()
    for _, kind in { AshCantor, VaultWarden } do
        local asleep = stage(kind, at(0, -60))
        asleep.run(3)
        equal(asleep.goal, nil, "stays asleep")
        local awake = stage(kind, at(0, -60), { awake = true })
        equal(awake.run(3, function() return awake.goal ~= nil end), true, "hunts")
    end
end)

test("a hymn ring shows where and when it bursts, and goes with the burst", function()
    local s = stage(AshCantor, at(0, -22), { roll = 0 })
    local tell = s.untilTell("CantorHymn")
    equal(#s.rings, 1, "rings")
    equal(s.rings[1].center, at(0, -22), "center")
    equal(s.rings[1].radius, 8, "radius")
    near(s.rings[1].duration, 1.35, 1e-6, "until the burst")
    s.run(1.30)
    equal(#s.rings, 1, "still there before the burst")
    s.run(0.10)
    equal(s.rings[2], "gone")
    equal(#s.bursts, 1, "bursts")
    equal(s.bursts[1].radius, 8)
    near(s.bursts[1].at - tell.at, 1.35, 0.04, "burst time")
end)

test("a stagger takes away a ring that is still being sung, not one that was released", function()
    for _, released in { false, true } do
        local s = stage(AshCantor, at(0, -22), { roll = 0 })
        s.untilTell("CantorHymn")
        s.run(if released then 1.1 else 0.5)
        AshCantor.stagger(s.enemy, s.body, 0.8, s.now)
        equal(s.rings[2], if released then nil else "gone", `released {released}`)
        s.run(0.5)
        equal(#s.bursts, if released then 1 else 0, `bursts, released {released}`)
    end
end)

test("ground attacks show their burst at their full size", function()
    local warden = stage(VaultWarden, at(0, -5), { roll = 0 })
    warden.untilTell("WardenSlam")
    warden.run(1)
    equal(#warden.bursts, 1, "slam")
    equal(warden.bursts[1].radius, 10)
    local sentinel = stage(HollowSentinel, at(0, -13), { roll = 0 })
    sentinel.untilTell("SentinelPulse")
    sentinel.run(1.2)
    equal(#sentinel.bursts, 1, "pulse")
    equal(sentinel.bursts[1].radius, 14)
end)

test("a glyph shows its ring and burst, and a kneel takes it away", function()
    for _, kneels in { false, true } do
        local s = stage(HollowSentinel, at(0, -20))
        HollowSentinel.setHealth(s.enemy, 500)
        s.untilTell("SentinelGlyph", 12)
        local ring = s.rings[#s.rings]
        equal(ring.radius, 10)
        near(ring.duration, 1.70, 1e-6, "until the burst")
        local bursts = #s.bursts
        if kneels then
            HollowSentinel.setHealth(s.enemy, 200)
        end
        -- A kneel lasts 1.50 s, and the next glyph may follow at once.
        s.run(if kneels then 1.45 else 1.75)
        equal(s.rings[#s.rings], "gone")
        equal(#s.bursts - bursts, if kneels then 0 else 1, `bursts, kneels {kneels}`)
    end
end)

test("floor scaling gives the documented totals", function()
    local rows = {
        { 60, 2, 67 }, { 45, 2, 50 }, { 45, 3, 56 }, { 45, 4, 61 }, { 140, 3, 174 }, { 140, 4, 190 }, { 140, 1, 140 },
    }
    for _, row in rows do equal(FloorScaling.health(row[1], row[2]), row[3], `health {row[1]} on floor {row[2]}`) end
    for _, row in { { 14, 2, 15 }, { 20, 2, 22 }, { 14, 3, 16 }, { 20, 4, 25 }, { 24, 3, 28 }, { 18, 4, 22 } } do
        equal(FloorScaling.damage(row[1], row[2]), row[3], `damage {row[1]} on floor {row[2]}`)
    end
    for _, row in { { 16, 2, 18 }, { 16, 4, 21 }, { 28, 3, 34 }, { 28, 4, 36 } } do
        equal(FloorScaling.xp(row[1], row[2]), row[3], `XP {row[1]} on floor {row[2]}`)
    end
end)

test("the Cantor and Warden have their documented health on each floor", function()
    equal(AshCantor.maxHealth(1), 45)
    equal(AshCantor.maxHealth(4), 61)
    equal(VaultWarden.maxHealth(1), 140)
    equal(VaultWarden.maxHealth(3), 174)
end)

test("a bolt has a 0.70 s wind-up, travels, and hits for 14", function()
    local s = stage(AshCantor, at(0, -22), { roll = 1 })
    local tell = s.untilTell("CantorBolt")
    equal(tell.duration, 0.70)
    s.run(3, function() return #s.hits > 0 end)
    equal(#s.hits, 1, "hits")
    equal(s.hits[1].amount, 14)
    equal(s.hits[1].canParry, true)
    assert(s.hits[1].at - tell.at > 0.70 + 0.3, "the bolt needs time to travel")
    s.run(0.5)
    equal(#s.hits, 1, "one bolt hits once")
    equal(s.bolts[#s.bolts], "gone", "the bolt is removed")
end)

-- Floor 2 has a dais 2 studs up and Floor 4 has galleries 3 studs up.
test("a bolt reaches a player standing higher or lower", function()
    for _, height in { 2, 3, -3 } do
        local s = stage(AshCantor, vector.create(0, -height, 22), { roll = 1 })
        s.untilTell("CantorBolt")
        s.run(2, function() return #s.hits > 0 end)
        equal(#s.hits, 1, `hits from {height} studs up`)
        near(s.bolts[1].direction.y, -height / math.sqrt(22 * 22 + height * height), 1e-4, "the shown bolt has the same slope")
        near(vector.magnitude(s.bolts[1].direction), 1, 1e-4, "direction length")
        equal(s.facing.y, 0, "the body stays upright")
    end
end)

test("walking sideways avoids a bolt", function()
    local s = stage(AshCantor, at(0, -22), { roll = 1 })
    s.untilTell("CantorBolt")
    s.run(2.2, function() s.target += at(16 * FRAME, 0)
    return false end)
    equal(#s.hits, 0, "hits")
end)

test("a bolt ends after 28 studs and stops at cover", function()
    local s = stage(AshCantor, at(0, -26), { roll = 1 })
    s.untilTell("CantorBolt")
    s.run(0.72)
    s.target = at(0, -40)
    s.run(3, function() return s.bolts[#s.bolts] == "gone" end)
    equal(#s.hits, 0, "past its range")
    equal(s.bolts[#s.bolts], "gone")
    local covered = stage(AshCantor, at(0, -22), { roll = 1 })
    covered.untilTell("CantorBolt")
    covered.run(0.75)
    covered.clear = false
    covered.run(1.5, function() return covered.bolts[#covered.bolts] == "gone" end)
    equal(#covered.hits, 0, "behind cover")
end)

test("a hymn marks the player's feet, holds 0.35 s, and cannot be parried", function()
    local s = stage(AshCantor, at(0, -22))
    local tell = s.untilTell("CantorHymn")
    equal(tell.duration, 1.00)
    equal(tell.center, at(0, -22), "ring at the player's feet")
    s.run(3, function() return #s.hits > 0 end)
    equal(s.hits[1].amount, 20)
    equal(s.hits[1].canParry, false)
    near(s.hits[1].at - tell.at, 1.35, 2 * FRAME, "burst time")
end)

test("the hymn ring stays put and is 8 studs wide from its middle", function()
    for _, case in { { 7.9, 1 }, { 8.1, 0 } } do
        local s = stage(AshCantor, at(0, -22))
        s.untilTell("CantorHymn")
        s.target = at(case[1], -22)
        s.run(1.4)
        equal(#s.hits, case[2], `hits {case[1]} studs out`)
    end
end)

test("no hymn follows a hymn", function()
    local s = stage(AshCantor, at(0, -22))
    s.run(20)
    local hymns = 0
    for index, tell in s.tells do
        if tell.id == "CantorHymn" then
            hymns += 1
            local before = s.tells[index - 1]
            equal(before ~= nil and before.id == "CantorHymn", false, "two hymns in a row")
        end
    end
    assert(hymns >= 2, "the run must contain several hymns")
end)

test("a hymn still bursts after a stagger", function()
    local s = stage(AshCantor, at(0, -22))
    s.untilTell("CantorHymn")
    s.run(1.1)
    s.stagger = AshCantor.stagger(s.enemy, s.body, 0.8, s.now)
    s.run(0.4)
    equal(s.stagger, true)
    equal(#s.hits, 1, "hits")
end)

test("a stagger stops a hymn that has not finished its warning", function()
    local s = stage(AshCantor, at(0, -22))
    s.untilTell("CantorHymn")
    s.run(0.5)
    AshCantor.stagger(s.enemy, s.body, 0.8, s.now)
    s.run(1.2)
    equal(#s.hits, 0, "hits")
end)

test("two seconds in melee makes the Cantor step back 10 studs", function()
    local s = stage(AshCantor, at(0, -5), { roll = 1 })
    local begun = s.now
    local tell = s.untilTell("CantorRetreat")
    equal(tell.duration, 0.40)
    assert(tell.at - begun >= 2 - FRAME, "not before 2 s")
    local from = s.position
    s.run(0.9)
    near(vector.magnitude(s.position - from), 10, 0.5, "backstep")
    assert(s.position.z > from.z, "away from the player")
end)

test("a cornered Cantor casts instead of stepping into a wall", function()
    local s = stage(AshCantor, at(0, -5), { roll = 1, clear = function(_from: vector, to: vector) return to.z <= 0.1 end })
    s.run(8)
    for _, tell in s.tells do assert(tell.id ~= "CantorRetreat", "stepped into the wall") end
    assert(#s.tells >= 2, "still fights")
end)

test("the Cantor closes in from too far and backs off from too near", function()
    local far = stage(AshCantor, at(0, -36), { roll = 1 })
    far.untilTell("CantorBolt")
    assert(vector.magnitude(far.target - far.position) <= 28, "in bolt range")
    local close = stage(AshCantor, at(0, -13), { roll = 1 })
    close.untilTell("CantorBolt")
    assert(vector.magnitude(close.target - close.position) > 14, "made room first")
end)

-- Floor 4 as proposed in #104 and #112: galleries 3 studs up, open on their inner edge at 24, Cantors at 28.
local function gallery(target: vector): any
    return stage(AshCantor, target, { roll = 1, position = at(28, 0),
        hasFloor = function(from: vector, to: vector) return math.min(from.x, to.x) >= 24 end })
end

test("a Cantor on a gallery stays up there and shoots a player in the middle of the room", function()
    local s = gallery(vector.create(0, -3, 0))
    s.run(8)
    assert(s.position.x >= 24, `walked off the gallery to {s.position.x}`)
    assert(#s.hits > 0 and s.hits[1].amount == 14, "its bolt still reaches the player")
end)

test("a Cantor on a gallery throws no bolt that would fall short", function()
    local s = gallery(vector.create(-8, -3, 0))
    s.run(8)
    assert(s.position.x >= 24, `walked off the gallery to {s.position.x}`)
    equal(#s.bolts, 0, "bolts")
    equal(#s.tells, 1, "tells")
    equal(s.tells[1].id, "CantorHymn")
end)

test("a Cantor does not step back over an edge", function()
    local s = gallery(at(36, 0))
    s.run(8)
    assert(s.position.x >= 24, `stepped off the gallery to {s.position.x}`)
    assert(#s.tells > 0, "it fights on instead")
    for _, tell in s.tells do assert(tell.id ~= "CantorRetreat", "no step back") end
end)

test("a slam has a 0.95 s wind-up and reaches 10 studs all around", function()
    for _, case in { { at(0, 9.9), 1 }, { at(0, 10.2), 0 } } do
        local s = stage(VaultWarden, at(0, -8))
        local tell = s.untilTell("WardenSlam")
        equal(tell.duration, 0.95)
        s.target = case[1]
        s.run(1.0)
        equal(#s.hits, case[2], `hits at {case[1]}`)
        if case[2] == 1 then equal(s.hits[1].amount, 24); equal(s.hits[1].canParry, true) end
    end
end)

test("a sweep has a 0.75 s wind-up, 140 degrees and 9 studs", function()
    local function point(degrees: number, reach: number): vector
        return at(math.sin(math.rad(degrees)) * reach, -math.cos(math.rad(degrees)) * reach)
    end
    for _, case in { { 69, 8.9, 1 }, { 71, 8.9, 0 }, { 0, 9.1, 0 } } do
        local s = stage(VaultWarden, at(0, -8), { roll = 1 })
        equal(s.untilTell("WardenSweep").duration, 0.75)
        s.target = point(case[1], case[2])
        s.run(0.8)
        equal(#s.hits, case[3], `hits at {case[1]} degrees, {case[2]} studs`)
        if case[3] == 1 then equal(s.hits[1].amount, 18) end
    end
end)

test("the Warden walks at 9 studs a second", function()
    local s = stage(VaultWarden, at(0, -30))
    s.run(2)
    equal(s.speed, 9)
end)

test("a struck Warden guards its front for 1.20 s after a 0.50 s raise", function()
    local s = stage(VaultWarden, at(0, -8))
    local front, behind = at(0, -5), at(0, 5)
    VaultWarden.struck(s.enemy)
    local tell = s.untilTell("WardenGuard")
    equal(tell.duration, 0.50)
    equal(VaultWarden.damageTaken(s.enemy, vector.zero, front), 1, "while raising")
    s.run(0.6)
    equal(VaultWarden.damageTaken(s.enemy, vector.zero, front), 0.40, "front")
    equal(VaultWarden.damageTaken(s.enemy, vector.zero, behind), 1, "flank")
    s.run(1.0)
    equal(VaultWarden.damageTaken(s.enemy, vector.zero, front), 0.40, "still up")
    s.run(0.2)
    equal(VaultWarden.damageTaken(s.enemy, vector.zero, front), 1, "dropped")
    equal(#s.hits, 0, "guard deals no damage")
end)

test("a Warden that is not struck never guards, and never guards twice in a row", function()
    local calm = stage(VaultWarden, at(0, -8))
    calm.run(12)
    for _, tell in calm.tells do assert(tell.id ~= "WardenGuard", "guarded without pressure") end
    local s = stage(VaultWarden, at(0, -8))
    s.run(25, function() VaultWarden.struck(s.enemy)
    return false end)
    local guards = 0
    for index, tell in s.tells do
        if tell.id == "WardenGuard" then
            guards += 1
            assert(index == 1 or s.tells[index - 1].id ~= "WardenGuard", "two guards in a row")
        end
    end
    assert(guards >= 2, "the run must contain several guards")
end)

test("a Parry cannot stagger the Warden", function()
    local s = stage(VaultWarden, at(0, -8))
    local tell = s.untilTell("WardenSlam")
    s.run(0.3)
    equal(VaultWarden.stagger(), false)
    s.run(0.7, function() return #s.hits > 0 end)
    near(s.hits[1].at - tell.at, 0.95, 2 * FRAME, "slam on time")
end)

test("later floors scale damage and keep the warnings the same length", function()
    local cantor = stage(AshCantor, at(0, -22), { floor = 4 })
    equal(cantor.untilTell("CantorHymn").duration, 1.00)
    cantor.run(1.5)
    equal(cantor.hits[1].amount, 25)
    local warden = stage(VaultWarden, at(0, -8), { floor = 3 })
    equal(warden.untilTell("WardenSlam").duration, 0.95)
    warden.run(1.0)
    equal(warden.hits[1].amount, 28)
end)

-- Runs a Sentinel whose health is already at `share`, past the kneel that starts the phase.
local function sentinel(share: number, target: vector, options: any?): any
    local s = stage(HollowSentinel, target, options)
    if share < 1 then
        HollowSentinel.setHealth(s.enemy, share * HollowSentinel.maxHealth)
        s.run(1.5)
    end
    return s
end

test("the Sentinel gets up for five seconds before it fights", function()
    for _, distance in { 8, 40 } do
        local s = stage(HollowSentinel, at(0, -distance), { kneeling = true })
        equal(s.pose, "SentinelRise")
        s.run(4.9)
        equal(s.pose, "SentinelRise", "still rising")
        equal(#s.tells, 0, "no attack")
        equal(#s.hits, 0, "no hit")
        equal(s.goal, nil, "no step")
        equal(HollowSentinel.damageTaken(s.enemy), 0, "takes nothing")
        s.run(0.15)
        equal(s.pose, "Idle", "up")
        equal(HollowSentinel.damageTaken(s.enemy), 1, "can be hurt")
        s.run(0.8)
        equal(#s.tells, 0, "a moment to breathe")
    end
end)

test("the Sentinel kneels towards the player and does not follow every step", function()
    local s = stage(HollowSentinel, at(0, 50), { kneeling = true })
    s.run(0.1)
    equal(s.facing, at(0, 1), "towards the entrance")
    s.target = at(20, 50)
    s.run(1)
    equal(s.facing, at(0, 1), "keeps still")
    -- The body can be there before the player is.
    s.target = at(0, -50)
    s.run(1)
    equal(s.facing, at(0, -1), "the player arrived somewhere else")
end)

test("the Sentinel has 900 health and starts in phase 1", function()
    equal(HollowSentinel.maxHealth, 900)
    equal(HollowSentinel.phase(sentinel(1, at(0, -8)).enemy), 1)
end)

test("phase 1 only cleaves and pulses, and rests 0.90 s after each", function()
    local s = sentinel(1, at(0, -8))
    s.run(20, function()
        s.roll = 1 - s.roll
        return false
    end)
    local seen: { [string]: number } = {}
    for _, tell in s.tells do
        seen[tell.id] = tell.duration
    end
    equal(seen.SentinelCleave, 0.80)
    equal(seen.SentinelPulse, 1.10)
    equal(seen.SentinelRecover, 0.90)
    equal(seen.SentinelGlyph, nil)
    equal(seen.SentinelRush, nil)
end)

test("a cleave covers 120 degrees and 12 studs for 20", function()
    for _, case in { { 59, 11.9, 1 }, { 61, 11.9, 0 }, { 0, 12.1, 0 } } do
        local s = sentinel(1, at(0, -8))
        s.untilTell("SentinelCleave")
        s.target = at(math.sin(math.rad(case[1])) * case[2], -math.cos(math.rad(case[1])) * case[2])
        s.run(0.85)
        equal(#s.hits, case[3], `hits at {case[1]} degrees, {case[2]} studs`)
        if case[3] == 1 then
            equal(s.hits[1].amount, 20)
        end
    end
end)

test("a pulse reaches 14 studs on every side for 22", function()
    for _, case in { { 13.9, 1 }, { 14.1, 0 } } do
        local s = sentinel(1, at(0, -8), { roll = 0.999 })
        s.untilTell("SentinelPulse")
        s.target = at(0, case[1])
        s.run(1.15)
        equal(#s.hits, case[2], `hits {case[1]} studs behind it`)
        if case[2] == 1 then
            equal(s.hits[1].amount, 22)
        end
    end
end)

test("health thresholds start a 1.50 s kneel that takes and deals no damage", function()
    local s = stage(HollowSentinel, at(0, -8))
    s.untilTell("SentinelCleave")
    HollowSentinel.setHealth(s.enemy, 0.66 * 900 + 1)
    equal(HollowSentinel.phase(s.enemy), 1, "just above 66%")
    HollowSentinel.setHealth(s.enemy, 0.66 * 900)
    local tells = #s.tells
    s.run(1.45)
    equal(HollowSentinel.phase(s.enemy), 2)
    equal(HollowSentinel.damageTaken(s.enemy), 0, "invulnerable")
    equal(#s.summons, 1, "calls its shardlings")
    equal(s.summons[1].kind, "SentinelShardling")
    equal(s.summons[1].count, 2)
    equal(#s.hits, 0, "the cleave was dropped")
    equal(#s.tells, tells, "no tell while kneeling")
    s.run(0.1)
    equal(HollowSentinel.damageTaken(s.enemy), 1, "up again")
end)

test("one huge hit cannot skip phase 2", function()
    local s = stage(HollowSentinel, at(0, -8))
    HollowSentinel.setHealth(s.enemy, 100)
    s.run(0.1)
    equal(HollowSentinel.phase(s.enemy), 2)
    s.run(1.6)
    equal(HollowSentinel.phase(s.enemy), 3, "then phase 3")
    equal(HollowSentinel.damageTaken(s.enemy), 0, "with its own kneel")
end)

test("a glyph marks the player's feet and bursts 0.50 s after its warning", function()
    for _, case in { { 9.9, 1 }, { 10.1, 0 } } do
        local s = sentinel(0.5, at(0, -20), { roll = 0.999 })
        local tell = s.untilTell("SentinelGlyph")
        equal(tell.duration, 1.20)
        equal(tell.center, at(0, -20))
        s.target = at(case[1], -20)
        s.run(1.75)
        equal(#s.hits, case[2], `hits {case[1]} studs out`)
        if case[2] == 1 then
            equal(s.hits[1].amount, 24)
            equal(s.hits[1].canParry, false)
            near(s.hits[1].at - tell.at, 1.70, 2 * FRAME, "burst time")
        end
    end
end)

test("phase 2 rests 0.65 s and phase 3 cleaves after 0.60 s", function()
    local two = sentinel(0.5, at(0, -8))
    equal(two.untilTell("SentinelCleave").duration, 0.80)
    equal(two.untilTell("SentinelRecover").duration, 0.65)
    local three = stage(HollowSentinel, at(0, -8))
    HollowSentinel.setHealth(three.enemy, 200)
    equal(three.untilTell("SentinelCleave", 12).duration, 0.60)
end)

test("a phase 3 rush covers 18 studs, hits once for 26, then rests 1.10 s", function()
    local s = stage(HollowSentinel, at(0, -16), { roll = 0.999 })
    HollowSentinel.setHealth(s.enemy, 200)
    local tell = s.untilTell("SentinelRush", 12)
    equal(tell.duration, 0.70)
    local from = s.position
    local rest = s.untilTell("SentinelRecover")
    equal(rest.duration, 1.10)
    near(vector.magnitude(s.position - from), 18, 0.5, "distance")
    equal(#s.hits, 1, "hits")
    equal(s.hits[1].amount, 26)
end)

test("stepping aside avoids the rush", function()
    local s = stage(HollowSentinel, at(0, -16), { roll = 0.999 })
    HollowSentinel.setHealth(s.enemy, 200)
    s.untilTell("SentinelRush", 12)
    s.target = s.target + at(8, 0)
    s.untilTell("SentinelRecover")
    equal(#s.hits, 0, "hits")
end)

test("no player means no tells, and a blocked tell slot waits", function()
    for _, kind in { AshCantor, VaultWarden, HollowSentinel } do
        local alone = stage(kind, nil)
        alone.run(5)
        equal(#alone.tells, 0, "tells without a player")
        local held = stage(kind, at(0, -8), { held = true })
        held.run(5)
        equal(#held.tells, 0, "tells while another enemy holds the slot")
    end
end)

test("a long frame never skips a warning", function()
    for _, kind in { AshCantor, VaultWarden, HollowSentinel } do
        local s = stage(kind, at(0, -8))
        s.run(6, function() return #s.tells > 0 end)
        s.now += 5
        s.run(FRAME)
        assert(#s.hits <= 1, "at most one hit after a stall")
        equal(#s.tells <= 2, true, "no burst of tells")
    end
end)

-- The moment to strike back. `rest` is the recovery and the shortest wait after it.
local PACE = {
    { name = "Stalker", kind = HollowStalker, far = 5, rest = 0.45 + 0.7 },
    { name = "Cantor", kind = AshCantor, far = 20, rest = 0.45 + 0.7 },
    { name = "Warden", kind = VaultWarden, far = 5, rest = 0.8 + 0.7 },
    { name = "Sentinel", kind = HollowSentinel, far = 8, rest = 0.9 },
    { name = "Shardling", kind = SentinelShardling, far = 3, rest = 0.7 + 0.9 },
}
local function attacksOf(s: any): { any }
    local list = {}
    for _, tell in s.tells do
        if not string.find(tell.id, "Recover") then
            table.insert(list, tell)
        end
    end
    return list
end
test("after every attack there is a break, in which it stands open", function()
    for _, one in PACE do
        for _, roll in { 0, 0.99 } do
            local s = stage(one.kind, at(0, -one.far), { roll = roll })
            local rested = 0
            s.run(25, function()
                local attacks = attacksOf(s)
                local last = attacks[#attacks]
                -- The Rush and the Lunge go on after their warning.
                if last and not string.find(last.id, "Rush") and not string.find(last.id, "Lunge") then
                    local since = s.now - last.at - last.duration
                    if since > 0.1 and since < 0.4 then
                        equal(string.find(s.pose, "Recover") ~= nil, true, `{one.name} after {last.id} shows {s.pose}`)
                        rested += 1
                    end
                end
                return false
            end)
            equal(rested > 30, true, `{one.name} rests`)
            local attacks = attacksOf(s)
            equal(#attacks >= 4, true, `{one.name} attacks {#attacks} times`)
            for index = 2, #attacks do
                local before = attacks[index - 1]
                local rest = attacks[index].at - before.at - before.duration
                equal(rest >= one.rest - 0.02, true, `{one.name} attacks again {rest} s after {before.id}`)
            end
        end
    end
end)
test("a fight is the same wherever in the room it happens", function()
    for _, one in PACE do
        local function told(position: vector): string
            local s = stage(one.kind, position + at(0, -one.far), { position = position, roll = 0.6 })
            s.run(25)
            local list = {}
            for _, tell in s.tells do
                table.insert(list, `{tell.id} {math.round(tell.at * 60)}`)
            end
            for _, hit in s.hits do
                table.insert(list, `{hit.amount} {tostring(hit.canParry)} {math.round(hit.at * 60)}`)
            end
            equal(#s.hits > 0, true, `{one.name} hits`)
            return table.concat(list, ", ")
        end
        equal(told(at(64, -32)), told(at(0, 0)), one.name)
    end
end)
test("under pressure a Warden adds the other blow once, and then still rests", function()
    local s = stage(VaultWarden, at(0, -5))
    s.senses.pressure = { chain = 1, lead = 0, flank = 0, together = 9 }
    s.run(25)
    local attacks = attacksOf(s)
    equal(#attacks >= 6, true, "attacks")
    for index = 2, #attacks do
        local before, now = attacks[index - 1], attacks[index]
        local rest = now.at - before.at - before.duration
        if index % 2 == 0 then
            near(rest, 0.25, 0.05, "the second blow")
            equal(now.id ~= before.id, true, "is the other one")
        else
            equal(rest >= 1.48, true, `then it rests for {rest} s`)
        end
    end
    -- Out of reach, or not allowed to warn: no second blow.
    for _, why in { "far", "held" } do
        local other = stage(VaultWarden, at(0, -5))
        other.senses.pressure = { chain = 1, lead = 0, flank = 0, together = 9 }
        local first = nil :: any
        other.run(8, function() first = attacksOf(other)[1] return first ~= nil end)
        if why == "far" then
            other.target = at(0, -30)
        else
            other.held = true
        end
        other.run(first.duration + 0.5)
        equal(#attacksOf(other), 1, why)
        equal(other.pose, "WardenRecover", why)
    end
end)
test("a Cantor makes room only where there is some, and only for a second", function()
    local s = stage(AshCantor, at(0, -14))
    s.held = true
    s.run(1.5, function() return s.goal ~= nil end)
    equal(s.goal ~= nil and s.goal.z > 0, true, "steps back")
    for _, closed in { "wall", "edge" } do
        local other = stage(AshCantor, at(0, -14), {
            clear = if closed == "wall" then function(from: vector, to: vector) return to.z < from.z end else true,
            hasFloor = if closed == "edge" then function(from: vector, to: vector) return to.z < from.z end else nil,
        })
        other.run(12)
        equal(other.position.z < 0.01, true, `{closed}: stays at {other.position.z}`)
        equal(#other.tells >= 3, true, `{closed}: casts`)
    end
    -- Somebody who keeps coming closer does not keep it from casting.
    local chased = stage(AshCantor, at(0, -14))
    chased.run(10, function()
        chased.target = chased.position + at(0, -14)
        return false
    end)
    equal(#attacksOf(chased) >= 3, true, "casts while followed")
end)

test("it walks up to a player on any side, faces them and hits them", function()
    for _, one in PACE do
        for _, side in { at(1, 0), at(-1, 0), at(0, 1) } do
            local s = stage(one.kind, side * 34, { roll = 0.6, awake = true })
            s.run(25)
            local label = `{one.name} toward {side.x} {side.z}`
            equal(#s.hits > 0, true, `{label}: hits`)
            equal(vector.magnitude(s.target - s.position) < 30, true, `{label}: comes near`)
            local way = vector.normalize(s.target - s.position)
            equal(vector.dot(way, s.facing) > 0.99, true, `{label}: looks at them`)
        end
    end
end)
test("a Warden guards once for a blow, and not again within six seconds", function()
    local function guards(s: any): { any }
        local list = {}
        for _, tell in s.tells do
            if tell.id == "WardenGuard" then
                table.insert(list, tell)
            end
        end
        return list
    end
    local once = stage(VaultWarden, at(0, -5))
    VaultWarden.struck(once.enemy)
    once.run(30)
    equal(#guards(once), 1, "for one blow")
    local often = stage(VaultWarden, at(0, -5))
    often.run(40, function()
        VaultWarden.struck(often.enemy)
        return false
    end)
    local list = guards(often)
    equal(#list >= 3, true, "it guards again")
    for index = 2, #list do
        equal(list[index].at - list[index - 1].at >= 6, true, "not too often")
    end
end)
test("the Sentinel's blade can be parried", function()
    local s = stage(HollowSentinel, at(0, -8), { roll = 0 })
    s.untilTell("SentinelCleave", 20)
    s.hits = {}
    s.run(1.2, function() return #s.hits > 0 end)
    equal(#s.hits, 1)
    equal(s.hits[1].canParry, true)
end)

if #failures > 0 then
    error(`{#failures} of {count} future enemy tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Future enemy tests passed: {count}`)
