--!strict
-- The Sanctuary as the first room of the campaign: coming in as a team, waiting for a power, the gate, and coming back.
local Hall = require("../src/server/Tower/Hall") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end

local function game(): any
    local g: any = { now = 0, power = {}, at = {}, body = {}, waits = {}, crossed = {}, started = {}, running = {}, room = {}, spawned = {}, left = {}, takes = true }
    local ada, bo, cy = { name = "Ada" }, { name = "Bo" }, { name = "Cy" }
    g.ada, g.bo, g.cy = ada, bo, cy
    for _, player in { ada, bo, cy } do
        g.power[player], g.body[player] = true, true
    end
    g.hall = Hall.new({
        now = function() return g.now end,
        hasPower = function(player: any) return g.power[player] == true end,
        enter = function(player: any, place: number)
            g.place = place
            return g.body[player] == true
        end,
        isAtGate = function(player: any) return g.body[player] == true and g.at[player] == true end,
        isInRun = function(player: any) return g.running[player] == true end,
        spawn = function(player: any) g.spawned[player] = (g.spawned[player] or 0) + 1 end,
        start = function(team: any): any
            if not g.takes then
                return { ok = false, reason = "Unavailable" }
            end
            table.insert(g.started, team)
            for _, player in team do
                g.running[player] = player ~= g.late
            end
            return { ok = true }
        end,
        onRoom = function(player: any, room: string) g.room[player] = room end,
        onLeft = function(player: any) g.left[player] = true end,
        onWait = function(player: any, reason: string?) g.waits[player] = reason end,
        cross = function(player: any, seconds: number) table.insert(g.crossed, { player = player, seconds = seconds, at = g.now }) end,
    })
    function g.wait(seconds: number)
        for _ = 1, seconds * 10 do
            g.now += 0.1
            g.hall.Step()
        end
    end
    return g
end

-- Alone: in, power, gate.
local g = game()
g.power[g.ada] = false
check(g.hall.Enter({ g.ada }).ok, "a newcomer may come in")
check(g.hall.IsIn(g.ada) and g.room[g.ada] == "Sanctuary", "the hall knows who is in it")
g.at[g.ada] = true
g.wait(30)
check(#g.started == 0, "went up without a power")
g.power[g.ada] = true
g.wait(0.2 + Hall.CROSS_SECONDS)
check(#g.started == 1 and g.started[1][1] == g.ada, "the gate did not take a player with a power")
check(not g.hall.IsIn(g.ada), "still in the hall during the run")

-- Back after the run, and up again without the lobby.
g.running[g.ada], g.at[g.ada] = false, false
g.hall.Return(g.ada, "run1")
check(g.hall.IsIn(g.ada) and g.room[g.ada] == "Sanctuary", "not back in the hall")
g.wait(5)
check(#g.started == 1, "went up again without walking to the gate")
g.at[g.ada] = true
g.wait(0.2 + Hall.CROSS_SECONDS)
check(#g.started == 2, "could not try again")

-- A body that is gone cannot come in.
g = game()
g.body[g.ada] = false
check(not g.hall.Enter({ g.ada }).ok and not g.hall.IsIn(g.ada), "came in without a body")

-- A team goes together, and not before the last one has a power.
g = game()
g.power[g.bo] = false
check(g.hall.Enter({ g.ada, g.bo }).ok, "a team may come in")
g.at[g.ada] = true
g.wait(20)
check(#g.started == 0, "left a newcomer behind at the altar")
check(g.waits[g.ada] == "Power" and g.waits[g.bo] == nil, "does not say why the gate waits")
g.power[g.bo] = true
g.wait(1)
check(g.waits[g.ada] == "Team", "does not say who is missing")
check(#g.started == 0, "did not wait for the second one at the gate")
g.at[g.bo] = true
g.wait(0.2 + Hall.CROSS_SECONDS)
check(#g.started == 1 and #g.started[1] == 2, "the team did not go together")
check(next(g.waits) == nil, "still waits after going")

-- Whoever stays away from the gate does not hold the others forever, and stays in the hall.
g = game()
g.hall.Enter({ g.ada, g.bo, g.cy })
g.at[g.ada], g.at[g.bo] = true, true
g.wait(Hall.CALL_SECONDS - 1)
check(#g.started == 0, "did not wait")
g.wait(1.5 + Hall.CROSS_SECONDS)
check(#g.started == 1 and #g.started[1] == 2, "waited forever")
check(g.hall.IsIn(g.cy) and not g.hall.IsIn(g.ada), "the wrong one stayed")
-- Stepping back out ends the call.
g = game()
g.hall.Enter({ g.ada, g.bo })
g.at[g.ada] = true
g.wait(4)
g.at[g.ada] = false
g.wait(20)
g.at[g.ada] = true
g.wait(Hall.CALL_SECONDS - 1)
check(#g.started == 0, "an old call went on")

-- Somebody whom the first floor did not take is still here.
g = game()
g.late = g.bo
g.hall.Enter({ g.ada, g.bo })
g.at[g.ada], g.at[g.bo] = true, true
g.wait(0.1 + Hall.CROSS_SECONDS)
check(g.hall.IsIn(g.bo) and not g.hall.IsIn(g.ada), "a player is nowhere")

-- A floor that does not open is not asked for on every frame.
g = game()
g.takes = false
local asked = 0
g.hall.Enter({ g.ada })
g.at[g.ada] = true
g.wait(0.1 + Hall.CROSS_SECONDS)
g.takes = true
g.wait(0.5)
asked = #g.started
check(asked == 0, "asked again at once")
g.wait(1 + Hall.CROSS_SECONDS)
check(#g.started == 1, "never asked again")

-- A team comes back one by one and is a team again.
g = game()
g.hall.Return(g.ada, "run7")
g.hall.Return(g.bo, "run7")
g.hall.Return(g.cy, "run8")
g.at[g.ada], g.at[g.cy] = true, true
g.wait(0.2 + Hall.CROSS_SECONDS)
check(#g.started == 1 and g.started[1][1] == g.cy, "another team waited, or this one did not")
g.at[g.bo] = true
g.wait(0.2 + Hall.CROSS_SECONDS)
check(#g.started == 2 and #g.started[2] == 2, "the old team did not go together")

-- Back to the lobby, and leaving the game.
g = game()
g.hall.Enter({ g.ada, g.bo })
check(g.hall.Leave(g.ada) and g.room[g.ada] == "Lobby" and g.spawned[g.ada] == 1 and g.left[g.ada], "did not get back to the lobby")
check(not g.hall.Leave(g.ada), "left twice")
g.at[g.bo] = true
g.wait(0.2 + Hall.CROSS_SECONDS)
check(#g.started == 1, "waits for somebody who left")
g = game()
g.hall.Enter({ g.ada, g.bo })
g.hall.HandlePlayerLeaving(g.ada)
check(not g.hall.IsIn(g.ada) and g.spawned[g.ada] == nil, "a player who is gone got a body")
-- What the gate said is taken back when somebody leaves, and the last one out closes the group.
g = game()
g.hall.Enter({ g.ada, g.bo })
g.at[g.ada] = true
g.wait(1)
check(g.waits[g.ada] == "Team", "says nothing about the team")
g.hall.Leave(g.ada)
check(g.waits[g.ada] == nil, "still told to wait in the lobby")
g.hall.Leave(g.bo)
g.hall.Return(g.ada, "run9")
g.at[g.ada] = true
g.wait(0.2 + Hall.CROSS_SECONDS)
check(#g.started == 1 and #g.started[1] == 1, "went with a team that is gone")
-- Only those at the gate are told to wait.
g = game()
g.hall.Enter({ g.ada, g.bo, g.cy })
g.at[g.ada] = true
g.wait(1)
check(g.waits[g.bo] == nil and g.waits[g.cy] == nil, "told somebody to wait who is not at the gate")
-- A player who loses the power in between ends the call.
g.wait(3)
g.power[g.cy] = false
g.wait(1)
g.power[g.cy] = true
g.wait(Hall.CALL_SECONDS - 1)
check(#g.started == 0, "an old call went on after the altar")
-- Coming in twice does not make two of them.
g = game()
g.hall.Enter({ g.ada })
g.hall.Enter({ g.ada })
g.hall.Leave(g.ada)
check(not g.hall.IsIn(g.ada), "one of them stayed")
-- Going in is seen before the floor begins: everybody who goes is told once, and the floor waits that long.
g = game()
g.hall.Enter({ g.ada, g.bo })
g.at[g.ada], g.at[g.bo] = true, true
g.wait(0.1)
check(#g.crossed == 2 and g.crossed[1].seconds == Hall.CROSS_SECONDS, "nobody sees themselves go in")
g.wait(Hall.CROSS_SECONDS - 0.3)
check(#g.started == 0 and #g.crossed == 2, "the floor began in the middle of the crossing")
g.wait(0.4)
check(#g.started == 1 and #g.crossed == 2, "the floor did not begin after the crossing")
-- Somebody who gets lost on the way in does not go up, and the next try is a whole one.
g = game()
g.hall.Enter({ g.ada })
g.at[g.ada] = true
g.wait(0.5)
g.at[g.ada] = false
g.wait(Hall.CROSS_SECONDS + 1)
check(#g.started == 0, "went up from outside the gate")
g.at[g.ada] = true
g.wait(0.5)
check(#g.started == 0 and #g.crossed == 2, "an old crossing went on")
g.wait(Hall.CROSS_SECONDS)
check(#g.started == 1, "the second crossing led nowhere")
print(`Hall checks passed ({count})`)
