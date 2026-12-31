-- Run through check_adapter.py, which inserts the real adapter. StarterPower and TowerService are the real ones.
-- Expected values come from C01, C03, C12, C13 and API_CONTRACTS.md.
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
local function loadSnapshotAdapter(): any
    local game = { GetService = function(_, name) assert(name == "Players") return players end }
    local function warn() warnings += 1 end
    -- INSERT SNAPSHOT
end
local SnapshotAdapter = loadSnapshotAdapter()

local function remote(name: string): any
    return {
        Name = name, OnServerEvent = signal(), sent = {},
        IsA = function(_, class) return class == "RemoteEvent" end,
        FireClient = function(self, player, payload) table.insert(self.sent, { player = player, payload = payload }) end,
    }
end
local function setup(change: any?): any
    local s: any = { now = 100, runs = 0, published = {}, states = {}, sent = {} }
    s.ada, s.bo = { name = "ada", Parent = players }, { name = "bo", Parent = players }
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
        onRunChanged = function(player, snapshot)
            s.states[player] = snapshot
            table.insert(s.sent, `run {player.name} {snapshot.phase}`)
        end,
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

-- Lost updates (C13)
local function recovery(publishState: any?): any
    players.PlayerRemoving = signal()
    local s = setup()
    s.ask = remote("RequestSnapshot")
    s.publishState = publishState or function(player)
        table.insert(s.sent, `state {player.name}`)
        return true
    end
    s.stop = SnapshotAdapter.bind(s.ask, s.publishState, s.tower.Publish, function() return s.now end)
    -- What the server sends because of one request, in order.
    function s.lost(player: any, ...: any): string
        table.clear(s.sent)
        s.ask.OnServerEvent.fire(player, ...)
        return table.concat(s.sent, ", ")
    end
    return s
end
test("a player without a run gets only their own state again", function()
    local s = recovery()
    equal(s.lost(s.ada), "state ada")
end)
test("a player in a run gets their state first and then that run", function()
    local s = recovery()
    s.send(s.choose, s.ada, FLAME)
    s.send(s.enter, s.ada, SOLO)
    equal(s.lost(s.ada), "state ada, run ada Combat")
    equal(s.lost(s.bo), "state bo")
end)
test("a lost victory comes back with the same deadline, and nothing about it after the return", function()
    local s = recovery()
    s.send(s.choose, s.ada, FLAME)
    s.send(s.enter, s.ada, SOLO)
    s.tower.OnEncounterCleared(s.states[s.ada].encounterId)
    local deadline = s.states[s.ada].returnsAt
    s.now += 2
    equal(s.lost(s.ada), "state ada, run ada Cleared")
    equal(s.states[s.ada].returnsAt, deadline)
    s.now += 4
    s.tower.Step()
    equal(s.lost(s.ada), "state ada")
end)
test("nothing in the request changes the answer", function()
    local s = recovery()
    s.send(s.choose, s.ada, FLAME)
    s.send(s.enter, s.ada, SOLO)
    for _, payload in { {}, { version = 1 }, { version = 9 }, { health = 999, xp = 50, floor = 5 }, "Solo", 7, false } :: { any } do
        s.now += 2
        equal(s.lost(s.ada, payload), "state ada, run ada Combat")
    end
    s.now += 2
    equal(s.lost(s.ada, {}, s.bo), "state ada, run ada Combat")
end)
test("each player is answered once per 2 seconds, and asking too soon does not extend the wait", function()
    local s = recovery()
    equal(s.lost(s.ada), "state ada")
    equal(s.lost(s.ada), "")
    equal(s.lost(s.bo), "state bo", "the other player")
    s.now = 101.9
    equal(s.lost(s.ada), "")
    s.now = 102
    equal(s.lost(s.ada), "state ada")
    equal(#s.rejected.sent, 0, "refusals")
end)
test("a run is held back until the player's state can be sent with it", function()
    local ready = false
    local s
    s = recovery(function(player)
        if ready then
            table.insert(s.sent, `state {player.name}`)
        end
        return ready
    end)
    s.send(s.choose, s.ada, FLAME)
    s.send(s.enter, s.ada, SOLO)
    equal(s.lost(s.ada), "")
    ready = true
    s.now += 2
    equal(s.lost(s.ada), "state ada, run ada Combat")
end)
test("an error is logged, and the next request still works", function()
    local broken = true
    local s
    s = recovery(function(player)
        assert(not broken, "no profile yet")
        table.insert(s.sent, `state {player.name}`)
        return true
    end)
    local before = warnings
    equal(s.lost(s.ada), "")
    equal(warnings, before + 1)
    broken = false
    s.now += 2
    equal(s.lost(s.ada), "state ada")
end)
test("a player who left gets nothing, and their wait is forgotten", function()
    local s = recovery()
    s.lost(s.ada)
    players.PlayerRemoving.fire(s.ada)
    equal(s.lost(s.ada), "state ada")
    s.now += 2
    s.ada.Parent = nil
    equal(s.lost(s.ada), "")
end)
test("disconnecting stops the answers and leaves no listeners", function()
    local s = recovery()
    s.disconnect()
    equal(s.lost(s.ada), "state ada")
    s.stop()
    s.now += 2
    equal(s.lost(s.ada), "")
    assert(s.ask.OnServerEvent.empty() and players.PlayerRemoving.empty(), "still listening")
end)
test("cancelling still works after a double tap, and has a limit of its own", function()
    local s = setup()
    local asked: { string } = {}
    s.disconnect()
    local stop = Adapter.bind({
        ChoosePower = s.choose, StartRun = s.enter, RequestRejected = s.rejected, power = s.power,
        startRun = function(_player: any, modeId: string)
            table.insert(asked, modeId)
            return { ok = true }
        end,
        publish = function() return true end,
    }, function() return s.now end)
    for _, mode in { "Duo", "Duo", "Cancel", "Cancel", "Cancel", "Duo" } do
        s.enter.OnServerEvent.fire(s.ada, { modeId = mode })
        s.now += 0.1
    end
    equal(table.concat(asked, " "), "Duo Duo Cancel Cancel")
    stop()
end)
test("a wrong remote or a missing publisher is refused before anything is connected", function()
    local s = recovery()
    s.disconnect()
    s.stop()
    local publishRun = s.tower.Publish
    assert(not pcall(SnapshotAdapter.bind, remote("Other"), s.publishState, publishRun), "wrong remote accepted")
    assert(not pcall(SnapshotAdapter.bind, nil, s.publishState, publishRun), "missing remote accepted")
    assert(not pcall(SnapshotAdapter.bind, s.ask, nil, publishRun), "missing state accepted")
    assert(not pcall(SnapshotAdapter.bind, s.ask, s.publishState, nil), "missing run accepted")
    assert(s.ask.OnServerEvent.empty() and players.PlayerRemoving.empty(), "still listening")
end)

if #failures > 0 then
    error(`{#failures} of {count} session request checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Session request checks passed ({count})`)
