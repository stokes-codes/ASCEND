--!strict
-- Recreate all services between attempts. Only the fake storage survives.
local Tower = require("../src/server/Tower/TowerService") :: any
local Journal = require("../src/server/Data/RewardJournal") :: any
local Progression = require("../src/server/Progression/ProgressionService") :: any
local Economy = require("../src/server/Economy/EconomyService") :: any
local Rewards = require("../src/server/Progression/EncounterRewards") :: any

local disk: { [string]: any } = {}
local writes = 0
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
    if nextValue then
        writes += 1
        disk[key] = nextValue
    end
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
-- The combined payout failed. The full entitlement survives, neither balance changed.
check(20, 1, 0, 0)
local owed = disk["profile/20"].encounters[encounter]
assert(not owed.xpDone and not owed.goldDone)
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
-- Local Studio users have distinct signed keys. Zero and unsafe numbers are invalid.
for _, uid in { 0, 0.5, -1.5, 0/0, math.huge, -math.huge, 2^53, -(2^53) } do
    expect(final.load(uid), "Invalid")
    expect(final.resume(uid), "Invalid")
end
local before = writes
check(-1, 1, 0, 0)
expect(final.resume(-1))
assert(writes == before and disk["profile/-1"] == nil, "read created a record")
expect(final.enqueue(-1, id, 48, 40))
expect(final.enqueue(-2, id, 0, 5))
expect(final.enqueue(1, id, 0, 6))
before = writes
expect(final.enqueue(-1, id, 48, 40))
check(-1, 1, 0, 0)
assert(writes == before, "pending replay or load rewrote the record")

-- The read lock alone cannot stop overlap while the payment callback yields.
local worker = coroutine.create(function()
    expect(final.recover(-1, function(p: any, n: number, tx: string)
        coroutine.yield()
        return xp3(p, n, tx)
    end, gold3))
end)
assert(coroutine.resume(worker))
assert(coroutine.status(worker) == "suspended")
expect(final.resume(-1), "Conflict")
expect(final.recover(-1, xp3, gold3), "Conflict")
expect(final.resume(-2))
assert(coroutine.resume(worker))
assert(coroutine.status(worker) == "dead")
check(-1, 2, 8, 40)
check(-2, 1, 0, 5)
check(1, 1, 0, 0)
before = writes
expect(final.resume(-1))
check(-1, 2, 8, 40)
assert(writes == before, "settled recovery wrote to storage")
fault = "before"
expect(final.resume(-1), "Unavailable")
fault = ""
expect(final.resume(-1))

-- Simulate a later server admitting smaller rewards. Honor old receipts and debt.
expect(final.enqueue(23, id, 48, 40))
local limited = Journal.new(update, 10)
expect((limited.load(-1)))
expect(limited.enqueue(-1, id, 48, 40), "Duplicate")
expect(limited.enqueue(23, "new", 11, 0), "Invalid")
expect(limited.enqueue(23, id, 48, 40))
expect(limited.resume(23))
check(23, 2, 8, 40)
expect(limited.enqueue(23, "small", 0, 10))
expect(limited.resume(23))
check(23, 2, 8, 50)
-- Never trust the candidate if the backend fails after running the read callback.
fault = "after"
local unavailable, leaked = limited.load(23)
expect(unavailable, "Unavailable")
assert(leaked == nil)
fault = ""
-- If a concurrent writer settles the debt, the final transform wins.
expect(final.enqueue(24, id, 48, 40))
race = function() expect(limited.resume(24)) end
expect(final.enqueue(24, id, 48, 40), "Duplicate")
check(24, 2, 8, 40)
-- No schema 1 writer pays positive Gold first. Do not repair by minting XP.
disk["profile/25"] = {
    schema = 1, profile = { version = 1, level = 1, xp = 0, gold = 40 },
    encounters = { [id] = { xp = 48, gold = 40, xpDone = false, goldDone = true } },
}
expect(limited.resume(25), "Invalid")
expect(limited.load(25), "Unavailable")
assert(disk["profile/25"].profile.xp == 0 and not disk["profile/25"].encounters[id].xpDone)
-- An adapter with an authoritative read must not spend update calls on scans.
assert(not pcall(Journal.new, update, 0))
local updates = 0
local reads = 0
local reader = Journal.new(function(key: string, transform: (any) -> any)
    updates += 1
    return update(key, transform)
end, nil, function(key: string)
    reads += 1
    if fault == "read" then error("offline") end
    return disk[key]
end)
expect((reader.load(-1)))
expect(reader.resume(-1))
expect(reader.resume(26))
assert(reads == 3 and updates == 0 and disk["profile/26"] == nil)
fault = "read"
expect(reader.resume(26), "Unavailable")
fault = ""
expect(reader.enqueue(26, id, 48, 40))
local incoming = { UserId = 26 }
-- A live clear during a recovery write conflicts. The caller must retain its ID.
race = function()
    expect(reader.grantEncounterRewards(incoming, "next", 48, 40), "Conflict")
end
expect(reader.resume(26))
assert(updates == 2, "conflict should not issue a nested update")
check(26, 2, 8, 40)
expect(reader.grantEncounterRewards(incoming, "next", 48, 40))
expect(reader.grantEncounterRewards(incoming, "next", 48, 40), "Duplicate")
check(26, 3, 1, 80)
-- One durable entitlement plus one atomic payout. Both grants share the same
-- candidate. Even a lost acknowledgement cannot cause a second level-up.
local commits = 0
local loseReply = false
local function countingUpdate(key: string, transform: (any) -> any): any
    local value = update(key, transform)
    if value then
        commits += 1
        if loseReply and value.profile.gold == 80 then error("reply lost") end
    end
    return value
end
local batched = Journal.new(countingUpdate)
local live = { UserId = 27 }
expect(batched.grantEncounterRewards(live, id, 48, 40))
assert(commits == 2, "normal clear should commit entitlement and payout only")
check(27, 2, 8, 40)
loseReply = true
expect(batched.grantEncounterRewards(live, "next", 48, 40), "Unavailable")
loseReply = false
expect(batched.grantEncounterRewards(live, "next", 48, 40), "Duplicate")
assert(commits == 4)
check(27, 3, 1, 80)

-- Pause after the read lock releases but before XP. No competing live job
-- may bypass the recovery reservation. The owner retries the unadmitted ID.
expect(batched.enqueue(28, id, 48, 40))
local overlap = { UserId = 28 }
local paused = coroutine.create(function()
    expect(batched.recover(28, function(p: any, n: number, tx: string)
        coroutine.yield()
        return xp3(p, n, tx)
    end, gold3))
end)
assert(coroutine.resume(paused))
assert(coroutine.status(paused) == "suspended")
expect(batched.grantEncounterRewards(overlap, "next", 48, 40), "Conflict")
assert(disk["profile/28"].encounters.next == nil)
assert(coroutine.resume(paused))
assert(coroutine.status(paused) == "dead")
expect(batched.grantEncounterRewards(overlap, "next", 48, 40))
check(28, 3, 1, 80)
-- Simulate a second server committing XP between the combined payout's
-- transform and commit. The retry must see that receipt and grant Gold only.
local round = 0
local rival = { UserId = 29 }
local racing = Journal.new(function(key: string, transform: (any) -> any)
    round += 1
    if round == 2 then
        race = function()
            expect(xp3(rival, 48, id))
        end
    end
    return update(key, transform)
end)
expect(racing.grantEncounterRewards(rival, id, 48, 40))
check(29, 2, 8, 40)
assert(round == 2)
-- Verify that replay of debt after a full restart is a single settlement.
expect(batched.enqueue(30, id, 48, 40))
local priorCommits = commits
local fresh = Journal.new(countingUpdate)
expect(fresh.resume(30))
expect(fresh.resume(30))
assert(commits == priorCommits + 1)
check(30, 2, 8, 40)
-- Single-component and empty payouts never call the other service.
local single = { UserId = 31 }
expect(fresh.grantEncounterRewards(single, "one", 48, 0))
expect(fresh.grantEncounterRewards(single, "two", 0, 40))
expect(fresh.grantEncounterRewards(single, "none", 0, 0))
expect(fresh.grantEncounterRewards(single, "none", 0, 0), "Duplicate")
check(31, 2, 8, 40)

-- No GUID tombstone can expire until stale producers are fenced. Fill all
-- but one slot, then let a competing server win it during admission.
local receipts: { [string]: any } = {}
for i = 1, Journal.receiptLimit - 1 do
    receipts[string.rep("x", 120) .. tostring(i)] = { xp = 1, gold = 1, xpDone = true, goldDone = true }
end
disk["profile/32"] = {
    schema = 1, profile = { version = 1, level = 1, xp = 0, gold = 0 }, encounters = receipts,
}
local capacity = Journal.new(update)
local rivalStore = Journal.new(update)
local startWrites = writes
local available, slots = capacity.remainingSlots(32)
expect(available)
assert(slots == 1 and writes == startWrites)
race = function()
    expect(rivalStore.enqueue(32, "winner", 48, 40))
end
expect(capacity.enqueue(32, "loser", 48, 40), "Unavailable")
assert(writes == startWrites + 1 and disk["profile/32"].encounters.loser == nil)
local full, free = capacity.remainingSlots(32)
expect(full)
assert(free == 0)
expect(capacity.enqueue(32, "winner", 48, 40))
expect(capacity.resume(32))
expect(capacity.enqueue(32, "winner", 48, 40), "Duplicate")
expect(capacity.enqueue(32, string.rep("x", 120) .. "1", 1, 1), "Duplicate")
check(32, 2, 8, 40)
assert(writes == startWrites + 2)
local badRead, unknown = capacity.remainingSlots(19)
expect(badRead, "Unavailable")
assert(unknown == nil)
-- A competing writer changes the record shape between transform attempts.
-- Never replace a record we cannot interpret, even if the schema tag is stale.
local migration = Journal.new(update)
expect(migration.enqueue(33, id, 48, 40))
local beforeMigration = writes
local original = disk["profile/33"]
for _, scope in { "root", "profile", "receipt", "schema" } do
    disk["profile/33"] = original
    local changed = table.clone(original)
    changed.profile = table.clone(original.profile)
    changed.encounters = table.clone(original.encounters)
    changed.encounters[id] = table.clone(original.encounters[id])
    if scope == "root" then
        changed.extra = { marker = true }
    elseif scope == "profile" then
        changed.profile.extra = { marker = true }
    elseif scope == "receipt" then
        changed.encounters[id].extra = true
    else
        changed.schema = 2
    end
    race = function() disk["profile/33"] = changed end
    expect(migration.enqueue(33, "late", 1, 1), "Unavailable")
    expect(migration.resume(33), "Invalid")
    local rejected, invalidSnapshot = migration.load(33)
    expect(rejected, "Unavailable")
    assert(invalidSnapshot == nil and writes == beforeMigration and disk["profile/33"] == changed)
    assert(not changed.encounters[id].xpDone and changed.encounters.late == nil)
end
disk["profile/33"] = original
expect(migration.resume(33))
assert(writes == beforeMigration + 1)
check(33, 2, 8, 40)
print("Reward journal checks passed")
