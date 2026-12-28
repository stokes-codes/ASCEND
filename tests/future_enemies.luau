--!strict
-- AshCantor and VaultWarden with a hand-driven clock. Neither is spawned by the game yet.
-- Expected values come from docs/MILESTONE_1_FIVE_FLOOR.md and the telegraph brief, not from FutureTuning.
local AshCantor = require("../src/server/Enemies/AshCantor") :: any
local FloorScaling = require("../src/server/Enemies/FloorScaling") :: any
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
        tells = {}, hits = {}, bolts = {}, dash = nil, speed = 0, goal = nil }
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
    }
    local senses: any = { body = body,
        random = function(low: number, high: number) return low + (high - low) * s.roll end,
        canTell = function() return s.held ~= true end,
        tell = function(_id: string, tellId: string, duration: number, center: vector?)
            table.insert(s.tells, { id = tellId, duration = duration, at = s.now, center = center })
        end,
        hit = function(_id: string, amount: number, canParry: boolean)
            table.insert(s.hits, { amount = amount, canParry = canParry, at = s.now })
        end }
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
    return s
end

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
    s.stagger = AshCantor.stagger(s.enemy, { halt = function() end, pose = function() end, bolt = function() end }, 0.8, s.now)
    s.run(0.4)
    equal(s.stagger, true)
    equal(#s.hits, 1, "hits")
end)

test("a stagger stops a hymn that has not finished its warning", function()
    local s = stage(AshCantor, at(0, -22))
    s.untilTell("CantorHymn")
    s.run(0.5)
    AshCantor.stagger(s.enemy, { halt = function() end, pose = function() end, bolt = function() end }, 0.8, s.now)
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

test("no player means no tells, and a blocked tell slot waits", function()
    for _, kind in { AshCantor, VaultWarden } do
        local alone = stage(kind, nil)
        alone.run(5)
        equal(#alone.tells, 0, "tells without a player")
        local held = stage(kind, at(0, -8), { held = true })
        held.run(5)
        equal(#held.tells, 0, "tells while another enemy holds the slot")
    end
end)

test("a long frame never skips a warning", function()
    for _, kind in { AshCantor, VaultWarden } do
        local s = stage(kind, at(0, -8))
        s.run(6, function() return #s.tells > 0 end)
        s.now += 5
        s.run(FRAME)
        assert(#s.hits <= 1, "at most one hit after a stall")
        equal(#s.tells <= 2, true, "no burst of tells")
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} future enemy tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Future enemy tests passed: {count}`)
