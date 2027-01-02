"""Runs the real PlacesWiring and Travel as three servers with simulated teleports: lobby, arena, and the lobby again."""
from pathlib import Path
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
harness = r"""
local Modes = require("./Modes")
local Arrival = require("./Places/Arrival")
local Departure = require("./Places/Departure")
local PersistenceBridge = require("./Places/PersistenceBridge")
local WaitMarks = require("./Tower/WaitMarks")
local now = 1000
local later = {}
local function signal()
    local list = {}
    return {
        Connect = function(_, fn)
            table.insert(list, fn)
            return {Disconnect = function() local at = table.find(list, fn) if at then table.remove(list, at) end end}
        end,
        fire = function(...) for _, fn in table.clone(list) do coroutine.wrap(fn)(...) end end,
        count = function() return #list end,
    }
end
local task = {
    spawn = function(fn, ...) coroutine.wrap(fn)(...) end,
    wait = function(seconds) local co = coroutine.running() table.insert(later, {at = now + seconds, run = function() coroutine.resume(co) end}) coroutine.yield() end,
    delay = function(seconds, fn) table.insert(later, {at = now + seconds, run = function() coroutine.wrap(fn)() end}) end,
}
local os = {clock = function() return now end}
local warnings = {}
local function warn(...) table.insert(warnings, table.concat({...}, " ")) end
local workspace = {}
local Enum = {TeleportResult = {Flooded = {Name = "Flooded"}, Failure = {Name = "Failure"}, GameFull = {Name = "GameFull"}}}
local Instance = {new = function(class)
    assert(class == "TeleportOptions")
    return {SetTeleportData = function(self, data) self.data = data end}
end}
local ids = {Lobby = 11, Tower = 22, Limitless = 33}
local SplitPlaces = -- PLACES
local trips, refuse = {}, 0

local function server(placeId, carry)
    local me = {players = {}, begun = {}, inRun = {}, powers = {}, attributes = {}}
    local Players = {PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function() return table.clone(me.players) end}
    local Heartbeat, Failed = signal(), signal()
    local guid = 0
    local services = {
        Players = Players, RunService = {Heartbeat = Heartbeat},
        TeleportService = {TeleportInitFailed = Failed, TeleportAsync = function(_, place, team, options)
            if refuse > 0 then refuse -= 1 error("HTTP 500") end
            local code = options.ReservedServerAccessCode
            if options.ShouldReserveServer then
                guid += 1
                code = `access-{placeId}-{guid}`
            end
            table.insert(trips, {place = place, team = table.clone(team), reserved = code, shouldReserve = options.ShouldReserveServer == true, data = options.data, options = {ReservedServerAccessCode = code}})
            return {ReservedServerAccessCode = code}
        end},
        ReplicatedStorage = {ASCEND = {Modes = Modes, Places = SplitPlaces}},
    }
    local game = {PlaceId = placeId, GetService = function(_, name) return assert(services[name], name) end}
    local import = require
    local function loadTravel()
        -- TRAVEL
    end
    local script = {Parent = {Places = {Arrival = Arrival, Departure = Departure, PersistenceBridge = PersistenceBridge, Roblox = {Travel = loadTravel()}}, ServiceTypes = {}, Tower = {WaitMarks = WaitMarks}}}
    local function loadWiring()
        local function require(module) return module end
        -- WIRING
    end
    me.failed = Failed
    me.wiring = loadWiring().create({
        network = {SetAttribute = function(_, name, value) me.attributes[name] = value end}, carry = carry,
        isReady = function(player) return me.powers[player] == true end,
        begin = function(player, mode)
            if mode == "Cancel" then
                me.inRun[player] = nil
                player.Room = "Lobby"
                me.wiring.onReturned(player)
                return {ok = true}
            end
            table.insert(me.begun, {player = player, mode = mode}) me.inRun[player] = true return {ok = true}
        end,
        isAway = function(player) return me.inRun[player] == true end,
    })
    function me.join(person, ticket)
        local player = {Name = person, Parent = Players, kicked = nil}
        player.SetAttribute = function(self, name, value) self[name] = value end
        player.GetAttribute = function(self, name) return self[name] end
        player.GetJoinData = function() return {TeleportData = ticket} end
        player.Kick = function(self, why) self.kicked = why end
        player.Character = {FindFirstChildOfClass = function() return {Health = 100} end, IsDescendantOf = function() return true end}
        me.powers[player] = true
        table.insert(me.players, player)
        Players.PlayerAdded.fire(player)
        return player
    end
    function me.leave(player)
        table.remove(me.players, table.find(me.players, player))
        player.Parent = nil
        Players.PlayerRemoving.fire(player)
    end
    function me.step(seconds)
        now += seconds
        for index = #later, 1, -1 do
            if later[index].at <= now then table.remove(later, index).run() end
        end
        Heartbeat.fire()
    end
    if me.wiring then me.wiring.component.init() me.wiring.component.start() end
    return me
end
local saved, canSave = {}, true
local carry = {
    leave = function(player) if canSave then table.insert(saved, "out " .. player.Name) end return canSave end,
    arrive = function(player) table.insert(saved, "in " .. player.Name) return player.Name ~= "Broken" end,
}

-- One place, or no way to carry progress: nothing of this is there.
assert(server(0, carry).wiring == nil and server(0, carry).attributes.Place == "Whole")
local plain = server(11, nil)
assert(plain.wiring == nil and plain.attributes.Place == "Whole" and #warnings == 1)

-- Two pick Limitless together in the lobby.
local lobby = server(11, carry)
assert(lobby.attributes.Place == "Lobby")
local ada, bo = lobby.join("Ada"), lobby.join("Bo")
assert(lobby.wiring.startRun(ada, "LimitlessDuo").ok and ada.WaitMode == "LimitlessDuo" and ada.WaitCount == 1 and #trips == 0)
assert(lobby.wiring.startRun(bo, "LimitlessDuo").ok and not ada.WaitMode)
assert(#trips == 1 and trips[1].place == 33 and #trips[1].team == 2 and trips[1].shouldReserve and trips[1].reserved == "access-11-1")
assert(ada.Crossing == "Limitless" and bo.Crossing == "Limitless")
assert(table.concat(saved, ",") == "in Ada,in Bo,out Ada,out Bo", "progress leaves before its player")
assert(lobby.wiring.startRun(ada, "Solo").reason == "Conflict")

-- A flood: the player is sent again to the same server after a rest.
lobby.failed.fire(bo, Enum.TeleportResult.Flooded, "", 33)
lobby.step(5)
assert(#trips == 1)
lobby.step(11)
assert(#trips == 2 and trips[2].team[1] == bo and trips[2].reserved == trips[1].reserved)
-- No room: the player stays and can pick again.
lobby.failed.fire(bo, Enum.TeleportResult.GameFull, "", 33)
assert(not bo.Crossing and bo.CrossingFailed == 1)
lobby.failed.fire(ada, Enum.TeleportResult.GameFull, "", 22)
assert(ada.Crossing == "Limitless", "that was about another place")

-- The arena takes in who came, with what the lobby sent.
local ticket = trips[1].data
local arena = server(33, carry)
local there = arena.join("Ada", ticket)
assert(there.WaitMode == "LimitlessDuo" and there.WaitCount == 1)
assert(arena.wiring.startRun(there, "Solo").reason == "Unavailable", "the pick is made in the lobby")
arena.step(1)
assert(#arena.begun == 0)
arena.step(30)
assert(#arena.begun == 1 and arena.begun[1].mode == "Limitless" and not there.WaitMode, "alone when the other never came")
arena.inRun[there] = nil
there.Room = "Lobby"
there.WaveResult = "abc-1|7|30|95"
arena.wiring.onReturned(there)
assert(#trips == 2)
arena.step(1.1)
assert(#trips == 3 and trips[3].place == 11 and not trips[3].reserved and there.Crossing == "Lobby")

-- Home again: the screen with the result is there.
local back = lobby.join("Ada", trips[3].data)
assert(back.WaveResult == "abc-1|7|30|95" and back.WaveMode == "Limitless")
assert(lobby.join("Cy", {version = 1, mode = "Limitless", result = "made up"}).WaveResult == nil)

-- After a run in the tower everybody stays in its hall, until they want to go back to the lobby.
local tower = server(22, carry)
local solo = tower.join("Di", Departure.ticket(Modes.get("Solo")))
tower.step(0.1)
assert(tower.begun[1].mode == "Solo")
solo.Room = "Sanctuary"
tower.wiring.onReturned(solo)
tower.step(60)
assert(#trips == 3)
assert(tower.wiring.startRun(solo, "Duo").reason == "Unavailable")
assert(tower.wiring.startRun(solo, "Cancel").ok)
tower.step(1.1)
assert(#trips == 4 and trips[4].place == 11)

-- Nobody is sent away with unsaved progress, and nobody plays with progress that did not load.
canSave = false
assert(lobby.wiring.startRun(back, "Solo").ok)
assert(#trips == 4 and not back.Crossing and back.CrossingFailed == 1)
canSave = true
assert(lobby.join("Broken").kicked and not there.kicked)

-- Roblox answers with an error twice, then it works.
refuse = 2
assert(lobby.wiring.startRun(back, "Solo").ok and #trips == 4)
lobby.step(1.1)
lobby.step(2.1)
assert(#trips == 5 and back.Crossing == "Tower")
-- And when it never works the player stays.
refuse = 9
lobby.leave(back)
local again = lobby.join("Ada")
assert(lobby.wiring.startRun(again, "Solo").ok)
for _ = 1, 4 do lobby.step(3.1) end
assert(#trips == 5 and not again.Crossing and again.CrossingFailed == 1)

-- Original Astra's cases (hub 8249094746). A journey that ended keeps nothing alive that could send its player.
refuse = 0
local lob = server(11, carry)
local eve = lob.join("Eve")
trips = {}
assert(lob.wiring.startRun(eve, "Solo").ok and #trips == 1)
lob.failed.fire(eve, Enum.TeleportResult.GameFull, "", 22)
assert(eve.CrossingFailed == 1 and lob.wiring.startRun(eve, "Solo").ok and #trips == 2)
lob.failed.fire(eve, Enum.TeleportResult.Failure, "", 22)
lob.step(1.1)
assert(#trips == 3 and trips[3].reserved == trips[2].reserved, `{#trips} trips: only the new one tries again`)
-- A second try that throws is tried again too, and then given up.
refuse = 9
lob.failed.fire(eve, Enum.TeleportResult.Failure, "", 22)
for _ = 1, 6 do lob.step(1.1) end
assert(not eve.Crossing and eve.CrossingFailed == 2, "not left behind a dark screen")
refuse = 0
-- A save that takes too long. Meanwhile the player gave up and picked something else.
local slow = carry.leave
carry.leave = function(player) task.wait(120) return slow(player) end
trips = {}
assert(lob.wiring.startRun(eve, "Solo").ok)
lob.step(61)
assert(not eve.Crossing)
carry.leave = slow
assert(lob.wiring.startRun(eve, "Limitless").ok and #trips == 1 and trips[1].place == 33)
lob.step(59.5)
assert(#trips == 1 and eve.Crossing == "Limitless", "the first pick is over")
-- Somebody who leaves while it is saved is not sent, their teammate is.
local fay, gus = lob.join("Fay"), lob.join("Gus")
carry.leave = function(player) task.wait(3) return slow(player) end
trips = {}
assert(lob.wiring.startRun(fay, "Duo").ok and lob.wiring.startRun(gus, "Duo").ok)
lob.leave(gus)
for _ = 1, 3 do lob.step(3.1) end
assert(#trips == 1 and #trips[1].team == 1 and trips[1].team[1] == fay)
carry.leave = slow
-- Hub 8249697091. News about the first journey says nothing about the second one to the same place.
local hal = lob.join("Hal")
trips = {}
assert(lob.wiring.startRun(hal, "Solo").ok)
lob.step(61)
local before = hal.CrossingFailed
assert(not hal.Crossing and lob.wiring.startRun(hal, "Solo").ok and #trips == 2 and trips[1].reserved ~= trips[2].reserved)
lob.failed.fire(hal, Enum.TeleportResult.GameFull, "", 22, trips[1].options)
assert(hal.Crossing == "Tower" and hal.CrossingFailed == before, "the old journey ended the new one")
-- The same failure told twice is tried again once.
for _ = 1, 2 do lob.failed.fire(hal, Enum.TeleportResult.Failure, "", 22, trips[2].options) end
lob.step(1.1)
assert(#trips == 3 and trips[3].reserved == trips[2].reserved, `{#trips - 2} tries for one failure`)
lob.failed.fire(hal, Enum.TeleportResult.GameFull, "", 22, trips[2].options)
assert(not hal.Crossing and hal.CrossingFailed == before + 1)
-- Also when the call throws and the failure is told as well.
trips, refuse = {}, 1
assert(lob.wiring.startRun(hal, "Solo").ok and #trips == 0)
lob.failed.fire(hal, Enum.TeleportResult.Failure, "", 22)
lob.step(1.1)
assert(#trips == 1, `{#trips} tries after an error that was told twice`)
print("Places passed")
"""


def body(path):
    return (root / path).read_text().replace("--!strict", "")


places = body("src/shared/Places.luau").replace("Lobby = 0, Tower = 0, Limitless = 0", "Lobby = 11, Tower = 22, Limitless = 33")
assert "Lobby = 11" in places
travel = body("src/server/Places/Roblox/Travel.luau").replace('require("../Departure")', "Departure")
types = [line for line in places.splitlines() if line.startswith("export type")]
places = "(function()\n" + "\n".join(line for line in places.splitlines() if not line.startswith("export type")).replace(": Ids?", "").replace(": Ids", "").replace(": Role", "") + "\nend)()"


def strip(source):
    # Types cannot be declared inside a function.
    lines, skip = [], False
    for line in source.splitlines():
        if line.startswith(("export type", "type ")):
            skip = not line.rstrip().endswith("}") or line.count("{") > line.count("}")
            continue
        if skip:
            skip = line != "}"
            continue
        lines.append(line)
    return "\n".join(lines)


wiring = body("src/server/PlacesWiring.luau")
source = harness.replace("-- PLACES", places).replace("-- TRAVEL", strip(travel)).replace("-- WIRING", strip(wiring))
with tempfile.TemporaryDirectory() as folder:
    base = Path(folder)
    (base / "Places").mkdir()
    (base / "Tower").mkdir()
    (base / "Modes.luau").write_text((root / "src/shared/Modes.luau").read_text())
    for name in ("Arrival", "Departure", "PersistenceBridge"):
        (base / "Places" / f"{name}.luau").write_text((root / f"src/server/Places/{name}.luau").read_text())
    (base / "Tower/Gathering.luau").write_text((root / "src/server/Tower/Gathering.luau").read_text())
    (base / "Tower/WaitMarks.luau").write_text((root / "src/server/Tower/WaitMarks.luau").read_text())
    (base / "check.luau").write_text(source)
    subprocess.run(["luau", str(base / "check.luau")], check=True)
