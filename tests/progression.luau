--!strict
-- Profiles, XP, Gold and floor rewards in memory. No Roblox instances.
-- Expected values come from MILESTONE_1_FIVE_FLOOR.md, SLICE_0_VERTICAL_SLICE.md and C07/C08/C11, not from Tuning.
local DataService = require("../src/server/Data/DataService") :: any
local EconomyService = require("../src/server/Economy/EconomyService") :: any
local EncounterRewards = require("../src/server/Progression/EncounterRewards") :: any
local ProgressionService = require("../src/server/Progression/ProgressionService") :: any
local TowerService = require("../src/server/Tower/TowerService") :: any
local TowerTuning = require("../src/server/Tower/Tuning") :: any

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
local function accepted(result: any, label: string?)
    if not result.ok then
        error(`{label or "result"}: expected ok, got {result.reason}`, 2)
    end
end
local function refused(result: any, reason: string, label: string?)
    if result.ok or result.reason ~= reason then
        error(`{label or "result"}: expected {reason}, got {if result.ok then "ok" else result.reason}`, 2)
    end
end

local function services(): any
    local s: any = { ada = { UserId = 1 }, bo = { UserId = 2 } }
    local store = DataService.new()
    s.data = store.service
    s.progression = ProgressionService.new(store.applyGrant)
    s.economy = EconomyService.new(store.applyGrant)
    s.pay = EncounterRewards.new(s.progression, s.economy)
    function s.has(player: any, level: number, xp: number, gold: number, label: string?)
        local profile = s.data.GetProfile(player)
        local found = `level {profile.level}, {profile.xp} XP, {profile.gold} Gold`
        equal(found, `level {level}, {xp} XP, {gold} Gold`, label or "profile")
    end
    return s
end

-- Profiles
test("a new player starts at level 1 with nothing", function()
    local s = services()
    s.has(s.ada, 1, 0, 0)
    equal(s.data.GetProfile(s.ada).version, 1)
end)
test("changing a returned profile does not change the player", function()
    local s = services()
    s.data.GetProfile(s.ada).gold = 9999
    s.has(s.ada, 1, 0, 0)
end)
test("something that is not a player has no profile and gets nothing", function()
    local s = services()
    equal(s.data.GetProfile({}), nil)
    refused(s.progression.GrantExperience({}, 10, "t1"), "Invalid")
    refused(s.economy.GrantGold({}, 10, "t1"), "Invalid")
end)

-- XP and levels
test("each level needs the XP in the approved table, and keeps its pattern after level 10", function()
    local s = services()
    local expected = { 40, 55, 70, 90, 110, 135, 160, 190, 220, 255, 290, 330, 370, 415 }
    for level, xp in expected do
        equal(s.progression.GetXpToNextLevel(level), xp, `level {level}`)
    end
end)
test("one XP short stays on the level, and the exact amount moves up with 0 left", function()
    local s = services()
    accepted(s.progression.GrantExperience(s.ada, 39, "t1"))
    s.has(s.ada, 1, 39, 0)
    accepted(s.progression.GrantExperience(s.ada, 1, "t2"))
    s.has(s.ada, 2, 0, 0)
end)
test("one grant can cross several levels", function()
    local s = services()
    accepted(s.progression.GrantExperience(s.ada, 407, "t1"))
    s.has(s.ada, 6, 42, 0)
end)

-- Transactions
test("Gold adds up, and players do not share it", function()
    local s = services()
    accepted(s.economy.GrantGold(s.ada, 40, "t1"))
    accepted(s.economy.GrantGold(s.ada, 55, "t2"))
    s.has(s.ada, 1, 0, 95)
    s.has(s.bo, 1, 0, 0)
end)
test("the same transaction pays each kind once per player", function()
    local s = services()
    for _, player in { s.ada, s.bo } do
        accepted(s.progression.GrantExperience(player, 10, "t1"))
        accepted(s.economy.GrantGold(player, 5, "t1"))
        refused(s.progression.GrantExperience(player, 10, "t1"), "Duplicate")
        refused(s.economy.GrantGold(player, 5, "t1"), "Duplicate")
        s.has(player, 1, 10, 5)
    end
end)
test("a bad amount or ID is Invalid, changes nothing and does not use up the transaction", function()
    local s = services()
    local function refusesBadInput(grant: any)
        for _, amount in { 0, -1, 1.5, 0 / 0, math.huge, 1001, "5", false } :: { any } do
            refused(grant(s.ada, amount, "t1"), "Invalid", tostring(amount))
        end
        refused(grant(s.ada, nil, "t1"), "Invalid", "no amount")
        for _, id in { "", 5, false } :: { any } do
            refused(grant(s.ada, 10, id), "Invalid", `ID {id}`)
        end
        refused(grant(s.ada, 10, nil), "Invalid", "no ID")
    end
    refusesBadInput(s.progression.GrantExperience)
    refusesBadInput(s.economy.GrantGold)
    s.has(s.ada, 1, 0, 0)
    accepted(s.progression.GrantExperience(s.ada, 10, "t1"))
    accepted(s.economy.GrantGold(s.ada, 1000, "t1"))
    s.has(s.ada, 1, 10, 1000)
end)
test("a player who leaves and rejoins the same server keeps everything", function()
    local s = services()
    accepted(s.pay(s.ada, "t1", 48, 40))
    local rejoined = { UserId = 1 }
    s.has(rejoined, 2, 8, 40)
    refused(s.economy.GrantGold(rejoined, 40, "t1"), "Duplicate")
end)

-- Floor rewards (C11)
test("a floor reward pays XP and Gold once, and paying again is ok but changes nothing", function()
    local s = services()
    accepted(s.pay(s.ada, "t1", 48, 40))
    s.has(s.ada, 2, 8, 40)
    accepted(s.pay(s.ada, "t1", 48, 40))
    s.has(s.ada, 2, 8, 40)
end)
-- Records the calls and lets a test decide how many of them fail.
local function flaky(): any
    local f: any = { calls = {}, xpFails = 0, goldFails = 0 }
    local function answer(name: string, left: string): any
        table.insert(f.calls, name)
        if f[left] > 0 then
            f[left] -= 1
            return { ok = false, reason = "Unavailable" }
        end
        return { ok = true }
    end
    f.pay = EncounterRewards.new({
        GrantExperience = function(_player: any, amount: number, id: string) return answer(`xp {amount} {id}`, "xpFails") end,
    }, {
        GrantGold = function(_player: any, amount: number, id: string) return answer(`gold {amount} {id}`, "goldFails") end,
    })
    return f
end
test("when Gold fails, only Gold is tried again, up to 3 more times", function()
    local f = flaky()
    f.goldFails = 3
    accepted(f.pay({ UserId = 1 }, "t1", 48, 40))
    equal(table.concat(f.calls, "; "), "xp 48 t1; gold 40 t1; gold 40 t1; gold 40 t1; gold 40 t1")
    f = flaky()
    f.goldFails = 99
    refused(f.pay({ UserId = 1 }, "t1", 48, 40), "Unavailable")
    equal(#f.calls, 5)
end)
test("Gold is not paid while XP is failing", function()
    local f = flaky()
    f.xpFails = 99
    refused(f.pay({ UserId = 1 }, "t1", 48, 40), "Unavailable")
    equal(#f.calls, 4)
    equal(table.find(f.calls, "gold 40 t1"), nil)
end)
test("a floor that pays 0 of one kind pays only the other", function()
    local s = services()
    accepted(s.pay(s.ada, "t1", 48, 0))
    s.has(s.ada, 2, 8, 0)
    accepted(s.pay(s.bo, "t1", 0, 40))
    s.has(s.bo, 1, 0, 40)
end)
test("a refused amount is not tried again at once, because it would be refused again", function()
    local calls = 0
    local pay = EncounterRewards.new({
        GrantExperience = function()
            calls += 1
            return { ok = false, reason = "Invalid" }
        end,
    }, { GrantGold = function() return { ok = true } end })
    refused(pay({ UserId = 1 }, "t1", 5000, 40), "Invalid")
    equal(calls, 1)
    local s = services()
    refused(s.pay(s.ada, "t1", -1, 40), "Invalid", "less than 0")
    s.has(s.ada, 1, 0, 0)
end)
test("a reward that stopped halfway is finished later without paying XP twice", function()
    local s = services()
    local broken = true
    local pay = EncounterRewards.new(s.progression, {
        GrantGold = function(player: any, amount: number, id: string)
            return if broken then { ok = false, reason = "Unavailable" } else s.economy.GrantGold(player, amount, id)
        end,
    })
    refused(pay(s.ada, "t1", 48, 40), "Unavailable")
    s.has(s.ada, 2, 8, 0)
    broken = false
    accepted(pay(s.ada, "t1", 48, 40))
    s.has(s.ada, 2, 8, 40)
end)

test("every floor's reward is small enough to be paid", function()
    local s = services()
    for floor, reward in TowerTuning.floors do
        accepted(s.pay(s.ada, "floor" .. floor, reward.xp, reward.gold), `floor {floor}`)
    end
end)

-- With the real TowerService
local function game(): any
    local g = services()
    g.now, g.runs, g.outage = 100, 0, false
    g.tower = TowerService.new({
        now = function() return g.now end,
        newRunId = function()
            g.runs += 1
            return "run" .. g.runs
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
        getPower = function() return "Flame" end,
        grantEncounterRewards = function(player: any, id: string, xp: number, gold: number)
            return if g.outage then { ok = false, reason = "Unavailable" } else g.pay(player, id, xp, gold)
        end,
        onRunChanged = function(_player: any, snapshot: any) g.run = snapshot end,
        onReturned = function() end,
        onGrantFailed = function() end,
    })
    function g.start(player: any)
        accepted(g.tower.BeginRun(player, "Solo"))
    end
    function g.wait(seconds: number)
        for _ = 1, seconds * 10 do
            g.now += 0.1
            g.tower.Step()
        end
    end
    return g
end
test("winning Floor 1 pays 48 XP and 40 Gold once, and a second win pays again", function()
    local g = game()
    g.start(g.ada)
    g.tower.OnEncounterCleared(g.run.encounterId)
    g.wait(10)
    g.has(g.ada, 2, 8, 40)
    g.start(g.ada)
    g.tower.OnEncounterCleared(g.run.encounterId)
    g.tower.Step()
    accepted(g.tower.SkipReturn(g.ada, g.run.runId))
    g.wait(60)
    g.has(g.ada, 3, 1, 80)
end)
test("losing Floor 1 pays nothing", function()
    local g = game()
    g.start(g.ada)
    g.tower.OnPlayerDefeated(g.ada, g.run.encounterId)
    g.wait(60)
    g.has(g.ada, 1, 0, 0)
end)
test("a winner who leaves before being paid finds the reward after rejoining, once", function()
    local g = game()
    g.outage = true
    g.start(g.ada)
    g.tower.OnEncounterCleared(g.run.encounterId)
    g.wait(3)
    g.tower.HandlePlayerLeaving(g.ada)
    g.wait(20)
    local rejoined = { UserId = 1 }
    g.has(rejoined, 1, 0, 0)
    g.outage = false
    g.wait(60)
    g.has(rejoined, 2, 8, 40)
end)

if #failures > 0 then
    error(`{#failures} of {count} progression checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Progression checks passed ({count})`)
