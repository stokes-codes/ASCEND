--!strict
-- Recreate all services between attempts. Only the fake storage survives.
local Tower = require("../src/server/Tower/TowerService") :: any
local Journal = require("../src/server/Data/RewardJournal") :: any
local Progression = require("../src/server/Progression/ProgressionService") :: any
local Economy = require("../src/server/Economy/EconomyService") :: any
local Rewards = require("../src/server/Progression/EncounterRewards") :: any

local disk: { [string]: any } = {}
local blockGold = false
local fault = ""
local race: (() -> ())? = nil
local function update(key: string, transform: (any) -> any): any
    if fault == "before" then error("offline") end
    local nextValue = transform(disk[key])
    if blockGold and nextValue and nextValue.profile.gold > 0 then error("gold offline") end
    local hook = race
    if hook then
        race = nil
        hook()
        nextValue = transform(disk[key])
    end
    if nextValue then disk[key] = nextValue end
    if fault == "after" then error("reply lost") end
    return nextValue
end

local function server()
    local j = Journal.new(update)
    local xp = Progression.new(j.applyGrant)
    local gold = Economy.new(j.applyGrant)
    return j, xp.GrantExperience, gold.GrantGold, Rewards.new(xp, gold)
end
local function expect(result: any, reason: string?)
    if reason then
        assert(result.ok == false and result.reason == reason, reason)
    else
        assert(result.ok == true, tostring(result.reason))
    end
end
local function check(uid: number, level: number, xp: number, gold: number)
    local j = server()
    local result, p = j.load(uid)
    expect(result)
    assert(p.level == level and p.xp == xp and p.gold == gold, "unexpected saved balances")
    p.gold = -1 -- must be detached
end

local player = { UserId = 17 }
local id = "12345678-1234-1234-1234-123456789abc"
local first, grantXp, grantGold = server()
expect(first.enqueue(17, id, 48, 40))
expect(grantGold(player, 40, id), "Conflict")
expect(grantXp(player, 48, id))
fault = "before"
expect(grantGold(player, 40, id), "Unavailable")
fault = ""
check(17, 2, 8, 0)

local second, xp, gold, pay = server()
expect(second.enqueue(17, id, 48, 40)) -- pending is not a settled Duplicate
local calls = 0
expect(second.recover(17, function() calls += 1 end, gold))
assert(calls == 0, "XP retried after successful commit")
check(17, 2, 8, 40)
expect(second.enqueue(17, id, 48, 40), "Duplicate")
expect(xp(player, 48, id), "Duplicate")
expect(gold(player, 40, id), "Duplicate")
expect(pay(player, id, 48, 40))
check(17, 2, 8, 40)

-- Lost acknowledgement of enqueue, then of the XP payment.
fault = "after"
expect(second.enqueue(18, id, 48, 40), "Unavailable")
expect(xp({ UserId = 18 }, 48, id), "Unavailable")
fault = ""
local third, xp3, gold3 = server()
expect(third.recover(18, xp3, gold3))
check(18, 2, 8, 40)
check(17, 2, 8, 40)

-- Simulate another server winning the commit during a transform retry.
expect(third.enqueue(17, "next", 48, 40))
race = function()
    expect(xp3(player, 48, "next"), "Conflict")
    expect(xp(player, 48, "next"))
end
expect(xp3(player, 48, "next"), "Duplicate")
expect(third.recover(17, xp3, gold3))
check(17, 3, 1, 80)

expect(third.enqueue(17, id, 48, 41), "Invalid")
expect(third.enqueue(17, "", 0, 0), "Invalid")
expect(third.enqueue(17, "negative", -1, 0), "Invalid")
expect(third.enqueue(17, "fraction", 0, 1.5), "Invalid")
expect(third.enqueue(17, "over", 1001, 0), "Invalid")
expect(third.enqueue(17, "free", 0, 0))
expect(third.enqueue(17, "gold", 0, 5))
expect(third.enqueue(17, "xp", 2, 0))
expect(xp3(player, 1, "unknown"), "Invalid")
expect(gold3(player, 6, "gold"), "Invalid")
expect(third.recover(17, xp3, function() error("unavailable") end), "Unavailable")
check(17, 3, 3, 80)
expect(third.recover(17, xp3, gold3))
check(17, 3, 3, 85)
disk["profile/19"] = { schema = 99 }
local failed, missing = third.load(19)
expect(failed, "Unavailable")
assert(missing == nil and disk["profile/19"].schema == 99)

-- The actual ID includes a suffix after the 36-byte GUID. Pay through Tower.
local snapshot: any
local owner = { UserId = 20 }
local tower = Tower.new({
    now = function() return 0 end,
    newRunId = function() return id end,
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
    grantEncounterRewards = third.grantEncounterRewards,
    onRunChanged = function(_: any, run: any) snapshot = run end,
    onReturned = function() end, onGrantFailed = function() end,
})
expect(tower.BeginRun(owner, "Solo"))
local encounter = snapshot.encounterId
assert(encounter == id .. ":F1-Stalkers")
tower.OnEncounterCleared(encounter)
blockGold = true
tower.Step()
expect(tower.SkipReturn(owner, id))
tower.HandlePlayerLeaving(owner)
blockGold = false
check(20, 2, 8, 0)
local restarted = server()
expect(restarted.resume(20))
expect(restarted.grantEncounterRewards({ UserId = 20 }, encounter, 48, 40), "Duplicate")
check(20, 2, 8, 40)
-- The first durable write must contain both obligations, even if no grant ran.
expect(restarted.enqueue(21, encounter, 48, 40))
local final = server()
expect(final.resume(21))
check(21, 2, 8, 40)
fault = "before"
expect(final.grantEncounterRewards({ UserId = 22 }, encounter, 48, 40), "Unavailable")
assert(disk["profile/22"] == nil)
fault = ""
expect(final.grantEncounterRewards({ UserId = 22 }, encounter, 48, 40))
check(22, 2, 8, 40)
print("Reward journal checks passed")
