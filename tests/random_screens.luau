--!strict
-- The player's own screen at random. No Roblox instances.
-- Enemies: every kind plays every attack, cut off at any moment, with lost frames, late news and a clock that jumps.
-- Keys: random presses go through the client's gate to the real combat rules over a slow connection.
-- Messages: whatever arrives, the checks and the sounds never stop with an error.
-- Run: luau tests/random_screens.luau   (more: -a 200)
local ActionGate = require("../src/client/Combat/ActionGate") :: any
local CombatService = require("../src/server/Combat/CombatService") :: any
local EnemyClips = require("../src/client/Effects/EnemyClips") :: any
local HitFeed = require("../src/client/Combat/HitFeed") :: any
local Router = require("../src/client/Audio/Router") :: any
local Skills = require("../src/shared/Skills") :: any
local StalkerMotion = require("../src/client/Effects/StalkerMotion") :: any
local UIState = require("../src/client/UI/Slice0UIState") :: any

local GAMES = tonumber((...)) or 20
local LOUD = (...) ~= nil

local function dice(seed: number): (number, number) -> number
    local state = seed * 7919 % 2147483646 + 1
    return function(low: number, high: number): number
        state = state * 48271 % 2147483647
        return low + (high - low) * state / 2147483647
    end
end
local function picker(random: (number, number) -> number): ({ any }) -> any
    return function(list: { any }): any
        return list[math.min(math.floor(random(0, 1) * #list) + 1, #list)]
    end
end

local failures: { string } = {}
local function test(name: string, body: (seed: number) -> ())
    local bad = 0
    for seed = 1, GAMES do
        local ok, err = pcall(body, seed)
        if not ok then
            bad += 1
            if bad <= 6 then
                table.insert(failures, `{name}, seed {seed}: {err}`)
            end
        end
    end
    if bad > 6 then
        table.insert(failures, `{name}: {bad} of {GAMES} in all`)
    end
end

-- Everything a server can write into "Pose".
local KINDS: { string }, WARNINGS: { string } = {}, {}
for kind in EnemyClips.STANCES do
    table.insert(KINDS, kind)
end
for _, file in { "DepthsClips", "CrimsonClips", "ShatteredClips", "FallenClips", "BossClips" } do
    local realm = (require :: any)("../src/client/Effects/" .. file)
    for name in realm.CLIPS do
        table.insert(WARNINGS, name)
    end
end
for _, name in { "StalkerSwipe", "StalkerLunge", "CantorLine", "WardenSlam", "WardenGuard" } do
    if EnemyClips.get(name) then
        table.insert(WARNINGS, name)
    end
end
table.sort(KINDS)
table.sort(WARNINGS)
local OTHER: { string } = { "Idle", "Idle", "Stagger", "SomethingNew", "", "OtherRecover" }
for name in EnemyClips.HELD do
    table.insert(OTHER, name)
end
for name in EnemyClips.ENTRANCES do
    table.insert(OTHER, name)
end
table.sort(OTHER)

local widest, where = 0, ""
test("enemies keep moving", function(seed: number)
    local random = dice(seed)
    local pick = picker(random)
    for _, kind in KINDS do
        local state = StalkerMotion.new(seed, kind)
        local pose, attack, warnedAt, seconds = "Idle", nil :: string?, nil :: number?, nil :: number?
        local age, clock, news = random(-1, 1), 100, 0
        for frame = 1, 600 do
            local deltaTime = if random(0, 1) < 0.02 then random(0, 2) else random(0.004, 0.034)
            clock += deltaTime
            age += deltaTime
            if random(0, 1) < 0.04 then
                pose = pick({ WARNINGS, WARNINGS, { "StalkerRecover" }, OTHER })
                pose = if type(pose) == "table" then pick(pose) else pose
                news = random(0, 0.1)
                if EnemyClips.get(pose) and random(0, 1) < 0.9 then
                    attack, warnedAt, seconds = pose, clock, if random(0, 1) < 0.05 then 0 else random(0.2, 2)
                end
            end
            news -= deltaTime
            if random(0, 1) < 0.03 then
                StalkerMotion.flinch(state)
            end
            local isOut = news <= 0 and warnedAt ~= nil
            local motion = StalkerMotion.step(state, {
                deltaTime = deltaTime, speed = random(0, 60), pose = pose, age = age, reduced = random(0, 1) < 0.1,
                attack = if isOut then attack else nil,
                -- Two clocks: the server's can be a little behind.
                attackAge = if isOut then clock - (warnedAt :: number) + random(-0.05, 0.05) else nil,
                attackSeconds = if isOut then seconds else nil,
            })
            for _, channel in StalkerMotion.CHANNELS do
                local value = motion[channel]
                if value ~= value or math.abs(value) > 400 then
                    error(`{kind} in {pose} after {attack}, frame {frame}: {channel} is {value}`, 0)
                elseif math.abs(value) > widest then
                    widest, where = math.abs(value), `{kind} {pose} {channel}`
                end
            end
        end
    end
end)

local presses, refusals = 0, 0
local why: { [string]: number } = {}
test("keys", function(seed: number)
    local random = dice(seed)
    local pick = picker(random)
    local powerId, level = pick({ "Flame", "Lightning", "Frost" }), pick({ 1, 5, 12, 20, 40, 100 })
    local skills = Skills.open(powerId, level)
    local now, delay = 0, random(0, 0.2)
    local player: any = { Name = "tester" }
    local service = CombatService.new({
        now = function() return now end,
        getPose = function() return { position = vector.zero, facing = vector.create(0, 0, -1) } end,
        getPing = function() return delay end, dash = function() end, setMoveMultiplier = function() end, spawnCharacter = function() end,
        getLevel = function() return level end, getSkills = function() return skills end,
    }, {
        getTargets = function() return { { id = "e", position = vector.create(0, 0, -5), radius = 1.5 } } end,
        damage = function() return true end, stagger = function() end, slow = function() end,
    }, function() end)
    service.SpawnPlayer(player)
    service.BindEncounter(player, "fight")
    local gate = ActionGate.new()
    ActionGate.learn(gate, skills)
    local wire: { { at: number, run: () -> () } } = {}
    local function later(run: () -> ())
        table.insert(wire, { at = now + delay, run = run })
    end
    local function publish()
        local state = service.GetCombatState(player)
        local ends = service.GetCooldownEndsAt(player)
        later(function()
            ActionGate.sync(gate, { mana = state.mana, cooldownEndsAt = ends })
        end)
    end
    local function send(id: string)
        ActionGate.sent(gate, id, now)
        presses += 1
        later(function()
            local result = service.HandleAction(player, { actionId = id, aim = vector.create(0, 0, -1) })
            if result.ok then
                publish()
            else
                refusals += 1
                why[`{id} {result.reason}`] = (why[`{id} {result.reason}`] or 0) + 1
                later(function()
                    ActionGate.refused(gate, id, result.reason, now)
                end)
            end
        end)
    end
    local ids = { "Basic", "Basic", "Basic", "Dodge", "Parry", "Block", "Skill1", "Skill2", "Skill3", "Ultimate" }
    local released = 0
    local function frame(isPlaying: boolean)
        now += 1 / 60
        while #wire > 0 and wire[1].at <= now do
            local news = wire[1]
            table.remove(wire, 1)
            news.run()
        end
        service.Step()
        if random(0, 1) < 0.15 then
            publish()
        end
        if isPlaying and random(0, 1) < 0.12 then
            local id = pick(ids)
            if ActionGate.press(gate, id, now) == "Send" then
                send(id)
                if id == "Block" then
                    released = now + random(0.05, 0.6)
                end
            end
        end
        if released > 0 and now >= released then
            released = 0
            later(function()
                service.HandleAction(player, { actionId = "Block", aim = vector.zero, released = true })
                publish()
            end)
        end
        if isPlaying and random(0, 1) < 0.02 then
            ActionGate.hold(gate, random(0, 1) < 0.5)
        end
        local id = ActionGate.step(gate, now)
        if id then
            send(id)
        end
        if gate.mana ~= gate.mana then
            error("mana is not a number", 0)
        end
    end
    for _ = 1, 60 * 60 do
        frame(true)
    end
    -- After a rest every key works again.
    ActionGate.hold(gate, false)
    for _ = 1, 60 * 60 do
        frame(false)
    end
    for _, id in { "Basic", "Dodge", "Parry", "Block", "Skill1", "Skill2", "Skill3", "Ultimate" } do
        if skills[id] or not table.find({ "Skill2", "Skill3", "Ultimate" }, id) then
            local answer, reason = ActionGate.press(gate, id, now)
            if answer ~= "Send" then
                error(`{powerId} {level}: {id} is still {answer} {reason} after a minute of rest`, 0)
            end
        end
    end
end)

-- Something of any type, sometimes nearly right.
local function junk(random: (number, number) -> number, pick: ({ any }) -> any, depth: number): any
    local kind = math.floor(random(0, 11))
    if kind == 0 then return nil
    elseif kind == 1 then return 0 / 0
    elseif kind == 2 then return math.huge
    elseif kind == 3 then return random(-1e9, 1e9)
    elseif kind == 4 then return math.floor(random(-3, 200))
    elseif kind == 5 then return pick({ "", "Combat", "Cleared", "Boss", "Defeat", "StalkerSwipe", "run1", "Flame" })
    elseif kind == 6 then return random(0, 1) < 0.5
    elseif kind == 7 then return vector.create(1, 2, 3)
    elseif depth <= 0 then return {}
    end
    local made: { [any]: any } = {}
    for index = 1, math.floor(random(0, 4)) do
        made[if random(0, 1) < 0.5 then index else pick({ "enemyId", "health", "maxHealth", "isBoss", "archetypeId", "Basic" })] = junk(random, pick, depth - 1)
    end
    return made
end
test("messages", function(seed: number)
    local random = dice(seed)
    local pick = picker(random)
    local function good(kind: string, revision: number): any
        if kind == "State" then
            return {
                version = 1, revision = revision, level = 3, xp = 5, xpToNextLevel = 90, gold = 12, health = math.floor(random(0, 100)),
                maxHealth = 100, mana = random(0, 100), maxMana = 100, cooldownEndsAt = { Basic = 4 }, isDodging = false,
                isParrying = random(0, 1) < 0.3, isBlocking = false, isStunned = false, activeStatuses = {}, powerId = "Flame",
            }
        elseif kind == "Run" then
            local enemies = {}
            for index = 1, math.floor(random(0, 4)) do
                enemies[index] = { enemyId = "e" .. index, archetypeId = "HollowStalker", health = math.floor(random(0, 60)), maxHealth = 60, isBoss = index == 3 }
            end
            return { version = 1, revision = revision, runId = "run1", floor = 1, phase = pick({ "Combat", "Boss", "Cleared", "Defeat" }), enemies = enemies }
        end
        return { sourceId = "e1", tellId = "StalkerSwipe", duration = 0.8, startedAt = revision }
    end
    local checks = {
        State = UIState.isStateSnapshot, Run = UIState.isRunSnapshot, Tell = UIState.isTellSnapshot,
    }
    local router, feed, now = Router.new(), HitFeed.new(), 0
    for revision = 1, 400 do
        now += random(0, 0.3)
        local kind = pick({ "State", "Run", "Tell" })
        local message = good(kind, revision)
        assert(checks[kind](message) == true, `a good {kind} was refused`)
        for _ = 1, math.floor(random(0, 3)) do
            local fields = {}
            for field in message do
                table.insert(fields, field)
            end
            table.sort(fields)
            message[pick(fields)] = junk(random, pick, 3)
        end
        if random(0, 1) < 0.1 then
            message = junk(random, pick, 3)
        end
        local passes = checks[kind](message)
        assert(type(passes) == "boolean", `{kind}: {passes}`)
        UIState.isCurrent({}, kind, message)
        Router.route(router, { kind = kind, snapshot = message }, now)
        -- Only what passed goes further.
        if passes and kind == "Run" then
            HitFeed.finalKills(message, HitFeed.run(feed, message))
        elseif passes and kind == "State" then
            HitFeed.state(feed, message, now)
        end
        Router.route(router, junk(random, pick, 2), now)
    end
end)

if LOUD then
    print("widest", widest, where, #KINDS, #WARNINGS)
    print("presses", presses, "refused", refusals)
    for what, times in why do
        print("   ", what, times)
    end
end
if #failures > 0 then
    error(`Random screens went wrong:\n{table.concat(failures, "\n")}`, 0)
end
print(`Random screens passed: {GAMES} rounds`)
