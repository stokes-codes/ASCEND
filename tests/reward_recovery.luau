--!strict
local DataService = require("../src/server/Data/DataService")
local Recovery = require("../src/server/Data/RewardRecovery")
local Journal = require("../src/server/Data/RewardJournal")
local timers: { { seconds: number, run: () -> () } } = {}
local reports: { string } = {}
local function schedule(seconds: number, callback: () -> ())
    table.insert(timers, { seconds = seconds, run = callback })
end
local function tickTimer(seconds: number)
    local nextTimer = table.remove(timers, 1)
    assert(nextTimer and nextTimer.seconds == seconds)
    nextTimer.run()
end
local function report(_: number, reason: string)
    table.insert(reports, reason)
end

-- Only stored values survive recreation. Queue a signed Studio user and
-- recover after an outage longer than the arena timeout.
local disk: { [string]: any } = {}
local offline = false
local writes = 0
local function update(key: string, edit: (any) -> any): any
    if offline then error("offline") end
    local value = edit(disk[key])
    if value then
        disk[key] = value
        writes += 1
    end
    return value
end
local original = Journal.new(update)
assert(original.enqueue(-1, "first", 48, 40).ok)
local restarted = Journal.new(update)
local worker = Recovery.new(restarted.resume, schedule, report, function() return 1 end)
assert(not worker.request(0) and not worker.request(0/0))
offline = true
for _, seconds in { 0, 1, 2, 4, 8, 16, 30, 30 } do
    for _ = 1, 2 do assert(worker.request(-1)) end
    assert(#timers == 1)
    tickTimer(seconds)
end
assert(#reports == 1 and reports[1] == "Unavailable")
offline = false
tickTimer(30)
assert(#timers == 0 and writes == 2)
local loaded, p = restarted.load(-1)
assert(loaded.ok and p and p.level == 2 and p.xp == 8 and p.gold == 40)

-- A second join during a yielding scan requires exactly one follow-up.
local calls = 0
local overlapping = Recovery.new(function(uid: number): DataService.Result
    if uid == 1 then
        calls += 1
        if calls == 1 then coroutine.yield() end
    end
    return { ok = true }
end, schedule, report)
assert(overlapping.request(1))
local suspended = coroutine.create(function() tickTimer(0) end)
assert(coroutine.resume(suspended))
assert(coroutine.status(suspended) == "suspended")
for _ = 1, 2 do assert(overlapping.request(1)) end
assert(overlapping.request(2))
tickTimer(0)
assert(#timers == 0)
assert(coroutine.resume(suspended))
tickTimer(0)
assert(calls == 2 and #timers == 0)

local tries = 0
local transient = Recovery.new(function(_: number): DataService.Result
    tries += 1
    if tries == 1 then error("backend threw") end
    return { ok = false, reason = "Conflict" }
end, schedule, report, function() return 1 end)
assert(transient.request(3))
tickTimer(0)
tickTimer(1)
assert(reports[#reports] == "Conflict")
transient.stop()
tickTimer(2)
assert(tries == 2 and not transient.request(3) and #timers == 0)
local invalid = Recovery.new(function(_: number): DataService.Result
    return { ok = false, reason = "Invalid" }
end, schedule, report)
assert(invalid.request(4))
tickTimer(0)
assert(#timers == 0 and reports[#reports] == "Invalid")
local broken = Recovery.new(restarted.resume, function() error("no timer") end, report)
for _ = 1, 2 do assert(not broken.request(5)) end
assert(reports[#reports] == "ScheduleFailed")
-- Shutdown while storage is yielding must not resurrect a discarded job.
local stopping = Recovery.new(function(_: number): DataService.Result
    coroutine.yield()
    return { ok = false, reason = "Unavailable" }
end, schedule, report)
assert(stopping.request(6))
local inFlight = coroutine.create(function() tickTimer(0) end)
assert(coroutine.resume(inFlight))
assert(coroutine.status(inFlight) == "suspended")
stopping.stop()
assert(coroutine.resume(inFlight))
assert(coroutine.status(inFlight) == "dead" and #timers == 0)

-- Bad schema must not consume a request every 30 seconds indefinitely.
disk["profile/7"] = {schema = 99}
assert(worker.request(7))
tickTimer(0)
assert(#timers == 0 and reports[#reports] == "Invalid", "corrupt record retried")
assert(disk["profile/7"].schema == 99)

-- Reject inline timers before they can recurse through a failing scan.
local inlineCalls = 0
local inline = Recovery.new(function(): DataService.Result
    inlineCalls += 1
    return {ok = true}
end, function(_: number, run: () -> ()) run() end, report)
assert(not inline.request(8) and inlineCalls == 0)
assert(reports[#reports] == "ScheduleFailed")

-- Four paused scans fill the shared pool. The fifth retains its job without
-- touching storage. A rejoin doesn't reset its timer.
local started = 0
local pool = Recovery.new(function(uid: number): DataService.Result
    started += 1
    if uid < 15 then coroutine.yield() end
    return {ok = true}
end, schedule, report, function() return 0 end)
local threads: {thread} = {}
for uid = 11, 14 do
    assert(pool.request(uid))
    local scan = coroutine.create(function() tickTimer(0) end)
    table.insert(threads, scan)
    assert(coroutine.resume(scan))
end
assert(pool.request(15))
tickTimer(0)
assert(started == 4 and pool.request(15) and #timers == 1)
for _, t in threads do assert(coroutine.resume(t)) end
tickTimer(0.75)
assert(started == 5 and #timers == 0)
print("Reward recovery scheduler checks passed")
