--!strict
-- Standalone fake standard DataStore. Never enables Studio storage access.
local Adapter = require("../src/server/Data/RewardStoreAdapter")
local reads, writes, calls = 0, 0, 0
local stored: any = nil
local fail = false
local conflict = false
local info: any = nil
local ids: {number} = {}
local tags: any = {}
local function version(users: {number}, metadata: any)
    return {
        GetUserIds = function() return users end,
        GetMetadata = function() return metadata end,
    }
end
local store = {}
function store:GetAsync(key: string, options: any)
    assert(key == "profile/17" and options.UseCache == false)
    reads += 1
    if fail then error("read outage") end
    return stored, info
end
function store:UpdateAsync(_key: string, edit: any)
    calls += 1
    if fail then error("write outage") end
    local value, users, metadata = edit(stored, info)
    if conflict then
        conflict = false
        stored = 8
        info = version({ 17, 18 }, { source = "newer" })
        value, users, metadata = edit(stored, info)
    end
    if value == nil then return nil end
    stored, ids, tags = value, users, metadata
    info = version(ids, tags)
    writes += 1
    return stored, info
end
local readBudget, writeBudget = 10, 10
local brokenProbe = false
local function budget(kind: string): number
    if brokenProbe then error("budget service failed") end
    if kind == "StandardRead" then return readBudget end
    assert(kind == "StandardWrite")
    return writeBudget
end
local adapter = Adapter.new(store, function(name)
    assert(name == "DataStoreGetOptions")
    return { UseCache = true }
end, budget)
local key = "profile/17"
local function add(old: any): number return (old or 0) + 1 end
assert(adapter.read(key) == nil)
assert(reads == 1 and calls == 0)
assert(adapter.update(key, add) == 1)
assert(#ids == 1 and ids[1] == 17)
conflict = true
assert(adapter.update(key, add) == 9)
assert(ids[2] == 18 and tags.source == "newer")
assert(adapter.update(key, function() return nil end) == nil)
assert(adapter.read(key) == 9 and calls == 3 and writes == 2)
fail = true
assert(not pcall(adapter.read, key))
assert(not pcall(adapter.update, key, add))
fail = false
info = nil
assert(not pcall(adapter.update, key, add))
stored = nil
assert(not pcall(adapter.update, "profile/0", add))
assert(adapter.update("profile/-1", add) == 1 and #ids == 0)

-- Use the actual staged journal over the fake store, retaining only persistent
-- values across service recreation. An uncached read must see pending work.
local Journal = require("../src/server/Data/RewardJournal")
stored, info, writes = nil, nil, 0
local journal = Journal.new(adapter.update, nil, adapter.read)
assert(journal.enqueue(17, "checkpoint", 48, 40).ok)
local restarted = Journal.new(adapter.update, nil, adapter.read)
assert(restarted.resume(17).ok)
assert(restarted.resume(17).ok)
local loaded, profile = restarted.load(17)
assert(loaded.ok and profile and profile.level == 2 and profile.xp == 8 and profile.gold == 40)
assert(writes == 2 and ids[1] == 17)
fail = true
local unavailable, missing = restarted.load(17)
assert(not unavailable.ok and unavailable.reason == "Unavailable" and missing == nil)
-- Simulate a backend that masks callback failures as cancellations. Even
-- after one good candidate, the last invocation must complete successfully.
local maskedErrors = 0
local masked = Adapter.new({
    UpdateAsync = function(_: any, _: string, edit: any)
        local candidate = edit(nil, nil)
        if type(candidate) == "table" then
            candidate.encounters = {} -- competing base still needs this grant
        end
        local ok = pcall(edit, candidate, nil) -- existing value without key info
        if not ok then maskedErrors += 1 end
        return nil
    end,
}, function() return {} end, budget)
assert(not pcall(masked.update, key, add), "masked callback error looked like a cancel")
local failedJournal = Journal.new(masked.update, nil, masked.read)
local failedResult = failedJournal.enqueue(17, "masked", 48, 40)
assert(not failedResult.ok and failedResult.reason == "Unavailable")
assert(maskedErrors == 2)
local neverCalled = Adapter.new({
    UpdateAsync = function() return nil end,
}, function() return {} end, budget)
assert(not pcall(neverCalled.update, key, add), "missing callback looked like a cancel")
-- No request should reach the backend on missing budget. Updates need
-- both pools, whereas a read may run with no remaining write budget.
fail = false
local initialReads, initialCalls = reads, calls
readBudget = 0
local denied, absent = journal.load(17)
assert(not denied.ok and denied.reason == "Unavailable" and absent == nil)
local deniedWrite = journal.enqueue(17, "budget", 48, 40)
assert(not deniedWrite.ok and deniedWrite.reason == "Unavailable")
assert(reads == initialReads and calls == initialCalls, "backend touched with no read budget")
for _, invalid in { -1, math.huge, 0/0 } do
    readBudget = invalid
    assert(not journal.load(17).ok and reads == initialReads)
end
brokenProbe = true
assert(not journal.load(17).ok and reads == initialReads)
brokenProbe = false
readBudget, writeBudget = 1, 0
assert(journal.load(17).ok and reads == initialReads + 1)
assert(not journal.enqueue(17, "budget", 48, 40).ok and calls == initialCalls)
writeBudget = 1
assert(journal.enqueue(17, "budget", 48, 40).ok)
writeBudget = 0
local delayed = restarted.resume(17)
assert(not delayed.ok and delayed.reason == "Unavailable")
assert(calls == initialCalls + 1 and writes == 3)
writeBudget = 1
assert(restarted.resume(17).ok and writes == 4)
assert(restarted.resume(17).ok and writes == 4)
local final, balance = restarted.load(17)
assert(final.ok and balance and balance.gold == 80 and balance.level == 3 and balance.xp == 1)
-- Three pending clears share a single user key. Exhaust each budget
-- mid-pass in turn and restart with only the committed record available.
for _, id in {"batch-a", "batch-b", "batch-c"} do
    assert(journal.enqueue(17, id, 1, 10).ok)
end
local batchCalls, batchWrites = calls, writes
for index = 1, 3 do
    local startReads, startCalls = reads, calls
    local probes = 0
    local metered = Adapter.new(store, function() return {} end, function(kind)
        probes += 1
        local updates = calls - startCalls
        if kind == "StandardRead" then
            -- The scan costs one read. Each update needs both pools.
            return (if index == 2 then 2 else 10) - (reads - startReads) - updates
        end
        return (if index == 1 then 1 else 10) - updates
    end)
    local attempt = Journal.new(metered.update, nil, metered.read).resume(17)
    if index < 3 then
        assert(not attempt.ok and attempt.reason == "Unavailable")
    else
        assert(attempt.ok)
    end
    -- One initial read, one update, then at most one denied request.
    assert(probes == (if index == 1 then 5 elseif index == 2 then 4 else 3))
    assert(reads == startReads + 1 and calls == batchCalls + index and writes == batchWrites + index)
    local status, view = journal.load(17)
    assert(status.ok and view and view.gold == 80 + index * 10 and view.xp == 1 + index)
end
assert(restarted.resume(17).ok and calls == batchCalls + 3 and writes == batchWrites + 3)
-- A backend failure is local to an attempt. Later receipts must still run.
for _, id in {"fault-a", "fault-b", "fault-c"} do
    assert(journal.enqueue(17, id, 1, 10).ok)
end
local attempts = 0
local isolated = Journal.new(function(k, edit)
    attempts += 1
    if attempts == 1 then error("backend unavailable") end
    return adapter.update(k, edit)
end, nil, adapter.read)
local partial = isolated.resume(17)
assert(not partial.ok and partial.reason == "Unavailable" and attempts == 3)
local _, partialView = journal.load(17)
assert(partialView and partialView.gold == 130)
assert(isolated.resume(17).ok and attempts == 4)
local _, completeView = journal.load(17)
assert(completeView and completeView.gold == 140)
-- A full pending ledger must not repeat a shared budget failure for each
-- receipt. Exercise the real component services as well as combined resume.
local Progression = require("../src/server/Progression/ProgressionService")
local Economy = require("../src/server/Economy/EconomyService")
local pending: {[string]: any} = {}
for i = 1, Journal.receiptLimit do
    pending[tostring(i)] = { xp = 1, gold = 1, xpDone = false, goldDone = false }
end
stored = {schema = 1, profile = {version = 1, level = 1, xp = 0, gold = 0}, encounters = pending}
local noUpdates = calls
local probes, throwProbe = 0, false
local blocked = Adapter.new(store, function() return {} end, function(kind)
    probes += 1
    if kind == "StandardRead" then return 1 end
    if throwProbe then error("budget probe outage") end
    return 0
end)
local full = Journal.new(blocked.update, nil, blocked.read)
local xp = Progression.new(full.applyGrant)
local gold = Economy.new(full.applyGrant)
for _, throws in {false, true} do
    throwProbe = throws
    probes = 0
    local combined = full.resume(17)
    assert(not combined.ok and combined.reason == "Unavailable" and probes == 3)
    probes = 0
    local injected = full.recover(17, xp.GrantExperience, gold.GrantGold)
    assert(not injected.ok and injected.reason == "Unavailable" and probes == 3)
    assert(calls == noUpdates)
end
-- Historical partial grants may start directly at Gold.
for _, receipt in pending do receipt.xpDone = true end
throwProbe = false
probes = 0
local goldOnly = full.recover(17, xp.GrantExperience, gold.GrantGold)
assert(not goldOnly.ok and goldOnly.reason == "Unavailable" and probes == 3 and calls == noUpdates)
-- Repeated component contention is retryable too. Rotate even when
-- each attempt conflicts before reaching the storage adapter.
local conflicts: {string} = {}
local function contested(_: any, _: number, id: string): {ok: false, reason: string}
    table.insert(conflicts, id)
    return {ok=false, reason="Conflict"}
end
local lastConflict = ""
for _ = 1, 2 do
    table.clear(conflicts)
    local pass = full.recover(17, xp.GrantExperience, contested)
    assert(not pass.ok and pass.reason == "Conflict")
    assert(#conflicts == 4 and conflicts[1] > lastConflict and calls == noUpdates)
    lastConflict = conflicts[4]
end
-- Positive budget snapshots do not preclude a backend outage. Bound
-- failed requests even if all 12,288 pending receipts are affected.
local failedCalls = 0
local outage = Journal.new(function()
    failedCalls += 1
    error("backend outage")
end, nil, adapter.read)
local failedPass = outage.resume(17)
assert(not failedPass.ok and failedPass.reason == "Unavailable" and failedCalls == 4)

-- Rebuild the map in alternating order as a backend might. Eight failing
-- IDs must not keep the remaining four from settling on a later pass.
local entries: {[string]: any} = {}
for i = 1, 12 do
    entries[string.format("r%02d", i)] = {xp=1, gold=1, xpDone=false, goldDone=false}
end
local record: any = {schema=1, profile={version=1,level=1,xp=0,gold=0}, encounters=entries}
local reverse, down = false, true
local settledCount = 0
local function shuffled(_: string)
    reverse = not reverse
    local snapshot = table.clone(record)
    snapshot.encounters = {}
    for i = 1, 12 do
        local id = string.format("r%02d", if reverse then 13-i else i)
        snapshot.encounters[id] = record.encounters[id]
    end
    return snapshot
end
local function flaky(k: string, edit: (any) -> any)
    local base = shuffled(k)
    local candidate = edit(base)
    if candidate then
        for id, receipt in candidate.encounters do
            if receipt ~= base.encounters[id] and down and id <= "r08" then
                failedCalls += 1
                error("isolated backend failure")
            end
        end
        record = candidate
        settledCount += 1
    end
    return candidate
end
local rotating = Journal.new(flaky, nil, shuffled)
for _ = 1, 3 do
    local before = failedCalls
    local pass = rotating.resume(17)
    assert(not pass.ok and pass.reason == "Unavailable" and failedCalls-before == 4)
end
assert(settledCount==4 and record.profile.gold==4)
down = false
local recovered = Journal.new(flaky, nil, shuffled)
assert(recovered.resume(17).ok)
assert(recovered.resume(17).ok and settledCount==12 and record.profile.gold==12)
-- An outage on the first ID may consume the only write in each window.
-- Retry the denied ID next, including Gold after a successful XP write.
for _, split in {false, true} do
    stored = {schema=1, profile={version=1,level=1,xp=0,gold=0}, encounters={
        a={xp=1,gold=1,xpDone=false,goldDone=false},
        b={xp=1,gold=1,xpDone=false,goldDone=false},
    }}
    info = version({17}, {})
    local remaining, broken, injectedThrows = 0, true, 0
    local limitedStore = {GetAsync = store.GetAsync}
    function limitedStore:UpdateAsync(key: string, edit: any)
        remaining -= 1
        return store:UpdateAsync(key, function(old: any, meta: any)
            local value, users, metadata = edit(old, meta)
            if broken and value and value.encounters.a ~= old.encounters.a then
                injectedThrows += 1
                error("a unavailable")
            end
            return value, users, metadata
        end)
    end
    local limited = Adapter.new(limitedStore, function() return {} end, function(kind)
        return if kind == "StandardRead" then 1 else remaining
    end)
    local retry = Journal.new(limited.update, nil, limited.read)
    local exp = Progression.new(retry.applyGrant)
    local coins = Economy.new(retry.applyGrant)
    for _ = 1, if split then 3 else 2 do
        remaining = 1
        local pass = if split then retry.recover(17, exp.GrantExperience, coins.GrantGold) else retry.resume(17)
        assert(not pass.ok and pass.reason == "Unavailable" and remaining == 0)
    end
    assert(injectedThrows == 1)
    assert(stored.encounters.b.goldDone and not stored.encounters.a.xpDone)
    broken, remaining = false, 1
    local freshJournal = Journal.new(limited.update, nil, limited.read)
    assert(freshJournal.resume(17).ok)
    assert(freshJournal.resume(17).ok)
    assert(stored.profile.gold == 2 and stored.profile.xp == 2 and remaining == 0)
end
-- Injected recovery: XP commits, then the Gold callback throws. The
-- next pass must start at the fifth receipt and wrap without repeating XP.
stored = {schema=1, profile={version=1,level=1,xp=0,gold=0}, encounters={}}
for i = 1, 5 do
    stored.encounters[tostring(i)] = {xp=1,gold=1,xpDone=false,goldDone=false}
end
info = version({17}, {})
local splitJournal = Journal.new(adapter.update, nil, adapter.read)
local splitXp = Progression.new(splitJournal.applyGrant)
local splitGold = Economy.new(splitJournal.applyGrant)
local rejected: {string} = {}
local function rejectGold(_: any, _: number, id: string): never
    table.insert(rejected, id)
    error("Gold outage")
end
for _, expected in {"1234", "5123"} do
    table.clear(rejected)
    local pass = splitJournal.recover(17, splitXp.GrantExperience, rejectGold)
    assert(not pass.ok and pass.reason == "Unavailable" and table.concat(rejected) == expected)
    assert(stored.profile.xp == (if expected == "1234" then 4 else 5) and stored.profile.gold == 0)
end
assert(splitJournal.recover(17, splitXp.GrantExperience, splitGold.GrantGold).ok)
assert(Journal.new(adapter.update, nil, adapter.read).resume(17).ok)
assert(stored.profile.xp == 5 and stored.profile.gold == 5)
print("Reward store adapter checks passed")
