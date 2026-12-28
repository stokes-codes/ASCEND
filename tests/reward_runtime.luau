--!strict
local DataService = require("../src/server/Data/DataService")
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
assert(reports[#reports] == "PublishFailed" and writes == 4 and #timers == 1)
local beforeHudRetry = reads
tick()
assert(reads == beforeHudRetry and writes == 4 and #timers == 0)
assert(reports[#reports] == "PublishRetryFailed")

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

-- Delay a completed read after the journal releases its per-user lock.
-- Another settlement can then invalidate the snapshot before it is cached.
local delayRead = true
local forceConflict = false
local lastDelay = -1
local beforeReports = #reports
local delayed = Runtime.new({
    load = function(uid: number): (DataService.Result, DataService.Profile?)
        if forceConflict then return {ok = false, reason = "Conflict"}, nil end
        local answer, snapshot = journal.load(uid)
        if delayRead then coroutine.yield() end
        return answer, snapshot
    end,
    resume = journal.resume,
    grantEncounterRewards = journal.grantEncounterRewards,
}, function(seconds: number, run: () -> ())
    lastDelay = seconds
    table.insert(timers, run)
end, function(player: any)
    table.insert(published, player)
    return true
end, function(_: number, reason: string) table.insert(reports, reason) end)
local function pauseRead(): thread
    delayRead = true
    local taskThread = coroutine.create(tick)
    assert(coroutine.resume(taskThread))
    assert(coroutine.status(taskThread) == "suspended")
    delayRead = false
    return taskThread
end
local function finishRead(t: thread)
    assert(coroutine.resume(t))
    assert(coroutine.status(t) == "dead")
end
local old, new = {UserId = 3}, {UserId = 3}
assert(delayed.join(old))
local firstRead = pauseRead()
assert(delayed.grantEncounterRewards(old, "a", 48, 40).ok)
finishRead(firstRead)
assert(#published == 3 and delayed.service.GetProfile(old) == nil)
assert(#timers == 1 and lastDelay == 0, "stale refresh delayed a queued rescan")
tick()
local fresh = delayed.service.GetProfile(old)
assert(fresh and fresh.gold == 40 and published[4] == old)

assert(delayed.grantEncounterRewards(old, "b", 48, 40).ok)
local secondRead = pauseRead()
delayed.leave(old)
assert(delayed.join(new))
finishRead(secondRead)
assert(#published == 4 and #timers == 1 and lastDelay == 0)
tick()
local nextProfile = delayed.service.GetProfile(new)
assert(nextProfile and nextProfile.gold == 80 and published[5] == new)

assert(delayed.grantEncounterRewards(new, "c", 48, 40).ok)
local thirdRead = pauseRead()
delayed.leave(new)
finishRead(thirdRead)
assert(#timers == 0 and #published == 5 and #reports == beforeReports)
assert(delayed.service.GetProfile(new) == nil and writes == 12)
-- Genuine contention without a newer request must retain normal backoff.
forceConflict = true
assert(delayed.join(new))
tick()
assert(#timers == 1 and lastDelay >= 0.75 and lastDelay <= 1)
assert(reports[#reports] == "Conflict" and #published == 5)
forceConflict = false
tick()
assert(#timers == 0 and published[6] == new and writes == 12)
delayed.leave(nil)
delayed.stop()

-- Two joins behind four suspended explicit recoveries. Model callback ordering,
-- not Studio timing. Reconnect the first user before its reserved slot runs.
local firstJoin, secondJoin, rejoin = {UserId = 41}, {UserId = 42}, {UserId = 41}
assert(journal.enqueue(41, "pending", 48, 40).ok)
assert(journal.enqueue(42, "pending", 10, 5).ok)
local priorWrites, priorReports = writes, #reports
local delivered: {any} = {}
local occupied: {thread} = {}
local saturated = Runtime.new({
    resume = function(uid: number): DataService.Result
        if uid >= 100 then coroutine.yield() end
        return journal.resume(uid)
    end,
    load = journal.load,
    grantEncounterRewards = journal.grantEncounterRewards,
}, function(_, run) table.insert(timers, run) end, function(player)
    table.insert(delivered, player)
    return true
end, function(_, reason) table.insert(reports, reason) end)
local view = saturated.service.GetProfile
for uid = 100, 103 do
    assert(saturated.recover(uid))
    local blocked = coroutine.create(tick)
    assert(coroutine.resume(blocked) and coroutine.status(blocked) == "suspended")
    table.insert(occupied, blocked)
end
assert(saturated.join(firstJoin) and saturated.join(secondJoin))
local staleTimer = timers[1]
tick()
tick()
assert(#timers == 0 and #delivered == 0 and writes == priorWrites)
assert(view(firstJoin) == nil and view(secondJoin) == nil)
finishRead(occupied[1])
local reserved = timers[1]
saturated.leave(firstJoin)
assert(saturated.join(rejoin))
saturated.leave(firstJoin)
staleTimer()
assert(#timers == 1 and view(rejoin) == nil)
finishRead(occupied[2])
assert(#timers == 2)
-- Run the second reservation first. A stalled peer cannot receive its data.
local secondSlot = table.remove(timers, 2)
assert(secondSlot)
secondSlot()
local secondView = view(secondJoin)
assert(secondView and secondView.gold == 5 and secondView.xp == 10)
assert(view(rejoin) == nil and #delivered == 1 and delivered[1] == secondJoin)
tick()
reserved()
secondSlot()
local firstView = view(rejoin)
assert(firstView and firstView.gold == 40 and firstView.level == 2 and firstView.xp == 8)
assert(view(firstJoin) == nil and #delivered == 2 and delivered[2] == rejoin)
finishRead(occupied[3])
finishRead(occupied[4])
assert(#timers == 0 and #reports == priorReports and writes == priorWrites + 2)
-- Discovery alone must leave room for two unrelated joins even if both
-- background reads stall. A join on an in-flight key must share its scan.
table.clear(delivered)
local blockedScans: {thread} = {}
for uid = 104, 105 do
    assert(saturated.admitOffline(uid))
    local scan = coroutine.create(tick)
    assert(coroutine.resume(scan) and coroutine.status(scan) == "suspended")
    table.insert(blockedScans, scan)
end
assert(not saturated.admitOffline(106))
local waitingPlayer = {UserId = 104}
assert(saturated.join(waitingPlayer) and #timers == 0)
local left, right = {UserId = 43}, {UserId = 44}
assert(saturated.join(left) and saturated.join(right))
tick()
tick()
assert(delivered[1] == left and delivered[2] == right)
assert(view(left) and view(right) and not view(waitingPlayer))
finishRead(blockedScans[1])
assert(#timers == 1 and #delivered == 2)
local followup = coroutine.create(tick)
assert(coroutine.resume(followup) and coroutine.status(followup) == "suspended")
finishRead(followup)
assert(delivered[3] == waitingPlayer and view(waitingPlayer))
finishRead(blockedScans[2])
assert(#timers == 0 and #delivered == 3 and writes == priorWrites + 2)
saturated.stop()
-- A join can inherit a longer retry delay than the client's initial
-- request window. Profile readiness must publish without another request.
local latePlayer = {UserId = 71}
assert(journal.enqueue(71, "late", 48, 40).ok)
local beforeLate = writes
local delay, pushes = 0, 0
local late = Runtime.new(journal, function(seconds, run)
    delay = seconds
    table.insert(timers, run)
end, function(recipient)
    assert(recipient == latePlayer)
    pushes += 1
    return true
end, function(_, reason) table.insert(reports, reason) end)
offline = true
assert(late.admitOffline(71))
for _ = 1, 6 do tick() end
assert(delay >= 22.5 and delay <= 30 and #timers == 1)
local sleeping = timers[1]
assert(late.join(latePlayer) and #timers == 1 and timers[1] == sleeping)
assert(not late.service.GetProfile(latePlayer) and pushes == 0)
offline = false
tick()
assert(pushes == 1 and writes == beforeLate + 1)
-- Deliberately re-fire the consumed timer. The initial tick already published.
sleeping()
local recovered = late.service.GetProfile(latePlayer)
assert(recovered and recovered.gold == 40 and recovered.xp == 8 and recovered.level == 2)
assert(writes == beforeLate + 1 and pushes == 1 and #timers == 0)
late.stop()

-- Explicit publication rejection after polling stops. Retry only the push.
-- Success at this boundary does not prove delivery over the network.
local reject, schedulerDown = true, false
local pausePush = false
local recipients: {any} = {}
local outbound = Runtime.new(journal, function(_, run)
    table.insert(timers, run)
    if schedulerDown then error("timer failed after registration") end
end, function(recipient)
    if pausePush then
        coroutine.yield()
        return false
    end
    if reject then return false end
    table.insert(recipients, recipient)
    return true
end, function(_, reason) table.insert(reports, reason) end)
assert(outbound.join(latePlayer))
tick()
assert(#timers == 1 and #recipients == 0 and outbound.service.GetProfile(latePlayer))
local retryPush = timers[1]
local priorReads = reads
reject = false
tick()
retryPush()
assert(#recipients == 1 and recipients[1] == latePlayer and reads == priorReads)
assert(#timers == 0 and writes == beforeLate + 1)
-- A rejected push cannot target a replacement player or revive an old view.
reject = true
assert(outbound.recover(71))
tick()
assert(#timers == 1)
outbound.leave(latePlayer)
local successor = {UserId = 71}
assert(outbound.join(successor))
reject = false
tick()
assert(#recipients == 1)
tick()
assert(#recipients == 2 and recipients[2] == successor and #timers == 0)
assert(writes == beforeLate + 1)
-- A timer retained by a throwing scheduler has no authority to publish.
reject = true
assert(outbound.recover(71))
schedulerDown = true
tick()
assert(reports[#reports] == "PublishScheduleFailed" and #timers == 1)
schedulerDown, reject = false, false
tick()
assert(#recipients == 2 and #timers == 0)
-- A newer refresh supersedes a yielded publisher for the same session.
pausePush = true
assert(outbound.recover(71))
local stalePush = coroutine.create(tick)
assert(coroutine.resume(stalePush) and coroutine.status(stalePush) == "suspended")
local priorFailures = #reports
assert(outbound.recover(71))
pausePush = false
finishRead(stalePush)
assert(#reports == priorFailures and #timers == 1)
tick()
assert(#recipients == 3 and recipients[3] == successor and #timers == 0)
reject = true
assert(outbound.recover(71))
tick()
outbound.stop()
reject = false
tick()
assert(#recipients == 3 and #timers == 0 and writes == beforeLate + 1)
-- A synchronous scheduler must not recurse into the rejected publication.
local inlineCalls = 0
local inlineRuntime = Runtime.new(journal, function(seconds, run)
    if seconds == 0 then table.insert(timers, run) else run() end
end, function(_)
    inlineCalls += 1
    return false
end, function(_, reason) table.insert(reports, reason) end)
assert(inlineRuntime.join(successor))
tick()
assert(inlineCalls == 1 and #timers == 0 and reports[#reports] == "PublishScheduleFailed")
inlineRuntime.stop()
-- A failed join timer or failed retry timer must not turn the next
-- successful grant into a refresh-only pass while older debt is pending.
for uid = 95, 97 do
    local joining = {UserId = uid}
    assert(journal.enqueue(uid, "prior", 48, 40).ok)
    local failSchedule = uid == 95
    local failures, sent = 0, 0
    local interrupted = Runtime.new(journal, function(_, run)
        if failSchedule then error("scheduler rejected callback") end
        table.insert(timers, run)
    end, function(recipient)
        if recipient == joining then sent += 1 end
        return true
    end, function(_, reason)
        if reason == "ScheduleFailed" then failures += 1 end
    end)
    if uid == 95 then
        assert(not interrupted.join(joining))
    else
        assert(interrupted.join(joining))
        offline, failSchedule = true, true
        tick()
        offline = false
    end
    assert(failures == 1 and #timers == 0 and sent == 0)
    failSchedule = uid == 97
    local baseline = writes
    assert(interrupted.grantEncounterRewards(joining, "next", 48, 40).ok)
    if uid == 97 then
        -- Registration fails again after the new payment commits. Even a
        -- duplicate grant must re-arm the missed scan without paying twice.
        assert(failures == 2 and sent == 0 and #timers == 0)
        assert(writes == baseline + 2 and disk["profile/97"].profile.gold == 40)
        failSchedule = false
        local duplicate = interrupted.grantEncounterRewards(joining, "next", 48, 40)
        assert(not duplicate.ok and duplicate.reason == "Duplicate")
        assert(writes == baseline + 2 and #timers == 1)
    end
    tick()
    local settled = interrupted.service.GetProfile(joining)
    assert(settled and settled.gold == 80 and settled.level == 3 and settled.xp == 1)
    assert(writes == baseline + 3 and sent == 1 and #timers == 0)
    assert(interrupted.recover(uid))
    tick()
    assert(writes == baseline + 3 and #timers == 0)
    interrupted.stop()
end
-- A live offline retry keeps its place. A rejected timer or stopped
-- worker releases the hint even when the last write returns after stop.
for _, mode in {"leave", "reject", "stop", "yield"} do
    local uid = 123
    local player = {UserId=uid}
    local record: any = {schema=1, profile={version=1,level=1,xp=0,gold=0}, encounters={}}
    for i = 1, 5 do
        record.encounters[tostring(i)] = {xp=1,gold=1,xpDone=false,goldDone=false}
    end
    local attempts: {string} = {}
    local outage = Journal.new(function(_, edit)
        local candidate = assert(edit(record))
        for id, receipt in candidate.encounters do
            if receipt.goldDone then table.insert(attempts, id) end
        end
        if mode == "yield" and #attempts == 4 then coroutine.yield() end
        error("write failed")
    end, nil, function() return record end)
    local worker = Runtime.new(outage, function(delay, run)
        if mode == "reject" and delay > 0 then error("retry rejected") end
        table.insert(timers, run)
    end, function() error("unexpected publish") end, function() end)
    assert(worker.join(player))
    local thread = coroutine.create(tick)
    assert(coroutine.resume(thread))
    assert(table.concat(attempts) == "1234")
    worker.leave(player)
    if mode == "leave" then
        tick()
        assert(attempts[5] == "5")
    elseif mode == "reject" then
        assert(#timers == 0)
    end
    worker.stop()
    if mode == "yield" then assert(coroutine.resume(thread)) end
    assert(coroutine.status(thread) == "dead")
    while #timers > 0 do tick() end
    local count = #attempts
    assert(not outage.resume(uid).ok)
    assert(attempts[count+1] == "1", mode)
end
print("Reward runtime checks passed")
