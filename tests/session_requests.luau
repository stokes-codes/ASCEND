-- Run through check_adapter.py, which inserts the real adapter. StarterPower and TowerService are the real ones.
-- Expected values come from C01, C03, C12 and API_CONTRACTS.md.
local StarterPower = require("./Powers/StarterPower") :: any
local TowerService = require("./Tower/TowerService") :: any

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

local function signal(): any
    local listeners = {}
    return {
        Connect = function(_, callback)
            listeners[callback] = true
            return { Disconnect = function() listeners[callback] = nil end }
        end,
        fire = function(...)
            for callback in table.clone(listeners) do
                callback(...)
            end
        end,
        empty = function() return next(listeners) == nil end,
    }
end
local players = { PlayerRemoving = signal() }
local warnings = 0
local function loadAdapter(): any
    local game = { GetService = function(_, name) assert(name == "Players") return players end }
    local script = { Parent = { Parent = {
        ServiceTypes = "./ServiceTypes", Powers = { StarterPower = "./Powers/StarterPower" },
    } } }
    local function warn() warnings += 1 end
    -- INSERT SESSION
end
local Adapter = loadAdapter()

local function remote(name: string): any
    return {
        Name = name, OnServerEvent = signal(), sent = {},
        IsA = function(_, class) return class == "RemoteEvent" end,
        FireClient = function(self, player, payload) table.insert(self.sent, { player = player, payload = payload }) end,
    }
end
local function setup(change: any?): any
    local s: any = { now = 100, runs = 0, published = {}, states = {}, ada = { Parent = players }, bo = { Parent = players } }
    s.power = StarterPower.new()
    s.tower = TowerService.new({
        now = function() return s.now end,
        newRunId = function()
            s.runs += 1
            return "run" .. s.runs
        end,
        newSeed = function() return 1 end,
        openArena = function() end, enterArena = function() return true end, closeArena = function() end,
    }, {
        combat = {
            GetCombatState = function() return {} end,
            BindEncounter = function() return { ok = true } end,
            UnbindEncounter = function() return { ok = true } end,
            SpawnPlayer = function() end,
        },
        enemies = { SpawnEncounter = function() return { ok = true } end, ClearEncounter = function() end },
        getSnapshots = function() return {} end,
        getPower = s.power.GetPower,
        grantEncounterRewards = function() return { ok = true } end,
        onRunChanged = function(player, snapshot) s.states[player] = snapshot end,
        onReturned = function() end,
        onGrantFailed = function() end,
    })
    s.choose, s.enter, s.rejected = remote("ChoosePower"), remote("StartRun"), remote("RequestRejected")
    s.deps = {
        ChoosePower = s.choose, StartRun = s.enter, RequestRejected = s.rejected,
        power = s.power, startRun = s.tower.BeginRun,
        publish = function(player)
            table.insert(s.published, player)
            return true
        end,
    }
    for key, value in change or {} do
        s.deps[key] = value
    end
    s.disconnect = Adapter.bind(s.deps, function() return s.now end)
    -- Every request waits long enough to stay clear of the request limit.
    function s.send(event: any, player: any, ...: any): string
        s.now += 2
        local before = #s.rejected.sent
        event.OnServerEvent.fire(player, ...)
        local reply = s.rejected.sent[before + 1]
        if not reply then
            return "ok"
        end
        equal(reply.player, player, "who hears about it")
        equal(reply.payload.request, event.Name, "request name")
        for key in reply.payload do
            assert(key == "request" or key == "reason", `unexpected field {key}`)
        end
        return reply.payload.reason
    end
    return s
end
local FLAME = { powerId = "Flame" }
local SOLO = { modeId = "Solo" }

-- Choosing a power
test("choosing Flame works, and only that player gets a fresh snapshot", function()
    local s = setup()
    equal(s.send(s.choose, s.ada, FLAME), "ok")
    equal(s.power.GetPower(s.ada), "Flame")
    equal(s.power.GetPower(s.bo), nil)
    equal(#s.published, 1)
    equal(s.published[1], s.ada)
end)
test("a second choice is refused as Conflict and changes nothing", function()
    local s = setup()
    s.send(s.choose, s.ada, FLAME)
    equal(s.send(s.choose, s.ada, FLAME), "Conflict")
    equal(s.send(s.choose, s.ada, { powerId = "Frost" }), "Conflict")
    equal(s.power.GetPower(s.ada), "Flame")
    equal(#s.published, 1)
end)
test("Lightning and Frost are not available yet, and do not use up the choice", function()
    local s = setup()
    equal(s.send(s.choose, s.ada, { powerId = "Lightning" }), "Unavailable")
    equal(s.send(s.choose, s.ada, { powerId = "Frost" }), "Unavailable")
    equal(s.power.GetPower(s.ada), nil)
    equal(s.send(s.choose, s.ada, FLAME), "ok")
end)
test("a malformed choice is Invalid and chooses nothing", function()
    local s = setup()
    local bad: { any } = {
        "Flame", 5, false, {}, { powerId = "Fire" }, { powerId = "flame" }, { powerId = 5 },
        { powerId = { "Flame" } }, { powerId = "Flame", level = 99 }, { "Flame" },
    }
    for index, payload in bad do
        equal(s.send(s.choose, s.ada, payload), "Invalid", `payload {index}`)
    end
    equal(s.send(s.choose, s.ada), "Invalid", "nothing sent")
    equal(s.send(s.choose, s.ada, FLAME, "extra"), "Invalid", "extra value")
    equal(s.power.GetPower(s.ada), nil)
    equal(#s.published, 0)
end)

-- Entering the tower, with the real TowerService
test("entering without a power is refused", function()
    local s = setup()
    equal(s.send(s.enter, s.ada, SOLO), "Unavailable")
    equal(s.states[s.ada], nil)
end)
test("entering with Flame starts Floor 1 for that player only", function()
    local s = setup()
    s.send(s.choose, s.ada, FLAME)
    equal(s.send(s.enter, s.ada, SOLO), "ok")
    equal(s.states[s.ada].floor, 1)
    equal(s.states[s.ada].phase, "Combat")
    equal(s.states[s.bo], nil)
    equal(#s.published, 2, "snapshots")
end)
test("entering is refused during a fight and during the win countdown, and works again afterwards", function()
    local s = setup()
    s.send(s.choose, s.ada, FLAME)
    s.send(s.enter, s.ada, SOLO)
    equal(s.send(s.enter, s.ada, SOLO), "Conflict")
    s.tower.OnEncounterCleared(s.states[s.ada].encounterId)
    s.tower.Step()
    equal(s.send(s.enter, s.ada, SOLO), "WrongPhase")
    s.now += 5
    s.tower.Step()
    equal(s.send(s.enter, s.ada, SOLO), "ok")
    equal(s.states[s.ada].runId, "run2")
end)
test("a defeat keeps the power for the next run", function()
    local s = setup()
    s.send(s.choose, s.ada, FLAME)
    s.send(s.enter, s.ada, SOLO)
    s.tower.OnPlayerDefeated(s.ada, s.states[s.ada].encounterId)
    s.now += 3
    s.tower.Step()
    equal(s.power.GetPower(s.ada), "Flame")
    equal(s.send(s.enter, s.ada, SOLO), "ok")
end)
test("a malformed entry is Invalid and starts nothing", function()
    local s = setup()
    s.send(s.choose, s.ada, FLAME)
    for index, payload in { "Solo", {}, { modeId = "Party" }, { modeId = 1 }, { modeId = "Solo", floor = 100 } } :: { any } do
        equal(s.send(s.enter, s.ada, payload), "Invalid", `payload {index}`)
    end
    equal(s.send(s.enter, s.ada, SOLO, 100), "Invalid", "extra value")
    equal(s.states[s.ada], nil)
end)

test("only a short piece of text ever reaches the tower", function()
    local received = {}
    local s = setup({ startRun = function(_player, modeId)
        table.insert(received, modeId)
        return { ok = false, reason = "Invalid" }
    end })
    for _, id in { 5, true, {}, string.rep("a", 37) } :: { any } do
        equal(s.send(s.enter, s.ada, { modeId = id }), "Invalid")
    end
    equal(#received, 0)
    s.send(s.enter, s.ada, SOLO)
    equal(received[1], "Solo")
end)

-- Leaving
test("leaving forgets the power, and a player who left is ignored", function()
    local s = setup()
    s.send(s.choose, s.ada, FLAME)
    s.send(s.choose, s.bo, FLAME)
    players.PlayerRemoving.fire(s.ada)
    s.ada.Parent = nil
    equal(s.power.GetPower(s.ada), nil)
    equal(s.power.GetPower(s.bo), "Flame")
    s.choose.OnServerEvent.fire(s.ada, FLAME)
    equal(s.power.GetPower(s.ada), nil)
    equal(#s.rejected.sent, 0)
end)

-- Limits
test("a third press of the same button within a second is RateLimited, and works a second later", function()
    local s = setup()
    local bad = { powerId = "Fire" }
    for _ = 1, 3 do
        s.choose.OnServerEvent.fire(s.ada, bad)
    end
    equal(#s.rejected.sent, 3)
    equal(s.rejected.sent[2].payload.reason, "Invalid")
    equal(s.rejected.sent[3].payload.reason, "RateLimited")
    s.choose.OnServerEvent.fire(s.bo, FLAME)
    equal(s.power.GetPower(s.bo), "Flame", "the other player")
    s.enter.OnServerEvent.fire(s.bo, SOLO)
    equal(s.states[s.bo].phase, "Combat", "the other button")
    s.now += 1
    s.choose.OnServerEvent.fire(s.ada, FLAME)
    equal(s.power.GetPower(s.ada), "Flame")
end)
test("both buttons keep separate limits", function()
    local s = setup()
    s.choose.OnServerEvent.fire(s.ada, FLAME)
    s.choose.OnServerEvent.fire(s.ada, FLAME)
    s.choose.OnServerEvent.fire(s.ada, FLAME)
    s.enter.OnServerEvent.fire(s.ada, SOLO)
    equal(s.states[s.ada].phase, "Combat")
end)
test("a player hears at most 4 refusals a second", function()
    local s = setup()
    for _ = 1, 20 do
        s.choose.OnServerEvent.fire(s.ada, FLAME)
        s.enter.OnServerEvent.fire(s.ada, {})
    end
    equal(#s.rejected.sent, 4)
    s.now += 1
    s.enter.OnServerEvent.fire(s.ada, {})
    equal(#s.rejected.sent, 5)
end)

-- When something breaks
test("an error while entering is reported as Unavailable, and the button keeps working", function()
    local broken = true
    local s = setup({ startRun = function()
        if broken then
            error("arena failed")
        end
        return { ok = true }
    end })
    local before = warnings
    equal(s.send(s.enter, s.ada, SOLO), "Unavailable")
    equal(warnings, before + 1)
    broken = false
    equal(s.send(s.enter, s.ada, SOLO), "ok")
end)
test("a failed snapshot does not turn a choice into a refusal", function()
    local s = setup({ publish = function() error("no profile yet") end })
    equal(s.send(s.choose, s.ada, FLAME), "ok")
    equal(s.power.GetPower(s.ada), "Flame")
end)
test("a reason C12 does not list is sent as Unavailable", function()
    local s = setup({ startRun = function() return { ok = false, reason = "Duplicate" } end })
    equal(s.send(s.enter, s.ada, SOLO), "Unavailable")
end)

-- Binding
test("disconnecting stops both buttons and leaves no listeners", function()
    local s = setup()
    s.disconnect()
    s.choose.OnServerEvent.fire(s.ada, FLAME)
    equal(s.power.GetPower(s.ada), nil)
    assert(s.choose.OnServerEvent.empty() and s.enter.OnServerEvent.empty(), "still listening")
end)
test("a wrong or missing remote is refused before anything is connected", function()
    for _, name in { "ChoosePower", "StartRun", "RequestRejected" } do
        local s = setup()
        s.disconnect()
        s.deps[name] = remote("Other")
        assert(not pcall(Adapter.bind, s.deps), name .. " was accepted")
        s.deps[name] = nil
        assert(not pcall(Adapter.bind, s.deps), name .. " missing was accepted")
        assert(s.choose.OnServerEvent.empty() and s.enter.OnServerEvent.empty(), "still listening")
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} session request checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Session request checks passed ({count})`)
