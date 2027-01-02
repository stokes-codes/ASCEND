--!strict
-- Duo, trio and squad runs, with the real CombatService, EnemyService and TowerService and a hand-driven clock.
-- Joshua, 2026-12-30: "for a duo the levels should be basicly doubled in enimies and quadruple for squad and tripple for
-- trio ... when someone is dead then theyre amount of ennimes/boss health should be reduced accordiungly for if they where
-- never there", and a revive after a death.
local CombatService = require("../src/server/Combat/CombatService") :: any
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local TowerService = require("../src/server/Tower/TowerService") :: any
local Revives = require("../src/server/Tower/Revives") :: any
local TowerTuning = require("../src/server/Tower/Tuning") :: any
local UIState = require("../src/client/UI/Slice0UIState") :: any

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
local function accepted(result: any)
    if not result.ok then
        error(`expected ok, got {result.reason}`, 2)
    end
end
local function refused(result: any, reason: string)
    if result.ok or result.reason ~= reason then
        error(`expected {reason}, got {if result.ok then "ok" else result.reason}`, 2)
    end
end

local FRAME = 1 / 30
local NAMES = { "Ada", "Bo", "Cy", "Di", "Eve" }
local MODES = { [2] = "Duo", [3] = "Trio", [4] = "Squad" }

local function party(options: any?): any
    local g: any = {
        now = 100, floor = 1, hurts = false, lastFloor = 100, revives = false, bodies = {}, players = {}, at = {}, loadsAt = {}, room = {},
        sent = {}, last = {}, waiting = {}, grants = {}, returned = {}, arenas = {}, gate = {}, spawned = {}, unpaid = {}, endings = {},
    }
    for key, value in options or {} :: any do
        g[key] = value
    end
    for index, name in NAMES do
        g.players[index] = { name = name }
    end
    local combat: any, tower: any
    local function preyOf(id: string): any
        return tower.GetPrey(id, combat.IsFighting)
    end
    local enemies = EnemyService.new({
        now = function() return g.now end,
        getSpawnPoints = function()
            local points = {}
            for index = 0, 15 do
                table.insert(points, vector.create(-60 + index * 8, 0, -45))
            end
            return points
        end,
        spawnBody = function(id: string, _archetype: string, position: vector) g.bodies[id] = position end,
        removeBody = function(id: string) g.bodies[id] = nil end,
        getPose = function(id: string)
            return if g.bodies[id] then { position = g.bodies[id], facing = vector.create(0, 0, -1) } else nil
        end,
        isPathClear = function() return true end, isSightClear = function() return true end, hasFloor = function() return true end,
        hasRoom = function() return true end, chase = function() end, halt = function() end, face = function() end,
        lunge = function() end, pose = function() end, bolt = function() end, ring = function() end, moveRing = function() end,
        scar = function() end, warp = function() end, aura = function() end, burst = function() end, order = function() end,
        mark = function() end, shades = function() end, drop = function() end, wave = function() end,
    }, {
        getTargetPosition = function(id: string)
            local prey = preyOf(id)
            return if prey then g.at[prey] else nil
        end,
        hasTargetActed = function(id: string) return combat.HasActed((string.gsub(id, "#%d+$", ""))) end,
        getPeople = function(id: string)
            local people = {}
            for _, player in tower.GetStanding(id) do
                table.insert(people, { who = player, position = g.at[player], isPrey = player == preyOf(id) })
            end
            return people
        end,
        hitTarget = function(id: string, amount: number, source: string, _canParry: boolean, who: any)
            local prey = who or preyOf(id)
            -- Off unless a test asks for it, so nobody falls by accident.
            if prey and g.hurts then
                combat.ApplyIncomingDamage(prey, amount, source)
            end
        end,
        onTell = function() end,
        onCleared = function(id: string) tower.OnEncounterCleared(id) end,
    }, {})
    combat = CombatService.new({
        now = function() return g.now end,
        getPose = function(player: any) return { position = g.at[player], facing = vector.create(0, 0, -1) } end,
        getPing = function() return 0 end,
        dash = function() end, setMoveMultiplier = function() end,
        spawnCharacter = function(player: any)
            g.spawned[player] = (g.spawned[player] or 0) + 1
            g.loadsAt[player], g.room[player] = g.now + 1, nil
        end,
    }, enemies.Enemies, function(player: any, id: string) tower.OnPlayerDefeated(player, id) end)
    local ids = 0
    tower = TowerService.new({
        now = function() return g.now end,
        newRunId = function()
            ids += 1
            return "run" .. ids
        end,
        newSeed = function() return 3 end,
        openArena = function(id: string) g.arenas[id] = true end,
        hasBody = function(player: any) return g.now >= (g.loadsAt[player] or 0) end,
        enterArena = function(player: any, id: string)
            if g.now < (g.loadsAt[player] or 0) then
                return false
            end
            g.room[player], g.at[player] = id, vector.zero
            return true
        end,
        closeArena = function(id: string)
            equal(g.arenas[id], true, "closed an open arena")
            g.arenas[id] = nil
        end,
        openGate = function(id: string) g.gateAt = id end,
        checkGate = function(player: any, id: string)
            if g.room[player] ~= id then
                return "Gone"
            end
            return if g.gate[player] then "Through" else "Waiting"
        end,
        crossGate = function() end,
    }, {
        combat = combat, enemies = enemies,
        getSnapshots = enemies.GetSnapshots,
        getPower = function() return if g.noPower then nil else "Flame" end,
        grantEncounterRewards = function(player: any, id: string)
            if g.unpaid[player] then
                return { ok = false, reason = "Unavailable" } :: any
            end
            local key = `{player.name} {id}`
            equal(g.grants[key], nil, "paid twice")
            g.grants[key] = true
            return { ok = true }
        end,
        onRunChanged = function(player: any, snapshot: any)
            -- The HUD throws away what it does not accept, and then stays in the fight for good.
            assert(UIState.isRunSnapshot(snapshot), `the HUD refuses {snapshot.phase}`)
            table.insert(g.sent, player)
            g.last[player] = snapshot
        end,
        onReturned = function(player: any, runId: string)
            g.returnedFrom = runId
            g.returned[player] = (g.returned[player] or 0) + 1
        end,
        onGrantFailed = function() end,
        gather = g.gather,
        onEnding = function(player: any, choice: string) g.endings[player] = choice end,
        teams = {
            spawn = enemies.SpawnEncounter, hasBoss = enemies.HasBoss, withdraw = enemies.Withdraw, giveBack = enemies.Return,
            setStrength = enemies.SetStrength, join = combat.JoinEncounter,
            offersRevive = function() return g.revives end,
            onChanged = function(player: any, state: string)
                if g.paid then
                    g.paid.Changed(player, state)
                end
            end,
            onWaiting = function(player: any, info: any) g.waiting[player] = info end,
        },
    }, g.lastFloor, g.floor)
    for _, player in g.players do
        combat.SpawnPlayer(player)
        g.loadsAt[player], g.spawned[player] = 0, 0
        g.at[player] = vector.zero
    end
    g.combat, g.tower, g.enemies = combat, tower, enemies
    function g.step()
        g.now += FRAME
        enemies.Step()
        combat.Step()
        tower.Step()
    end
    function g.play(seconds: number)
        for _ = 1, math.round(seconds / FRAME) do
            g.step()
        end
    end
    function g.start(size: number): string
        for index = 1, size do
            accepted(tower.BeginRun(g.players[index], MODES[size] or "Solo"))
        end
        return g.last[g.players[1]].encounterId
    end
    function g.fall(index: number)
        combat.HandleCharacterLost(g.players[index])
    end
    -- Every enemy that is there now, and every wave after it.
    function g.win(room: string)
        local members = g.tower.GetMembers(room)
        for _ = 1, 4000 do
            for _, member in members do
                if g.last[member].phase == "Cleared" then
                    return
                end
            end
            for _, enemy in enemies.GetSnapshots(room) do
                enemies.Enemies.damage(enemy.enemyId, 1e6)
            end
            g.step()
        end
        error("the room never cleared")
    end
    return g
end

test("a team waits in the Sanctuary until it is full, then starts in one room with that many times the enemies", function()
    local alone = party()
    local solo = #alone.enemies.GetSnapshots(alone.start(1))
    for size = 2, 4 do
        local g = party()
        for index = 1, size - 1 do
            accepted(g.tower.BeginRun(g.players[index], MODES[size]))
            equal(g.tower.IsInRun(g.players[index]), false)
            for earlier = 1, index do
                equal(g.waiting[g.players[earlier]].count, index, "everybody sees who waits")
                equal(g.waiting[g.players[earlier]].size, size)
            end
        end
        accepted(g.tower.BeginRun(g.players[size], MODES[size]))
        local room = g.last[g.players[1]].encounterId
        for index = 1, size do
            equal(g.waiting[g.players[index]], nil)
            equal(g.last[g.players[index]].encounterId, room, "one room")
            equal(#g.last[g.players[index]].enemies, solo * size, "times the enemies")
            equal(g.combat.IsFighting(g.players[index]), true)
        end
        equal(#g.tower.GetMembers(room), size)
    end
end)
test("a full team waits for a new body and never starts without somebody", function()
    for size = 2, 4 do
        for late = 1, size do
            local g = party()
            -- As after a fall in Limitless: the state is there at once, the body a second later.
            g.combat.SpawnPlayer(g.players[late])
            for index = 1, size do
                accepted(g.tower.BeginRun(g.players[index], MODES[size]))
            end
            equal(g.tower.IsInRun(g.players[1]), false, "nobody is inside yet")
            equal(g.waiting[g.players[1]].count, size)
            g.play(1.2)
            for index = 1, size do
                equal(g.tower.IsInRun(g.players[index]), true, `player {index} of {size}, late {late}`)
                equal(g.waiting[g.players[index]], nil)
            end
            equal(#g.tower.GetMembers(g.last[g.players[1]].encounterId), size)
        end
    end
end)
test("somebody else can take the place of a body that does not come, who then waits for the next team", function()
    local g = party()
    g.combat.SpawnPlayer(g.players[1])
    g.loadsAt[g.players[1]] = 1e9
    accepted(g.tower.BeginRun(g.players[1], "Duo"))
    accepted(g.tower.BeginRun(g.players[2], "Duo"))
    equal(g.tower.IsInRun(g.players[2]), false)
    accepted(g.tower.BeginRun(g.players[3], "Duo"))
    equal(g.tower.IsInRun(g.players[2]) and g.tower.IsInRun(g.players[3]), true)
    equal(g.tower.IsInRun(g.players[1]), false)
    equal(g.waiting[g.players[1]].count, 1)
    accepted(g.tower.BeginRun(g.players[1], "Cancel"))
    equal(g.waiting[g.players[1]], nil)
end)
test("somebody who leaves or cancels while the full team waits for a body is not taken along", function()
    for _, how in { "leaves", "cancels" } do
        local g = party()
        g.combat.SpawnPlayer(g.players[1])
        accepted(g.tower.BeginRun(g.players[1], "Duo"))
        accepted(g.tower.BeginRun(g.players[2], "Duo"))
        if how == "leaves" then
            g.tower.HandlePlayerLeaving(g.players[2])
        else
            accepted(g.tower.BeginRun(g.players[2], "Cancel"))
        end
        g.play(1.5)
        equal(g.tower.IsInRun(g.players[1]) or g.tower.IsInRun(g.players[2]), false, how)
        equal(g.waiting[g.players[1]].count, 1, how)
    end
end)
test("waiting can be stopped, changed and left, and is not a run", function()
    local g = party()
    local ada, bo, cy = g.players[1], g.players[2], g.players[3]
    refused(g.tower.BeginRun(ada, "Cancel"), "WrongPhase")
    refused(g.tower.BeginRun(ada, "Raid"), "Invalid")
    refused(g.tower.BeginRun(ada, 4), "Invalid")
    accepted(g.tower.BeginRun(ada, "Duo"))
    refused(g.tower.BeginRun(ada, "Duo"), "Duplicate")
    equal(g.tower.IsShopOpen(ada), true)
    accepted(g.tower.BeginRun(ada, "Cancel"))
    equal(g.waiting[ada], nil)
    accepted(g.tower.BeginRun(ada, "Trio"))
    accepted(g.tower.BeginRun(bo, "Duo"))
    accepted(g.tower.BeginRun(ada, "Duo"))
    equal(g.tower.IsInRun(bo), true, "a change of mind joins the other team")
    accepted(g.tower.BeginRun(cy, "Duo"))
    accepted(g.tower.BeginRun(cy, "Solo"))
    equal(g.waiting[cy], nil)
    accepted(g.tower.BeginRun(g.players[4], "Duo"))
    g.tower.HandlePlayerLeaving(g.players[4])
    accepted(g.tower.BeginRun(g.players[5], "Duo"))
    equal(g.tower.IsInRun(g.players[5]), false, "nobody starts with a player who left")
    refused(g.tower.BeginRun(cy, "Duo"), "Conflict")
end)
test("every part hunts its own player, and everybody can hit all of them", function()
    local g = party()
    local room = g.start(3)
    local seen: { [any]: boolean } = {}
    for _, part in { room, room .. "#2", room .. "#3" } do
        local prey = g.tower.GetPrey(part, nil)
        equal(seen[prey], nil, "one part each")
        seen[prey] = true
    end
    equal(g.tower.GetPrey(room .. "#4", nil), nil)
    equal(#g.enemies.Enemies.getTargets(room), #g.last[g.players[1]].enemies)
end)
test("a fallen player's enemies are gone and the others fight on", function()
    local g = party()
    local room = g.start(4)
    local each = #g.last[g.players[1]].enemies / 4
    for fallen = 1, 3 do
        g.fall(fallen)
        for index = 1, 4 do
            equal(#g.last[g.players[index]].enemies, each * (4 - fallen), "as if they were never there")
            equal(g.last[g.players[index]].phase, if index <= fallen then "Defeat" else "Combat")
        end
    end
    g.play(3)
    equal(g.spawned[g.players[1]], 0, "they stay with the team")
    equal(g.tower.IsInRun(g.players[1]), true)
    equal(#g.enemies.Enemies.getTargets(room) >= each, true)
end)
test("a boss loses the part of the fallen player, and of one who left", function()
    local one = party({ floor = 5 })
    one.start(1)
    local health = one.last[one.players[1]].boss.maxHealth
    local g = party({ floor = 5 })
    g.start(4)
    equal(g.last[g.players[1]].boss.maxHealth, health * 4)
    g.fall(2)
    equal(g.last[g.players[1]].boss.maxHealth, health * 3)
    equal(g.last[g.players[1]].boss.health, health * 3)
    g.tower.HandlePlayerLeaving(g.players[3])
    equal(g.last[g.players[1]].boss.maxHealth, health * 2)
    g.tower.HandlePlayerLeaving(g.players[2])
    equal(g.last[g.players[1]].boss.maxHealth, health * 2, "the fallen one took theirs along already")
    equal(#g.last[g.players[1]].enemies, 1)
end)
test("a boss turns to another living player now and then, never to a fallen one", function()
    local g = party({ floor = 5 })
    local room = g.start(3)
    g.fall(2)
    local hunted: { [any]: boolean } = {}
    for _ = 1, 40 do
        g.now += 1
        hunted[g.tower.GetPrey(room, nil)] = true
    end
    equal(hunted[g.players[1]] and hunted[g.players[3]], true)
    equal(hunted[g.players[2]], nil)
end)
test("the floor is won when what is left is beaten, everybody is paid once, and the fallen are back", function()
    local g = party()
    local ada, bo = g.players[1], g.players[2]
    local room = g.start(2)
    g.fall(2)
    g.win(room)
    for _, player in { ada, bo } do
        equal(g.last[player].phase, "Cleared")
    end
    g.play(2)
    equal(g.grants[`Ada {room}`] and g.grants[`Bo {room}`], true)
    equal(g.room[bo], room, "in the room again")
    g.gate[ada], g.gate[bo] = true, true
    g.play(6)
    local nextRoom = g.last[ada].encounterId
    equal(nextRoom ~= room, true)
    equal(g.last[bo].encounterId, nextRoom)
    equal(g.last[bo].phase, "Combat")
    equal(g.combat.IsFighting(bo), true)
    equal(g.arenas[room], nil)
end)
test("beating your own part is not the end while a teammate still fights, but it is when they fall", function()
    local g = party()
    local room = g.start(2)
    for _ = 1, 900 do
        for _, enemy in g.enemies.GetSnapshots(room) do
            if string.find(enemy.enemyId, room .. "#2", 1, true) then
                g.enemies.Enemies.damage(enemy.enemyId, 1e6)
            end
        end
        g.step()
    end
    equal(g.enemies.GetAliveCount(room .. "#2"), 0)
    equal(g.enemies.GetAliveCount(room) > 0, true)
    equal(g.last[g.players[1]].phase, "Combat")
    g.fall(1)
    equal(g.last[g.players[1]].phase, "Cleared")
    equal(g.last[g.players[2]].phase, "Cleared")
end)
test("when nobody stands the run is lost for all, 2 seconds later they are in the Sanctuary", function()
    local g = party()
    g.start(2)
    g.fall(1)
    g.play(5)
    g.fall(2)
    equal(g.last[g.players[1]].phase, "Defeat")
    g.play(1.9)
    equal(g.returned[g.players[1]], nil)
    g.play(0.3)
    for index = 1, 2 do
        equal(g.returned[g.players[index]], 1)
        equal(g.spawned[g.players[index]], 1)
        equal(g.tower.IsInRun(g.players[index]), false)
    end
    equal(next(g.arenas), nil)
    equal(next(g.bodies), nil)
    equal(next(g.grants), nil)
end)
test("leaving in the middle ends nothing for the others, and the last one closes the room", function()
    local g = party()
    local room = g.start(3)
    g.tower.HandlePlayerLeaving(g.players[1])
    equal(#g.tower.GetMembers(room), 2)
    equal(#g.last[g.players[2]].enemies, #g.last[g.players[1]].enemies / 3 * 2)
    g.play(1)
    g.tower.HandlePlayerLeaving(g.players[3])
    equal(g.arenas[room], true)
    g.tower.HandlePlayerLeaving(g.players[2])
    equal(next(g.arenas), nil)
    equal(next(g.bodies), nil)
    g.play(1)
end)
test("a revive brings a solo player back into the same fight, with the enemies as they were", function()
    local g = party({ revives = true })
    local ada = g.players[1]
    local room = g.start(1)
    local target = g.enemies.Enemies.getTargets(room)[1]
    local before = #g.enemies.GetSnapshots(room)
    g.enemies.Enemies.damage(target.id, 25)
    refused(g.tower.Revive(ada), "WrongPhase")
    g.fall(1)
    equal(g.last[ada].phase, "Defeat")
    equal(g.last[ada].returnsAt, g.now + TowerTuning.reviveSeconds, "the offer has an end")
    g.play(TowerTuning.reviveSeconds - 1)
    equal(g.returned[ada], nil)
    accepted(g.tower.Revive(ada))
    refused(g.tower.Revive(ada), "WrongPhase")
    equal(g.tower.StateOf(ada), "Arriving")
    g.play(2)
    equal(g.tower.StateOf(ada), "Fighting")
    equal(g.last[ada].phase, "Combat")
    equal(g.last[ada].encounterId, room)
    equal(g.combat.IsFighting(ada), true)
    equal(#g.last[ada].enemies, before)
    local missing = 0
    for _, enemy in g.last[ada].enemies do
        missing += enemy.maxHealth - enemy.health
    end
    equal(missing, 25)
    g.win(room)
    equal(g.last[ada].phase, "Cleared")
end)
test("an offer that nobody takes ends the run, and so does giving up", function()
    local g = party({ revives = true })
    local ada = g.players[1]
    g.start(1)
    g.fall(1)
    g.play(TowerTuning.reviveSeconds + 0.1)
    equal(g.returned[ada], 1)
    equal(next(g.bodies), nil)
    refused(g.tower.Revive(ada), "WrongPhase")
    g.play(1)
    g.start(1)
    g.fall(1)
    accepted(g.tower.SkipReturn(ada, g.last[ada].runId))
    equal(g.returned[ada], 2)
    equal(next(g.arenas), nil)
    equal(next(g.bodies), nil)
end)
test("an open purchase window holds the offer, for a minute at most", function()
    local g = party({ revives = true })
    g.start(1)
    g.fall(1)
    g.play(TowerTuning.reviveSeconds - 1)
    g.tower.HoldRevive(g.players[1])
    g.play(30)
    equal(g.returned[g.players[1]], nil)
    g.play(31)
    equal(g.returned[g.players[1]], 1)
end)
test("opening the purchase window again and again does not stop the countdown", function()
    local g = party({ revives = true })
    g.start(1)
    g.fall(1)
    for _ = 1, 12 do
        g.play(10)
        g.tower.HoldRevive(g.players[1])
    end
    equal(g.returned[g.players[1]], 1)
end)
test("a player keeps the defeat until they stand in the room again", function()
    local g = party({ revives = true })
    g.start(2)
    g.fall(1)
    equal(g.last[g.players[1]].phase, "Defeat")
    equal(g.tower.Revive(g.players[1]).ok, true)
    equal(g.tower.StateOf(g.players[1]), "Arriving")
    equal(g.last[g.players[1]].phase, "Defeat", "on the way back")
    equal(g.last[g.players[2]].phase, "Combat", "the teammate")
    g.play(3)
    equal(g.tower.StateOf(g.players[1]), "Fighting")
    equal(g.last[g.players[1]].phase, "Combat", "standing")
end)
test("in a team a revive works for as long as somebody stands, and the enemies come back with the player", function()
    for _, floor in { 1, 5 } do
        local g = party({ revives = true, floor = floor })
        g.start(2)
        local function size(): number
            local total = 0
            for _, enemy in g.last[g.players[2]].enemies do
                total += enemy.maxHealth
            end
            return total
        end
        local full = size()
        g.fall(1)
        equal(size(), full / 2)
        g.play(40)
        equal(g.returned[g.players[1]], nil, "no countdown while a teammate stands")
        accepted(g.tower.Revive(g.players[1]))
        g.play(2)
        equal(g.tower.StateOf(g.players[1]), "Fighting")
        equal(size() >= full, true, "and so do the enemies")
    end
end)
test("after everybody fell one revive carries the run on, and the others can still follow", function()
    for _, floor in { 1, 5 } do
        local g = party({ revives = true, floor = floor })
        local room = g.start(2)
        local full = #g.last[g.players[1]].enemies
        local boss = g.last[g.players[1]].boss
        g.fall(1)
        g.fall(2)
        equal(#g.enemies.GetSnapshots(room), 0)
        accepted(g.tower.Revive(g.players[2]))
        g.play(1.5)
        equal(g.last[g.players[2]].phase, if boss then "Boss" else "Combat")
        equal(g.last[g.players[1]].phase, "Defeat")
        accepted(g.tower.Revive(g.players[1]))
        g.play(1.5)
        equal(#g.enemies.GetSnapshots(room), full)
        if boss then
            equal(g.last[g.players[1]].boss.maxHealth, boss.maxHealth)
        end
    end
end)
test("the room waits for a player who paid and is on the way", function()
    local g = party({ revives = true })
    local room = g.start(2)
    g.fall(1)
    accepted(g.tower.Revive(g.players[1]))
    g.fall(2)
    equal(g.last[g.players[2]].phase, "Defeat")
    g.play(1.5)
    equal(g.tower.StateOf(g.players[1]), "Fighting")
    equal(#g.enemies.GetSnapshots(room) > 0, true)
end)
test("whoever paid and leaves on the way back, or never gets a body, leaves nobody lying there for good", function()
    for _, isGone in { true, false } do
        for _, offers in { true, false } do
            local g = party({ revives = true })
            g.start(2)
            g.fall(1)
            g.fall(2)
            accepted(g.tower.Revive(g.players[1]))
            g.revives = offers
            g.play(0.5)
            if isGone then
                g.tower.HandlePlayerLeaving(g.players[1])
            else
                g.loadsAt[g.players[1]] = math.huge
                g.play(20)
            end
            equal(g.last[g.players[2]].phase, "Defeat")
            equal(g.last[g.players[2]].returnsAt ~= nil, offers, "a new countdown while a revive is on offer")
            g.play(40)
            equal(g.returned[g.players[2]], 1, "the other one is home")
            equal(next(g.arenas), nil)
        end
    end
end)
test("the first one in the gate calls the others, who are taken along", function()
    local g = party()
    local room = g.start(2)
    g.win(room)
    g.play(5)
    equal(g.gateAt, room)
    g.gate[g.players[1]] = true
    g.play(TowerTuning.callSeconds - 1)
    equal(g.last[g.players[1]].encounterId, room, "a moment for the others")
    g.play(3)
    equal(g.last[g.players[1]].encounterId ~= room, true)
    equal(g.last[g.players[2]].encounterId, g.last[g.players[1]].encounterId)
end)
-- A floor everybody has already climbed past has no gate, only the timer.
local function backOnKnownFloor(size: number): (any, string)
    local g = party()
    g.win(g.start(size))
    g.play(5)
    for index = 1, size do
        g.gate[g.players[index]] = true
    end
    g.play(3)
    equal(g.last[g.players[1]].floor, 2)
    for index = 1, size do
        g.fall(index)
    end
    g.play(5)
    table.clear(g.gate)
    local room = g.start(size)
    equal(g.last[g.players[1]].floor, 1)
    g.win(room)
    g.play(1)
    return g, room
end
test("on a known floor a team waits for whoever shops, but not without end", function()
    for size = 2, 4 do
        local g = backOnKnownFloor(size)
        g.tower.Browse(g.players[1], true)
        g.play(TowerTuning.teamShopSeconds - 1.5)
        equal(g.last[g.players[2]].floor, 1, `{size} players: time to shop`)
        g.play(1)
        equal(g.last[g.players[1]].floor, 2, `{size} players: the shopper comes along`)
        equal(g.last[g.players[2]].floor, 2, `{size} players: nobody waits longer`)
    end
end)
test("opening and closing the shop again and again does not hold the team longer", function()
    local g = backOnKnownFloor(2)
    local cleared = g.now - 1
    while g.last[g.players[2]].floor == 1 and g.now < cleared + 120 do
        g.tower.Browse(g.players[1], true)
        g.play(0.5)
        g.tower.Browse(g.players[1], false)
        g.play(0.5)
    end
    equal(g.last[g.players[2]].floor, 2)
    equal(g.now - cleared <= TowerTuning.teamShopSeconds + 1.1, true, `gone after {g.now - cleared} s`)
end)
test("a team goes on as soon as the shop is closed, and whoever is left alone shops as long as they like", function()
    local g = backOnKnownFloor(2)
    g.tower.Browse(g.players[1], true)
    g.play(8)
    g.tower.Browse(g.players[1], false)
    g.play(TowerTuning.afterShop + 0.2)
    equal(g.last[g.players[2]].floor, 2)

    g = backOnKnownFloor(2)
    g.tower.Browse(g.players[1], true)
    g.tower.HandlePlayerLeaving(g.players[2])
    g.play(TowerTuning.teamShopSeconds * 3)
    equal(g.last[g.players[1]].floor, 1)
end)
test("a team sees when the shops close: once, on a known floor, and only while it is a team", function()
    for size = 2, 4 do
        local g = backOnKnownFloor(size)
        local cleared = g.now - 1
        local ends = assert(g.tower.ShopEndsAt(g.players[1]), `{size} players: no end`)
        equal(math.abs(ends - cleared - TowerTuning.teamShopSeconds) < 0.3, true, `ends {ends - cleared} s after the floor`)
        for index = 1, size do
            equal(g.tower.ShopEndsAt(g.players[index]), ends, "the same for everybody")
        end
        g.tower.Browse(g.players[1], true)
        g.play(5)
        g.tower.Browse(g.players[1], false)
        g.tower.Browse(g.players[1], true)
        equal(g.tower.ShopEndsAt(g.players[1]), ends, "opening it again changes nothing")
        for index = 2, size do
            g.tower.HandlePlayerLeaving(g.players[index])
            equal(g.tower.ShopEndsAt(g.players[index]), nil, "gone")
        end
        equal(g.tower.ShopEndsAt(g.players[1]), nil, "alone there is no end")
    end
    local g = backOnKnownFloor(2)
    g.play(TowerTuning.teamShopSeconds)
    equal(g.last[g.players[1]].floor, 2)
    equal(g.tower.ShopEndsAt(g.players[1]), nil, "not in the next fight")
end)
test("the shops have no end at a gate, at home or when the run is over", function()
    local g = party()
    equal(g.tower.ShopEndsAt(g.players[1]), nil, "at home")
    local room = g.start(2)
    equal(g.tower.ShopEndsAt(g.players[1]), nil, "in a fight")
    g.win(room)
    g.play(1)
    equal(g.tower.ShopEndsAt(g.players[1]), nil, "the first time up a gate waits")
end)
test("a player who cannot be paid goes home alone", function()
    local g = party()
    g.unpaid[g.players[2]] = true
    local room = g.start(2)
    g.win(room)
    g.gate[g.players[1]] = true
    g.play(8)
    equal(g.returned[g.players[2]], 1)
    equal(g.tower.IsInRun(g.players[1]), true)
    equal(g.last[g.players[1]].encounterId ~= room, true)
    equal(#g.last[g.players[1]].enemies > 0, true)
end)
test("after Floor 100 everybody answers for themselves", function()
    local g = party({ floor = 100 })
    local room = g.start(2)
    g.fall(2)
    g.win(room)
    g.play(6)
    for index = 1, 2 do
        equal(g.last[g.players[index]].phase, "Conquest")
    end
    accepted(g.tower.ChooseEnding(g.players[1], g.last[g.players[1]].runId, "Home"))
    equal(g.endings[g.players[1]], "Home")
    equal(g.tower.IsInRun(g.players[2]), true)
    equal(g.arenas[room], true)
    accepted(g.tower.ChooseEnding(g.players[2], g.last[g.players[2]].runId, "Home"))
    equal(g.endings[g.players[2]], "Home")
    equal(next(g.arenas), nil)
end)
test("two teams at once do not touch each other", function()
    local g = party()
    accepted(g.tower.BeginRun(g.players[1], "Duo"))
    accepted(g.tower.BeginRun(g.players[2], "Duo"))
    accepted(g.tower.BeginRun(g.players[3], "Duo"))
    accepted(g.tower.BeginRun(g.players[4], "Duo"))
    local first, second = g.last[g.players[1]], g.last[g.players[3]]
    equal(first.encounterId ~= second.encounterId, true)
    g.fall(1)
    equal(#g.last[g.players[3]].enemies, #second.enemies)
    g.win(second.encounterId)
    equal(g.last[g.players[3]].phase, "Cleared")
    equal(g.last[g.players[2]].phase, "Combat")
end)

test("a boss hits everybody who stands in its blow, but nobody far away, down or in another room", function()
    local g = party({ hurts = true, floor = 5 })
    g.start(3)
    local boss = nil
    for id in g.bodies do
        boss = id
    end
    g.at[g.players[1]], g.at[g.players[2]] = g.bodies[boss] + vector.create(0, 0, 4), g.bodies[boss] + vector.create(0, 0, 4)
    g.at[g.players[3]] = vector.create(400, 0, 0)
    accepted(g.tower.BeginRun(g.players[4], "Solo"))
    g.at[g.players[4]] = g.at[g.players[1]]
    local function health(index: number): number
        return g.combat.GetCombatState(g.players[index]).health
    end
    local full, both = health(1), 0
    for _ = 1, 900 do
        local one, two = health(1), health(2)
        g.step()
        if health(1) < one and health(2) < two then
            both += 1
        end
        if g.tower.StateOf(g.players[1]) ~= "Fighting" or g.tower.StateOf(g.players[2]) ~= "Fighting" then
            break
        end
    end
    equal(both >= 2, true, `both hit at once {both} times`)
    equal(health(3), full, "the one far away")
end)

-- The paid revive on the real tower. The handler looks five times a second, so it does not see everything itself.
local function sell(g: any): (string) -> any
    local gone = false
    g.credits, g.prompts = 0, 0
    g.leave = function() gone = true end
    g.paid = Revives.new({
        product = 77, isFree = false, stateOf = g.tower.StateOf, revive = g.tower.Revive, hold = g.tower.HoldRevive,
        prompt = function() g.prompts += 1 end, isHere = function() return not gone end,
        wait = function() coroutine.yield() end, onCredits = function(_player: any, credits: number) g.credits = credits end,
    })
    return function(id: string): any
        local receipt: any = {}
        local thread = coroutine.create(function() receipt.answer = g.paid.Receive(g.players[1], id) end)
        function receipt.look()
            if receipt.answer == nil then
                assert(coroutine.resume(thread))
            end
        end
        receipt.look()
        return receipt
    end
end
test("a paid revive counts as soon as the player stands, whatever comes next", function()
    for _, what in { "falls", "leaves" } do
        local g = party({ revives = true })
        g.start(2)
        local buy = sell(g)
        g.fall(1)
        g.paid.Ask(g.players[1])
        local receipt = buy("p1")
        for _ = 1, 90 do
            if g.tower.StateOf(g.players[1]) == "Fighting" then
                break
            end
            g.step()
        end
        equal(g.tower.StateOf(g.players[1]), "Fighting")
        if what == "falls" then
            g.fall(1)
        else
            g.leave()
            g.tower.HandlePlayerLeaving(g.players[1])
        end
        receipt.look()
        equal(receipt.answer, true, what)
        equal(g.credits, 0, what)
    end
end)
test("a purchase from the last run does not start a revive in this one by itself", function()
    local g = party({ revives = true })
    local buy = sell(g)
    g.start(1)
    g.fall(1)
    g.paid.Ask(g.players[1])
    accepted(g.tower.SkipReturn(g.players[1], g.last[g.players[1]].runId))
    g.play(1.2)
    g.start(1)
    g.fall(1)
    local receipt = buy("p1")
    g.play(0.2)
    receipt.look()
    equal(g.tower.StateOf(g.players[1]), "Down")
    equal(g.credits, 1)
    g.paid.Ask(g.players[1])
    receipt.look()
    equal(g.tower.StateOf(g.players[1]), "Arriving")
    equal(g.prompts, 1, "paid once")
end)
test("a complete team goes to the hall first, without a power too, and the climb begins from there", function()
    local came: any = nil
    local g = party({ noPower = true, gather = function(players: any): any
        came = players
        return { ok = true }
    end })
    accepted(g.tower.BeginRun(g.players[1], "Duo"))
    equal(came, nil)
    accepted(g.tower.BeginRun(g.players[2], "Duo"))
    equal(#came, 2)
    equal(g.tower.IsInRun(g.players[1]), false, "not in the tower yet")
    accepted(g.tower.Start(came))
    equal(g.tower.IsInRun(g.players[1]), true)
    equal(g.tower.IsInRun(g.players[2]), true)
    local id = g.last[g.players[1]].runId
    g.fall(1)
    accepted(g.tower.SkipReturn(g.players[1], id))
    equal(g.returnedFrom, id, "the hall puts the players of one run together")
end)

if #failures > 0 then
    error(`{#failures} of {count} team checks failed:\n  {table.concat(failures, "\n  ")}`)
end
print(`Team checks passed ({count})`)
