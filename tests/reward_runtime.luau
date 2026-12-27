--!strict
local Runtime = require("../src/server/Data/RewardRuntime")
local Journal = require("../src/server/Data/RewardJournal")
local disk: {[string]: any} = {}
local timers: {() -> ()} = {}
local published: {any} = {}
local reports: {string} = {}
local reads, writes = 0, 0
local lost, offline, badHud = false, false, false
local journal = Journal.new(function(key: string, edit: (any) -> any)
    local value = edit(disk[key])
    if value then
        writes += 1
        disk[key] = value
        if lost then
            lost = false
            error("lost acknowledgement")
        end
    end
    return value
end, nil, function(key: string)
    reads += 1
    if offline then error("read failed") end
    return disk[key]
end)
local runtime = Runtime.new(journal, function(_: number, run: () -> ())
    table.insert(timers, run)
end, function(player: any)
    if badHud then error("HUD failed") end
    table.insert(published, player)
    return true
end, function(_: number, reason: string) table.insert(reports, reason) end)
local function tick()
    local run = table.remove(timers, 1)
    assert(run)
    run()
end
local get = runtime.service.GetProfile
local a, b = {UserId = 1}, {UserId = 1}
assert(runtime.join(a) and get(a) == nil)
tick()
assert(reads == 2 and published[1] == a)
assert(runtime.grantEncounterRewards(a, "first", 48, 40).ok)
assert(get(a) == nil and writes == 2)
offline = true
tick()
assert(reads == 3 and #timers == 1 and #published == 1)
offline = false
tick()
local current = get(a)
assert(current and current.gold == 40 and current.level == 2)
assert(reads == 4 and writes == 2 and #published == 2)

-- An ambiguous durable enqueue survives departure. A delayed leave must not
-- remove the replacement player's snapshot or send it to the old player.
lost = true
local result = runtime.grantEncounterRewards(a, "second", 48, 40)
assert(not result.ok and result.reason == "Unavailable")
assert(runtime.join(b))
runtime.leave(a)
assert(#timers == 1)
tick()
local replacement = get(b)
assert(replacement and replacement.gold == 80 and get(a) == nil)
assert(writes == 4 and published[3] == b)
badHud = true
local replay = runtime.grantEncounterRewards(a, "second", 48, 40)
assert(not replay.ok and replay.reason == "Duplicate")
tick()
assert(reports[#reports] == "PublishFailed" and writes == 4 and #timers == 0)

-- Offline debt can settle without creating a session or publishing.
assert(journal.enqueue(2, "offline", 48, 40).ok)
assert(runtime.recover(2))
tick()
assert(disk["profile/2"].profile.gold == 40 and writes == 6)
assert(#published == 3 and get({UserId = 2}) == nil)
assert(runtime.recover(1))
runtime.stop()
tick()
assert(get(b) == nil and not runtime.join(b) and #timers == 0)
print("Reward runtime checks passed")
