--!strict
-- A boss floor is a checkpoint. Whoever falls there starts there again, and a beaten boss moves it to the floor after.
local Climb = require("../src/server/Tower/Climb") :: any
local TowerService = require("../src/server/Tower/TowerService") :: any

local function equal(actual: any, expected: any, label: string)
    if actual ~= expected then
        error(`{label}: expected {expected}, got {actual}`, 2)
    end
end
for floor = 1, 100 do
    equal(Climb.isBoss(floor), floor == 5 or floor == 25 or floor == 50 or floor == 75 or floor == 100, `Floor {floor}`)
end

local ANSWER: any = { ok = true }
local function tower(): any
    local t: any = { now = 0, opened = {}, told = {}, state = {}, ids = 0, asked = 0 }
    t.service = TowerService.new({
        now = function() return t.now end,
        newRunId = function() t.ids += 1 return "run" .. t.ids end,
        newSeed = function() return 7 end,
        openArena = function(_: string, floor: number) table.insert(t.opened, floor) end,
        hasBody = function() return true end,
        enterArena = function() return true end,
        closeArena = function() end, openGate = function() end, crossGate = function() end,
        checkGate = function() return "Through" end,
    }, {
        combat = {
            GetCombatState = function() return {} end, BindEncounter = function() return ANSWER end,
            UnbindEncounter = function() return ANSWER end, SpawnPlayer = function() end,
        },
        enemies = { SpawnEncounter = function() return ANSWER end, ClearEncounter = function() end },
        getSnapshots = function() return {} end, getPower = function() return "Flame" end,
        grantEncounterRewards = function() return ANSWER end,
        onRunChanged = function(player: any, snapshot: any) t.state[player] = snapshot end,
        onReturned = function() end, onGrantFailed = function() end, onEnding = function() end,
        onCheckpoint = function(player: any, floor: number?) t.told[player] = floor or "none" end,
        teams = {
            hasBoss = Climb.isBoss, spawn = function() return ANSWER end, withdraw = function() end, giveBack = function() end,
            setStrength = function() end, join = function() return ANSWER end, offersRevive = function() return false end,
            onChanged = function() end, onWaiting = function() end,
        },
    }, 100)
    function t.start(...: any): number
        equal(t.service.Start({ ... }).ok, true, "start")
        return t.opened[#t.opened]
    end
    function t.play(seconds: number)
        for _ = 1, seconds * 10 do
            t.now += 0.1
            t.service.Step()
        end
    end
    function t.win(player: any)
        t.service.OnEncounterCleared(t.state[player].encounterId)
        t.play(12)
    end
    function t.fall(...: any)
        for _, player in { ... } do
            t.service.OnPlayerDefeated(player, t.state[player].encounterId)
        end
        t.play(20)
        for _, player in { ... } do
            equal(t.service.IsInRun(player), false, "the run is over")
        end
    end
    return t
end

local ada: any, bo: any = { name = "Ada" }, { name = "Bo" }

-- Before the first boss a fall still leads back to Floor 1.
local t = tower()
equal(t.start(ada), 1, "the first run")
t.win(ada)
equal(t.service.FloorOf(ada), 2, "one up")
equal(t.told[ada], nil, "no boss yet")
t.fall(ada)
equal(t.start(ada), 1, "no checkpoint yet")

-- At the boss the checkpoint counts at once, and as often as it takes.
for _ = 1, 4 do t.win(ada) end
equal(t.service.FloorOf(ada), 5, "the first boss")
equal(t.told[ada], 5, "the screen hears of it")
t.fall(ada)
equal(t.start(ada), 5, "again at the boss")
t.fall(ada)
equal(t.start(ada), 5, "and again")
-- A beaten boss stays beaten.
t.service.OnEncounterCleared(t.state[ada].encounterId)
equal(t.told[ada], 6, "past the boss")
t.play(12)
t.win(ada)
equal(t.service.FloorOf(ada), 7, "two floors further")
t.fall(ada)
equal(t.start(ada), 6, "after the boss that is beaten")
t.fall(ada)

-- From the bottom only for whoever wants that, and it costs nothing.
t.service.StartFresh(ada, true)
equal(t.start(ada), 1, "from the bottom")
for _ = 1, 4 do t.win(ada) end
equal(t.service.CheckpointOf(ada), 6, "an old boss does not pull it down")
t.fall(ada)
t.service.StartFresh(ada, false)
equal(t.start(ada), 6, "kept")
for _, bad in { "x", 1, {} } :: { any } do
    equal(t.service.StartFresh(ada, bad).ok, false, "a client may send anything")
end
t.fall(ada)

-- A team starts where all of them have been.
equal(t.start(ada, bo), 1, "a new teammate")
equal(t.service.SkipTo(ada, 25).ok, true, "an admin")
equal(t.told[bo], 25, "for everybody in the room")
t.fall(ada, bo)
equal(t.start(ada, bo), 25, "together at the boss")
t.fall(ada, bo)

-- Whoever beat the top begins a new climb.
equal(t.start(ada), 25, "alone again")
t.service.SkipTo(ada, 100)
equal(t.told[ada], 100, "the last boss")
t.service.OnEncounterCleared(t.state[ada].encounterId)
equal(t.told[ada], "none", "the climb is done")

-- Gone with the player.
t.service.HandlePlayerLeaving(bo)
equal(t.service.CheckpointOf(bo), nil, "left")

local Panel = require("../src/client/UI/TeamPanel") :: any
equal(Panel.hallText(nil, 25, false), "Your checkpoint is Floor 25.", "the hall says so")
equal(Panel.hallText(nil, 25, true), "You start at Floor 1.", "from the bottom")
equal(Panel.hallText("Team", 25, false), "Waiting for your team at the gate.", "the team first")
print("checkpoints: passed")
