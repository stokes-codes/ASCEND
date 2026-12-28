--!strict
local Journal = require("../src/server/Data/RewardJournal")
local Sessions = require("../src/server/Data/RewardSessions")
local DataService = require("../src/server/Data/DataService")

local disk: {[string]: any} = {}
local writes, reads = 0, 0
local function update(key: string, edit: (any) -> any): any
    local value = edit(disk[key])
    if value then
        writes += 1
        disk[key] = value
    end
    return value
end
local journal = Journal.new(update)
local pause, offline = false, false
local cache = Sessions.new(function(uid: number): (DataService.Result, DataService.Profile?)
    reads += 1
    if offline then error("offline") end
    local result, profile = journal.load(uid)
    if pause then coroutine.yield() end
    return result, profile
end)
local get = cache.service.GetProfile
local a, b, other = {UserId = -1}, {UserId = -1}, {UserId = -2}
assert(not cache.join({UserId = 0}))
assert(not cache.join({UserId = 0/0}))
assert(cache.join(a) and cache.join(other))
assert(get(a) == nil and reads == 0)
assert(cache.refresh(other).ok)

local function suspendRefresh(player: any): thread
    pause = true
    local thread = coroutine.create(function()
        local result = cache.refresh(player)
        assert(not result.ok and result.reason == "Conflict")
    end)
    assert(coroutine.resume(thread))
    pause = false
    assert(coroutine.status(thread) == "suspended")
    return thread
end
local function finish(t: thread)
    local ok, message = coroutine.resume(t)
    assert(ok, tostring(message))
    assert(coroutine.status(t) == "dead")
end

-- A delayed initial read must not replace a newer login's post-payment profile.
local old = suspendRefresh(a)
local busy = cache.refresh(a)
assert(not busy.ok and busy.reason == "Conflict" and reads == 2)
assert(cache.join(b))
assert(journal.grantEncounterRewards(a, "first", 48, 40).ok)
cache.invalidate(a.UserId)
assert(cache.refresh(b).ok)
cache.leave(a)
finish(old)
assert(get(a) == nil)
local visible = get(b)
assert(visible and visible.level == 2 and visible.xp == 8 and visible.gold == 40)
visible.gold = 0
local detached = get(b)
assert(detached and detached.gold == 40 and reads == 3)
local isolated = get(other)
assert(isolated and isolated.gold == 0)

-- Same session, but an intervening settlement invalidates an in-flight read.
local stale = suspendRefresh(b)
assert(journal.grantEncounterRewards(b, "second", 48, 40).ok)
cache.invalidate(b.UserId)
finish(stale)
assert(get(b) == nil)
offline = true
local failed = cache.refresh(b)
assert(not failed.ok and failed.reason == "Unavailable" and get(b) == nil)
offline = false
assert(cache.refresh(b).ok)
local restored = get(b)
assert(restored and restored.level == 3 and restored.xp == 1 and restored.gold == 80)
assert(cache.join(b) and get(b) ~= nil)
local last = suspendRefresh(b)
cache.leave(b)
finish(last)
assert(get(b) == nil and writes == 4)
print("Reward session checks passed")
