--!strict
-- A fake key listing and fake storage, no Roblox services.
local DataService = require("../src/server/Data/DataService")
local Discovery = require("../src/server/Data/RewardDiscovery")
local Journal = require("../src/server/Data/RewardJournal")
local Runtime = require("../src/server/Data/RewardRuntime")
local budget, listings = 0, 0
local fail, pause, stuck = true, true, true
local store = {}
local function page(cursor: string, keys: {string})
    return { Cursor = cursor, GetCurrentPage = function()
        local items = {}
        for _, key in keys do table.insert(items, {KeyName = key}) end
        return items
    end }
end
function store:ListKeysAsync(prefix: string, size: number, cursor: string, exclude: boolean)
    listings += 1
    assert(prefix == "profile/" and size == 32 and exclude)
    if fail then error("listing outage") end
    if pause then
        pause = false
        coroutine.yield()
    end
    if cursor == "" then return page("next", {}) end
    assert(cursor == "next")
    if stuck then return page("next", {}) end
    return page("", {"profile/01", "profile/0", "profile/9007199254740992",
        "other/2", "profile/1.5", "profile/1", "profile/-2"})
end
local disk: {[string]: any} = {}
local writes = 0
local function update(key: string, edit: (any) -> any)
    local value = edit(disk[key])
    if value then
        writes += 1
        disk[key] = value
    end
    return value
end
local prior = Journal.new(update)
assert(prior.enqueue(1, "one", 48, 40).ok)
assert(prior.enqueue(-2, "two", 48, 40).ok)
local timers: {() -> ()} = {}
local published = 0
local function runtime()
    return Runtime.new(Journal.new(update), function(_, run) table.insert(timers, run) end,
        function()
            published += 1
            return true
        end, function() end)
end
local worker = runtime()
local accept = false
local seen: {number} = {}
local function sweep()
    return Discovery.new(store, function() return budget end, function(uid)
        table.insert(seen, uid)
        return accept and worker.admitOffline(uid)
    end)
end
local scan = sweep()
assert(scan.step() == "ListBlocked" and listings == 0)
budget = 1
assert(scan.step() == "Unavailable")
fail = false
local reader = coroutine.create(function() assert(scan.step() == "More") end)
assert(coroutine.resume(reader) and coroutine.status(reader) == "suspended")
assert(scan.step() == "Busy" and listings == 2)
assert(coroutine.resume(reader) and coroutine.status(reader) == "dead")
assert(scan.step() == "CursorCycle")
assert(scan.step() == "CursorCycle" and listings == 3)
stuck = false
scan = sweep()
assert(scan.step() == "More")
assert(scan.step() == "WorkerBlocked" and seen[1] == 1)
accept = true
assert(scan.step() == "Queued" and seen[2] == 1 and listings == 5)
assert(scan.step() == "Queued" and seen[3] == -2)
assert(scan.step() == "Done" and listings == 5 and #timers == 2)
-- Stop after only one queued job settles. A fresh sweep must pick up the
-- second one, without duplicating the first reward or publishing offline.
timers[1]()
worker.stop()
table.clear(timers)
assert(writes == 3)
worker = runtime()
local retry = sweep()
assert(retry.step() == "More")
assert(retry.step() == "Queued")
assert(retry.step() == "Queued")
assert(retry.step() == "Done")
for _, run in timers do run() end
assert(writes == 4 and published == 0)
for _, key in {"profile/1", "profile/-2"} do
    local profile = disk[key].profile
    assert(profile.level == 2 and profile.xp == 8 and profile.gold == 40)
end
worker.stop()
-- Drain the last unique page before refusing to revisit a cursor. A failed page
-- decode can retry the same transition without a false cycle.
local calls, admitted = 0, 0
local looping = {}
function looping:ListKeysAsync(_: string, _: number, cursor: string, _: boolean)
    calls += 1
    if calls == 1 then return { Cursor = "A", GetCurrentPage = function(): {{KeyName: string}} error("decode") end } end
    if cursor == "" then return page("A", {"profile/1"}) end
    if cursor == "A" then return page("B", {}) end
    assert(cursor == "B")
    return page("A", {"profile/2", "profile/3"})
end
local ready = false
local cycle = Discovery.new(looping, function() return 1 end, function(uid)
    if uid == 2 and not ready then return false end
    assert(uid == admitted + 1)
    admitted += 1
    return true
end)
assert(cycle.step() == "Unavailable")
assert(cycle.step() == "Queued")
assert(cycle.step() == "More")
assert(cycle.step() == "WorkerBlocked" and calls == 4 and admitted == 1)
ready = true
assert(cycle.step() == "Queued" and admitted == 2)
assert(cycle.step() == "Queued" and admitted == 3)
assert(cycle.step() == "CursorCycle")
assert(cycle.step() == "CursorCycle" and calls == 4 and admitted == 3)
-- Discovery must leave a local player's published profile readable. Duplicate
-- hints during a yielded offline scan must not schedule a second pass.
table.clear(timers)
local scans, pauseNext, failures = 0, false, 0
local backend = Journal.new(update)
local gated = Runtime.new({
    resume = function(uid: number)
        scans += 1
        if pauseNext then
            pauseNext = false
            coroutine.yield()
        end
        return backend.resume(uid)
    end,
    load = backend.load,
    grantEncounterRewards = backend.grantEncounterRewards,
}, function(_, run) table.insert(timers, run) end, function(_)
    published += 1
    return true
end, function() failures += 1 end)
local player = {UserId = 1}
assert(gated.join(player))
timers[1]()
table.clear(timers)
assert(gated.admitOffline(1) and gated.service.GetProfile(player))
assert(#timers == 0 and published == 1 and scans == 1)
pauseNext = true
assert(gated.admitOffline(-2))
assert(gated.admitOffline(-2) and #timers == 1)
local pending = coroutine.create(timers[1])
table.clear(timers)
assert(coroutine.resume(pending) and coroutine.status(pending) == "suspended")
assert(gated.admitOffline(-2))
assert(coroutine.resume(pending) and coroutine.status(pending) == "dead")
assert(#timers == 0 and published == 1 and scans == 2)
-- Leaving restores eligibility. A rejoin during that scan must still force
-- a new pass, even if discovery also sees the same key.
gated.leave(player)
pauseNext = true
assert(gated.admitOffline(1) and #timers == 1)
local interrupted = coroutine.create(timers[1])
table.clear(timers)
assert(coroutine.resume(interrupted) and coroutine.status(interrupted) == "suspended")
assert(gated.join(player) and gated.admitOffline(1))
assert(coroutine.resume(interrupted) and coroutine.status(interrupted) == "dead")
assert(#timers == 1 and published == 1 and scans == 3)
timers[1]()
table.clear(timers)
assert(gated.service.GetProfile(player) and published == 2 and scans == 4)
assert(gated.recover(1) and not gated.service.GetProfile(player))
timers[1]()
assert(gated.service.GetProfile(player) and published == 3 and scans == 5)
gated.stop()
assert(not gated.admitOffline(1) and writes == 4 and failures == 0)
-- No read budget. Two sleeping retries must hold admission capacity.
-- A duplicate can coalesce and an explicit join must still be scheduled.
table.clear(timers)
local denied, rejectTimer = true, false
local attempts: {number} = {}
local limited = Runtime.new({
    resume = function(uid: number): DataService.Result
        table.insert(attempts, uid)
        if denied then return {ok = false, reason = "Unavailable"} end
        return backend.resume(uid)
    end,
    load = backend.load,
    grantEncounterRewards = backend.grantEncounterRewards,
}, function(_, run)
    if rejectTimer then error("scheduler offline") end
    table.insert(timers, run)
end, function(_) return true end, function() end)
local pages = 0
local listing = {}
function listing:ListKeysAsync()
    pages += 1
    return page("", {"profile/3", "profile/4", "profile/5"})
end
local bounded = Discovery.new(listing, function() return 1 end, limited.admitOffline)
for _ = 1, 2 do assert(bounded.step() == "Queued") end
assert(bounded.step() == "WorkerBlocked" and #timers == 2)
local function runNext()
    local callback = table.remove(timers, 1)
    assert(callback)
    callback()
end
for _ = 1, 2 do runNext() end
assert(limited.admitOffline(3) and #timers == 2)
assert(bounded.step() == "WorkerBlocked" and pages == 1)
assert(limited.join(player) and #timers == 3)
denied = false
runNext()
rejectTimer = true
assert(bounded.step() == "WorkerBlocked")
rejectTimer = false
assert(bounded.step() == "Queued" and bounded.step() == "Done" and pages == 1)
for _ = 1, 3 do runNext() end
assert(#timers == 0 and attempts[5] == 1 and attempts[6] == 5)
assert(limited.service.GetProfile(player))
-- Even with a continuous foreground backlog, two discovered jobs can
-- enter the queue. Completing a foreground job must not free a third slot.
assert(prior.enqueue(91, "waiting", 48, 40).ok)
assert(limited.recover(81) and limited.recover(82))
assert(limited.admitOffline(91) and limited.admitOffline(92))
for uid = 83, 84 do
    runNext()
    assert(limited.recover(uid))
    assert(not limited.admitOffline(93))
end
runNext()
assert(disk["profile/91"].profile.gold == 40)
assert(limited.admitOffline(93))
for _ = 1, 4 do runNext() end
assert(#timers == 0)
limited.stop()
-- The scheduler may throw after keeping the callback. A reporter can
-- immediately re-admit the same ID. The stale callback must not consume
-- the new scan or clear its pending flag.
assert(prior.enqueue(94, "retry", 48, 40).ok)
local failTimer = true
local requeue: (number) -> boolean
local requeued = false
local rescued = Runtime.new(backend, function(_, run)
    table.insert(timers, run)
    if failTimer then
        failTimer = false
        error("registration failed")
    end
end, function() return true end, function(uid, reason)
    if reason == "ScheduleFailed" then requeued = requeue(uid) end
end)
requeue = rescued.admitOffline
local writesBeforeRetry = writes
assert(not rescued.admitOffline(94) and requeued and #timers == 2)
runNext()
assert(writes == writesBeforeRetry and disk["profile/94"].profile.gold == 0)
runNext()
assert(writes == writesBeforeRetry + 1 and disk["profile/94"].profile.gold == 40)
assert(#timers == 0)
rescued.stop()
print("Reward discovery checks passed")
