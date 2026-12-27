--!strict
-- Two isolated B01 runtimes share only a simulated versioned standard store.
-- No Roblox services, live player data, wall clock or network access.
local Adapter = require("../src/server/Data/RewardStoreAdapter")
local Journal = require("../src/server/Data/RewardJournal")
local Runtime = require("../src/server/Data/RewardRuntime")

local record: any = nil
local version, updates, reads = 0, 0, 0
local info = {
    GetUserIds = function() return { 17 } end,
    GetMetadata = function() return {} end,
}
local function server()
    local budget = { StandardRead = 50, StandardWrite = 50 }
    local timers: { () -> () } = {}
    local published: { any } = {}
    local reports: { string } = {}
    local flags = { pause = false, loseReply = false }
    local store = {}
    function store:GetAsync(key: string, options: any)
        assert(key == "profile/17" and options.UseCache == false)
        reads += 1
        budget.StandardRead -= 1
        return record
    end
    function store:UpdateAsync(key: string, edit: any)
        assert(key == "profile/17")
        updates += 1
        budget.StandardRead -= 1
        budget.StandardWrite -= 1
        local base = version
        local candidate, users = edit(record, if record then info else nil)
        if flags.pause then
            flags.pause = false
            coroutine.yield()
        end
        if version ~= base then
            candidate, users = edit(record, info)
        end
        if not candidate then return nil end
        assert(users[1] == 17)
        record = candidate
        version += 1
        if flags.loseReply then
            flags.loseReply = false
            error("lost commit acknowledgement")
        end
        return record
    end

    local adapter = Adapter.new(store, function() return {} end, function(kind)
        return budget[kind]
    end)
    local journal = Journal.new(adapter.update, nil, adapter.read)
    local runtime = Runtime.new(journal, function(_, run)
        table.insert(timers, run)
    end, function(player)
        table.insert(published, player)
        return true
    end, function(_, reason)
        table.insert(reports, reason)
    end)
    local function tick()
        local callback = table.remove(timers, 1)
        assert(callback, "no scheduled callback")
        callback()
    end
    return { runtime = runtime, timers = timers, tick = tick, flags = flags,
        budget = budget, published = published, reports = reports }
end

local id = "12345678-1234-1234-1234-123456789abc:F1-Stalkers"
local oldPlayer, newPlayer = {UserId = 17}, {UserId = 17}
local old = server()
assert(old.runtime.join(oldPlayer))
old.tick()
-- Enough for admission only. The deferred scan cannot bypass the write gate.
old.budget.StandardWrite = 1
local pending = old.runtime.grantEncounterRewards(oldPlayer, id, 48, 40)
assert(not pending.ok and pending.reason == "Unavailable")
old.tick()
assert(version == 1 and updates == 1 and record.profile.gold == 0)
assert(not record.encounters[id].xpDone and not record.encounters[id].goldDone)
assert(#old.timers == 1 and old.reports[1] == "Unavailable")
old.runtime.leave(oldPlayer)

-- The departing server's retry races the new server's join recovery.
-- Both see the debt. Only one candidate commits, and its reply is lost.
old.budget.StandardWrite = 10
old.flags.pause = true
local suspended = coroutine.create(old.tick)
assert(coroutine.resume(suspended))
assert(coroutine.status(suspended) == "suspended")
local new = server()
new.flags.loseReply = true
assert(new.runtime.join(newPlayer))
new.tick()
assert(version == 2 and #new.timers == 1 and #new.published == 0)
assert(coroutine.resume(suspended))
assert(coroutine.status(suspended) == "dead")
assert(#old.timers == 0 and #old.published == 1 and version == 2)
old.runtime.stop()

-- No budget, no backend call. A later retry reconciles the committed record.
new.budget.StandardRead = 0
local before = reads
new.tick()
assert(reads == before and updates == 3 and #new.timers == 1)
new.budget.StandardRead = 10
new.tick()
local profile = new.runtime.service.GetProfile(newPlayer)
assert(profile and profile.level == 2 and profile.xp == 8 and profile.gold == 40)
assert(#new.published == 1 and new.published[1] == newPlayer)
assert(#new.timers == 0 and version == 2 and updates == 3)
local replay = new.runtime.grantEncounterRewards(oldPlayer, id, 48, 40)
assert(not replay.ok and replay.reason == "Duplicate")
new.tick()
assert(version == 2 and new.published[2] == newPlayer)
new.runtime.stop()
print("Reward integration checks passed")
