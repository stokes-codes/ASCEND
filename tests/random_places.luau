--!strict
-- A lobby of its own and the servers behind it, with players who do random things: they pick, cancel, lose their body, leave the
-- game, travel, arrive late or never, play and come home. The real Departure, Arrival and Gathering. Roblox's teleports are
-- played by this file: they take their time, fail, get lost, or answer when nobody listens any more. No Roblox.
-- After every step: nobody is in two places or two lines, the screen shows the true line, teams are whole, and nobody is stuck.
-- Run: luau tests/random_places.luau   (more: -a 1000)
local Arrival = require("../src/server/Places/Arrival") :: any
local Departure = require("../src/server/Places/Departure") :: any
local Gathering = require("../src/server/Tower/Gathering") :: any
local Modes = require("../src/shared/Modes") :: any

local STEP, SECONDS = 0.25, 400
local GAMES = tonumber((...)) or 40
local HOLDERS = { "ada", "bo", "cy", "di", "ed", "flo" }

local function dice(seed: number): (number, number) -> number
    local state = seed * 7919 % 2147483646 + 1
    return function(low: number, high: number): number
        state = state * 48271 % 2147483647
        return low + (high - low) * state / 2147483647
    end
end

local seen: { [string]: number } = {}
local function note(what: string)
    seen[what] = (seen[what] or 0) + 1
end

local function play(seed: number): (any, any)
    local random = dice(seed)
    local function chance(share: number): boolean
        return random(0, 1) < share
    end
    local now = 1000
    local problem = ""
    local function wrong(text: string)
        if problem == "" then
            problem = string.format("game %d at %.2f s: %s", seed, now - 1000, text)
        end
    end
    local later: { { at: number, run: () -> () } } = {}
    local function after(seconds: number, run: () -> ())
        table.insert(later, { at = now + seconds, run = run })
    end

    -- Everybody who ever came. Weak: whoever is in it after a clean-up is still held by the server.
    local everybody: { [any]: string } = setmetatable({}, { __mode = "k" }) :: any
    -- Where everybody is: "lobby", "away" between two places, or a server.
    local online: { [string]: any } = {}
    local servers: { any } = {}
    local lobby: any
    local function join(name: string, ticket: any?)
        local player: any = { name = name, at = "lobby", bodyAt = now + random(0, 3), readyAt = now + random(0, 2), waiting = nil, crossing = nil, since = now }
        online[name], everybody[player] = player, `{name} of {math.floor(now - 1000)} s`
        if ticket and Arrival.result(ticket, Modes) then
            note("result")
        end
    end
    local function hasBody(player: any): boolean
        return now >= player.bodyAt
    end

    local function newServer(place: string): any
        local server: any = { place = place, begun = {}, runs = 0 }
        local line: any
        server.arrival = Arrival.new({
            now = function() return now end,
            isReady = function(player: any) return now >= player.readyAt and hasBody(player) end,
            begin = function(player: any, modeId: string)
                if server.begun[player] then
                    wrong(`{player.name} begins twice`)
                elseif player.at ~= server then
                    wrong(`{player.name} begins where they are not`)
                end
                server.begun[player] = true
                if chance(0.03) then
                    note("not begun")
                    return { ok = false, reason = "Unavailable" }
                end
                return line.Join(player, modeId)
            end,
            isInRun = function(player: any) return player.inRun ~= nil end,
            goHome = function(player: any, ticket: any)
                if player.at ~= server then
                    wrong(`{player.name} is sent home from where they are not`)
                    return
                end
                player.inRun = nil
                line.Leave(player)
                server.arrival.HandlePlayerLeaving(player)
                player.at = "away"
                player.since = now
                note("home")
                after(random(1, 10), function()
                    if online[player.name] == player then
                        join(player.name, ticket)
                    end
                end)
            end,
            onWaiting = function() end,
        }, Modes, place)
        local sizes = {}
        for _, mode in Modes.list do
            sizes[mode.id] = mode.size
        end
        line = Gathering.new({
            sizes = sizes, isReady = function() return true end, hasBody = hasBody, onWaiting = function() end,
            start = function(team: { any }, modeId: string)
                local mode = Modes.get(modeId)
                if mode.world ~= place or #team ~= mode.size then
                    wrong(`{#team} play {modeId} in {place}`)
                end
                note("run of " .. #team)
                server.runs += 1
                if server.runs > 1 then
                    wrong(`a second run in one server`)
                end
                for _, player in team do
                    player.inRun = modeId
                    after(random(3, 40), function()
                        if player.at == server and online[player.name] == player then
                            server.arrival.Returned(player, if place == "Limitless" then "run-1|3|20|61" else nil)
                        end
                    end)
                end
                return { ok = true }
            end,
        })
        server.gone = function(player: any)
            line.Leave(player)
            server.arrival.HandlePlayerLeaving(player)
        end
        table.insert(servers, server)
        return server
    end

    lobby = Departure.new({
        now = function() return now end,
        isReady = function(player: any) return now >= player.readyAt end,
        hasBody = hasBody,
        onWaiting = function(player: any, waiting: any)
            player.waiting = waiting
        end,
        onCrossing = function(player: any, place: string?, hasFailed: boolean)
            player.crossing = place
            player.crossingSince = now
            if hasFailed then
                note("stays")
            end
        end,
        send = function(team: { any }, place: string, ticket: any, isGoing: (any) -> boolean, done: ({ any }) -> ())
            local known: { [any]: boolean } = {}
            local journey = {}
            local mode = Modes.get(ticket.mode)
            if not mode or #team ~= mode.size or ticket.size ~= mode.size or mode.world ~= place then
                wrong(`{#team} travel for {ticket.mode} to {place}`)
            end
            for _, player in team do
                if known[player] or online[player.name] ~= player or player.at ~= "lobby" then
                    wrong(`{player.name} cannot travel`)
                elseif mode.size > 1 and not hasBody(player) then
                    wrong(`{player.name} travels without a body`)
                end
                known[player] = true
                player.journey = journey
            end
            note("travel")
            local server = newServer(place)
            local slow = chance(0.2)
            for _, player in team do
                after(if slow then random(50, 90) else random(0.5, 8), function()
                    local isHere = online[player.name] == player and player.at == "lobby"
                    if chance(0.12) then
                        -- Late answers come too, for whoever left and for whoever has a new journey by now.
                        note("refused")
                        local isOld, before = player.journey ~= journey, player.crossing
                        done({ player })
                        if isOld and before then
                            note("old answer")
                            if player.crossing ~= before then
                                wrong(`an old answer ends the new journey of {player.name}`)
                            end
                        end
                    elseif chance(0.05) then
                        note("no answer")
                    elseif isGoing(player) then
                        if not isHere then
                            wrong(`{player.name} is taken from where they are not`)
                            return
                        end
                        lobby.HandlePlayerLeaving(player)
                        player.at, player.waiting, player.crossing, player.since = "away", nil, nil, now
                        after(random(1, if chance(0.1) then 50 else 12), function()
                            if online[player.name] ~= player then
                                return
                            end
                            player.at, player.since = server, now
                            player.bodyAt, player.readyAt = now + random(0, 4), now + (if chance(0.03) then 500 else random(0, 3))
                            local paper: any = ticket
                            if chance(0.03) then
                                note("bad ticket")
                                paper = ({ {}, "Duo", { version = 1, mode = "Duo", size = 4 }, { version = 1, mode = "Fly", size = 1 } } :: { any })[math.floor(random(1, 4.99))]
                            end
                            server.arrival.Arrive(player, paper)
                        end)
                    elseif isHere and player.crossing then
                        note("too late")
                    end
                end)
            end
        end,
    }, Modes)

    for _, name in HOLDERS do
        join(name)
    end
    local picks: { any } = { "Cancel", "Cancel", "Moon", 5 }
    for _, mode in Modes.list do
        table.insert(picks, mode.id)
        if mode.size > 1 then
            table.insert(picks, mode.id)
        end
    end
    if seed % 3 == 0 then
        local teams = { "Trio", "Squad", "LimitlessTrio", "LimitlessSquad" }
        picks = { teams[seed // 3 % #teams + 1], "Cancel" }
    end
    local function leaveGame(player: any)
        note("left")
        online[player.name] = nil
        if player.at == "lobby" then
            lobby.HandlePlayerLeaving(player)
            if player.waiting then
                wrong(`{player.name} left and still waits`)
            end
        elseif player.at ~= "away" then
            player.at.gone(player)
        end
        after(random(5, 40), function()
            if not online[player.name] then
                join(player.name)
            end
        end)
    end

    local blocked: { [string]: number } = {}
    local function check()
        local lines: { [string]: { any } } = {}
        for _, player in online do
            if player.at == "lobby" then
                if player.waiting then
                    if player.crossing then
                        wrong(`{player.name} waits and travels`)
                    end
                    local line = lines[player.waiting.mode] or {}
                    lines[player.waiting.mode] = line
                    table.insert(line, player)
                end
                if player.crossing and now - player.crossingSince > 60.5 then
                    wrong(`{player.name} travels for ever`)
                end
            elseif player.at == "away" then
                if now - player.since > 60 then
                    wrong(`{player.name} is lost between places`)
                end
            elseif not player.inRun and now - player.since > 31 then
                wrong(`{player.name} stands in {player.at.place} and nothing happens`)
            end
        end
        for _, mode in Modes.list do
            local line = lines[mode.id] or {}
            local fit = 0
            local together: { [any]: number } = {}
            for _, player in line do
                together[player.waiting.owner] = (together[player.waiting.owner] or 0) + 1
            end
            for _, player in line do
                fit += if hasBody(player) then 1 else 0
                if player.waiting.count ~= together[player.waiting.owner] or player.waiting.size ~= mode.size then
                    wrong(`{player.name} reads {player.waiting.count} of {player.waiting.size}, but {together[player.waiting.owner]} are together for {mode.id}`)
                end
            end
            blocked[mode.id] = if fit >= mode.size then (blocked[mode.id] or 0) + 1 else 0
            if blocked[mode.id] > 2 then
                wrong(`{fit} wait for {mode.id} and do not start`)
            end
        end
    end

    while now - 1000 < SECONDS and problem == "" do
        now += STEP
        local ran, err = xpcall(function()
            for index = #later, 1, -1 do
                if later[index].at <= now then
                    (table.remove(later, index) :: any).run()
                end
            end
            for _, name in HOLDERS do
                local player = online[name]
                if player and player.at == "lobby" then
                    if chance(0.05) then
                        local pick = picks[math.floor(random(1, #picks + 0.999))]
                        local before = player.waiting
                        local result = lobby.BeginRun(player, pick)
                        if pick == "Cancel" and result.ok ~= (before ~= nil) then
                            wrong(`{name} cancels {before and before.mode} and hears {result.ok}`)
                        elseif result.ok and pick ~= "Cancel" and not (player.crossing or player.waiting) then
                            wrong(`{name} picked {pick} and nothing happens`)
                        elseif not result.ok and player.waiting ~= before then
                            wrong(`{name} was refused {pick} and lost their line`)
                        end
                        note(if result.ok then "picked" else "not picked")
                    end
                    if chance(0.008) then
                        note("no body")
                        player.bodyAt = now + random(1, 6)
                    end
                end
                if player and chance(0.0015) then
                    leaveGame(player)
                end
            end
            lobby.Step()
            for _, server in servers do
                server.arrival.Step()
            end
            check()
            return nil
        end, function(message: any) return tostring(message) .. "\n" .. debug.traceback() end)
        if not ran then
            wrong(err :: any)
        end
    end
    for _, player in table.clone(online) do
        leaveGame(player)
    end
    if problem ~= "" then
        error(problem, 0)
    end
    -- What Roblox still has under way is not the server's.
    table.clear(later)
    for _, server in servers do
        table.clear(server.begun)
    end
    return everybody, { lobby, servers }
end

-- The test runner has it, Roblox does not.
local collect = (getfenv() :: any).collectgarbage
local failures: { string } = {}
for seed = 1, GAMES do
    local ok, err, server: any = pcall(play, seed)
    if not ok then
        table.insert(failures, tostring(err))
    else
        -- Looked at from here, where nothing of the game itself is left but the services.
        collect("collect")
        local _, held = next(err :: any)
        if held and server then
            table.insert(failures, `game {seed}: everybody left, and the server still holds {held}`)
        end
    end
end
if #failures > 0 then
    error(`{#failures} of {GAMES} random journeys went wrong:\n{table.concat(failures, "\n")}`, 0)
end
for _, what in { "travel", "refused", "no answer", "stays", "home", "left", "no body", "picked", "not picked", "result", "bad ticket", "not begun",
    "run of 1", "run of 2", "run of 3", "run of 4" } do
    assert(seen[what], `nobody ever: {what}`)
end
if (...) then
    for what, times in seen do
        print(what, times)
    end
end
print(`Random journeys passed: {GAMES}`)
