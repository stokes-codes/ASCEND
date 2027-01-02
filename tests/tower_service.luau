--!strict
-- TowerService with a hand-driven clock and recorded calls. No Roblox instances.
-- The last section runs it against the real CombatService and EnemyService.
-- Expected values come from docs/SLICE_0_VERTICAL_SLICE.md and C11/C14/C17/C18, not from Tuning.
local CombatService = require("../src/server/Combat/CombatService") :: any
local EnemyService = require("../src/server/Enemies/EnemyService") :: any
local TowerService = require("../src/server/Tower/TowerService") :: any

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

local FRAME = 1 / 60

-- `calls` lists what Tower asked the rest of the server to do, in order.
local function tower(options: any?): any
    local t: any = {
        now = 100, calls = {}, sent = {}, grants = {}, returned = {}, failed = {}, enemies = {}, ids = 0,
        onGrant = function() end, afterReturn = function() end,
        power = "Flame", loaded = true, combatReady = true,
        -- Slice 0 ends after Floor 1.
        lastFloor = 1, gate = "Waiting", endings = {},
        bindResult = { ok = true }, spawnResult = { ok = true }, grantResult = { ok = true },
    }
    for key, value in options or {} :: any do
        t[key] = value
    end
    t.player = { name = "Ada" }
    local function call(text: string)
        table.insert(t.calls, text)
    end
    t.service = TowerService.new({
        now = function() return t.now end,
        newRunId = function()
            t.ids += 1
            return "run" .. t.ids
        end,
        newSeed = function() return 7 end,
        openArena = function(encounterId: string, floor: number) call(`open {encounterId} {floor}`) end,
        enterArena = function(player: any, encounterId: string)
            call(`enter {player.name} {encounterId}`)
            return t.loaded
        end,
        closeArena = function(encounterId: string) call(`close {encounterId}`) end,
        openGate = function(encounterId: string, floor: number) call(`gate {encounterId} {floor}`) end,
        checkGate = function(player: any, encounterId: string)
            call(`check {player.name} {encounterId}`)
            return t.gate
        end,
        crossGate = function(encounterId: string, seconds: number) call(`cross {encounterId} {seconds}`) end,
    }, {
        combat = {
            GetCombatState = function(_player: any) return if t.combatReady then { health = 100 } else nil end,
            BindEncounter = function(player: any, encounterId: string)
                call(`bind {player.name} {encounterId}`)
                return t.bindResult
            end,
            UnbindEncounter = function(player: any, encounterId: string)
                call(`unbind {player.name} {encounterId}`)
                return { ok = true }
            end,
            SpawnPlayer = function(player: any) call(`spawn {player.name}`) end,
        },
        enemies = {
            SpawnEncounter = function(encounterId: string, floor: number, seed: number)
                call(`enemies {encounterId} {floor} {seed}`)
                return t.spawnResult
            end,
            ClearEncounter = function(encounterId: string) call(`clear {encounterId}`) end,
        },
        getSnapshots = function(_encounterId: string) return table.clone(t.enemies) end,
        getPower = function(_player: any) return t.power end,
        getLevel = if t.level then function(_player: any) return t.level end else nil,
        grantEncounterRewards = function(player: any, transactionId: string, xp: number, gold: number)
            table.insert(t.grants, { player = player, id = transactionId, xp = xp, gold = gold, at = t.now })
            t.onGrant()
            return t.grantResult
        end,
        onRunChanged = function(player: any, snapshot: any)
            table.insert(t.sent, snapshot)
            equal(player == t.player or player == t.other, true, "snapshot owner")
        end,
        onReturned = function(player: any)
            table.insert(t.returned, player)
            t.afterReturn()
        end,
        onEnding = if t.asks then function(player: any, choice: string)
            table.insert(t.endings, `{player.name} {choice}`)
        end else nil,
        onGrantFailed = function(_player: any, transactionId: string, reason: string)
            table.insert(t.failed, `{transactionId} {reason}`)
        end,
    }, t.lastFloor)
    function t.begin(player: any?): string
        accepted(t.service.BeginRun(player or t.player, "Solo"))
        return t.sent[#t.sent].encounterId
    end
    function t.play(to: number)
        while t.now < to - 1e-9 do
            t.now = math.min(to, t.now + FRAME)
            t.service.Step()
        end
    end
    function t.count(text: string): number
        local found = 0
        for _, line in t.calls do
            if string.find(line, text, 1, true) == 1 then
                found += 1
            end
        end
        return found
    end
    return t
end
local function last(t: any): any
    return t.sent[#t.sent]
end
local function enemy(id: string, health: number): any
    return { enemyId = id, archetypeId = "HollowStalker", health = health, maxHealth = 60, isBoss = false }
end

-- Starting a run
test("starting a run enters the arena, binds combat, then spawns the floor's enemies", function()
    local t = tower()
    local id = t.begin()
    equal(table.concat(t.calls, "; "), `open {id} 1; enter Ada {id}; bind Ada {id}; enemies {id} 1 7`)
end)
test("the first snapshot shows Floor 1 in combat", function()
    local t = tower({ enemies = { enemy("a", 60), enemy("b", 60) } })
    local id = t.begin()
    local snapshot = last(t)
    equal(#t.sent, 1)
    equal(snapshot.version, 1)
    equal(snapshot.revision, 1)
    equal(snapshot.runId, "run1")
    equal(snapshot.floor, 1)
    equal(snapshot.phase, "Combat")
    equal(snapshot.encounterId, id)
    equal(#snapshot.enemies, 2)
    equal(snapshot.boss, nil)
end)
test("only Solo runs start", function()
    local t = tower()
    refused(t.service.BeginRun(t.player, "Coop"), "Invalid")
    refused(t.service.BeginRun(t.player, nil), "Invalid")
    equal(#t.calls, 0)
end)
test("a run needs a chosen power", function()
    local t = tower()
    t.power = nil
    refused(t.service.BeginRun(t.player, "Solo"), "Unavailable")
    equal(#t.calls, 0)
end)
test("a run needs a spawned player", function()
    local t = tower({ combatReady = false })
    refused(t.service.BeginRun(t.player, "Solo"), "Unavailable")
    equal(#t.calls, 0)
end)
test("a second start during combat conflicts and changes nothing", function()
    local t = tower()
    t.begin()
    local calls = #t.calls
    refused(t.service.BeginRun(t.player, "Solo"), "Conflict")
    equal(#t.calls, calls)
    equal(#t.sent, 1)
end)
test("a character that is still loading leaves no run behind", function()
    local t = tower({ loaded = false })
    refused(t.service.BeginRun(t.player, "Solo"), "Unavailable")
    equal(t.count("bind"), 0)
    equal(t.count("close"), 1)
    equal(#t.sent, 0)
    t.loaded = true
    t.begin()
end)
test("a refused combat bind returns the player to Sanctuary", function()
    local t = tower({ bindResult = { ok = false, reason = "Dead" } })
    refused(t.service.BeginRun(t.player, "Solo"), "Dead")
    equal(t.count("enemies"), 0)
    equal(t.count("close"), 1)
    equal(t.count("spawn Ada"), 1)
    equal(#t.sent, 0)
end)
test("a refused enemy spawn releases combat and returns the player to Sanctuary", function()
    local t = tower({ spawnResult = { ok = false, reason = "Unavailable" } })
    refused(t.service.BeginRun(t.player, "Solo"), "Unavailable")
    equal(t.count("unbind"), 1)
    equal(t.count("close"), 1)
    equal(t.count("spawn Ada"), 1)
    t.spawnResult = { ok = true }
    t.begin()
end)
test("two players run separate encounters", function()
    local t = tower()
    t.other = { name = "Bo" }
    local first, second = t.begin(), t.begin(t.other)
    equal(first ~= second, true)
    t.service.OnEncounterCleared(second)
    t.service.Step()
    equal(#t.grants, 1)
    equal(t.grants[1].player, t.other)
    equal(t.count("unbind Ada"), 0)
end)

-- Snapshots during combat
test("a snapshot is sent when an enemy changes, and not otherwise", function()
    local t = tower({ enemies = { enemy("a", 60) } })
    t.begin()
    t.play(101)
    equal(#t.sent, 1)
    t.enemies = { enemy("a", 48) }
    t.play(102)
    equal(#t.sent, 2)
    equal(last(t).enemies[1].health, 48)
    equal(last(t).revision, 2)
    t.enemies = { enemy("a", 48), enemy("b", 60) }
    t.play(103)
    equal(#t.sent, 3)
    t.enemies = { enemy("a", 48), enemy("c", 60) }
    t.play(104)
    equal(#t.sent, 4)
end)
test("publishing again resends the run with a newer revision", function()
    local t = tower()
    equal(t.service.Publish(t.player), false)
    t.begin()
    equal(t.service.Publish(t.player), true)
    equal(#t.sent, 2)
    equal(last(t).revision, 2)
    equal(last(t).phase, "Combat")
end)
test("a player is in a run from the first floor until they are back in the Sanctuary", function()
    local t = tower()
    equal(t.service.IsInRun(t.player), false)
    t.begin()
    equal(t.service.IsInRun(t.player), true)
    t.service.OnPlayerDefeated(t.player, last(t).encounterId)
    equal(t.service.IsInRun(t.player), true, "still lying there")
    t.play(110)
    equal(t.service.IsInRun(t.player), false)
end)
test("revisions keep rising across runs and restart after a rejoin", function()
    local t = tower()
    t.service.OnEncounterCleared(t.begin())
    t.play(105.1)
    local before = last(t).revision
    t.begin()
    equal(last(t).revision, before + 1)
    t.service.HandlePlayerLeaving(t.player)
    t.begin()
    equal(last(t).revision, 1)
end)

-- Clearing
test("a clear ends combat at once and grants 48 XP and 40 Gold once", function()
    local t = tower()
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    equal(t.count(`unbind Ada {id}`), 1)
    equal(t.count(`clear {id}`), 1)
    equal(last(t).phase, "Cleared")
    -- The grant may wait on other services, so it never runs inside the combat step that got the kill.
    equal(#t.grants, 0)
    t.play(110)
    equal(#t.grants, 1)
    equal(t.grants[1].player, t.player)
    equal(t.grants[1].id, id)
    equal(t.grants[1].xp, 48)
    equal(t.grants[1].gold, 40)
end)
test("a winner returns to Sanctuary by itself after 5 seconds", function()
    local t = tower()
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    t.play(104.9)
    equal(t.count("spawn"), 0)
    equal(t.count("close"), 0)
    t.play(105.1)
    equal(t.count("spawn Ada"), 1)
    equal(t.count(`close {id}`), 1)
    equal(#t.returned, 1)
    t.play(115)
    equal(t.count("spawn"), 1)
end)
test("only a win carries the time of the automatic return, and resending keeps it", function()
    local t = tower()
    local id = t.begin()
    equal(last(t).returnsAt, nil)
    t.play(103)
    t.service.OnEncounterCleared(id)
    equal(last(t).phase, "Cleared")
    equal(last(t).returnsAt, t.now + 5)
    local deadline = last(t).returnsAt
    t.play(104)
    t.service.Publish(t.player)
    equal(last(t).returnsAt, deadline)
    t.play(108.1)
    id = t.begin()
    equal(last(t).returnsAt, nil)
    t.service.OnPlayerDefeated(t.player, id)
    equal(last(t).phase, "Defeat")
    equal(last(t).returnsAt, nil)
end)

-- Skip
test("Skip returns a winner at once, only once, and still pays the reward", function()
    local t = tower()
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    accepted(t.service.SkipReturn(t.player, "run1"))
    equal(t.count("spawn Ada"), 1)
    equal(t.count(`close {id}`), 1)
    equal(#t.returned, 1)
    refused(t.service.SkipReturn(t.player, "run1"), "Invalid")
    t.play(110)
    equal(t.count("spawn"), 1)
    equal(t.count("close"), 1)
    equal(#t.grants, 1)
    equal(t.grants[1].id, id)
    refused(t.service.SkipReturn(t.player, "run1"), "Invalid")
end)
test("Skip is refused during combat and after a defeat", function()
    local t = tower()
    local id = t.begin()
    refused(t.service.SkipReturn(t.player, "run1"), "WrongPhase")
    equal(last(t).phase, "Combat")
    t.service.OnPlayerDefeated(t.player, id)
    refused(t.service.SkipReturn(t.player, "run1"), "WrongPhase")
    t.play(101.9)
    equal(t.count("spawn"), 0)
end)
test("Skip only works for the owner of that run", function()
    local t = tower()
    t.other = { name = "Bo" }
    local first, second = t.begin(), t.begin(t.other)
    t.service.OnEncounterCleared(first)
    t.service.OnEncounterCleared(second)
    refused(t.service.SkipReturn(t.other, "run1"), "Invalid")
    refused(t.service.SkipReturn({ name = "Cy" }, "run1"), "Invalid")
    for _, junk in { 1, true, {}, "" } :: { any } do
        refused(t.service.SkipReturn(t.player, junk), "Invalid")
    end
    refused(t.service.SkipReturn(t.player, nil), "Invalid")
    equal(t.count("spawn"), 0)
    accepted(t.service.SkipReturn(t.other, "run2"))
    equal(t.count("spawn Bo"), 1)
    equal(t.count("spawn Ada"), 0)
end)
test("a late Skip from an earlier run does not end the next one", function()
    local t = tower()
    t.service.OnEncounterCleared(t.begin())
    accepted(t.service.SkipReturn(t.player, "run1"))
    t.service.OnEncounterCleared(t.begin())
    refused(t.service.SkipReturn(t.player, "run1"), "Invalid")
    equal(t.count("spawn"), 1)
    t.play(101)
    equal(#t.grants, 2)
    equal(t.grants[1].id ~= t.grants[2].id, true)
end)
test("repeated, unknown and late clears are ignored", function()
    local t = tower()
    local id = t.begin()
    t.service.OnEncounterCleared("someone-else")
    equal(last(t).phase, "Combat")
    t.service.OnEncounterCleared(id)
    t.service.OnEncounterCleared(id)
    t.play(103)
    t.service.OnEncounterCleared(id)
    t.play(106)
    equal(#t.grants, 1)
    equal(t.count("spawn"), 1)
    equal(t.count("unbind"), 1)
end)
test("starting again waits for the return to Sanctuary", function()
    local t = tower()
    t.service.OnEncounterCleared(t.begin())
    refused(t.service.BeginRun(t.player, "Solo"), "WrongPhase")
    t.play(105.1)
    local second = t.begin()
    t.service.OnEncounterCleared(second)
    t.play(106)
    equal(#t.grants, 2)
    equal(t.grants[2].id, second)
    equal(t.grants[1].id ~= second, true)
end)

-- CompleteFloor
test("a floor cannot be completed before it is cleared, or with someone else's ID", function()
    local t = tower()
    refused(t.service.CompleteFloor(t.player, "run1"), "Invalid")
    local id = t.begin()
    refused(t.service.CompleteFloor(t.player, id), "WrongPhase")
    refused(t.service.CompleteFloor(t.player, "stale"), "Invalid")
    refused(t.service.CompleteFloor({ name = "Bo" }, id), "Invalid")
    equal(#t.grants, 0)
end)
test("completing twice is a Duplicate and grants once", function()
    local t = tower()
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    accepted(t.service.CompleteFloor(t.player, id))
    refused(t.service.CompleteFloor(t.player, id), "Duplicate")
    t.play(101)
    equal(#t.grants, 1)
end)
test("completing while a grant is in flight conflicts", function()
    local t = tower()
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    local inner: any
    t.onGrant = function()
        t.onGrant = function() end
        inner = t.service.CompleteFloor(t.player, id)
    end
    accepted(t.service.CompleteFloor(t.player, id))
    refused(inner, "Conflict")
    equal(#t.grants, 1)
end)
test("a reward that cannot be paid never holds the player, and is retried until it is paid", function()
    local t = tower({ grantResult = { ok = false, reason = "Unavailable" } })
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    t.play(105.1)
    equal(t.count("spawn"), 1)
    t.play(200)
    -- 1 s, then twice as long each time, up to 30 s.
    for index, gap in { 1, 2, 4, 8, 16, 30, 30 } do
        local waited = t.grants[index + 1].at - t.grants[index].at
        equal(math.abs(waited - gap) <= 2 * FRAME, true, `gap {index} was {waited}`)
    end
    t.grantResult = { ok = true }
    t.play(230)
    local paid = #t.grants
    t.play(300)
    equal(#t.grants, paid)
    for _, grant in t.grants do
        equal(grant.id, id)
        equal(grant.xp, 48)
        equal(grant.gold, 40)
    end
end)
test("a reward that turns out to be paid already is not tried again", function()
    local t = tower({ grantResult = { ok = false, reason = "Duplicate" } })
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    accepted(t.service.CompleteFloor(t.player, id))
    refused(t.service.CompleteFloor(t.player, id), "Duplicate")
    t.play(200)
    equal(#t.grants, 1)
    equal(#t.failed, 0)
end)
test("a grant that answers nonsense counts as a failure, not a stuck floor", function()
    for _, answer in { "yes", 5, false, {} } :: { any } do
        local t = tower({ grantResult = answer })
        local id = t.begin()
        t.service.OnEncounterCleared(id)
        refused(t.service.CompleteFloor(t.player, id), "Unavailable")
        t.grantResult = { ok = true }
        accepted(t.service.CompleteFloor(t.player, id))
    end
end)
test("a failing reward is reported again only when the reason changes", function()
    local t = tower({ grantResult = { ok = false, reason = "Unavailable" } })
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    t.play(110)
    equal(#t.grants > 2, true)
    equal(table.concat(t.failed, ", "), `{id} Unavailable`)
    t.grantResult = { ok = false, reason = "Invalid" }
    t.play(200)
    equal(table.concat(t.failed, ", "), `{id} Unavailable, {id} Invalid`)
end)
test("an unpaid reward can still be completed after the return, once", function()
    local t = tower({ grantResult = { ok = false, reason = "Unavailable" } })
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    refused(t.service.CompleteFloor(t.player, id), "Unavailable")
    accepted(t.service.SkipReturn(t.player, "run1"))
    t.begin()
    refused(t.service.CompleteFloor({ name = "Bo" }, id), "Invalid")
    t.grantResult = { ok = true }
    accepted(t.service.CompleteFloor(t.player, id))
    refused(t.service.CompleteFloor(t.player, id), "Invalid")
    local grants = #t.grants
    t.play(140)
    equal(#t.grants, grants)
end)
test("an error inside the grant counts as a failure, not a stuck floor", function()
    local t = tower()
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    t.onGrant = function() error("boom") end
    refused(t.service.CompleteFloor(t.player, id), "Unavailable")
    t.onGrant = function() end
    accepted(t.service.CompleteFloor(t.player, id))
end)
test("a slow grant does not hold up other players", function()
    local t = tower()
    t.other = { name = "Bo" }
    local first, second = t.begin(), t.begin(t.other)
    t.service.OnEncounterCleared(first)
    t.service.OnEncounterCleared(second)
    local paused: { thread } = {}
    t.onGrant = function()
        table.insert(paused, coroutine.running())
        coroutine.yield()
    end
    coroutine.wrap(t.service.Step)()
    coroutine.wrap(t.service.Step)()
    equal(#t.grants, 2)
    for _, thread in paused do
        coroutine.resume(thread)
    end
    t.onGrant = function() end
    t.play(105.1)
    equal(#t.grants, 2)
    equal(#t.returned, 2)
end)

-- Starts a Step that stops inside its first grant. Returns the player it stopped on and how to go on.
local function pauseInGrant(t: any): (any, () -> ())
    local paused: thread
    t.onGrant = function()
        t.onGrant = function() end
        paused = coroutine.running()
        coroutine.yield()
    end
    coroutine.wrap(t.service.Step)()
    return t.grants[1].player, function() coroutine.resume(paused) end
end
test("leaving while a grant is in flight never respawns the player", function()
    local t = tower()
    t.service.OnEncounterCleared(t.begin())
    local _, resume = pauseInGrant(t)
    t.service.HandlePlayerLeaving(t.player)
    t.now = 105
    resume()
    t.play(110)
    equal(t.count("spawn"), 0)
    equal(#t.returned, 0)
    equal(#t.grants, 1)
end)
test("a player who leaves during someone else's grant is still paid, but not respawned", function()
    local t = tower()
    t.other = { name = "Bo" }
    local first, second = t.begin(), t.begin(t.other)
    t.service.OnEncounterCleared(first)
    t.service.OnEncounterCleared(second)
    local busy, resume = pauseInGrant(t)
    local leaver = if busy == t.player then t.other else t.player
    t.service.HandlePlayerLeaving(leaver)
    resume()
    t.play(106)
    equal(#t.grants, 2)
    equal(t.grants[2].player, leaver)
    equal(#t.returned, 1)
    equal(t.returned[1], busy)
end)

-- Defeat
test("defeat ends combat, grants nothing and respawns once after 2 seconds", function()
    local t = tower()
    local id = t.begin()
    t.service.OnPlayerDefeated(t.player, id)
    equal(last(t).phase, "Defeat")
    equal(t.count(`unbind Ada {id}`), 1)
    equal(t.count(`clear {id}`), 1)
    t.play(101.9)
    equal(t.count("spawn"), 0)
    t.play(102.1)
    equal(t.count("spawn Ada"), 1)
    equal(t.count(`close {id}`), 1)
    equal(#t.returned, 1)
    t.play(110)
    equal(t.count("spawn"), 1)
    equal(#t.grants, 0)
end)
test("a clear after defeat, or a defeat after a clear, changes nothing", function()
    local t = tower()
    local id = t.begin()
    t.service.OnPlayerDefeated(t.player, id)
    t.service.OnEncounterCleared(id)
    equal(last(t).phase, "Defeat")
    refused(t.service.CompleteFloor(t.player, id), "WrongPhase")
    t.play(102.1)
    equal(#t.grants, 0)
    id = t.begin()
    t.service.OnEncounterCleared(id)
    t.service.OnPlayerDefeated(t.player, id)
    equal(last(t).phase, "Cleared")
end)
test("a defeat for another encounter is ignored", function()
    local t = tower()
    t.begin()
    t.service.OnPlayerDefeated(t.player, "old")
    t.service.OnPlayerDefeated({ name = "Bo" }, "old")
    equal(last(t).phase, "Combat")
end)
test("the player can start again after defeat", function()
    local t = tower()
    t.service.OnPlayerDefeated(t.player, t.begin())
    refused(t.service.BeginRun(t.player, "Solo"), "WrongPhase")
    t.play(102.1)
    t.begin()
    equal(last(t).phase, "Combat")
end)

-- Leaving
test("a player who leaves while another returns in the same frame is not respawned", function()
    local t = tower()
    t.other = { name = "Bo" }
    local first, second = t.begin(), t.begin(t.other)
    t.service.OnPlayerDefeated(t.player, first)
    t.service.OnPlayerDefeated(t.other, second)
    t.afterReturn = function()
        t.service.HandlePlayerLeaving(if t.returned[1] == t.player then t.other else t.player)
    end
    t.play(103)
    equal(t.count("spawn"), 1)
    equal(t.count("close"), 2)
end)
test("leaving during combat removes the encounter with no defeat, grant or respawn", function()
    local t = tower()
    local id = t.begin()
    t.service.HandlePlayerLeaving(t.player)
    equal(t.count(`unbind Ada {id}`), 1)
    equal(t.count(`clear {id}`), 1)
    equal(t.count(`close {id}`), 1)
    t.service.OnEncounterCleared(id)
    t.play(110)
    equal(#t.sent, 1)
    equal(#t.grants, 0)
    equal(t.count("spawn"), 0)
end)
test("leaving after a defeat or a clear cancels the respawn", function()
    for _, ending in { "Defeat", "Cleared" } do
        local t = tower()
        local id = t.begin()
        if ending == "Defeat" then
            t.service.OnPlayerDefeated(t.player, id)
        else
            t.service.OnEncounterCleared(id)
        end
        t.service.HandlePlayerLeaving(t.player)
        t.play(110)
        equal(t.count("spawn"), 0, ending)
        equal(t.count("close"), 1, ending)
        equal(#t.grants, if ending == "Cleared" then 1 else 0, ending)
    end
end)
test("leaving does not lose an unpaid reward", function()
    local t = tower({ grantResult = { ok = false, reason = "Unavailable" } })
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    t.play(101.5)
    t.service.HandlePlayerLeaving(t.player)
    -- C08: a player the reward service no longer knows is Invalid, until they rejoin.
    t.grantResult = { ok = false, reason = "Invalid" }
    t.play(140)
    t.grantResult = { ok = true }
    t.play(180)
    local paid = #t.grants
    t.play(240)
    equal(#t.grants, paid)
    equal(t.grants[#t.grants].player, t.player)
    equal(t.grants[#t.grants].id, id)
    equal(t.count("spawn"), 0)
end)
test("leaving without a run is harmless", function()
    local t = tower()
    t.service.HandlePlayerLeaving(t.player)
    equal(#t.calls, 0)
end)

-- Going up (docs/MILESTONE_1_FIVE_FLOOR.md, provisional)
test("a win below the last floor leads to the next one, in the same run", function()
    local t = tower({ lastFloor = 5, gate = "Through" })
    local first = t.begin()
    t.service.OnEncounterCleared(first)
    equal(last(t).phase, "Cleared")
    -- No countdown to Sanctuary, so the HUD offers no Skip.
    equal(last(t).returnsAt, nil)
    t.play(102.9)
    equal(last(t).phase, "Cleared")
    equal(t.count("open"), 1)
    t.calls = {}
    t.play(105.4)
    local second = last(t).encounterId
    -- The gate is looked at every frame.
    for index = #t.calls, 1, -1 do
        if t.calls[index] == `check Ada {first}` then
            table.remove(t.calls, index)
        end
    end
    equal(table.concat(t.calls, "; "),
        `gate {first} 1; cross {first} 1.2; open {second} 2; enter Ada {second}; bind Ada {second}; enemies {second} 2 7; close {first}`)
    equal(last(t).phase, "Combat")
    equal(last(t).floor, 2)
    equal(last(t).runId, "run1")
    equal(second ~= first, true)
    equal(#t.returned, 0)
end)
test("a floor far below the player's level pays less XP, and the same Gold", function()
    -- Full up to five levels above the floor, then a tenth less for each, never under a tenth.
    for _, case in { { 1, 48 }, { 6, 48 }, { 7, 43 }, { 10, 29 }, { 14, 10 }, { 15, 5 }, { 100, 5 } } do
        local t = tower({ level = case[1] })
        t.begin()
        t.service.OnEncounterCleared(last(t).encounterId)
        t.play(t.now + 1)
        equal(t.grants[1].xp, case[2], `level {case[1]}`)
        equal(t.grants[1].gold, 40)
    end
end)
test("the XP is settled at the win, so a later try pays the same", function()
    local t = tower({ level = 10, grantResult = { ok = false, reason = "Unavailable" } })
    t.begin()
    t.service.OnEncounterCleared(last(t).encounterId)
    t.play(t.now + 1)
    t.level = 30
    t.play(t.now + 30)
    equal(#t.grants > 1, true)
    for _, grant in t.grants do
        equal(grant.xp, 29)
    end
end)
test("each floor pays its own reward once, and the last one goes home", function()
    local t = tower({ lastFloor = 5, gate = "Through" })
    t.begin()
    local xp, gold = { 48, 57, 72, 110, 120 }, { 40, 55, 75, 95, 100 }
    for floor = 1, 5 do
        equal(last(t).phase, "Combat")
        equal(last(t).floor, floor)
        t.service.OnEncounterCleared(last(t).encounterId)
        equal(last(t).returnsAt, if floor == 5 then t.now + 5 else nil)
        t.play(t.now + 6)
        equal(#t.grants, floor)
        equal(t.grants[floor].xp, xp[floor])
        equal(t.grants[floor].gold, gold[floor])
    end
    equal(t.count("spawn Ada"), 1)
    equal(t.count("open"), 5)
    equal(t.count("close"), 5)
    equal(#t.returned, 1)
end)
-- Joshua, 2027-01-01: "give only admin the ability to skip floors". Who an admin is, is checked in tests/admins.
test("an admin's jump leaves the fight, pays nothing and opens the other floor in the same run", function()
    local t = tower({ lastFloor = 100 })
    local first = t.begin()
    local before = #t.calls
    accepted(t.service.SkipTo(t.player, 40))
    local id = last(t).encounterId
    equal(id ~= first, true, "a new room")
    equal(table.concat(t.calls, "; ", before + 1), `unbind Ada {first}; clear {first}; open {id} 40; enter Ada {id}; bind Ada {id}; enemies {id} 40 7; close {first}`)
    equal(last(t).floor, 40)
    equal(last(t).phase, "Combat")
    equal(last(t).runId, "run1")
    t.play(110)
    equal(#t.grants, 0, "rewards")
    -- From there it goes on as always. The gate of Floor 1 was never passed, that of Floor 40 comes first.
    t.service.OnEncounterCleared(id)
    t.play(111)
    equal(#t.grants, 1)
    equal(t.grants[1].id, id)
end)
test("a jump back and forth never uses the same room twice", function()
    local t = tower({ lastFloor = 100 })
    local seen = { [t.begin()] = true }
    for _, floor in { 2, 1, 2, 3, 2 } do
        accepted(t.service.SkipTo(t.player, floor))
        local id = last(t).encounterId
        equal(seen[id], nil, id)
        seen[id] = true
    end
    equal(t.count("close"), 5)
end)
test("a jump works between two floors once the reward is paid, not before", function()
    local t = tower({ lastFloor = 100 })
    t.service.OnEncounterCleared(t.begin())
    refused(t.service.SkipTo(t.player, 9), "Conflict")
    t.service.Step()
    equal(#t.grants, 1)
    accepted(t.service.SkipTo(t.player, 9))
    equal(last(t).floor, 9)
    t.play(120)
    equal(#t.grants, 1)
    equal(last(t).floor, 9)
end)
test("a jump needs a run that is going on, and another floor of the tower", function()
    local t = tower({ lastFloor = 100 })
    refused(t.service.SkipTo(t.player, 5), "WrongPhase")
    local id = t.begin()
    for _, bad in { 0, 1, -1, 1.5, 101, 0 / 0, math.huge, "5" } :: { any } do
        refused(t.service.SkipTo(t.player, bad), "Invalid")
    end
    refused(t.service.SkipTo(t.player, nil), "Invalid")
    equal(last(t).encounterId, id)
    t.service.OnPlayerDefeated(t.player, id)
    refused(t.service.SkipTo(t.player, 5), "WrongPhase")
end)
-- Joshua, 2027-01-01: "add a level skip but for robux only stipulation is that you cannot go past any boss fights or cutscenes
-- so someone wouldnt be able to skip level 5 on there first play". Floor 1 and Floor 5 have a scene, and 5, 25, 50, 75 and 100 a boss.
test("a paid skip goes one floor up, alone and in a fight", function()
    local t = tower({ lastFloor = 100 })
    equal(t.service.MayPass(t.player), false, "in the Sanctuary")
    refused(t.service.Pass(t.player), "WrongPhase")
    t.begin()
    accepted(t.service.SkipTo(t.player, 2))
    for floor = 3, 5 do
        equal(t.service.MayPass(t.player), true)
        accepted(t.service.Pass(t.player))
        equal(last(t).floor, floor)
    end
    equal(#t.grants, 0, "a skipped floor pays nothing")
    accepted(t.service.SkipTo(t.player, 7))
    t.service.OnPlayerDefeated(t.player, last(t).encounterId)
    equal(t.service.MayPass(t.player), false, "fallen")
    refused(t.service.Pass(t.player), "WrongPhase")
end)
test("no floor with a boss or a scene can be skipped before it was beaten", function()
    local t = tower({ lastFloor = 100, gate = "Through" })
    t.begin()
    for _, floor in { 5, 25, 50, 75, 100, 1 } do
        if last(t).floor ~= floor then
            accepted(t.service.SkipTo(t.player, floor))
        end
        local id = last(t).encounterId
        equal(t.service.MayPass(t.player), false, `floor {floor}`)
        refused(t.service.Pass(t.player), if floor == 100 then "WrongPhase" else "Locked")
        equal(last(t).encounterId, id)
    end
    -- To jump past it, as an admin does, is not to beat it.
    accepted(t.service.SkipTo(t.player, 5))
    accepted(t.service.SkipTo(t.player, 6))
    accepted(t.service.SkipTo(t.player, 5))
    equal(t.service.MayPass(t.player), false)
    t.service.OnEncounterCleared(last(t).encounterId)
    equal(t.service.MayPass(t.player), false, "nothing to skip after a win")
    t.play(t.now + 8)
    equal(last(t).floor, 6)
    accepted(t.service.SkipTo(t.player, 5))
    equal(t.service.MayPass(t.player), true, "beaten once")
    accepted(t.service.Pass(t.player))
    equal(last(t).floor, 6)
end)
test("the last floor of a run has nothing above it", function()
    local t = tower({ lastFloor = 3 })
    t.begin()
    accepted(t.service.SkipTo(t.player, 3))
    equal(t.service.MayPass(t.player), false)
    refused(t.service.Pass(t.player), "WrongPhase")
end)
test("Skip is refused between floors", function()
    local t = tower({ lastFloor = 5, gate = "Through" })
    t.service.OnEncounterCleared(t.begin())
    refused(t.service.SkipReturn(t.player, "run1"), "WrongPhase")
    t.play(105.4)
    equal(last(t).floor, 2)
    equal(t.count("spawn"), 0)
end)
test("a defeat on a later floor ends the run, keeps earlier rewards and starts over at Floor 1", function()
    local t = tower({ lastFloor = 5, gate = "Through" })
    t.service.OnEncounterCleared(t.begin())
    t.play(105.4)
    t.service.OnPlayerDefeated(t.player, last(t).encounterId)
    equal(last(t).phase, "Defeat")
    equal(last(t).floor, 2)
    t.play(107.5)
    equal(t.count("spawn Ada"), 1)
    equal(t.count("close"), 2)
    equal(#t.grants, 1)
    t.begin()
    equal(last(t).floor, 1)
end)
-- A win without a time of return never leaves the screen, so the HUD has to be told before the player goes home.
local function goesHome(t: any)
    local cleared = last(t)
    equal(cleared.phase, "Cleared")
    equal(cleared.returnsAt ~= nil and cleared.returnsAt <= t.now, true, "time of return")
    equal(t.count("spawn Ada"), 1)
    equal(t.count("open"), t.count("close"))
    equal(#t.returned, 1)
    accepted(t.service.BeginRun(t.player, "Solo"))
    equal(last(t).floor, 1)
end
test("an unpaid win does not lead further up, and the reward stays owed", function()
    local t = tower({ lastFloor = 5, gate = "Through", grantResult = { ok = false, reason = "Unavailable" } })
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    t.play(105.4)
    equal(t.count("open"), 1)
    goesHome(t)
    t.grantResult = { ok = true }
    t.play(140)
    equal(t.grants[#t.grants].id, id)
end)
test("a player whose character is gone between floors goes home", function()
    local t = tower({ lastFloor = 5, gate = "Through" })
    t.service.OnEncounterCleared(t.begin())
    t.play(102.5)
    t.loaded = false
    t.play(105.4)
    equal(t.count("bind"), 1)
    t.loaded = true
    goesHome(t)
end)
test("a next floor that cannot start sends the player home", function()
    for _, broken in { "bindResult", "spawnResult" } do
        local t = tower({ lastFloor = 5, gate = "Through" })
        t.service.OnEncounterCleared(t.begin())
        t.play(103)
        t[broken] = { ok = false, reason = "Unavailable" }
        t.play(105.4)
        equal(t.count("unbind"), if broken == "spawnResult" then 2 else 1, broken)
        t[broken] = { ok = true }
        goesHome(t)
    end
end)
test("leaving between floors or on a later one closes every arena", function()
    for _, at in { 102, 104.5, 105.4 } do
        local t = tower({ lastFloor = 5, gate = "Through" })
        t.service.OnEncounterCleared(t.begin())
        t.play(at)
        t.service.HandlePlayerLeaving(t.player)
        t.play(120)
        equal(t.count("open"), t.count("close"))
        equal(t.count("spawn"), 0)
        equal(#t.grants, 1)
    end
end)

-- The first time up (Joshua, 2026-12-28): a gate on every new floor, the timer once the player has been through it
test("the first win on a floor opens a gate and waits for the player", function()
    local t = tower({ lastFloor = 5 })
    local first = t.begin()
    t.service.OnEncounterCleared(first)
    t.play(102.9)
    equal(t.count("gate"), 0)
    t.play(103.1)
    equal(t.count(`gate {first} 1`), 1)
    equal(last(t).phase, "Cleared")
    equal(last(t).returnsAt, nil)
    t.play(400)
    equal(t.count("gate"), 1)
    equal(t.count("open"), 1)
    refused(t.service.SkipReturn(t.player, "run1"), "WrongPhase")
    t.gate = "Through"
    t.play(401.4)
    equal(last(t).phase, "Combat")
    equal(last(t).floor, 2)
    equal(t.count("open"), 2)
    equal(t.count(`close {first}`), 1)
    equal(#t.grants, 1)
end)
test("a floor whose gate was used goes up by the timer, also in a later run", function()
    local t = tower({ lastFloor = 5, gate = "Through" })
    t.service.OnEncounterCleared(t.begin())
    t.play(105.4)
    equal(last(t).floor, 2)
    t.service.OnPlayerDefeated(t.player, last(t).encounterId)
    t.play(108)
    t.gate = "Waiting"
    t.service.OnEncounterCleared(t.begin())
    t.play(112.1)
    equal(last(t).floor, 2)
    equal(t.count("cross"), 1)
    equal(t.count("gate"), 1)
    -- Floor 2 is still new.
    t.service.OnEncounterCleared(last(t).encounterId)
    t.play(117)
    equal(last(t).floor, 2)
    equal(t.count("gate"), 2)
end)
-- Up to Floor 2 by the gate, then down again, so Floor 1 goes up by the timer.
local function known(): any
    local t = tower({ lastFloor = 5, gate = "Through" })
    t.service.OnEncounterCleared(t.begin())
    t.play(105.4)
    t.service.OnPlayerDefeated(t.player, last(t).encounterId)
    t.play(108)
    t.gate = "Waiting"
    t.begin()
    return t
end
test("the shop is open in the Sanctuary and between floors, and closed in a fight, at the end and in the gate", function()
    local t = tower({ lastFloor = 2 })
    local isOpen = t.service.IsShopOpen
    equal(isOpen(t.player), true)
    equal(t.service.FloorOf(t.player), nil)
    t.service.OnEncounterCleared(t.begin())
    equal(isOpen(t.player), true)
    equal(t.service.FloorOf(t.player), 1)
    t.play(110)
    equal(isOpen(t.player), true)
    t.gate = "Through"
    t.play(110.1)
    equal(isOpen(t.player), false, "in the gate")
    t.play(111.5)
    equal(isOpen(t.player), false, "in a fight")
    equal(t.service.FloorOf(t.player), 2)
    t.service.OnEncounterCleared(last(t).encounterId)
    equal(isOpen(t.player), false, "after the last floor")
    t.play(120)
    equal(isOpen(t.player), true)
end)
test("the timer to the next floor waits while the player shops, and a moment longer", function()
    local t = known()
    t.service.OnEncounterCleared(last(t).encounterId)
    t.play(109)
    t.service.Browse(t.player, true)
    t.play(300)
    equal(last(t).floor, 1)
    equal(#t.grants, 2, "the reward does not wait")
    t.service.Browse(t.player, false)
    t.play(301.4)
    equal(last(t).floor, 1)
    t.play(301.6)
    equal(last(t).floor, 2)
    -- The next floor does not remember it.
    t.service.OnEncounterCleared(last(t).encounterId)
    t.play(306)
    equal(t.count("gate"), 2)
end)
test("closing the shop early does not make the wait shorter or longer", function()
    local t = known()
    t.service.OnEncounterCleared(last(t).encounterId)
    t.service.Browse(t.player, true)
    t.play(109)
    t.service.Browse(t.player, false)
    t.play(110.9)
    equal(last(t).floor, 1)
    t.play(111.1)
    equal(last(t).floor, 2)
end)
test("shopping holds up nothing else: no fight, no gate, no way home", function()
    local t = tower({ lastFloor = 2, gate = "Through" })
    t.service.Browse(t.player, true)
    local first = t.begin()
    t.service.Browse(t.player, true)
    t.service.OnEncounterCleared(first)
    t.service.Browse(t.player, true)
    t.play(105.4)
    equal(last(t).floor, 2, "whoever walks through the gate goes")
    t.service.OnEncounterCleared(last(t).encounterId)
    t.service.Browse(t.player, true)
    t.play(111)
    equal(#t.returned, 1)
end)
test("a gate that was never used stays new, and every player has their own", function()
    local t = tower({ lastFloor = 5 })
    t.other = { name = "Bo" }
    t.service.OnEncounterCleared(t.begin())
    t.play(104.1)
    t.gate = "Gone"
    t.play(104.2)
    goesHome(t)
    t.gate = "Through"
    t.service.OnEncounterCleared(last(t).encounterId)
    t.play(109.6)
    equal(last(t).floor, 2)
    t.gate = "Waiting"
    t.service.OnEncounterCleared(t.begin(t.other))
    t.play(120)
    equal(last(t).floor, 1)
    equal(t.count("gate"), 3)
end)
test("dying at the gate ends the run and keeps the reward", function()
    local t = tower({ lastFloor = 5 })
    t.service.OnEncounterCleared(t.begin())
    t.play(110)
    t.gate = "Gone"
    t.play(110.1)
    equal(#t.grants, 1)
    goesHome(t)
end)
test("the player crosses a gate for 1.2 seconds, even if they step back out of it", function()
    local t = tower({ lastFloor = 5 })
    local first = t.begin()
    t.service.OnEncounterCleared(first)
    t.play(110)
    t.gate = "Through"
    t.play(110.1)
    equal(t.count(`cross {first} 1.2`), 1)
    t.gate = "Waiting"
    t.play(111.1)
    equal(last(t).phase, "Cleared")
    equal(t.count("open"), 1)
    t.play(111.4)
    equal(last(t).phase, "Combat")
    equal(last(t).floor, 2)
    equal(t.count("cross"), 1)
end)
test("dying while crossing ends the run and keeps the reward", function()
    local t = tower({ lastFloor = 5, gate = "Through" })
    t.service.OnEncounterCleared(t.begin())
    t.play(103.5)
    equal(t.count("cross"), 1)
    t.gate = "Gone"
    t.play(103.6)
    equal(#t.grants, 1)
    goesHome(t)
end)
test("an unpaid win opens no gate", function()
    local t = tower({ lastFloor = 5, grantResult = { ok = false, reason = "Unavailable" } })
    t.service.OnEncounterCleared(t.begin())
    t.play(104.1)
    equal(t.count("gate"), 0)
    goesHome(t)
end)
test("leaving at the gate closes the arena, and a rejoined player starts new", function()
    local t = tower({ lastFloor = 5, gate = "Through" })
    t.service.OnEncounterCleared(t.begin())
    t.play(105.4)
    t.service.HandlePlayerLeaving(t.player)
    equal(t.count("open"), t.count("close"))
    t.gate = "Waiting"
    t.service.OnEncounterCleared(t.begin())
    t.play(110)
    equal(last(t).floor, 1)
    equal(t.count("gate"), 2)
    t.service.HandlePlayerLeaving(t.player)
    t.play(120)
    equal(t.count("open"), t.count("close"))
end)

test("a floor with a living boss is a Boss phase, and its win still counts down", function()
    local t = tower({ lastFloor = 1 })
    local id = t.begin()
    equal(last(t).phase, "Combat")
    equal(last(t).boss, nil)
    t.enemies = { { enemyId = "b1", archetypeId = "HollowSentinel", health = 640, maxHealth = 900, isBoss = true } }
    t.play(100.2)
    equal(last(t).phase, "Boss")
    equal(last(t).boss.name, "HollowSentinel")
    equal(last(t).boss.health, 640)
    equal(last(t).boss.maxHealth, 900)
    t.enemies = {}
    t.service.OnEncounterCleared(id)
    equal(last(t).phase, "Cleared")
    equal(last(t).boss, nil)
    equal(last(t).returnsAt, t.now + 5)
end)

-- With the real CombatService and EnemyService
local function game(): any
    local g: any = { now = 100, ping = 0, bodies = {}, order = {}, sent = {}, grants = {}, spawns = 0, facing = vector.create(0, 0, -1) }
    g.player = { name = "Ada" }
    g.position = vector.zero
    local combat: any, towerService: any
    local enemies = EnemyService.new({
        now = function() return g.now end,
        getSpawnPoints = function()
            return { vector.create(-30, 0, -30), vector.create(30, 0, -30), vector.create(0, 0, -40) }
        end,
        spawnBody = function(id: string, _archetype: string, position: vector)
            g.bodies[id] = position
            table.insert(g.order, id)
        end,
        removeBody = function(id: string) g.bodies[id] = nil end,
        getPose = function(id: string)
            return if g.bodies[id] then { position = g.bodies[id], facing = g.facing } else nil
        end,
        isPathClear = function() return true end,
        chase = function() end, halt = function() end, face = function() end, lunge = function() end,
        pose = function() end,
    }, {
        getTargetPosition = function(id: string) return if combat.GetEncounterPlayer(id) then g.position else nil end,
        hitTarget = function(id: string, amount: number, source: string)
            combat.ApplyIncomingDamage(combat.GetEncounterPlayer(id), amount, source)
        end,
        onTell = function() end,
        onCleared = function(id: string) towerService.OnEncounterCleared(id) end,
    }, {})
    combat = CombatService.new({
        now = function() return g.now end,
        getPose = function() return { position = g.position, facing = g.facing } end,
        getPing = function() return g.ping end,
        dash = function() end,
        setMoveMultiplier = function() end,
        spawnCharacter = function() g.spawns += 1 end,
    }, enemies.Enemies, function(player: any, id: string) towerService.OnPlayerDefeated(player, id) end)
    towerService = TowerService.new({
        now = function() return g.now end,
        newRunId = function() return "run" .. #g.sent end,
        newSeed = function() return 3 end,
        openArena = function() end,
        enterArena = function() return true end,
        closeArena = function() end,
    }, {
        combat = combat,
        enemies = enemies,
        getSnapshots = enemies.GetSnapshots,
        getPower = function() return "Flame" end,
        grantEncounterRewards = function(_player: any, id: string)
            table.insert(g.grants, id)
            return { ok = true }
        end,
        onRunChanged = function(_player: any, snapshot: any) table.insert(g.sent, snapshot) end,
        onReturned = function() end,
        onGrantFailed = function() end,
    })
    combat.SpawnPlayer(g.player)
    g.combat, g.tower, g.enemies = combat, towerService, enemies
    function g.play(to: number)
        while g.now < to - 1e-9 do
            g.now = math.min(to, g.now + FRAME)
            enemies.Step()
            combat.Step()
            towerService.Step()
        end
    end
    return g
end
test("a real Floor 1 clears once when the last Stalker burns, then the player can fight again", function()
    local g = game()
    accepted(g.tower.BeginRun(g.player, "Solo"))
    equal(#last(g).enemies, 2)
    g.enemies.Enemies.damage(g.order[1], 60)
    g.enemies.Enemies.damage(g.order[2], 60)
    g.play(100.2)
    equal(last(g).phase, "Combat")
    equal(#last(g).enemies, 3)
    g.enemies.Enemies.damage(g.order[3], 60)
    g.enemies.Enemies.damage(g.order[5], 60)
    g.enemies.Enemies.damage(g.order[4], 4)
    g.bodies[g.order[4]] = vector.create(0, 0, -15)
    accepted(g.combat.HandleAction(g.player, { actionId = "Skill1", aim = g.facing }))
    g.play(101)
    equal(last(g).phase, "Combat")
    g.play(102)
    equal(last(g).phase, "Cleared")
    equal(#g.grants, 1)
    refused(g.combat.HandleAction(g.player, { actionId = "Basic", aim = g.facing }), "WrongPhase")
    equal(g.spawns, 1)
    g.play(107)
    equal(g.spawns, 2)
    accepted(g.tower.BeginRun(g.player, "Solo"))
    equal(last(g).phase, "Combat")
    equal(#last(g).enemies, 2)
end)
test("a hit still in its latency grace cannot kill the player after the clear", function()
    local g = game()
    g.ping = 0.1
    accepted(g.tower.BeginRun(g.player, "Solo"))
    g.play(108.1)
    equal(#g.order, 5)
    accepted(g.combat.ApplyIncomingDamage(g.player, 500, g.order[4]))
    for _, id in g.order do
        g.enemies.Enemies.damage(id, 60)
    end
    equal(last(g).phase, "Cleared")
    g.play(109)
    equal(last(g).phase, "Cleared")
    equal(g.combat.GetCombatState(g.player).health, 100)
    equal(#g.grants, 1)
end)
-- Plays to the step before Burn kills the last real Stalker.
local function lastStalkerBurning(): any
    local function start(): any
        local g = game()
        accepted(g.tower.BeginRun(g.player, "Solo"))
        g.play(108.1)
        for _, index in { 1, 2, 3, 5 } do
            g.enemies.Enemies.damage(g.order[index], 60)
        end
        g.enemies.Enemies.damage(g.order[4], 4)
        g.bodies[g.order[4]] = vector.create(0, 0, -15)
        accepted(g.combat.HandleAction(g.player, { actionId = "Skill1", aim = g.facing }))
        return g
    end
    local rehearsal, steps = start(), 0
    while last(rehearsal).phase == "Combat" do
        rehearsal.play(rehearsal.now + FRAME)
        steps += 1
    end
    equal(last(rehearsal).phase, "Cleared")
    local g = start()
    for _ = 1, steps - 1 do
        g.play(g.now + FRAME)
    end
    equal(last(g).phase, "Combat")
    return g
end
test("a real run is won when the last Stalker and the player die in the same step", function()
    local g = lastStalkerBurning()
    accepted(g.combat.ApplyIncomingDamage(g.player, 500, g.order[4]))
    g.play(g.now + FRAME)
    equal(last(g).phase, "Cleared")
    refused(g.combat.ApplyIncomingDamage(g.player, 500, g.order[4]), "WrongPhase")
    g.tower.OnPlayerDefeated(g.player, last(g).encounterId)
    g.play(g.now + 1)
    equal(last(g).phase, "Cleared")
    equal(#g.grants, 1)
end)
test("a real run is lost when the player dies one step before the last Stalker", function()
    local g = lastStalkerBurning()
    accepted(g.combat.ApplyIncomingDamage(g.player, 500, g.order[4]))
    g.combat.Step()
    equal(last(g).phase, "Defeat")
    g.tower.OnEncounterCleared(last(g).encounterId)
    g.play(g.now + 1)
    equal(last(g).phase, "Defeat")
    equal(#g.grants, 0)
end)
test("real Stalkers defeat an idle player, who is back at full health 2 seconds later", function()
    local g = game()
    accepted(g.tower.BeginRun(g.player, "Solo"))
    g.bodies[g.order[1]] = vector.create(0, 0, -5)
    while last(g).phase == "Combat" and g.now < 160 do
        g.play(g.now + FRAME)
    end
    equal(last(g).phase, "Defeat")
    equal(g.combat.GetCombatState(g.player).health, 0)
    g.play(g.now + 1.9)
    equal(g.spawns, 1)
    g.play(g.now + 0.2)
    equal(g.spawns, 2)
    equal(g.combat.GetCombatState(g.player).health, 100)
    equal(#g.grants, 0)
    equal(next(g.bodies), nil)
end)

-- After Floor 100. Joshua, 2026-12-30: exactly 100 floors, then go home, or stay and help. Both are a win.
local function atTheTop(options: any?): any
    local t = tower({ lastFloor = 100, gate = "Through", asks = true })
    for key, value in options or {} :: any do
        t[key] = value
    end
    t.begin()
    while last(t).floor < 100 do
        t.service.OnEncounterCleared(last(t).encounterId)
        t.play(t.now + 7)
    end
    return t
end
test("Floor 100 is won like any other, then asks its question and waits for as long as it takes", function()
    local t = atTheTop()
    local id = last(t).encounterId
    t.service.OnEncounterCleared(id)
    equal(last(t).phase, "Cleared")
    equal(last(t).returnsAt, nil, "no countdown")
    refused(t.service.SkipReturn(t.player, last(t).runId), "WrongPhase")
    equal(t.service.IsShopOpen(t.player), false, "no shop on the way to the question")
    t.play(t.now + 1)
    equal(#t.grants, 100, "paid before the question")
    refused(t.service.ChooseEnding(t.player, "run1", "Home"), "WrongPhase")
    t.play(t.now + 7)
    equal(last(t).phase, "Conquest")
    equal(last(t).floor, 100)
    t.play(t.now + 60)
    equal(last(t).phase, "Conquest")
    equal(#t.returned, 0)
    equal(t.count(`gate {id}`), 0, "no gate above the last floor")
    equal(t.service.IsShopOpen(t.player), false)
    refused(t.service.SkipReturn(t.player, "run1"), "WrongPhase")
    refused(t.service.BeginRun(t.player, "Solo"), "WrongPhase")
    equal(#t.endings, 0)
end)
test("the first valid answer counts, brings the player back and never pays again", function()
    for _, choice in { "Home" } do
        local t = atTheTop()
        t.service.OnEncounterCleared(last(t).encounterId)
        t.play(t.now + 7)
        for _, junk in { "home", "", 7, true, {} } :: { any } do
            refused(t.service.ChooseEnding(t.player, "run1", junk), "Invalid")
        end
        refused(t.service.ChooseEnding(t.player, "run1", nil), "Invalid")
        refused(t.service.ChooseEnding(t.player, "run2", choice), "Invalid")
        refused(t.service.ChooseEnding({ name = "Cy" }, "run1", choice), "Invalid")
        refused(t.service.ChooseEnding(t.player, "run1", "Stay"), "Locked")
        equal(#t.endings, 0, "staying is not open yet and changes nothing")
        accepted(t.service.ChooseEnding(t.player, "run1", choice))
        refused(t.service.ChooseEnding(t.player, "run1", "Home"), "Invalid")
        equal(table.concat(t.endings, ";"), `Ada {choice}`)
        equal(#t.returned, 1)
        t.play(t.now + 20)
        equal(#t.grants, 100)
        equal(#t.returned, 1)
        equal(t.service.IsShopOpen(t.player), true)
        accepted(t.service.BeginRun(t.player, "Solo"))
        equal(last(t).floor, 1)
    end
end)
test("a late payment does not hold up the question and is still paid once after the answer", function()
    local t = atTheTop()
    t.grantResult = { ok = false, reason = "Unavailable" }
    t.service.OnEncounterCleared(last(t).encounterId)
    t.play(t.now + 7)
    equal(last(t).phase, "Conquest")
    accepted(t.service.ChooseEnding(t.player, "run1", "Home"))
    t.grantResult = { ok = true }
    local tried = #t.grants
    t.play(t.now + 60)
    equal(#t.grants, tried + 1)
end)
test("leaving before the answer chooses nothing, and dying on Floor 100 asks nothing", function()
    local t = atTheTop()
    local id = last(t).encounterId
    t.service.OnEncounterCleared(id)
    t.play(t.now + 7)
    t.service.HandlePlayerLeaving(t.player)
    refused(t.service.ChooseEnding(t.player, "run1", "Home"), "Invalid")
    equal(#t.endings, 0)
    equal(t.count(`close {id}`), 1)
    local d = atTheTop()
    d.service.OnPlayerDefeated(d.player, last(d).encounterId)
    refused(d.service.ChooseEnding(d.player, "run1", "Home"), "WrongPhase")
    d.play(d.now + 3)
    equal(last(d).phase, "Defeat")
    equal(#d.returned, 1)
    equal(#d.endings, 0)
end)
test("a tower that ends before Floor 100, or a server without endings, keeps its countdown", function()
    local short = tower({ lastFloor = 1, asks = true })
    short.service.OnEncounterCleared(short.begin())
    equal(last(short).returnsAt ~= nil, true)
    short.play(short.now + 6)
    equal(#short.returned, 1)
end)

if #failures > 0 then
    error(`{#failures} of {count} tower checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Tower checks passed ({count})`)
