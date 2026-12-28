--!strict
-- A fake key listing and fake storage, no Roblox services.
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
        return accept and worker.recover(uid)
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
print("Reward discovery checks passed")
