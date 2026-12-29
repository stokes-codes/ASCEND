--!strict
-- Overlay #45 Reward*.luau in a disposable copy. No manual recover call.
local Journal = require("../../src/server/Data/RewardJournal")
local Runtime = require("../../src/server/Data/RewardRuntime")

for _, trigger in { "rejoin", "nextGrant" } do
    local disk: {[string]: any} = {}
    local writes, failures, published = 0, 0, 0
    local journal = Journal.new(function(key, edit)
        local value = edit(disk[key])
        if value then
            disk[key] = value
            writes += 1
            if writes == 1 then error("lost admission reply") end
        end
        return value
    end, nil, function(key) return disk[key] end)
    local player = { UserId = 101 }
    local timers: {() -> ()} = {}
    local reject = true
    local runtime = Runtime.new(journal, function(_, callback)
        table.insert(timers, callback)
        if reject then error("rejected after enqueue") end
    end, function(owner)
        assert(owner == player)
        published += 1
        return true
    end, function(uid, reason)
        assert(uid == 101 and reason == "ScheduleFailed")
        failures += 1
    end)
    local function drain()
        for _ = 1, 20 do
            if #timers == 0 then return end
            local callback = assert(table.remove(timers, 1))
            callback()
        end
        error("recovery loop")
    end
    assert(not journal.grantEncounterRewards(player, "old:1", 48, 40).ok)
    assert(not runtime.join(player) and failures == 1 and #timers == 1)
    local stale = assert(table.remove(timers))
    reject = false
    if trigger == "rejoin" then
        runtime.leave(player)
        player = { UserId = 101 }
        assert(runtime.join(player))
    else
        assert(runtime.grantEncounterRewards(player, "new:1", 48, 40).ok)
    end
    local before = writes
    stale()
    assert(writes == before and published == 0)
    drain()
    local profile = assert(runtime.service.GetProfile(player))
    local receipt = disk["profile/101"].encounters["old:1"]
    assert(receipt.xpDone and receipt.goldDone and published == 1)
    local expected = if trigger == "rejoin" then 2 else 4
    assert(profile.gold == expected * 20 and writes == expected)
    stale()
    local replay = runtime.grantEncounterRewards(player, "old:1", 48, 40)
    assert(not replay.ok and replay.reason == "Duplicate")
    drain()
    assert(writes == expected and failures == 1)
    runtime.stop()
    print("Rejected scheduler passed", trigger, writes)
end
