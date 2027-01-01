--!strict
-- The client half of combat: when a press is sent, what it aims at and how a dodge moves. No Roblox instances.
-- Every rule still lives on the server. These tests also fail when the client's copy of a timing differs from it.
local ActionGate = require("../src/client/Combat/ActionGate") :: any
local AimAssist = require("../src/client/Combat/AimAssist") :: any
local CloneGuard = require("../src/client/Effects/CloneGuard") :: any
local CombatPose = require("../src/client/Effects/CombatPose") :: any
local DashCurve = require("../src/client/Combat/DashCurve") :: any
local HitFeed = require("../src/client/Combat/HitFeed") :: any
local PoseJoints = require("../src/client/Combat/PoseJoints") :: any
local RemoteGate = require("../src/client/Combat/RemoteGate") :: any
local ServerTuning = require("../src/server/Combat/Tuning") :: any
local Timing = require("../src/client/Combat/Timing") :: any
local ActionRequest = require("../src/server/Combat/ActionRequest") :: any
local PlayerCombat = require("../src/server/Combat/PlayerCombat") :: any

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
local function near(actual: any, expected: number, label: string?)
    if type(actual) ~= "number" or math.abs(actual - expected) > 1e-3 then
        error(`{label or "value"}: expected about {expected}, got {actual}`, 2)
    end
end

-- Presses an action and sends it at once when the gate allows that, like the controller does.
local function press(gate: any, id: string, now: number): string
    local answer = ActionGate.press(gate, id, now)
    if answer == "Send" then
        ActionGate.sent(gate, id, now)
    end
    return answer
end
-- Runs the gate at 60 frames a second and returns the times at which each action went out.
local function run(gate: any, from: number, to: number): { { id: string, at: number } }
    local sent = {}
    local now = from
    while now <= to do
        local id = ActionGate.step(gate, now)
        if id then
            ActionGate.sent(gate, id, now)
            table.insert(sent, { id = id, at = now })
        end
        now += 1 / 60
    end
    return sent
end

test("client timings match the server", function()
    for index, attack in ServerTuning.Basic.combo do
        for _, key in { "windup", "active", "reach", "arcDegrees" } do
            equal(Timing.Basic.combo[index][key], attack[key], `combo {index} {key}`)
        end
    end
    equal(#Timing.Basic.combo, #ServerTuning.Basic.combo)
    equal(Timing.Basic.cooldown, ServerTuning.Basic.cooldown)
    equal(Timing.Basic.comboReset, ServerTuning.Basic.comboReset)
    for _, key in { "windup", "active", "reach", "arcDegrees" } do
        equal(Timing.Skill1[key], ServerTuning.Skill1.attack[key], "Skill1 " .. key)
    end
    for _, key in { "manaCost", "cooldown" } do
        equal(Timing.Skill1[key], ServerTuning.Skill1[key], "Skill1 " .. key)
    end
    for _, key in { "distance", "duration", "manaCost", "cooldown" } do
        equal(Timing.Dodge[key], ServerTuning.Dodge[key], "Dodge " .. key)
    end
    for _, key in { "window", "failRecovery", "cooldown" } do
        equal(Timing.Parry[key], ServerTuning.Parry[key], "Parry " .. key)
    end
end)

test("the first press goes out at once", function()
    for _, id in { "Basic", "Dodge", "Parry", "Block", "Skill1" } do
        equal(ActionGate.press(ActionGate.new(), id, 100), "Send", id)
    end
end)

test("a click during the last swing waits and then continues the combo", function()
    local gate = ActionGate.new()
    press(gate, "Basic", 100)
    equal(press(gate, "Basic", 100.10), "Queued")
    local sent = run(gate, 100.10, 101)
    equal(#sent, 1, "one click is one swing")
    equal(sent[1].id, "Basic")
    equal(gate.comboStep, 2)
end)

test("six clicks a second never break the combo or reach the server too early", function()
    local gate = ActionGate.new()
    local server = PlayerCombat.new(0)
    local swings, refused = 0, 0
    local function deliver(at: number)
        local parsed = ActionRequest.parse({ actionId = "Basic", aim = vector.create(0, 0, -1) }, nil)
        if PlayerCombat.tryAction(server, parsed.request, at).ok then
            swings += 1
        else
            refused += 1
        end
    end
    local now, nextClick = 100, 100
    while now < 103 do
        if now >= nextClick then
            nextClick += 1 / 6
            if press(gate, "Basic", now) == "Send" then
                deliver(now)
            end
        end
        local id = ActionGate.step(gate, now)
        if id then
            ActionGate.sent(gate, id, now)
            deliver(now)
        end
        now += 1 / 60
    end
    equal(refused, 0, "refused by the server")
    if swings < 9 then
        error(`only {swings} swings in 3 seconds`)
    end
end)

test("holding attack keeps swinging until it is released", function()
    local gate = ActionGate.new()
    press(gate, "Basic", 100)
    ActionGate.hold(gate, true)
    local sent = run(gate, 100, 101.5)
    if #sent < 4 then
        error(`only {#sent} more swings`)
    end
    ActionGate.hold(gate, false)
    equal(#run(gate, 101.5, 103), 0)
end)

test("the combo starts over after a pause", function()
    local gate = ActionGate.new()
    press(gate, "Basic", 100)
    equal(gate.comboStep, 1)
    press(gate, "Basic", 100.4)
    equal(gate.comboStep, 2)
    press(gate, "Basic", 100.8)
    equal(gate.comboStep, 3)
    press(gate, "Basic", 101.2)
    equal(gate.comboStep, 1)
    press(gate, "Basic", 102.5)
    equal(gate.comboStep, 1)
end)

test("a dodge interrupts a swing, and an attack waits for the dodge to finish", function()
    local gate = ActionGate.new()
    press(gate, "Basic", 100)
    equal(press(gate, "Dodge", 100.05), "Send")
    equal(press(gate, "Basic", 100.15), "Queued")
    local sent = run(gate, 100.15, 101)
    equal(sent[1].id, "Basic")
    if sent[1].at < 100.05 + 0.28 then
        error("the attack went out during the dash")
    end
end)

test("a dodge pressed just too early goes out as soon as it is ready", function()
    local gate = ActionGate.new()
    press(gate, "Dodge", 100)
    equal(press(gate, "Dodge", 100.95), "Queued")
    local sent = run(gate, 100.95, 102)
    equal(#sent, 1)
    if sent[1].at < 101.1 or sent[1].at > 101.2 then
        error(`sent at {sent[1].at}`)
    end
end)

test("a press long before it is ready is refused with the reason", function()
    local gate = ActionGate.new()
    press(gate, "Dodge", 100)
    local answer, reason = ActionGate.press(gate, "Dodge", 100.4)
    equal(answer, "Refused")
    equal(reason, "Cooldown")
    equal(#run(gate, 100.4, 102), 0, "a refused press is forgotten")
end)

test("no mana refuses an action without asking the server", function()
    local gate = ActionGate.new()
    ActionGate.sync(gate, { mana = 9, cooldownEndsAt = {} })
    local answer, reason = ActionGate.press(gate, "Dodge", 100)
    equal(answer, "Refused")
    equal(reason, "InsufficientMana")
    equal(ActionGate.press(gate, "Basic", 100), "Send", "attacks are free")
    ActionGate.sync(gate, { mana = 10, cooldownEndsAt = {} })
    equal(ActionGate.press(gate, "Dodge", 100), "Send")
end)

test("quick clicks do not push out a waiting dodge", function()
    local gate = ActionGate.new()
    press(gate, "Dodge", 100)
    press(gate, "Basic", 100.9)
    press(gate, "Dodge", 100.95)
    press(gate, "Basic", 101)
    local sent = run(gate, 101, 101.3)
    equal(sent[1].id, "Dodge")
end)

test("a server refusal for arriving early is tried once more", function()
    local gate = ActionGate.new()
    press(gate, "Basic", 100)
    ActionGate.refused(gate, "Basic", "Cooldown", 100.05)
    equal(#run(gate, 100.05, 100.4), 1)
    ActionGate.refused(gate, "Basic", "Cooldown", 100.4)
    equal(#run(gate, 100.4, 101), 0, "never loops")
end)

test("an attack right after a parry is tried now, and again when a missed parry ends", function()
    local gate = ActionGate.new()
    press(gate, "Parry", 100)
    equal(press(gate, "Basic", 100.1), "Send", "a successful parry can be punished at once")
    ActionGate.refused(gate, "Basic", "Conflict", 100.15)
    local sent = run(gate, 100.15, 101)
    equal(#sent, 1)
    if sent[1].at < 100.53 then
        error(`tried again during recovery at {sent[1].at}`)
    end
end)

test("a parry happens when you press it or not at all", function()
    local gate = ActionGate.new()
    press(gate, "Parry", 100)
    local answer, reason = ActionGate.press(gate, "Parry", 101.3)
    equal(answer, "Refused", "a tenth of a second too early")
    equal(reason, "Cooldown")
    equal(#run(gate, 101.3, 103), 0, "sent later by itself")
    press(gate, "Parry", 103)
    ActionGate.refused(gate, "Parry", "Cooldown", 103.05)
    equal(#run(gate, 103.05, 105), 0, "tried again by itself")
end)

-- Holds attack after one action and says when the first swing goes out.
local function swingAfter(gate: any, id: string): number
    equal(press(gate, id, 100), "Send", id)
    ActionGate.hold(gate, true)
    return run(gate, 100, 103)[1].at - 100
end
test("after an attack the next swing waits exactly until it is over", function()
    local function between(at: number, from: number, label: string)
        equal(at >= from - 1e-6 and at < from + 0.02, true, `{label}: next swing after {at} s, not {from} s`)
    end
    -- 0.18 windup + 0.10 active + 0.03 margin, from the Slice 0 numbers.
    between(swingAfter(ActionGate.new(), "Skill1"), 0.31, "Cinder Sweep")
    local gate = ActionGate.new()
    ActionGate.learn(gate, {
        Skill2 = { mana = 30, cooldown = 9, windup = 0.40, shape = "zone" },
        Skill3 = { mana = 30, cooldown = 9, windup = 0.10, shape = "line", dash = { duration = 0.50 } },
    })
    between(swingAfter(gate, "Skill2"), 0.53, "a skill")
    gate = ActionGate.new()
    ActionGate.learn(gate, { Skill3 = { mana = 30, cooldown = 9, windup = 0.10, shape = "line", dash = { duration = 0.50 } } })
    between(swingAfter(gate, "Skill3"), 0.53, "a skill with a dash")
    -- And a skill waits for a swing: 0.08 + 0.12.
    gate = ActionGate.new()
    ActionGate.learn(gate, { Skill2 = { mana = 30, cooldown = 9, windup = 0.40, shape = "zone" } })
    press(gate, "Basic", 100)
    equal(press(gate, "Skill2", 100.02), "Queued")
    between(run(gate, 100.02, 101)[1].at - 100, 0.20, "a skill after a swing")
    -- Nothing pressed or held: nothing goes out later.
    equal(#run(gate, 102, 104), 0)
end)
test("a skill that is not open stays shut, and says so", function()
    for _, id in { "Skill2", "Skill3", "Ultimate" } do
        local answer, why = ActionGate.press(ActionGate.new(), id, 100)
        equal(answer, "Refused", id)
        equal(why, "Unavailable", id)
    end
end)
test("Stormstride shortens the wait between dodges only while it lasts", function()
    local function secondDodge(first: number): number
        local gate = ActionGate.new()
        ActionGate.learn(gate, { Ultimate = { mana = 50, cooldown = 40, windup = 0.20, shape = "self", storm = { seconds = 6, dodge = 0.5 } } })
        equal(press(gate, "Ultimate", 100), "Send")
        equal(press(gate, "Dodge", first), "Send")
        local now = first
        while ActionGate.press(gate, "Dodge", now) ~= "Send" do
            now += 0.01
        end
        return now - first
    end
    near(secondDodge(106.1), 0.58, "in the storm")
    near(secondDodge(106.3), 1.13, "after it")
end)
test("a refused dodge can be pressed again unless the server says it is cooling down", function()
    local gate = ActionGate.new()
    press(gate, "Dodge", 100)
    ActionGate.refused(gate, "Dodge", "WrongPhase", 100.1)
    equal(ActionGate.press(gate, "Dodge", 100.2), "Send")
    ActionGate.sync(gate, { mana = 100, cooldownEndsAt = { Dodge = 105 } })
    ActionGate.refused(gate, "Dodge", "InsufficientMana", 100.3)
    equal(ActionGate.press(gate, "Dodge", 100.4), "Refused")
end)

local ORIGIN = vector.create(10, 3, 10)
local NORTH = vector.create(0, 0, -1)
local function at(degrees: number, distance: number): vector
    local angle = math.rad(degrees)
    return ORIGIN + vector.create(math.sin(angle) * distance, 0.5, -math.cos(angle) * distance)
end
local function degreesTo(direction: vector, target: vector): number
    local offset = target - ORIGIN
    local flat = vector.normalize(vector.create(offset.x, 0, offset.z))
    return math.deg(math.acos(math.clamp(vector.dot(direction, flat), -1, 1)))
end

-- Vectors are single precision, so an exact hit can read as a few hundredths of a degree.
local function aimedAt(degrees: number, expected: number, label: string?)
    if math.abs(degrees - expected) > 0.1 then
        error(`{label or "aim"}: {degrees} degrees off`, 2)
    end
end

test("an attack turns to a Stalker near the pointer", function()
    local target = at(40, 6)
    aimedAt(degreesTo(AimAssist.pick(ORIGIN, NORTH, { target }, 8), target), 0)
end)

test("an attack turns to a Stalker beside or behind you when nobody is near the pointer", function()
    for _, degrees in { 69, 112, 145, 180 } do
        local target = at(degrees, 6)
        aimedAt(degreesTo(AimAssist.pick(ORIGIN, NORTH, { target }, 8), target), 0, `{degrees} degrees`)
    end
end)

test("an aimed skill never turns away from the pointer", function()
    local behind = at(170, 5)
    aimedAt(degreesTo(AimAssist.pick(ORIGIN, NORTH, { behind }, 16, nil, true), at(0, 5)), 0, "Stalker behind you")
    local near = at(40, 5)
    aimedAt(degreesTo(AimAssist.pick(ORIGIN, NORTH, { behind, near }, 16, nil, true), near), 0, "Stalker near the pointer")
end)

test("the pointer chooses between two Stalkers", function()
    local left, right = at(-50, 5), at(35, 6)
    aimedAt(degreesTo(AimAssist.pick(ORIGIN, at(45, 1) - ORIGIN, { left, right }, 8), right), 0)
    aimedAt(degreesTo(AimAssist.pick(ORIGIN, at(-45, 1) - ORIGIN, { left, right }, 8), left), 0)
end)

test("the Stalker you point at beats a closer one beside you", function()
    local pointed, close = at(50, 7), at(75, 1)
    aimedAt(degreesTo(AimAssist.pick(ORIGIN, NORTH, { close, pointed }, 8), pointed), 0)
end)

test("of two Stalkers in the same direction from the pointer the closer one is hit", function()
    local far, close = at(10, 9), at(-10, 3)
    for _, order in { { far, close }, { close, far } } do
        local aim = AimAssist.pick(ORIGIN, NORTH, order, 8)
        aimedAt(degreesTo(aim, close), 0)
    end
end)
test("a Stalker that is out of reach does not steal the aim", function()
    local aim = AimAssist.pick(ORIGIN, NORTH, { at(90, 9), at(30, 25) }, 8)
    near(aim.x, 0)
    near(aim.z, -1)
end)

test("aim is always flat and one long, even straight down or on top of a Stalker", function()
    for _, desired in { vector.create(0, -1, 0), vector.create(3, 9, -4), vector.zero } do
        for _, targets in { {}, { ORIGIN }, { ORIGIN + vector.create(0, 4, 0) } } do
            local aim = AimAssist.pick(ORIGIN, desired, targets, 8, NORTH)
            near(vector.magnitude(aim), 1)
            near(aim.y, 0)
        end
    end
end)

test("a dodge covers 12 studs in 0.28 s at any frame rate", function()
    for _, fps in { 20, 30, 60, 144 } do
        local travelled, elapsed = 0, 0
        while elapsed < 1 do
            travelled += DashCurve.advance(elapsed, 1 / fps)
            elapsed += 1 / fps
        end
        near(travelled, 12, `{fps} frames a second`)
        near(DashCurve.advance(0.28, 1), 0, "after the dodge")
    end
end)

test("a dodge starts fast and eases out near running speed", function()
    local first = DashCurve.advance(0, 0.01) / 0.01
    local last = DashCurve.advance(0.27, 0.01) / 0.01
    if first < 55 or last > 26 then
        error(`first {first}, last {last}`)
    end
end)

-- A dodge from the origin against flat walls. Each wall is a point on it and the direction it faces.
local function dashAgainst(direction: vector, walls: { { at: vector, normal: vector } }, rate: number?): vector
    local function cast(from: vector, move: vector): (number?, vector?)
        local nearest, normal = nil, nil
        for _, wall in walls do
            local towards = -vector.dot(vector.normalize(move), wall.normal)
            if towards > 1e-6 then
                local distance = vector.dot(from - wall.at, wall.normal) / towards
                if distance <= vector.magnitude(move) and (not nearest or distance < nearest) then
                    nearest, normal = distance, wall.normal
                end
            end
        end
        return nearest, normal
    end
    local position, elapsed = vector.zero, 0
    local frame = 1 / (rate or 60)
    while elapsed < 0.28 do
        position += DashCurve.step(position, 0, direction, elapsed, frame, cast)
        elapsed += frame
    end
    return position
end
local EAST = vector.create(1, 0, 0)

test("a dodge in the open goes straight", function()
    local position = dashAgainst(EAST, {})
    near(position.x, 12)
    near(position.z, 0)
end)

test("a dodge into a wall stops in front of it", function()
    local position = dashAgainst(EAST, { { at = vector.create(5, 0, 0), normal = -EAST } })
    if position.x > 5 or position.x < 4.7 then
        error(`stopped at {position.x}`)
    end
    near(position.z, 0)
end)

test("a dodge up a ramp covers the full distance", function()
    -- Floor 4: 3 studs up over 12. The lower wall ray leaves 2 studs above the feet and 1 stud ahead of the middle.
    local function feetAt(x: number): number
        return math.clamp(x / 4, 0, 3)
    end
    local function cast(from: vector, move: vector): (number?, vector?)
        local ray = from.y + 2
        local free = ray * 4 - from.x - 1
        if ray >= 3 or free > vector.magnitude(move) then
            return nil, nil
        end
        return free, vector.normalize(vector.create(-1, 4, 0))
    end
    local position, elapsed = vector.zero, 0
    while elapsed < 0.28 do
        position += DashCurve.step(position, feetAt(position.x), EAST, elapsed, 1 / 60, cast)
        elapsed += 1 / 60
    end
    near(position.x, 12)
end)

test("a dodge against a slanted wall slides along it", function()
    local normal = vector.normalize(vector.create(-1, 0, 1))
    local position = dashAgainst(EAST, { { at = vector.create(4, 0, 0), normal = normal } })
    if vector.dot(position - vector.create(4, 0, 0), normal) < 0 then
        error("went through the wall")
    end
    if position.z < 3 then
        error(`slid only {position.z}`)
    end
end)

test("a dodge slides as far along a wall at any frame rate", function()
    -- 4 studs to the wall, and of the 8 that are left what points along it: 4 to the side and 4 on.
    local normal = vector.normalize(vector.create(-1, 0, 1))
    for _, rate in { 15, 30, 60, 144, 240 } do
        local position = dashAgainst(EAST, { { at = vector.create(4, 0, 0), normal = normal } }, rate)
        if math.abs(position.x - 8) > 0.1 or math.abs(position.z - 4) > 0.1 then
            error(`{rate} frames: ended at {position.x}, {position.z}`)
        end
    end
end)
test("a dodge onto something flat on top is not thrown aside", function()
    -- The ray meets a face that looks straight up: there is no wall to slide along.
    local moved = DashCurve.step(vector.zero, 0, EAST, 0, 1 / 60, function() return 0.5, vector.create(0, 1, 0) end)
    near(moved.z, 0)
    equal(moved.x > 0 and moved.x <= 0.5, true, "stops before it")
end)
test("a dodge into a corner stops without going through", function()
    local direction = vector.normalize(vector.create(1, 0, 1))
    local position = dashAgainst(direction, {
        { at = vector.create(3, 0, 0), normal = -EAST }, { at = vector.create(0, 0, 3), normal = vector.create(0, 0, -1) },
    })
    if position.x > 3 or position.z > 3 or position.x < 2.6 or position.z < 2.6 then
        error(`stopped at {position.x}, {position.z}`)
    end
end)

local function runView(phase: string, health: { [string]: number }, runId: string?): any
    local enemies = {}
    for id, value in health do
        table.insert(enemies, { enemyId = id, health = value })
    end
    return { runId = runId or "run1", phase = phase, enemies = enemies }
end

test("lost enemy health is shown once as a hit", function()
    local feed = HitFeed.new()
    equal(#HitFeed.run(feed, runView("Combat", { a = 60, b = 60 })), 0, "arriving")
    local hits = HitFeed.run(feed, runView("Combat", { a = 50, b = 60 }))
    equal(#hits, 1)
    equal(hits[1].enemyId, "a")
    equal(hits[1].damage, 10)
    equal(hits[1].killed, false)
    equal(#HitFeed.run(feed, runView("Combat", { a = 50, b = 60 })), 0, "the same update again")
end)

test("a kill is shown when the enemy reaches zero or leaves the list, never twice", function()
    local feed = HitFeed.new()
    HitFeed.run(feed, runView("Combat", { a = 12, b = 18 }))
    local first = HitFeed.run(feed, runView("Combat", { a = 0, b = 18 }))
    equal(first[1].killed, true)
    equal(first[1].damage, 12)
    local last = HitFeed.run(feed, runView("Cleared", {}))
    equal(#last, 1)
    equal(last[1].enemyId, "b")
    equal(last[1].killed, true)
end)

test("what falls along with a boss was not hit", function()
    local function view(phase: string, health: { [string]: number }): any
        local update = runView(phase, health)
        for _, enemy in update.enemies do
            enemy.isBoss = enemy.enemyId == "boss"
        end
        return update
    end
    local feed = HitFeed.new()
    HitFeed.run(feed, view("Boss", { boss = 40, one = 20, two = 20 }))
    local killed = HitFeed.run(feed, view("Boss", { boss = 40, two = 20 }))
    equal(#killed, 1, "a helper that is killed on its own")
    equal(killed[1].damage, 20)
    local cleared = view("Cleared", {})
    local last = HitFeed.finalKills(cleared, HitFeed.run(feed, cleared))
    equal(#last, 1, "final kills")
    equal(last[1].enemyId, "boss")
    equal(last[1].damage, 40)
end)

test("only the kill that clears the floor is a final kill, and only once", function()
    local feed = HitFeed.new()
    local function finalKills(view: any): { any }
        return HitFeed.finalKills(view, HitFeed.run(feed, view))
    end
    equal(#finalKills(runView("Combat", { a = 12, b = 18, c = 18 })), 0, "arriving")
    equal(#finalKills(runView("Combat", { a = 0, b = 18, c = 18 })), 0, "a kill mid-fight")
    equal(#finalKills(runView("Combat", { b = 6, c = 18 })), 0, "a hit")
    local last = finalKills(runView("Cleared", {}))
    equal(#last, 2, "one sweep can end two")
    equal(last[1].killed and last[2].killed, true)
    equal(#finalKills(runView("Cleared", {})), 0, "the same news again")
end)
test("a wave that dies before the next one arrives is not the end", function()
    local feed = HitFeed.new()
    HitFeed.run(feed, runView("Combat", { a = 12 }))
    local view = runView("Combat", {})
    equal(#HitFeed.finalKills(view, HitFeed.run(feed, view)), 0)
end)
test("losing or joining a cleared floor shows no final kill", function()
    local feed = HitFeed.new()
    HitFeed.run(feed, runView("Combat", { a = 12 }))
    local lost = runView("Defeat", {})
    equal(#HitFeed.finalKills(lost, HitFeed.run(feed, lost)), 0, "defeat")
    local joined = runView("Cleared", {}, "run2")
    equal(#HitFeed.finalKills(joined, HitFeed.run(feed, joined)), 0, "a run first seen when it was over")
end)

test("a defeat or a new run is not a hit", function()
    local feed = HitFeed.new()
    HitFeed.run(feed, runView("Combat", { a = 60 }))
    equal(#HitFeed.run(feed, runView("Defeat", {})), 0)
    HitFeed.run(feed, runView("Combat", { a = 60 }, "run2"))
    equal(#HitFeed.run(feed, runView("Combat", { a = 40 }, "run3")), 0)
end)

test("your own damage and a parry that worked are told apart", function()
    local feed = HitFeed.new()
    local function state(health: number, parrying: boolean, mana: number?): any
        return { health = health, isParrying = parrying, mana = mana or 50 }
    end
    equal(HitFeed.state(feed, state(100, false), 10).damage, 0, "first update")
    equal(HitFeed.state(feed, state(88, false), 11).damage, 12)
    equal(HitFeed.state(feed, state(100, false), 12).damage, 0, "a fresh spawn")
    HitFeed.state(feed, state(100, true), 20)
    equal(HitFeed.state(feed, state(100, false), 20.18).parried, false, "the window ran out")
    HitFeed.state(feed, state(100, true), 30)
    equal(HitFeed.state(feed, state(100, false), 30.08).parried, true, "ended early by a hit")
    HitFeed.state(feed, state(100, true, 50), 40)
    equal(HitFeed.state(feed, state(100, false, 58), 40.17).parried, true, "paid mana back")
    HitFeed.state(feed, state(100, true), 50)
    equal(HitFeed.state(feed, state(80, false), 50.05).parried, false, "hit from behind")
end)

test("every action moves the body and hands it back at the end", function()
    for _, name in { "Basic1", "Basic2", "Basic3", "Skill1", "Dodge", "Parry", "Block" } do
        local pose, middle = CombatPose.sample(name, 0.5)
        equal(next(pose) ~= nil, true, name)
        equal(middle, 1, name)
        for _, edge in { 0, 1, 2 } do
            local _, weight = CombatPose.sample(name, edge)
            equal(weight, 0, `{name} at {edge}`)
        end
    end
    equal(CombatPose.sample("Basic1", 0.1).RightShoulder.yaw < CombatPose.sample("Basic1", 0.9).RightShoulder.yaw, true)
    equal(CombatPose.sample("Basic2", 0.1).LeftShoulder.yaw > CombatPose.sample("Basic2", 0.9).LeftShoulder.yaw, true)
end)

test("combat poses only name cached joints", function()
    equal(PoseJoints.usable("RightShoulder", "Motor6D", true), true)
    equal(PoseJoints.usable("LeftShoulder", "AnimationConstraint", false), true)
    equal(PoseJoints.usable("Waist", "Motor6D", true), true)
    equal(PoseJoints.usable("Root", "Motor6D", true), true)
    equal(PoseJoints.usable("Neck", "Motor6D", true), true)
    equal(PoseJoints.usable("LeftHip", "Motor6D", true), true)
    equal(PoseJoints.usable("LeftWrist", "Motor6D", true), false)
    equal(PoseJoints.usable("RightShoulder", "Part", false), false)
    for _, name in { "Basic1", "Basic2", "Basic3", "Skill1", "Dodge", "Parry", "Block" } do
        local pose = CombatPose.sample(name, 0.5)
        for joint in pose do
            equal(PoseJoints.wanted(joint), true, `{name} {joint}`)
        end
    end
end)

test("the joint cache is complete only when every joint has arrived", function()
    equal(PoseJoints.count, 14)
    for _, joint in {
        "Root", "Waist", "Neck", "LeftShoulder", "RightShoulder", "LeftElbow", "RightElbow",
        "LeftHip", "RightHip", "LeftKnee", "RightKnee", "LeftAnkle", "RightAnkle", "RightWrist",
    } do
        equal(PoseJoints.wanted(joint), true, joint)
    end
end)

test("a ghost copy skips a part that cannot be cloned", function()
    equal(CloneGuard.usable(true, {}), true)
    equal(CloneGuard.usable(false, {}), false)
    equal(CloneGuard.usable(true, nil), false)
end)

test("a missing combat remote warns once and then stays quiet", function()
    local gate = RemoteGate.new()
    equal(RemoteGate.missing(gate), true)
    equal(RemoteGate.missing(gate), false)
    equal(RemoteGate.loadFailed(gate, "CombatAction"), true)
    equal(RemoteGate.loadFailed(gate, "CombatAction"), false)
    equal(RemoteGate.loadFailed(gate, "StateChanged"), true)
end)

-- Teams: what leaves with a fallen player was not hit by anybody.
test("a boss that gets smaller with the team was not hit, and a real hit in the same update still counts", function()
    local feed = HitFeed.new()
    local function boss(health: number, most: number): any
        return { runId = "run", phase = "Boss", enemies = { { enemyId = "b", health = health, maxHealth = most, isBoss = true } } }
    end
    HitFeed.run(feed, boss(3000, 4000))
    equal(#HitFeed.run(feed, boss(2250, 3000)), 0, "one player less")
    equal(#HitFeed.run(feed, boss(3000, 4000)), 0, "and back")
    local hits = HitFeed.run(feed, boss(2200, 3000))
    equal(#hits, 1)
    equal(hits[1].damage, 50)
end)
test("the enemies of a fallen teammate were not killed", function()
    local feed = HitFeed.new()
    HitFeed.run(feed, runView("Combat", { ["r:1"] = 60, ["r#2:1"] = 60 }))
    local hits = HitFeed.run(feed, runView("Combat", { ["r:1"] = 40 }), function(id: string) return id == "r#2:1" end)
    equal(#hits, 1)
    equal(hits[1].enemyId, "r:1")
end)

if #failures > 0 then
    error(`{#failures} of {count} combat input tests failed\n` .. table.concat(failures, "\n"))
end
print(`Combat input: {count} tests passed`)
