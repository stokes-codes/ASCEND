--!strict
-- The lobby as a place of its own: who travels where, who waits for whom there, and who comes home.
local Arrival = require("../src/server/Places/Arrival") :: any
local Departure = require("../src/server/Places/Departure") :: any
local Modes = require("../src/shared/Modes") :: any
local Places = require("../src/shared/Places") :: any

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
        error(`{label or "value"}: expected {tostring(expected)}, got {tostring(actual)}`, 2)
    end
end
local function refused(result: any, reason: string)
    equal(result.ok, false)
    equal(result.reason, reason)
end
local ada, bo, cy = { name = "Ada" }, { name = "Bo" }, { name = "Cy" }

local function lobby(): any
    local g: any = { now = 100, sent = {}, waiting = {}, crossing = {}, notReady = {}, noBody = {} }
    g.service = Departure.new({
        now = function() return g.now end,
        isReady = function(player: any) return not g.notReady[player] end,
        hasBody = function(player: any) return not g.noBody[player] end,
        send = function(team: any, place: string, data: any, isGoing: any, done: any)
            table.insert(g.sent, { team = table.clone(team), place = place, data = data, isGoing = isGoing, done = done })
        end,
        onWaiting = function(player: any, waiting: any) g.waiting[player] = waiting end,
        onCrossing = function(player: any, place: string?, failed: boolean) g.crossing[player] = if failed then "failed" else place end,
    }, Modes)
    return g
end
local function arrivals(place: string): any
    local g: any = { now = 100, begun = {}, home = {}, body = {}, waiting = {}, inRun = {} }
    g.service = Arrival.new({
        now = function() return g.now end,
        isReady = function(player: any) return g.body[player] == true end,
        begin = function(player: any, mode: string)
            table.insert(g.begun, player.name .. " " .. mode)
            g.inRun[player] = not g.broken
            return { ok = not g.broken, reason = "Unavailable" }
        end,
        isInRun = function(player: any) return g.inRun[player] == true end,
        goHome = function(player: any, data: any)
            table.insert(g.home, player.name)
            g.homeData = data
        end,
        onWaiting = function(player: any, waiting: any) g.waiting[player] = waiting end,
    }, Modes, place)
    function g.arrive(player: any, data: any)
        g.service.Arrive(player, data)
        g.body[player] = true
        g.service.Step()
    end
    return g
end
local function ticket(mode: string): any
    return Departure.ticket(Modes.get(mode))
end

test("without all places set there is one place for everything", function()
    equal(Places.isSplit({ Lobby = 0, Tower = 0, Limitless = 0 }), false)
    equal(Places.isSplit({ Lobby = 5, Tower = 6, Limitless = 0 }), false)
    equal(Places.isSplit({ Lobby = 5, Tower = 6, Limitless = 6 }), false, "one place cannot be two")
    local ids = { Lobby = 5, Tower = 6, Limitless = 7 }
    equal(Places.isSplit(ids), true)
    equal(Places.roleOf(6, ids), "Tower")
    equal(Places.roleOf(5, ids), "Lobby")
    equal(Places.roleOf(0, ids), "Whole", "a file that is not published")
    equal(Places.roleOf(99, ids), "Whole")
    equal(Places.roleOf(6, { Lobby = 5, Tower = 6, Limitless = 0 }), "Whole")
    equal(Places.roleOf(1), "Whole", "Joshua has not made the places yet")
end)
test("every way to play leads to a place there is", function()
    for _, mode in Modes.list do
        equal(Places.ids[mode.world] ~= nil, true, mode.id)
    end
end)
test("alone the pick decides the place and nobody waits", function()
    local g = lobby()
    equal(g.service.BeginRun(ada, "Solo").ok, true)
    equal(g.sent[1].place, "Tower")
    equal(g.sent[1].data.mode, "Solo")
    equal(g.crossing[ada], "Tower")
    equal(g.service.BeginRun(bo, "Limitless").ok, true)
    equal(g.sent[2].place, "Limitless")
    equal(#g.sent[2].team, 1)
    refused(g.service.BeginRun(ada, "Limitless"), "Conflict")
    refused(g.service.BeginRun(ada, "Cancel"), "Conflict")
    equal(#g.sent, 2)
end)
test("a team travels together, once it is complete", function()
    local g = lobby()
    equal(g.service.BeginRun(ada, "LimitlessDuo").ok, true)
    equal(g.waiting[ada].count, 1)
    equal(#g.sent, 0)
    equal(g.service.BeginRun(ada, "Duo").ok, true)
    equal(g.service.BeginRun(bo, "LimitlessDuo").ok, true)
    equal(#g.sent, 0, "one waits for the tower, one for the arena")
    equal(g.service.BeginRun(cy, "Duo").ok, true)
    equal(#g.sent, 1)
    equal(#g.sent[1].team, 2)
    equal(g.sent[1].place, "Tower")
    equal(g.sent[1].data.size, 2)
    equal(g.waiting[ada], nil)
    equal(g.service.BeginRun(bo, "Cancel").ok, true)
    refused(g.service.BeginRun(bo, "Cancel"), "WrongPhase")
end)
test("a pick that is no mode, or without a power, goes nowhere", function()
    local g = lobby()
    refused(g.service.BeginRun(ada, "Nonsense"), "Invalid")
    refused(g.service.BeginRun(ada, 7), "Invalid")
    g.notReady[ada] = true
    refused(g.service.BeginRun(ada, "Solo"), "Unavailable")
    equal(#g.sent, 0)
end)
test("whoever could not travel stays, is told and can pick again", function()
    local g = lobby()
    g.service.BeginRun(ada, "Duo")
    g.service.BeginRun(bo, "Duo")
    g.sent[1].done({ bo })
    equal(g.crossing[bo], "failed")
    equal(g.crossing[ada], "Tower")
    equal(g.service.BeginRun(bo, "Solo").ok, true)
    -- An answer from the first try must not free them from the second.
    g.sent[1].done({ bo })
    equal(g.crossing[bo], "Tower")
end)
test("somebody whose journey never answers is free after a while", function()
    local g = lobby()
    g.service.BeginRun(ada, "Solo")
    g.now += 30
    g.service.Step()
    equal(g.crossing[ada], "Tower")
    g.now += 60
    g.service.Step()
    equal(g.crossing[ada], "failed")
    equal(g.service.BeginRun(ada, "Solo").ok, true)
end)
test("a journey ends for whoever left, gave up waiting or picked again", function()
    local g = lobby()
    g.service.BeginRun(ada, "Duo")
    g.service.BeginRun(bo, "Duo")
    local first = g.sent[1].isGoing
    equal(first(ada), true)
    equal(first(cy), false, "never on it")
    g.service.HandlePlayerLeaving(bo)
    equal(first(bo), false, "left the game")
    equal(first(ada), true)
    g.now += 60
    g.service.Step()
    equal(first(ada), false, "waited long enough")
    g.service.BeginRun(ada, "Limitless")
    equal(first(ada), false, "on another one now")
    equal(g.sent[2].isGoing(ada), true)
end)
test("leaving the lobby leaves the line", function()
    local g = lobby()
    g.service.BeginRun(ada, "Duo")
    g.service.HandlePlayerLeaving(ada)
    g.service.BeginRun(bo, "Duo")
    equal(#g.sent, 0)
end)

test("over there the run starts when the whole team has arrived", function()
    local g = arrivals("Tower")
    g.arrive(ada, ticket("Duo"))
    equal(#g.begun, 0)
    equal(g.waiting[ada].count, 1)
    equal(g.waiting[ada].size, 2)
    g.arrive(bo, ticket("Duo"))
    equal(table.concat(g.begun, ","), "Ada Duo,Bo Duo")
    equal(g.waiting[ada], nil)
    g.service.Step()
    equal(#g.begun, 2, "only once")
end)
test("a teammate who never arrives does not hold the others for ever", function()
    local g = arrivals("Limitless")
    g.arrive(ada, ticket("LimitlessTrio"))
    g.now += 5
    g.arrive(bo, ticket("LimitlessTrio"))
    g.now += 26
    g.service.Step()
    equal(table.concat(g.begun, ","), "Ada LimitlessDuo,Bo LimitlessDuo", "a smaller team")
    g.arrive(cy, ticket("LimitlessTrio"))
    equal(table.concat(g.home, ","), "Cy", "too late for this one")
end)
test("a teammate who leaves on the way is not waited for", function()
    local g = arrivals("Tower")
    g.arrive(ada, ticket("Duo"))
    g.arrive(bo, nil)
    equal(table.concat(g.home, ","), "Bo", "without a ticket")
    g.service.HandlePlayerLeaving(ada)
    g.now += 60
    g.service.Step()
    equal(#g.begun, 0)
end)
test("whoever arrives twice counts once", function()
    local g = arrivals("Tower")
    g.service.Arrive(ada, ticket("Duo"))
    g.service.Arrive(ada, ticket("Duo"))
    equal(g.waiting[ada].count, 1)
    g.arrive(bo, ticket("Duo"))
    g.body[ada] = true
    g.service.Step()
    equal(table.concat(g.begun, ","), "Ada Duo,Bo Duo")
    g.service.Arrive(ada, ticket("Duo"))
    equal(#g.home, 0, "and is not sent home from their own run")
end)
test("a team never gets bigger than its ticket", function()
    local g = arrivals("Tower")
    for _, player in { ada, bo, cy } do
        g.body[player] = true
        g.service.Arrive(player, ticket("Duo"))
    end
    equal(g.waiting[ada].count, 2)
    g.service.Step()
    equal(table.concat(g.begun, ","), "Ada Duo,Bo Duo")
    equal(table.concat(g.home, ","), "Cy")
end)
test("who still waits sees that somebody left", function()
    local g = arrivals("Tower")
    g.service.Arrive(ada, ticket("Trio"))
    g.service.Arrive(bo, ticket("Trio"))
    equal(g.waiting[ada].count, 2)
    g.service.HandlePlayerLeaving(bo)
    equal(g.waiting[ada].count, 1)
end)
test("a ticket is checked: it is no secret and may be made up", function()
    for _, bad in { nil, 5, {}, { version = 1 }, { version = 1, mode = "Limitless", size = 1 }, { version = 2, mode = "Solo", size = 1 }, { version = 1, mode = "Solo", size = 4 } } :: { any } do
        local g = arrivals("Tower")
        g.arrive(ada, bad)
        equal(#g.begun, 0)
        equal(#g.home, 1)
    end
end)
test("after the run everybody goes back to the lobby, once, with what they reached", function()
    local g = arrivals("Limitless")
    g.arrive(ada, ticket("Limitless"))
    equal(#g.home, 0)
    g.inRun[ada] = nil
    g.service.Returned(ada, "r|3|40|90")
    equal(#g.home, 1)
    equal(g.homeData.result, "r|3|40|90")
    equal(g.homeData.mode, "Limitless")
    g.service.Returned(ada, "r|3|40|90")
    g.service.Step()
    equal(#g.home, 1)
end)
test("a run that cannot start sends everybody home", function()
    local g = arrivals("Tower")
    g.broken = true
    g.arrive(ada, ticket("Solo"))
    equal(#g.home, 1)
end)
test("the lobby shows a result only when it looks like one", function()
    equal(Arrival.result({ version = 1, mode = "Limitless", result = "a-b|3|40|90" }, Modes), "a-b|3|40|90")
    for _, bad in { nil, {}, { version = 1, result = 5 }, { version = 1, mode = "Limitless", result = string.rep("9", 500) }, { version = 1, mode = "Limitless", result = "<b>|1|2|3" }, { version = 1, mode = "Solo", result = "a|1|2|3" } } :: { any } do
        equal(Arrival.result(bad, Modes), nil)
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} place checks failed:\n  ` .. table.concat(failures, "\n  "))
end
print(`Place checks passed ({count})`)
