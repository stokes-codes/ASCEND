--!strict
-- Run: luau tests/first_run.luau
-- The gentle first floor of somebody who has never cleared one, and the hints that go with it.
-- Joshua, 2026-12-29: "on the very first level make it a tutorial your first play through"
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local FirstRun = require("../src/shared/FirstRun") :: any
local Theme = require("../src/client/UI/Slice0UITheme") :: any
local LessonPlan = require("../src/client/Combat/LessonPlan") :: any
local Tuning = require("../src/server/Enemies/Tuning") :: any

local count, failures = 0, {}
local function test(name: string, run: () -> ())
    count += 1
    local ok, message = pcall(run)
    if not ok then
        table.insert(failures, `{name}\n    {message}`)
    end
end
local function check(condition: boolean, message: string)
    if not condition then
        error(message, 3)
    end
end

local FRAME = 1 / 60
-- The player stands still in the middle. Bodies walk where they are sent.
local function arena(floor: number, isLearning: boolean?): any
    local a: any = { now = 100, bodies = {}, tells = {}, hits = 0, cleared = 0, alive = {} }
    local world = {
        now = function() return a.now end,
        getSpawnPoints = function()
            return { vector.create(-20, 0, -20), vector.create(20, 0, -20), vector.create(-20, 0, 20), vector.create(20, 0, 20), vector.create(0, 0, 25) }
        end,
        spawnBody = function(id: string, _kind: string, at: vector) a.bodies[id] = { at = at, facing = vector.create(0, 0, -1), speed = 0 } end,
        removeBody = function(id: string) a.bodies[id] = nil end,
        getPose = function(id: string)
            local body = a.bodies[id]
            return if body then { position = body.at, facing = body.facing } else nil
        end,
        isPathClear = function() return true end,
        isSightClear = function() return true end,
        hasFloor = function() return true end, hasRoom = function() return true end,
        chase = function(id: string, goal: vector, speed: number) a.bodies[id].goal, a.bodies[id].speed = goal, speed end,
        halt = function(id: string) a.bodies[id].goal = nil end,
        face = function(id: string, way: vector) a.bodies[id].facing = way end,
        pose = function() end, lunge = function() end, bolt = function() end, ring = function() end, burst = function() end, mark = function() end,
    }
    a.service = EnemyService.new(world, {
        getTargetPosition = function() return vector.zero end,
        hasTargetActed = function() return true end,
        isLearning = if isLearning == nil then nil else function() return isLearning end,
        hitTarget = function() a.hits += 1 end,
        onTell = function(_id: string, tell: any) table.insert(a.tells, tell) end,
        onCleared = function() a.cleared += 1 end,
    })
    function a.run(seconds: number)
        for _ = 1, math.round(seconds / FRAME) do
            a.now += FRAME
            for _, body in a.bodies do
                local way = if body.goal then body.goal - body.at else vector.zero
                if vector.magnitude(way) > 0.01 then
                    body.at += vector.normalize(way) * math.min(body.speed * FRAME, vector.magnitude(way))
                end
            end
            a.service.Step()
        end
    end
    function a.health(): number
        return a.service.GetSnapshots("run1")[1].health
    end
    function a.killAll()
        for id in table.clone(a.bodies) do
            a.service.Enemies.damage(id, 10000)
        end
    end
    -- The warnings of attacks since `from`.
    function a.attacks(from: number): { any }
        local attacks = {}
        for index = from, #a.tells do
            if a.tells[index].tellId ~= "StalkerRecover" then
                table.insert(attacks, a.tells[index])
            end
        end
        return attacks
    end
    assert(a.service.SpawnEncounter("run1", floor, 7).ok, "spawned")
    return a
end
local function size(a: any): number
    return a.service.GetAliveCount("run1")
end

test("only somebody without XP is learning, and only on the first floor", function()
    check(FirstRun.isLearning({ level = 1, xp = 0 }, 1), "new")
    check(not FirstRun.isLearning({ level = 1, xp = 5 }, 1), "has XP")
    check(not FirstRun.isLearning({ level = 2, xp = 0 }, 1), "level 2")
    check(not FirstRun.isLearning({ level = 1, xp = 0 }, 2), "floor 2")
    check(not FirstRun.isLearning(nil, 1), "no profile yet")
end)
test("a learner meets one Stalker first, and nobody else comes until it is dead", function()
    local a = arena(1, true)
    a.run(60)
    check(size(a) == 1, `{size(a)} enemies after a minute`)
end)
-- Joshua, 2027-01-01: "why does on of them have 240 health". One weak Stalker for each way to defend instead.
test("the first Stalker warns long enough to read a hint, and is no stronger than any other", function()
    local a = arena(1, true)
    check(a.health() <= Tuning.HollowStalker.maxHealth, `{a.health()} health`)
    a.run(30)
    local attacks = a.attacks(1)
    check(#attacks >= 4, `only {#attacks} attacks in 30 seconds`)
    for index, tell in attacks do
        check(tell.duration >= 2, `{tell.tellId} warns {tell.duration} seconds`)
        local before = attacks[index - 1]
        check(not before or tell.startedAt - (before.startedAt + before.duration) > 1, "no time to breathe between two attacks")
    end
end)
test("three of them come alone with an attack slow enough to learn from, soon after they arrive", function()
    local a = arena(1, true)
    for try = 1, 3 do
        check(size(a) == 1, `{size(a)} at once`)
        local from, at = #a.tells + 1, a.now
        a.run(4)
        local first = a.attacks(from)[1]
        check(first ~= nil and first.duration >= 1, `Stalker {try} teaches nothing`)
        check(first.startedAt - at < 3, `Stalker {try} waits {first.startedAt - at} seconds`)
        a.killAll()
        a.run(FRAME)
    end
end)
test("it speeds up group by group to the normal warnings, with as many Stalkers in all", function()
    local a = arena(1, true)
    local total, last = size(a), math.huge
    local groups = 0
    while a.cleared == 0 do
        groups += 1
        check(groups < 10, "never ends")
        local from = #a.tells + 1
        a.run(12)
        local shortest = math.huge
        for _, tell in a.attacks(from) do
            shortest = math.min(shortest, tell.duration)
        end
        check(shortest < last, `group {groups} warns {shortest} seconds after {last}`)
        last = shortest
        a.killAll()
        a.run(FRAME)
        total += size(a)
    end
    check(math.abs(last - Tuning.HollowStalker.Swipe.windup) < 1e-6, `ends with {last}`)
    check(groups == 4, `{groups} groups`)
    check(total == 5, `{total} Stalkers in all`)
end)
test("everybody else gets the floor as it was", function()
    for _, a in { arena(1, false), arena(1, nil) } do
        check(size(a) == 2, "two at once")
        a.run(6)
        check(size(a) == 5, "three more after five seconds")
        for _, tell in a.attacks(1) do
            check(tell.duration <= Tuning.HollowStalker.Lunge.windup + 1e-6, "normal warnings")
        end
    end
end)

local function swipe(plan: any, at: number, seconds: number?, id: string?)
    LessonPlan.noteTell(plan, { sourceId = id or "e1", tellId = "StalkerSwipe", duration = seconds or 2.2, startedAt = at }, at)
end
local QUIET = { isDodging = false, isBlocking = false, isParrying = false, skillUsed = false }
local function did(plan: any, at: number, what: string)
    local state: any = table.clone(QUIET)
    state[what] = true
    LessonPlan.noteState(plan, state, at)
    LessonPlan.noteState(plan, QUIET, at + 0.1)
end

local function hold(plan: any, at: number)
    LessonPlan.noteState(plan, { isDodging = false, isBlocking = true, isParrying = false, skillUsed = false }, at)
end
test("first walk up to it, then strike three times, then the power", function()
    local plan = LessonPlan.new()
    check(LessonPlan.hint(plan, 0, 25, true).id == "Approach", "walk")
    check(LessonPlan.hint(plan, 1, 8, true).id == "Basic", "strike")
    LessonPlan.noteHits(plan, 2)
    check(LessonPlan.hint(plan, 2, 8, true).id == "Basic", "one more")
    check(LessonPlan.hint(plan, 2, 8, true).count == 2, "counts")
    LessonPlan.noteHits(plan, 1)
    check(LessonPlan.hint(plan, 3, 8, true).id == "Skill1", "power")
    check(LessonPlan.hint(plan, 3, 8, false) == nil, "not while it is not ready")
    did(plan, 4, "skillUsed")
    check(LessonPlan.hint(plan, 5, 8, true) == nil, "nothing more until it attacks")
    check(not LessonPlan.isOver(plan), "still has to defend")
end)
test("a change of the block right after the blow does not count for that blow", function()
    for _, early in { true, false } do
        local plan = LessonPlan.new()
        LessonPlan.learn(plan, "Dodge")
        swipe(plan, 0)
        if early then
            hold(plan, 1)
        end
        LessonPlan.hint(plan, 2.19, 5, false)
        -- The blow falls at 2.2, and the news about the block comes before the next picture.
        if early then
            LessonPlan.noteState(plan, QUIET, 2.21)
        else
            hold(plan, 2.21)
        end
        LessonPlan.hint(plan, 2.22, 5, false)
        check((plan.learned.Block == true) == early, if early then "held through the blow" else "raised too late")
    end
end)
test("each slow attack teaches the next way to defend, whatever else is open", function()
    local plan = LessonPlan.new()
    for index, step in { { "Dodge", "isDodging" }, { "Block", "isBlocking" } } do
        local at = index * 10
        swipe(plan, at)
        check(LessonPlan.hint(plan, at + 0.1, 5, true).id == step[1], `{step[1]} comes first`)
        if step[1] == "Block" then
            hold(plan, at + 1)
            LessonPlan.hint(plan, at + 2.2, 5, true)
        else
            did(plan, at + 1, step[2])
        end
        local after = LessonPlan.hint(plan, at + 2.25, 5, true)
        check(plan.learned[step[1]] and (after == nil or after.id ~= step[1]), `{step[1]} is learned`)
    end
    swipe(plan, 30)
    check(LessonPlan.hint(plan, 30.1, 5, true).id == "Parry", "then parry")
end)
-- Found by Original Astra in review, 2026-12-29.
test("the warning is gone the moment the blow lands", function()
    for _, id in { "Dodge", "Block", "Parry" } do
        local plan = LessonPlan.new()
        for _, before in { "Dodge", "Block", "Parry" } do
            if before == id then
                break
            end
            LessonPlan.learn(plan, before)
        end
        swipe(plan, 0, 2.2)
        check(LessonPlan.hint(plan, 2.19, 5, true).id == id, `{id} is shown until then`)
        for _, at in { 2.21, 2.4 } do
            local after = LessonPlan.hint(plan, at, 5, true)
            check(after == nil or not (after.isDefence or after.isNow), `{id} still shown at {at}`)
        end
    end
end)
test("a dodge after the blow does not count, one that is reported a moment late does", function()
    local late, slow = LessonPlan.new(), LessonPlan.new()
    swipe(late, 0, 2.2)
    did(late, 2.35, "isDodging")
    check(not late.learned.Dodge, "150 ms after the blow")
    swipe(slow, 0, 2.2)
    LessonPlan.hint(slow, 2.21, 5, true)
    did(slow, 2.25, "isDodging")
    check(slow.learned.Dodge, "the news needed 50 ms")
end)
test("only a block that is up when the blow lands counts", function()
    local function block(from: number, to: number): boolean
        local plan = LessonPlan.new()
        LessonPlan.learn(plan, "Dodge")
        swipe(plan, 0, 2.2)
        for step = 0, 26 do
            local at = step / 10
            if math.abs(at - from) < 1e-6 then
                hold(plan, at)
            elseif math.abs(at - to) < 1e-6 then
                LessonPlan.noteState(plan, QUIET, at)
            end
            LessonPlan.hint(plan, at, 5, true)
        end
        return plan.learned.Block == true
    end
    check(not block(0.1, 0.2), "let go two seconds before")
    check(not block(2.4, 2.6), "raised after the blow")
    check(block(0.1, 2.5), "held from the start")
    check(block(2.0, 2.3), "raised in time")
end)
test("the parry hint says when, and only a parry that stopped a blow counts", function()
    local plan = LessonPlan.new()
    LessonPlan.learn(plan, "Dodge")
    LessonPlan.learn(plan, "Block")
    swipe(plan, 0, 2.2)
    check(not LessonPlan.hint(plan, 1.5, 5, true).isNow, "wait")
    check(LessonPlan.hint(plan, 1.95, 5, true).isNow, "now")
    check(math.abs(LessonPlan.hint(plan, 1.1, 5, true).left - 0.5) < 1e-6, "half the time is left")
    did(plan, 1, "isParrying")
    check(LessonPlan.hint(plan, 1.95, 5, true).id == "Parry", "too early does not count")
    LessonPlan.noteParried(plan)
    check(plan.learned.Parry, "learned")
end)
test("nobody gets stuck: a lesson is dropped after three tries", function()
    local plan = LessonPlan.new()
    for try = 1, 3 do
        swipe(plan, try * 10)
        check(LessonPlan.hint(plan, try * 10 + 0.1, 5, true).id == "Dodge", `try {try}`)
        LessonPlan.hint(plan, try * 10 + 5, 5, true)
    end
    swipe(plan, 40)
    check(LessonPlan.hint(plan, 40.1, 5, true).id == "Block", "goes on")
end)
test("fast attacks, recoveries and the attacks of dead enemies teach nothing", function()
    local plan = LessonPlan.new()
    swipe(plan, 0, 0.55)
    check(LessonPlan.hint(plan, 0.1, 5, true).id == "Basic", "too fast to read")
    LessonPlan.noteTell(plan, { sourceId = "e1", tellId = "StalkerRecover", duration = 3, startedAt = 5 }, 5)
    check(LessonPlan.hint(plan, 5.1, 5, true).id == "Basic", "no attack")
    swipe(plan, 10, 2.2, "e1")
    LessonPlan.noteAlive(plan, { e2 = true })
    check(LessonPlan.hint(plan, 10.1, 5, true).id == "Basic", "it is dead")
end)
test("it ends when everything is learned or skipped", function()
    local plan = LessonPlan.new()
    for _, id in LessonPlan.LESSONS do
        check(not LessonPlan.isOver(plan), "too early")
        LessonPlan.learn(plan, id)
    end
    check(LessonPlan.isOver(plan) and LessonPlan.hint(plan, 1, 30, true) == nil, "over")
end)
test("the short lesson of Limitless: walk, strike, the picked power, one dodge, and no slow attacks", function()
    local plan = LessonPlan.new(true)
    check(LessonPlan.hint(plan, 0, 25, true).id == "Approach", "walk")
    check(LessonPlan.hint(plan, 1, 8, true).id == "Basic", "strike")
    -- However long an attack warns, here it teaches nothing by itself.
    swipe(plan, 1)
    check(LessonPlan.hint(plan, 1.1, 8, true).id == "Basic", "no defence in the middle of it")
    LessonPlan.noteHits(plan, 3)
    check(LessonPlan.hint(plan, 2, 8, true).id == "Skill1", "power")
    LessonPlan.noteState(plan, { isDodging = false, isBlocking = false, isParrying = false, skillUsed = true }, 3)
    local dodge = LessonPlan.hint(plan, 4, 8, true)
    check(dodge.id == "Dodge" and not dodge.isDefence, "the dodge waits without a clock")
    check(not LessonPlan.isOver(plan), "one is left")
    LessonPlan.noteState(plan, { isDodging = true, isBlocking = false, isParrying = false, skillUsed = false }, 5)
    check(LessonPlan.isOver(plan) and LessonPlan.hint(plan, 6, 8, true) == nil, "over")
    -- A dodge before its turn counts too.
    local quick = LessonPlan.new(true)
    LessonPlan.noteState(quick, { isDodging = true, isBlocking = false, isParrying = false, skillUsed = true }, 0)
    LessonPlan.hint(quick, 0, 5, true)
    LessonPlan.noteHits(quick, 3)
    check(LessonPlan.isOver(quick), "knows it all")
end)

test("whoever learned in Limitless starts the tower with what is left, and nobody is taught twice", function()
    local short = LessonPlan.new(true)
    LessonPlan.noteHits(short, 3)
    LessonPlan.noteState(short, { isDodging = true, isBlocking = false, isParrying = false, skillUsed = false }, 0)
    local full = LessonPlan.follow(short, false)
    check(full.learned.Basic and not full.learned.Skill1, "keeps what was learned")
    check(not full.learned.Dodge, "a dodge in time is another lesson")
    check(not LessonPlan.isOver(full), "the defences come")
    for _, id in LessonPlan.LESSONS do
        LessonPlan.learn(full, id)
    end
    check(LessonPlan.isOver(LessonPlan.follow(full, true)), "the tower teaches all of Limitless")
    check(LessonPlan.follow(full, false) == full, "the same plan goes on")
end)

test("the power hint names the attack that this player has", function()
    check(LessonPlan.words("Skill1", "keyboard", Theme, "Frost Bolt") == "Use your power: Frost Bolt", "Frost")
    check(LessonPlan.words("Skill1", "keyboard", Theme) == "Use your power", "unknown yet")
end)

test("a dodge without a clock does not say that a blow is coming", function()
    local calm, key = LessonPlan.words("Dodge", "keyboard", Theme, nil, true)
    check(calm ~= LessonPlan.words("Dodge", "keyboard", Theme) and not string.find(calm, "about to"), calm)
    check(key ~= "", "a key")
end)

test("somebody without XP is new everywhere", function()
    check(FirstRun.isNew({ level = 1, xp = 0 }), "new")
    check(not FirstRun.isNew({ level = 1, xp = 3 }) and not FirstRun.isNew({ level = 2, xp = 0 }) and not FirstRun.isNew(nil), "not new")
end)

test("every hint has words for keyboard, controller and touch", function()
    for _, id in LessonPlan.LESSONS do
        for _, kind in { "keyboard", "gamepad", "touch" } do
            local text, key = LessonPlan.words(id, kind, Theme)
            check(#text > 0 and #text <= 48, `{id} {kind}: {text}`)
            check(#key > 0 and #key <= 12, `{id} {kind}: {key}`)
        end
    end
end)

test("the hint names the button of the device in use", function()
    local names: any = {
        actionNames = { Basic = "Attack", Block = "Guard", Dodge = "Dodge" },
        controllerKeybinds = { Basic = "RT", Block = "LB", Dodge = "B" },
        keybinds = { Basic = "LMB", Block = "q", Dodge = "Shift" },
    }
    local expected = {
        keyboard = { Basic = "CLICK", Block = "HOLD Q", Dodge = "SHIFT" },
        gamepad = { Basic = "RT", Block = "HOLD LB", Dodge = "B" },
        touch = { Basic = "ATTACK", Block = "HOLD GUARD", Dodge = "DODGE" },
    }
    for kind, keys in expected :: any do
        for id, key in keys do
            local _, shown = LessonPlan.words(id, kind, names)
            check(shown == key, `{kind} {id}: {shown}`)
        end
    end
end)
test("a lunge is taught like a swipe, its time runs down, and a dead enemy takes only its own hint along", function()
    local plan = LessonPlan.new()
    LessonPlan.noteTell(plan, { sourceId = "e1", tellId = "StalkerLunge", duration = 3, startedAt = 50 }, 50)
    LessonPlan.noteAlive(plan, { e1 = true })
    local first = LessonPlan.hint(plan, 50.3, 5, true)
    check(first.id == "Dodge" and first.isDefence, "a defence")
    check(math.abs(first.left - 0.9) < 1e-6, `{first.left} of the time is left`)
    check(math.abs(LessonPlan.hint(plan, 52.7, 5, true).left - 0.1) < 1e-6, "runs down")
    LessonPlan.noteAlive(plan, { e2 = true })
    check(not LessonPlan.hint(plan, 52.8, 5, true).isDefence, "gone with its enemy")
end)

if #failures > 0 then
    error(`{#failures} of {count} first run checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
-- Somebody who strikes first and kills every attacker during its warning still sees all three defences, then the first again.
do
    local Lessons = require("../src/client/Combat/LessonPlan") :: any
    local plan = Lessons.new()
    for round, id in { "Dodge", "Block", "Parry", "Dodge" } do
        local at = round * 10
        Lessons.noteTell(plan, { sourceId = `s{round}`, tellId = "StalkerSwipe", duration = 2, startedAt = at }, at)
        local shown = Lessons.hint(plan, at + 0.5, 20, true)
        assert(shown and shown.id == id, `attacker {round} teaches {shown and shown.id}, not {id}`)
        Lessons.noteAlive(plan, {})
        assert(not plan.learned[id], "a hint cut short is not learned")
    end
    -- An attack that lands is tried again at once, as before.
    plan = Lessons.new()
    for round = 1, 2 do
        local at = round * 10
        Lessons.noteTell(plan, { sourceId = "s", tellId = "StalkerSwipe", duration = 2, startedAt = at }, at)
        assert(Lessons.hint(plan, at + 0.5, 20, true).id == "Dodge", "a failed dodge comes again")
        Lessons.hint(plan, at + 3, 20, true)
    end
end

print(`First run checks passed ({count})`)
