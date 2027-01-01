--!strict
-- A Limitless run from the first wave to the way home, with the real CombatService and EnemyService and a hand-driven clock.
local CombatService = require("../src/server/Combat/CombatService") :: any
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local LimitlessService = require("../src/server/Limitless/LimitlessService") :: any
local Waves = require("../src/server/Limitless/Waves") :: any
local Skills = require("../src/shared/Skills") :: any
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
        revives = false, chooses = false, told = {}, paid = {}, changes = {}, bodies = {}, arenas = {}, sent = {}, homes = 0, peak = 0, summaries = {}, foes = {}, spawnedAt = {},
    }
    for key, value in options or {} :: any do
        g[key] = value
    end
    local people: { any } = { { name = "Ada" }, { name = "Bo" }, { name = "Cy" }, { name = "Di" } }
    local player, other = people[1], people[2]
    g.people, g.lastOf, g.statusOf, g.waiting, g.spawnedFor, g.loadsAt, g.strengths = people, {}, {}, {}, {}, {}, {}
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
        spawnCharacter = function(who: any)
            g.homes += 1
            g.loadsAt[who] = g.now + 1
        end,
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
        hasBody = function(who: any) return g.loaded and g.now >= (g.loadsAt[who] or 0) end,
        enterArena = function(who: any, _id: string, place: number)
            g.place = place
            return g.loaded and g.now >= (g.loadsAt[who] or 0)
        end,
        closeArena = function(id: string)
            equal(g.arenas[id], true, "closed an open arena")
            g.arenas[id] = nil
        end,
    }, {
        combat = combat, join = combat.JoinEncounter, setStrength = function(id: string, strength: number)
            g.strengths[id] = strength
            enemies.SetStrength(id, strength)
        end,
        onWaiting = function(who: any, waiting: any) g.waiting[who] = waiting end,
        spawn = function(id: string, floor: number, seed: number, how: any): any
            if not g.takes then
                return { ok = false, reason = "Unavailable" }
            end
            g.spawnedAt[id] = g.now
            return enemies.SpawnEncounter(id, floor, seed, how)
        end,
        clear = enemies.ClearEncounter, countAlive = enemies.GetAliveCount, getSnapshots = enemies.GetSnapshots,
        getLevel = function(who: any) return if g.levels then g.levels[who.name] else g.level end,
        onRunChanged = function(who: any, snapshot: any)
            g.lastOf[who] = snapshot
            assert(UIState.isRunSnapshot(snapshot), `the HUD refuses {snapshot.phase}`)
            table.insert(g.sent, snapshot)
            g.last = snapshot
        end,
        offersRevive = function() return g.revives end,
        onChanged = function(who: any, state: string) table.insert(g.changes, `{who.name} {state}`) end,
        pay = function(who: any, id: string, gold: number)
            local key = `{who.name} {id}`
            equal(g.paid[key], nil, "paid twice")
            g.paid[key] = gold
        end,
        withdraw = enemies.Withdraw, giveBack = enemies.Return,
        powers = if g.chooses then { "Flame", "Lightning", "Frost" } else nil,
        onPower = function(who: any) table.insert(g.told, who.name) end,
        onStatus = function(who: any, status: any) g.status, g.statusOf[who] = status, status end,
        onReturned = function(who: any, summary: any)
            summary.who = who
            table.insert(g.summaries, summary)
        end,
    })
    for _, who in people do
        combat.SpawnPlayer(who)
    end
    g.homes, g.loadsAt = 0, {}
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
    -- Starts a team and returns its room.
    function g.gather(mode: string, size: number): string
        for index = 1, size do
            assert(limitless.BeginRun(people[index], mode).ok, `player {index} may wait`)
        end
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
    equal(g.status.nextAt, g.now + 3)
    equal(table.concat(g.foes, ","):find(Waves.at(1, 1, 11).kinds[1]) ~= nil, true, "the screen knows who comes")
    g.play(2.9)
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
    equal(math.abs(g.status.nextAt - g.now - 3) < 0.1, true, "a pause")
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
    g.play(3.1)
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
    local lived = g.now - 103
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
test("nobody starts without a body, and nobody is stuck when a wave cannot come", function()
    local g = game()
    g.loaded = false
    refused(g.service.BeginRun(g.player), "Unavailable")
    equal(next(g.arenas), nil)
    g.loaded, g.takes = true, false
    g.start()
    g.play(6.2)
    equal(g.homes, 1)
    equal(g.service.IsInRun(g.player), false)
end)

-- The shop between waves --
-- Joshua, 2026-12-31: "the limitless should let you but stuff in an intermition part of things where it lets you go buy
-- stuff then continueing to fight".
test("after every fifth wave the shop is open, and only then", function()
    local g = game({ level = 40 })
    local room = g.start()
    equal(g.service.IsShopOpen(g.player), false)
    g.clear(room, 4)
    equal(g.status.isBreak, false)
    equal(g.service.IsShopOpen(g.player), false)
    g.clear(room, 5)
    equal(g.status.isBreak, true)
    equal(g.service.IsShopOpen(g.player), true)
    equal(math.abs(g.status.nextAt - g.now - LimitlessService.BREAK_SECONDS) < 0.1, true)
    g.play(LimitlessService.BREAK_SECONDS - 0.5)
    equal(#g.last.enemies, 0)
    g.play(0.6)
    equal(#g.last.enemies > 0, true, "the fight goes on")
    equal(g.status.isBreak, false)
    equal(g.service.IsShopOpen(g.player), false)
    g.clear(room, 10)
    equal(g.status.isBreak, true, "after a boss too")
end)
test("no wave rushes into the last one before the shop", function()
    local g = game({ level = 40 })
    local room = g.start()
    g.clear(room, 4)
    g.play(5.1)
    equal(g.status.number, 5)
    g.play(200)
    equal(g.status.number, 5)
end)
test("whoever is ready does not wait, and a team goes when all of them are", function()
    local g = game({ level = 40 })
    local room = g.start()
    refused(g.service.SkipReturn(g.player, g.last.runId), "WrongPhase")
    g.clear(room, 5)
    equal(g.service.SkipReturn(g.player, g.last.runId).ok, true)
    equal(g.status.nextAt <= g.now + 3, true)
    g.play(3.1)
    equal(g.status.number, 6)
    equal(#g.last.enemies > 0, true)

    g = game({ level = 40 })
    room = g.gather("LimitlessDuo", 2)
    g.clear(room, 5)
    equal(g.service.SkipReturn(g.player, g.last.runId).ok, true)
    g.play(4)
    equal(#g.last.enemies, 0, "the other one is not ready")
    equal(g.service.SkipReturn(g.other, g.last.runId).ok, true)
    g.play(3.1)
    equal(#g.last.enemies > 0, true)
end)
test("an open shop holds the next wave: alone as long as it takes, in a team not forever", function()
    local g = game({ level = 40 })
    local room = g.start()
    g.service.Browse(g.player, true)
    g.clear(room, 5)
    g.service.Browse(g.player, true)
    g.play(300)
    equal(#g.last.enemies, 0)
    g.service.Browse(g.player, false)
    g.play(1)
    equal(#g.last.enemies, 0, "a moment to put things away")
    g.play(2.2)
    equal(#g.last.enemies > 0, true)

    g = game({ level = 40 })
    room = g.gather("LimitlessDuo", 2)
    g.clear(room, 5)
    g.service.Browse(g.other, true)
    g.play(LimitlessService.BREAK_SECONDS + 5)
    equal(#g.last.enemies, 0)
    g.play(LimitlessService.SHOP_SECONDS)
    equal(#g.last.enemies > 0, true)
end)
test("opening and closing the shop again and again holds a team no longer than one open shop, and nobody who is alone", function()
    for _, isTeam in { true, false } do
        local g = game({ level = 40 })
        g.clear(if isTeam then g.gather("LimitlessDuo", 2) else g.start(), 5)
        local wait = 0
        while #g.last.enemies == 0 and wait < 200 do
            g.service.Browse(g.player, true)
            g.play(0.5)
            g.service.Browse(g.player, false)
            g.play(0.5)
            wait += 1
        end
        if isTeam then
            equal(wait <= LimitlessService.BREAK_SECONDS + LimitlessService.SHOP_SECONDS + 1, true, `the team waited {wait} seconds`)
        else
            equal(wait, 200, "alone there is no limit")
        end
    end
end)

test("a break knows nothing of the one before it: neither who was ready nor an open shop", function()
    local g = game({ level = 40 })
    local room = g.gather("LimitlessDuo", 2)
    g.clear(room, 5)
    for _, who in { g.player, g.other } do
        equal(g.service.SkipReturn(who, g.last.runId).ok, true)
    end
    equal(math.abs(g.status.nextAt - g.now - 3) < 0.01, true, "three seconds to get ready")
    g.clear(room, 10)
    equal(g.service.SkipReturn(g.player, g.last.runId).ok, true)
    g.play(4)
    equal(#g.last.enemies, 0, "the other one was ready five waves ago")

    g = game({ level = 40 })
    room = g.gather("LimitlessDuo", 2)
    g.clear(room, 5)
    g.service.Browse(g.other, true)
    g.clear(room, 10)
    g.play(LimitlessService.BREAK_SECONDS + 1)
    equal(#g.last.enemies > 0, true, "the shop was open five waves ago")
end)

test("a wave is beaten when the last ones left belonged to somebody who falls, and the fall has a moment for itself", function()
    local g = game()
    g.gather("LimitlessDuo", 2)
    g.play(4.2)
    -- One player's half.
    g.kill(g.last.encounterId, #g.last.enemies / 2)
    g.play(0.1)
    local stands, falls = g.player, g.other
    if g.service.PartsOf(stands) then
        stands, falls = falls, stands
    end
    equal(g.service.PartsOf(stands), nil)
    equal(g.status.cleared, 0, "the other half is still there")
    g.combat.HandleCharacterLost(falls)
    equal(g.statusOf[stands].cleared, 1)
    equal(math.abs(g.statusOf[stands].nextAt - g.now - 3) < 0.01, true, "the pause after a wave")
    local paid = 0
    for key in g.paid do
        paid += 1
        equal(string.sub(key, 1, #stands.name), stands.name, "only who stands is paid")
    end
    equal(paid, 1)
    g.play(1)
    equal(g.homes, 0)
    g.play(2.5)
    equal(g.homes, 1)
    equal(g.service.StateOf(falls), "Fighting")
end)

test("the countdown to a wave stands still while a revive is on offer, and is not on the screen", function()
    local g = game({ revives = true })
    g.start()
    g.play(1)
    -- The second time shows that the first one is not counted again.
    for _ = 1, 2 do
        local left = g.status.nextAt - g.now
        g.combat.HandleCharacterLost(g.player)
        equal(g.status, nil, "no countdown over the offer")
        g.play(10)
        equal(g.service.Revive(g.player).ok, true)
        g.play(1.2)
        equal(g.service.StateOf(g.player), "Fighting")
        equal(math.abs(g.status.nextAt - g.now - left) < 0.3, true, `{g.status.nextAt - g.now} seconds instead of {left}`)
    end
end)

test("every wave pays Gold once to everybody who stands, more for elites and bosses", function()
    local g = game({ level = 40 })
    local room = g.gather("LimitlessDuo", 2)
    g.clear(room, 1)
    g.play(5.1)
    g.combat.HandleCharacterLost(g.other)
    g.clear(room, 2)
    local function paidTo(name: string): (number, number)
        local times, gold = 0, 0
        for key, amount in g.paid do
            if string.find(key, name, 1, true) == 1 then
                times += 1
                gold += amount
            end
        end
        return times, gold
    end
    local times, gold = paidTo("Ada")
    equal(times, 2)
    equal(gold, 2 * LimitlessService.GOLD.Wave)
    equal((paidTo("Bo")), 1)
    g.clear(room, 5)
    times, gold = paidTo("Ada")
    equal(gold, 4 * LimitlessService.GOLD.Wave + LimitlessService.GOLD.Elite)
    equal(gold >= 60, true, "enough for a chest at the first shop")
    equal(LimitlessService.GOLD.Boss > LimitlessService.GOLD.Elite, true)
end)

-- Getting up again --
-- Joshua, 2026-12-31: "until you die with a revive option for both the campain and limtitless".
test("alone a fall offers a revive, and it goes on with what was left of the wave", function()
    local g = game({ revives = true, level = 40 })
    local room = g.start()
    g.clear(room, 2)
    g.play(5.2)
    local whole = #g.last.enemies
    g.kill(room, 1)
    g.play(FRAME)
    local left, health = #g.last.enemies, 0
    equal(left, whole - 1)
    for _, enemy in g.last.enemies do
        health += enemy.health
    end
    g.combat.HandleCharacterLost(g.player)
    equal(g.last.phase, "Defeat")
    equal(math.abs(g.last.returnsAt - g.now - 15) < 0.1, true, "time to decide")
    equal(g.bodyCount(), 0, "nobody waits over a body")
    equal(g.changes[#g.changes], "Ada Down")
    g.play(3)
    equal(#g.summaries, 0)
    equal(g.service.Revive(g.player).ok, true)
    refused(g.service.Revive(g.player), "WrongPhase")
    g.play(1.2)
    equal(g.service.StateOf(g.player), "Fighting")
    equal(g.changes[#g.changes], "Ada Fighting")
    equal(g.last.phase, "Combat")
    equal(g.status.cleared, 2, "a fall is no win")
    equal(#g.last.enemies, left)
    local after = 0
    for _, enemy in g.last.enemies do
        after += enemy.health
    end
    equal(after, health, "their health")
    equal(g.service.GetPrey(g.service.PartsOf(g.player), g.combat.IsFighting), g.player)
    g.clear(room, 3)
    equal(#g.summaries, 0)
end)
test("without a revive the run ends when the time is over, and the purchase window holds it", function()
    local g = game({ revives = true })
    g.start()
    g.play(5)
    g.combat.HandleCharacterLost(g.player)
    local fell = g.now
    g.service.HoldRevive(g.player)
    g.play(40)
    equal(#g.summaries, 0, "the purchase window is open")
    g.play(21)
    equal(#g.summaries, 1)
    equal(math.abs(g.summaries[1].seconds - (fell - 103)) < 0.1, true, "lying there is not surviving")
    equal(g.status, nil)
    equal(next(g.arenas), nil)
    refused(g.service.Revive(g.player), "WrongPhase")
    g = game({ revives = true })
    g.start()
    g.play(5)
    g.combat.HandleCharacterLost(g.player)
    equal(g.service.SkipReturn(g.player, g.last.runId).ok, true)
    equal(#g.summaries, 1, "or at once")
end)
test("in a team a revive works in the middle of a wave, and after the last fall any of them brings it back", function()
    local g = game({ revives = true, level = 40 })
    local room = g.gather("LimitlessDuo", 2)
    g.play(4.2)
    local whole = #g.last.enemies
    g.combat.HandleCharacterLost(g.other)
    g.play(0.1)
    equal(g.lastOf[g.other].returnsAt, nil, "the other one still fights")
    equal(g.service.Revive(g.other).ok, true)
    g.play(1.2)
    equal(g.service.StateOf(g.other), "Fighting")
    g.combat.HandleCharacterLost(g.other)
    g.combat.HandleCharacterLost(g.player)
    g.play(1)
    equal(g.last.phase, "Defeat")
    equal(g.service.Revive(g.other).ok, true)
    g.play(1.2)
    equal(#g.lastOf[g.other].enemies, whole / 2)
    equal(g.lastOf[g.player].phase, "Defeat")
    equal(g.service.GetPrey(g.service.PartsOf(g.other), g.combat.IsFighting), g.other, "they are after who stands")
    g.clear(room, 1)
    g.play(5)
    equal(g.service.StateOf(g.player), "Fighting", "back for nothing, as after every wave")
end)
test("a boss keeps the health it had, and grows with everybody who gets up", function()
    local g = game({ revives = true, level = 40 })
    local room = g.gather("LimitlessDuo", 2)
    g.clear(room, 9)
    g.play(8.2)
    local whole = g.last.boss.maxHealth
    g.combat.HandleCharacterLost(g.other)
    g.combat.HandleCharacterLost(g.player)
    g.play(1)
    equal(g.service.Revive(g.player).ok, true)
    g.play(1.2)
    equal(g.lastOf[g.player].boss.maxHealth, whole / 2)
    equal(g.service.Revive(g.other).ok, true)
    g.play(1.2)
    equal(g.lastOf[g.player].boss.maxHealth, whole)
end)

-- Together --
-- Joshua, 2026-12-31: "also the limitless mode should have a multiplayer mode too". The rules are those of the tower.
local SIZES: { [string]: number } = { LimitlessDuo = 2, LimitlessTrio = 3, LimitlessSquad = 4 }
local function first(): number
    return #Waves.at(1, 1, 11).kinds
end
test("a team waits until it is complete, then stands in one arena with a wave for each of them", function()
    for mode, size in SIZES do
        local g = game()
        for index = 1, size - 1 do
            equal(g.service.BeginRun(g.people[index], mode).ok, true)
        end
        equal(g.last, nil, "nobody starts yet")
        equal(g.waiting[g.player].count, size - 1)
        equal(g.waiting[g.player].size, size)
        equal(g.service.BeginRun(g.people[size], mode).ok, true)
        equal(g.waiting[g.player], nil)
        local room = g.last.encounterId
        for index = 1, size do
            equal(g.lastOf[g.people[index]].encounterId, room, "one arena")
            equal(g.statusOf[g.people[index]].number, 1)
        end
        g.play(4.2)
        equal(#g.lastOf[g.people[size]].enemies, first() * size, `{mode}: enemies`)
        equal(#g.service.GetMembers(room .. "#1"), size)
        g.clear(room, 1)
        equal(g.status.kills, first() * size)
    end
end)
test("somebody can stop waiting, and choosing another size leaves the first line", function()
    local g = game()
    equal(g.service.BeginRun(g.player, "LimitlessDuo").ok, true)
    equal(g.service.BeginRun(g.player, "LimitlessTrio").ok, true)
    equal(g.waiting[g.player].mode, "LimitlessTrio")
    equal(g.service.BeginRun(g.other, "LimitlessDuo").ok, true)
    equal(g.last, nil, "one waits for two, the other for three")
    equal(g.service.BeginRun(g.player, "Cancel").ok, true)
    equal(g.waiting[g.player], nil)
    refused(g.service.BeginRun(g.player, "Cancel"), "WrongPhase")
    refused(g.service.BeginRun(g.player, "LimitlessTen"), "Invalid")
    g.service.HandlePlayerLeaving(g.other)
    equal(g.service.BeginRun(g.player, "LimitlessDuo").ok, true)
    equal(g.last, nil, "whoever left does not count")
end)
test("a boss is one enemy with health for everybody, and weaker when somebody falls", function()
    local function bossOf(mode: string?, size: number): (any, string, number)
        local g = game({ level = 40 })
        local room = if mode then g.gather(mode, size) else g.start()
        g.clear(room, 9)
        g.play(8.2)
        equal(g.last.phase, "Boss")
        equal(#g.last.enemies, 1)
        return g, room, g.last.boss.maxHealth
    end
    local _, _, alone = bossOf(nil, 1)
    local g, _, whole = bossOf("LimitlessSquad", 4)
    equal(whole, alone * 4)
    g.combat.HandleCharacterLost(g.people[4])
    g.play(0.1)
    equal(g.lastOf[g.player].boss.maxHealth, alone * 3)
    g.combat.HandleCharacterLost(g.people[3])
    g.play(0.1)
    equal(g.lastOf[g.player].boss.maxHealth, alone * 2)
end)
test("the enemies of a fallen player go with them, and the player is back when the arena is empty", function()
    local g = game()
    local room = g.gather("LimitlessDuo", 2)
    g.play(4.2)
    equal(#g.last.enemies, first() * 2)
    g.combat.HandleCharacterLost(g.other)
    g.play(0.1)
    equal(#g.lastOf[g.player].enemies, first(), "as if they were never there")
    equal(g.lastOf[g.player].phase, "Combat")
    equal(g.lastOf[g.other].phase, "Defeat")
    equal(g.lastOf[g.other].returnsAt, nil)
    equal(g.service.StateOf(g.other), "Down")
    equal(#g.service.GetStanding(room .. "#1"), 1)
    equal(#g.service.GetMembers(room .. "#1"), 2)
    g.play(10)
    equal(g.homes, 0, "they wait")
    g.clear(room, 1)
    g.play(5)
    equal(g.service.StateOf(g.other), "Fighting")
    equal(g.lastOf[g.other].phase, "Combat")
    equal(g.combat.IsFighting(g.other), true)
    equal(#g.summaries, 0)
    g.play(5)
    equal(#g.last.enemies, #Waves.at(2, 1, 11).kinds * 2, "the next wave counts them again")
end)
test("the wave waits for somebody who is on the way back, but not forever", function()
    local g = game()
    local room = g.gather("LimitlessDuo", 2)
    g.play(4.2)
    g.combat.HandleCharacterLost(g.other)
    g.clear(room, 1)
    -- The new body never comes.
    g.loadsAt = setmetatable({}, { __index = function(_, who) return if who == g.other then math.huge else 0 end, __newindex = function() end })
    g.play(6)
    equal(g.status.number, 2)
    equal(g.status.nextAt ~= nil, true, "it waits")
    g.play(20)
    equal(g.service.IsInRun(g.other), false, "and then goes on without them")
    equal(#g.last.enemies > 0, true)
end)
test("the run ends when nobody stands, for everybody once", function()
    local g = game()
    local room = g.gather("LimitlessTrio", 3)
    g.clear(room, 1)
    g.play(5.2)
    for index = 1, 3 do
        equal(#g.summaries, 0)
        g.combat.HandleCharacterLost(g.people[index])
        g.play(0.5)
    end
    equal(g.bodyCount(), 0)
    g.play(3)
    equal(#g.summaries, 3)
    for index = 1, 3 do
        equal(g.summaries[index].cleared, 1)
        equal(g.service.IsInRun(g.people[index]), false)
        equal(g.statusOf[g.people[index]], nil)
    end
    equal(next(g.arenas), nil)
    g.play(20)
    equal(#g.summaries, 3)
end)
test("a fallen player can go home alone, a standing one cannot, and the others fight on", function()
    local g = game()
    local room = g.gather("LimitlessDuo", 2)
    g.play(4.2)
    refused(g.service.SkipReturn(g.other, g.last.runId), "WrongPhase")
    g.combat.HandleCharacterLost(g.other)
    equal(g.service.SkipReturn(g.other, g.last.runId).ok, true)
    equal(#g.summaries, 1)
    equal(g.summaries[1].who, g.other)
    equal(g.arenas[room], true)
    equal(g.service.IsInRun(g.player), true)
    g.status = g.statusOf[g.player]
    g.clear(room, 2)
    equal(#g.last.enemies, 0)
end)
test("whoever leaves the game takes their enemies along, and the last one closes the arena", function()
    local g = game()
    local room = g.gather("LimitlessTrio", 3)
    g.play(4.2)
    g.service.HandlePlayerLeaving(g.people[3])
    equal(#g.enemies.GetSnapshots(room), first() * 2)
    g.combat.HandleCharacterLost(g.other)
    g.service.HandlePlayerLeaving(g.player)
    g.play(2.5)
    equal(#g.summaries, 1, "only a fallen one was left, so it is over")
    equal(next(g.arenas), nil)
    equal(g.bodyCount(), 0)
end)
test("the arena takes more enemies for a team, and the strength is the middle of their levels", function()
    local g = game({ levels = { Ada = 1, Bo = 41, Cy = 1, Di = 1 } })
    local room = g.gather("LimitlessDuo", 2)
    g.play(4.2)
    equal(g.service.FloorOf(g.player), Waves.at(1, 21, 11).strength)
    g.play(600)
    equal(g.peak <= LimitlessService.FIELD * 2, true, `{g.peak} at once`)
    equal(g.peak > LimitlessService.FIELD, true)
    equal(#g.enemies.GetSnapshots(room) > 0, true)
end)
test("every enemy is after somebody who stands, and its place in the arena follows its player", function()
    local g = game()
    local room = g.gather("LimitlessSquad", 4)
    g.play(4.2)
    local hunted = {}
    for index = 1, 4 do
        local prey = g.service.GetPrey(`{room}#{index}`, g.combat.IsFighting)
        equal(prey, g.people[index])
        hunted[prey] = true
        equal(g.service.PlaceOf(`{room}#{index}`), index)
        equal(g.service.PartsOf(g.people[index]), `{room}#{index}`)
    end
end)

-- Found by random_waves.luau.
test("a fall in an empty arena waits for the revive like every other", function()
    local g = game({ revives = true })
    g.start()
    g.play(1)
    g.combat.HandleCharacterLost(g.player)
    equal(g.last.phase, "Defeat")
    g.play(5)
    equal(g.service.StateOf(g.player), "Down", "nobody gets up for nothing")
    assert(g.service.Revive(g.player).ok, "a revive is still on offer")
    g.play(2)
    equal(g.last.phase, "Combat")
    equal(g.combat.IsFighting(g.player), true)
end)

test("a body that never loads after a revive closes the arena once", function()
    local g = game({ revives = true })
    local room = g.start()
    g.play(6)
    g.combat.HandleCharacterLost(g.player)
    assert(g.service.Revive(g.player).ok, "a revive is on offer")
    g.loaded = false
    g.play(12)
    equal(g.arenas[room], nil)
    equal(g.service.IsInRun(g.player), false)
    equal(#g.summaries, 1)
end)

test("a team that is ready goes on when the one it waits for is gone", function()
    for _, way in { "leaves", "falls" } do
        local g = game()
        local room = g.gather("LimitlessTrio", 3)
        g.clear(room, 5)
        g.play(1)
        for index = 1, 2 do
            assert(g.service.SkipReturn(g.people[index], g.last.runId).ok, "ready")
        end
        equal(g.status.nextAt > g.now + 20, true, "it waits for the third")
        if way == "leaves" then
            g.service.HandlePlayerLeaving(g.people[3])
            g.combat.CleanupPlayer(g.people[3])
            equal(g.status.nextAt <= g.now + 3, true, "the others go on")
            g.play(3.2)
            equal(g.status.number, 6)
            equal(g.status.isBreak, false)
        else
            -- They are back in a moment, and may still want the shop.
            g.combat.HandleCharacterLost(g.people[3])
            g.play(4)
            equal(g.service.StateOf(g.people[3]), "Fighting")
            equal(g.status.isBreak, true)
        end
    end
end)

-- Issues 211 and 212: a power for every run, and its attacks one after the other.
test("no wave comes before the power is chosen, and then the countdown starts", function()
    local g = game({ chooses = true })
    local room = g.start()
    equal(g.status.isChoosing, true)
    equal(Skills.everyWaves, LimitlessService.SKILL_EVERY, "the screen and the server")
    equal(#Skills.order, 4)
    equal(g.status.power, nil)
    equal(g.status.skills, 0)
    equal(g.status.nextAt, nil)
    equal(g.status.chooseBy, nil, "alone there is no hurry")
    equal(g.service.LoadoutOf(g.player).power, nil)
    equal(table.concat(g.told, ","), "Ada", "the old power is gone from the screen")
    g.play(300)
    equal(g.bodyCount(), 0, "nobody is pushed into a fight")
    refused(g.service.ChoosePower(g.player, "Shadow"), "Invalid")
    refused(g.service.ChoosePower(g.player, nil), "Invalid")
    refused(g.service.ChoosePower(g.player, { "Flame" }), "Invalid")
    refused(g.service.ChoosePower(g.other, "Flame"), "WrongPhase")
    equal(g.service.ChoosePower(g.player, "Lightning").ok, true)
    equal(g.status.isChoosing, false)
    equal(g.status.skills, 1)
    equal(g.status.nextAt, g.now + 3)
    equal(g.status.startedAt, g.now + 3, "choosing is no time in the fight")
    equal(g.service.LoadoutOf(g.player).power, "Lightning")
    refused(g.service.ChoosePower(g.player, "Frost"), "Conflict")
    g.play(4.1)
    equal(#g.last.enemies > 0, true)
    equal(g.service.LoadoutOf(g.player).power, "Lightning")
    equal(LimitlessService.owns(room), true)
end)
test("an attack opens after waves 5, 10 and 15, and the next run starts over", function()
    local g = game({ chooses = true, level = 40 })
    local room = g.start()
    g.service.ChoosePower(g.player, "Frost")
    for waves = 1, 21 do
        g.clear(room, waves)
        local expected = if waves >= 15 then 4 elseif waves >= 10 then 3 elseif waves >= 5 then 2 else 1
        equal(g.service.LoadoutOf(g.player).skills, expected, `after wave {waves}`)
        equal(g.status.skills, expected)
        equal(g.status.power, "Frost")
    end
    g.combat.HandleCharacterLost(g.player)
    g.play(3)
    equal(g.service.LoadoutOf(g.player), nil, "the power of the campaign is back")
    refused(g.service.ChoosePower(g.player, "Flame"), "WrongPhase")
    g.play(2)
    g.start()
    equal(g.service.LoadoutOf(g.player).power, nil)
    equal(g.service.LoadoutOf(g.player).skills, 0)
    equal(g.status.isChoosing, true)
end)
test("a team waits for everybody, but not forever once the first has chosen", function()
    local g = game({ chooses = true })
    g.gather("LimitlessTrio", 3)
    g.play(120)
    equal(g.bodyCount(), 0)
    equal(g.statusOf[g.people[1]].chooseBy, nil)
    equal(g.service.ChoosePower(g.people[2], "Frost").ok, true)
    local limit = g.statusOf[g.people[1]].chooseBy
    equal(limit, g.now + 30)
    equal(g.statusOf[g.people[2]].skills, 1)
    equal(g.statusOf[g.people[1]].skills, 0, "everybody sees their own")
    g.play(10)
    g.service.ChoosePower(g.people[3], "Lightning")
    equal(g.statusOf[g.people[1]].chooseBy, limit, "the second one gives no more time")
    table.clear(g.told)
    g.play(20.1)
    equal(g.service.LoadoutOf(g.people[1]).power, "Flame", "whoever does nothing gets the first")
    equal(table.concat(g.told, ","), "Ada")
    equal(g.service.LoadoutOf(g.people[2]).power, "Frost")
    equal(g.statusOf[g.people[1]].isChoosing, false)
    equal(g.bodyCount(), 0)
    g.play(4.1)
    equal(g.bodyCount() > 0, true)
end)
test("one idle teammate in any slot gets one fallback at the deadline", function()
    for mode, size in SIZES do
        for idle = 1, size do
            local g = game({ chooses = true })
            g.gather(mode, size)
            local waiting = g.people[idle]
            for index = size, 1, -1 do
                if index ~= idle then
                    equal(g.service.ChoosePower(g.people[index], "Frost").ok, true)
                end
            end
            table.clear(g.told)
            g.play(29.9)
            equal(g.statusOf[waiting].isChoosing, true)
            equal(g.bodyCount(), 0)
            equal(#g.told, 0)
            g.now = g.statusOf[waiting].chooseBy
            g.service.Step()
            g.service.Step()
            equal(#g.told, 1)
            equal(g.service.ChoosePower(waiting, "Lightning").ok, false)
            for index = 1, size do
                local who = g.people[index]
                equal(g.statusOf[who].isChoosing, false)
                equal(g.service.LoadoutOf(who).power, if index == idle then "Flame" else "Frost")
            end
            g.play(4.2)
            equal(#g.lastOf[waiting].enemies, first() * size)
        end
    end
end)
test("a pick that arrives before the fallback is handed out still counts", function()
    local g = game({ chooses = true })
    g.gather("LimitlessDuo", 2)
    g.service.ChoosePower(g.people[1], "Frost")
    g.now = g.statusOf[g.people[1]].chooseBy + 0.05
    equal(g.service.ChoosePower(g.people[2], "Lightning").ok, true)
    g.play(1)
    equal(g.service.LoadoutOf(g.people[2]).power, "Lightning", "their own pick, no Flame")
    equal(g.statusOf[g.people[2]].isChoosing, false)
    equal(g.service.ChoosePower(g.people[2], "Flame").reason, "Conflict")
end)

test("nobody waits for a player who left while choosing", function()
    local g = game({ chooses = true })
    g.gather("LimitlessDuo", 2)
    g.service.ChoosePower(g.player, "Flame")
    g.play(1)
    g.service.HandlePlayerLeaving(g.other)
    g.play(4.2)
    equal(g.bodyCount() > 0, true)
end)
test("a fall keeps the power and the attacks, and a fall while choosing breaks nothing", function()
    local g = game({ chooses = true })
    local room = g.gather("LimitlessDuo", 2)
    g.combat.HandleCharacterLost(g.other)
    g.play(6)
    equal(g.service.StateOf(g.other), "Fighting", "back in the empty arena")
    g.service.ChoosePower(g.player, "Flame")
    g.service.ChoosePower(g.other, "Lightning")
    g.clear(room, 5)
    g.play(33)
    g.combat.HandleCharacterLost(g.other)
    equal(g.service.LoadoutOf(g.other).power, "Lightning")
    equal(g.service.LoadoutOf(g.other).skills, 2)
    equal(g.service.Revive(g.other).ok, true)
    g.play(2)
    equal(g.service.StateOf(g.other), "Fighting")
    equal(g.service.LoadoutOf(g.other).power, "Lightning")
    equal(g.service.LoadoutOf(g.other).skills, 2)
end)
test("choosing long and falling then counts no time", function()
    local g = game({ chooses = true })
    g.start()
    g.play(60)
    g.combat.HandleCharacterLost(g.player)
    g.play(3)
    equal(g.summaries[1].seconds, 0)
    equal(g.summaries[1].cleared, 0)
end)
test("without powers to choose everything is as before", function()
    local g = game()
    g.start()
    equal(g.service.LoadoutOf(g.player), nil)
    refused(g.service.ChoosePower(g.player, "Flame"), "WrongPhase")
    equal(g.status.isChoosing, false)
    equal(g.status.skills, nil)
end)

if #failures > 0 then
    error(`{#failures} of {count} Limitless checks failed:\n  {table.concat(failures, "\n  ")}`, 0)
end
print(`Limitless checks passed ({count})`)
