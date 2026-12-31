--!strict
-- A Limitless run from the first wave to the way home, with the real CombatService and EnemyService and a hand-driven clock.
local CombatService = require("../src/server/Combat/CombatService") :: any
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local LimitlessService = require("../src/server/Limitless/LimitlessService") :: any
local Waves = require("../src/server/Limitless/Waves") :: any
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
local function refused(result: any, reason: string)
    if result.ok or result.reason ~= reason then
        error(`expected {reason}, got {if result.ok then "ok" else result.reason}`, 2)
    end
end
local FRAME = 1 / 30

local function game(options: any?): any
    local g: any = {
        now = 100, level = 1, power = "Flame", hurts = false, loaded = true, seed = 11, takes = true,
        bodies = {}, arenas = {}, sent = {}, homes = 0, peak = 0, summaries = {}, foes = {}, spawnedAt = {},
    }
    for key, value in options or {} :: any do
        g[key] = value
    end
    local player = { name = "Ada" }
    local other = { name = "Bo" }
    local combat: any, limitless: any
    local enemies = EnemyService.new(setmetatable({
        now = function() return g.now end,
        getSpawnPoints = function()
            local points = {}
            for index = 1, 8 do
                points[index] = vector.create(math.cos(index * math.pi / 4), 0, math.sin(index * math.pi / 4)) * 38
            end
            return points
        end,
        spawnBody = function(id: string, _kind: string, position: vector)
            g.bodies[id] = position
            local alive = 0
            for _ in g.bodies do
                alive += 1
            end
            g.peak = math.max(g.peak, alive)
        end,
        removeBody = function(id: string) g.bodies[id] = nil end,
        getPose = function(id: string)
            return if g.bodies[id] then { position = g.bodies[id], facing = vector.create(0, 0, -1) } else nil
        end,
        isPathClear = function() return true end, isSightClear = function() return true end, hasFloor = function() return true end,
        hasRoom = function() return true end,
    }, { __index = function() return function() end end }), {
        getTargetPosition = function(id: string) return if limitless.GetPrey(id, combat.IsFighting) then vector.zero else nil end,
        hitTarget = function(id: string, amount: number, source: string)
            local prey = limitless.GetPrey(id, combat.IsFighting)
            if prey and g.hurts then
                combat.ApplyIncomingDamage(prey, amount, source)
            end
        end,
        onTell = function() end,
        onCleared = function(id: string) limitless.OnEncounterCleared(id) end,
        isLearning = function() return true end,
    })
    combat = CombatService.new({
        now = function() return g.now end,
        getPose = function() return { position = vector.zero, facing = vector.create(0, 0, -1) } end,
        getPing = function() return 0 end, dash = function() end, setMoveMultiplier = function() end,
        spawnCharacter = function() g.homes += 1 end,
    }, enemies.Enemies, function(who: any, id: string) limitless.OnPlayerDefeated(who, id) end)
    local ids = 0
    limitless = LimitlessService.new({
        now = function() return g.now end,
        newRunId = function()
            ids += 1
            return "run" .. ids
        end,
        newSeed = function() return g.seed end,
        openArena = function(id: string, foes: any) g.arenas[id], g.foes = true, foes end,
        expect = function(_id: string, foes: any) g.foes = foes end,
        enterArena = function() return g.loaded end,
        closeArena = function(id: string)
            equal(g.arenas[id], true, "closed an open arena")
            g.arenas[id] = nil
        end,
    }, {
        combat = combat,
        spawn = function(id: string, floor: number, seed: number, how: any): any
            if not g.takes then
                return { ok = false, reason = "Unavailable" }
            end
            g.spawnedAt[id] = g.now
            return enemies.SpawnEncounter(id, floor, seed, how)
        end,
        clear = enemies.ClearEncounter, countAlive = enemies.GetAliveCount, getSnapshots = enemies.GetSnapshots,
        getPower = function() return g.power end, getLevel = function() return g.level end,
        onRunChanged = function(_who: any, snapshot: any)
            assert(UIState.isRunSnapshot(snapshot), `the HUD refuses {snapshot.phase}`)
            table.insert(g.sent, snapshot)
            g.last = snapshot
        end,
        onStatus = function(_who: any, status: any) g.status = status end,
        onReturned = function(_who: any, summary: any) table.insert(g.summaries, summary) end,
    })
    combat.SpawnPlayer(player)
    combat.SpawnPlayer(other)
    g.homes = 0
    g.player, g.other, g.combat, g.enemies, g.service = player, other, combat, enemies, limitless
    function g.play(seconds: number)
        for _ = 1, math.round(seconds / FRAME) do
            g.now += FRAME
            enemies.Step()
            combat.Step()
            limitless.Step()
        end
    end
    function g.start(): string
        assert(limitless.BeginRun(player).ok, "the run starts")
        return g.last.encounterId
    end
    function g.kill(room: string, most: number?)
        for index, enemy in enemies.GetSnapshots(room) do
            if index <= (most or math.huge) then
                -- A shield may hold a blow back.
                for _ = 1, 50 do
                    if enemies.Enemies.damage(enemy.enemyId, 1e6) ~= "Hit" then
                        break
                    end
                end
            end
        end
    end
    -- Plays until that many waves are cleared.
    function g.clear(room: string, waves: number)
        for _ = 1, waves * 60 * 30 do
            if g.status.cleared >= waves then
                return
            end
            g.kill(room)
            g.play(FRAME)
        end
        error("the waves stop")
    end
    function g.bodyCount(): number
        local found = 0
        for _ in g.bodies do
            found += 1
        end
        return found
    end
    return g
end

test("a run begins with an empty arena, counts down and sends the first wave, with no lesson in it", function()
    local g = game()
    local room = g.start()
    equal(LimitlessService.owns(room), true)
    equal(LimitlessService.owns("run1:F1-Stalkers"), false)
    equal(g.arenas[room], true)
    equal(g.last.phase, "Combat")
    equal(g.last.floor, 0, "no floor of the tower")
    equal(#g.last.enemies, 0)
    equal(g.status.number, 1)
    equal(g.status.nextAt, g.now + 4)
    equal(table.concat(g.foes, ","):find(Waves.at(1, 1, 11).kinds[1]) ~= nil, true, "the screen knows who comes")
    g.play(3.9)
    equal(g.bodyCount(), 0)
    g.play(0.2)
    equal(#g.last.enemies, #Waves.at(1, 1, 11).kinds)
    equal(g.status.nextAt, nil)
    equal(g.combat.IsFighting(g.player), true)
    equal(g.service.IsInRun(g.player), true)
    equal(g.service.GetMembers(room .. "#1")[1], g.player)
end)
test("waves follow each other with a pause, get harder and never crowd the arena", function()
    local g = game({ level = 40 })
    local room = g.start()
    g.clear(room, 1)
    equal(g.status.number, 2)
    equal(math.abs(g.status.nextAt - g.now - 5) < 0.1, true, "a pause")
    local before = g.service.FloorOf(g.player)
    g.clear(room, 31)
    equal(g.status.cleared, 31)
    equal(g.service.FloorOf(g.player) > before + 50, true, "harder")
    equal(g.peak <= LimitlessService.FIELD, true, `{g.peak} at once`)
    equal(g.enemies.GetAliveCount(room .. "#3"), 0)
    local kills = 0
    for number = 1, 31 do
        kills += #Waves.at(number, 40, 11).kinds
    end
    equal(g.status.kills, kills)
end)
test("whoever only runs gets the next wave too, until the arena is full, and never next to a boss", function()
    local g = game({ level = 40 })
    local room = g.start()
    g.play(4.1)
    local first = #g.last.enemies
    g.play(44)
    equal(#g.last.enemies, first)
    g.play(2)
    equal(#g.last.enemies > first, true, "the second wave came into the first")
    g.play(600)
    equal(#g.last.enemies <= LimitlessService.FIELD, true, "the arena is full")
    equal(g.peak <= LimitlessService.FIELD, true)
    g.clear(room, 9)
    g.play(8.1)
    equal(g.last.phase, "Boss")
    equal(#g.last.enemies, 1)
    equal(g.last.boss.name, g.last.enemies[1].archetypeId)
    g.play(120)
    equal(g.status.number, 10, "a boss is alone")
end)
test("a cleared wave gives health back, an elite more and a boss all of it", function()
    local g = game({ level = 40 })
    local room = g.start()
    local function healthAfter(waves: number): number
        g.clear(room, waves - 1)
        g.play(8.1)
        g.combat.ApplyIncomingDamage(g.player, 80, "test")
        g.play(FRAME * 2)
        local low = g.combat.GetCombatState(g.player).health
        g.clear(room, waves)
        return g.combat.GetCombatState(g.player).health - low
    end
    local whole = g.combat.GetCombatState(g.player).maxHealth
    equal(healthAfter(2), math.round(whole * 0.25))
    equal(healthAfter(5), math.min(80, math.round(whole * 0.6)))
    equal(healthAfter(10), 80)
    equal(g.combat.GetCombatState(g.player).health, whole)
end)
test("a fall ends the run: a count, an empty arena and the way home, once", function()
    local g = game()
    local room = g.start()
    g.clear(room, 2)
    g.play(5.2)
    g.kill(room, 1)
    local lived = g.now - 104
    g.combat.HandleCharacterLost(g.player)
    equal(g.last.phase, "Defeat")
    equal(g.last.returnsAt, nil, "nothing to buy")
    equal(g.bodyCount(), 0)
    equal(g.status, nil)
    equal(#g.summaries, 0)
    refused(g.service.BeginRun(g.player), "Conflict")
    g.play(1.9)
    equal(g.homes, 0)
    g.play(0.2)
    equal(g.homes, 1)
    equal(next(g.arenas), nil)
    equal(g.service.IsInRun(g.player), false)
    equal(#g.summaries, 1)
    local summary = g.summaries[1]
    equal(summary.cleared, 2)
    equal(summary.kills, #Waves.at(1, 1, 11).kinds + #Waves.at(2, 1, 11).kinds + 1)
    equal(math.abs(summary.seconds - lived) < 0.1, true, `lived {lived}, says {summary.seconds}`)
    g.play(30)
    equal(g.homes, 1)
    equal(#g.summaries, 1)
    -- And once more from the start.
    g.start()
    equal(g.status.cleared, 0)
end)
test("the enemies really defeat a player who does nothing", function()
    local g = game({ level = 100, hurts = true })
    g.start()
    -- They stand still here, so they come to the player by hand.
    for _ = 1, 400 do
        for id in g.bodies do
            g.bodies[id] = vector.create(3, 0, 0)
        end
        g.play(0.5)
        if g.last.phase == "Defeat" then
            return
        end
    end
    error("nobody falls")
end)
test("the way home can be shortened after a fall only, and only for the own run", function()
    local g = game()
    g.start()
    refused(g.service.SkipReturn(g.player, g.last.runId), "WrongPhase")
    refused(g.service.SkipReturn(g.other, g.last.runId), "Invalid")
    refused(g.service.SkipReturn(g.player, nil), "Invalid")
    g.combat.HandleCharacterLost(g.player)
    equal(g.service.SkipReturn(g.player, g.last.runId).ok, true)
    equal(g.homes, 1)
end)
test("two players have an arena each, and one who leaves takes everything along", function()
    local g = game()
    g.start()
    local mine = g.last.encounterId
    equal(g.service.BeginRun(g.other).ok, true)
    local theirs = g.last.encounterId
    equal(mine ~= theirs, true)
    g.play(5)
    equal(#g.enemies.GetSnapshots(mine) > 0 and #g.enemies.GetSnapshots(theirs) > 0, true)
    equal(g.service.GetPrey(theirs .. "#1", g.combat.IsFighting), g.other)
    g.service.HandlePlayerLeaving(g.other)
    equal(#g.enemies.GetSnapshots(theirs), 0)
    equal(g.arenas[theirs], nil)
    equal(#g.enemies.GetSnapshots(mine) > 0, true)
    g.service.HandlePlayerLeaving(g.player)
    equal(g.bodyCount(), 0)
    equal(next(g.arenas), nil)
    g.play(5)
    equal(g.homes, 0)
end)
test("nobody starts without a power or a body, and nobody is stuck when a wave cannot come", function()
    local g = game({ power = false })
    g.power = nil
    refused(g.service.BeginRun(g.player), "Unavailable")
    g.power, g.loaded = "Frost", false
    refused(g.service.BeginRun(g.player), "Unavailable")
    equal(next(g.arenas), nil)
    g.loaded, g.takes = true, false
    g.start()
    g.play(6.2)
    equal(g.homes, 1)
    equal(g.service.IsInRun(g.player), false)
end)

if #failures > 0 then
    error(`{#failures} of {count} Limitless checks failed:\n  {table.concat(failures, "\n  ")}`, 0)
end
print(`Limitless checks passed ({count})`)
