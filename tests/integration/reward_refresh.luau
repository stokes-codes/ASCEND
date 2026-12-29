-- Inserted by check_wiring.py --reward-refresh inside the fake Roblox server.
-- The normal in-memory fixture remains independent of the optional B01 draft.
do
    local disk, timers, writes = {}, {}, 0
    local journal = require("../../Data/RewardJournal").new(function(key, edit)
        local value = edit(disk[key])
        if value then
            disk[key] = value
            writes += 1
            if writes == 1 then error("lost admission reply") end
        end
        return value
    end, nil, function(key) return disk[key] end)
    local publishProfile
    local function publish(who)
        if not publishProfile then return false end
        return publishProfile(who)
    end
    assert(publish(one) == false)
    local rejectSchedule, failures, unexpected = true, 0, {}
    -- Proposed composition for #45. Only ScheduleFailed needs an external
    -- wakeup. An ordinary storage retry already belongs to RewardRecovery.
    local owners, pending = {}, {}
    local runtime = require("../../Data/RewardRuntime").new(journal, function(_, job)
        table.insert(timers, job)
        -- Even a retained callback must be inert after the scheduler rejects it.
        if rejectSchedule then error("scheduler unavailable") end
    end, publish, function(uid, reason)
        if reason == "ScheduleFailed" then
            failures += 1
            local owner = owners[uid]
            if owner and not pending[uid] then
                pending[uid] = { owner = owner, due = now + 1, delay = 1 }
            end
        else
            table.insert(unexpected, reason)
        end
    end)
    local function join(who)
        local uid = who.UserId
        owners[uid], pending[uid] = who, nil
        return runtime.join(who)
    end
    local leaving = players.PlayerRemoving:Connect(function(who)
        local uid = who.UserId
        if owners[uid] == who then
            owners[uid], pending[uid] = nil, nil
        end
        runtime.leave(who)
    end)
    local retry = heartbeat:Connect(function()
        for uid, job in pending do
            if now < job.due then continue end
            if owners[uid] ~= job.owner or runtime.service.GetProfile(job.owner) then
                pending[uid] = nil
                continue
            end
            -- Keep the reservation through synchronous ScheduleFailed reports.
            job.delay = math.min(30, job.delay * 2)
            job.due = now + job.delay
            if runtime.recover(uid) and pending[uid] == job then
                pending[uid] = nil
            end
        end
    end)
    local function drain()
        for _ = 1, 20 do
            if #timers == 0 then return end
            table.remove(timers, 1)()
        end
        error("refresh did not quiesce")
    end
    local session = loadSession().create({
        data = runtime.service,
        progression = require("../../Progression/ProgressionService").new(journal.applyGrant),
        commitEncounterRewards = runtime.grantEncounterRewards,
    })
    publishProfile = assert(session.publishProfile, "missing session refresh callback")
    Lifecycle.boot(session.components)
    -- Retire a rejected join before its deadline. A same-ID replacement
    -- must not inherit that timer or receive a second profile publication.
    local departing = player()
    departing.UserId = one.UserId
    assert(not join(departing) and pending[one.UserId])
    players.PlayerRemoving.fire(departing)
    assert(not next(pending))
    assert(not join(one) and failures == 2)
    drain()
    heartbeat.fire()
    assert(failures == 2 and #timers == 0)
    now += 1
    heartbeat.fire()
    assert(failures == 3 and #timers == 1)
    rejectSchedule = false
    assert(join(two))
    drain()
    assert(runtime.service.GetProfile(one) == nil and runtime.service.GetProfile(two))
    assert(#root.Network.StateChanged.messages == 1 and root.Network.StateChanged.messages[1].owner == two)
    -- No new grant, request, rejoin or manual scan can rescue this idle owner.
    now += 1.9
    heartbeat.fire()
    assert(#timers == 0)
    now += 0.2
    heartbeat.fire()
    heartbeat.fire()
    assert(#timers == 1 and not next(pending))
    drain()
    assert(runtime.service.GetProfile(one) and writes == 0)
    local net = root.Network
    local snapshots, runs = net.StateChanged.messages, net.RunChanged.messages
    net.ChoosePower.OnServerEvent.fire(one, {powerId = "Flame"})
    net.StartRun.OnServerEvent.fire(one, {modeId = "Solo"})
    local originalId = runs[1].value.encounterId
    hooks.onCleared(originalId)
    heartbeat.fire()
    assert(writes == 1 and runs[#runs].value.phase == "Securing")
    assert(publish(one) == false)
    -- Do not drain B01's refresh queue until the old session has gone.
    now += 10.1
    heartbeat.fire()
    assert(runs[#runs].value.phase == "Returned" and writes == 2)
    local receipt = disk["profile/101"].encounters[originalId]
    assert(receipt.xpDone and receipt.goldDone)
    players.PlayerRemoving.fire(one)
    one.Parent = nil
    local replacement = player()
    replacement.UserId = one.UserId
    replacement.Character.IsDescendantOf = function() return true end
    replacement.Character.PivotTo = function() end
    track(replacement)
    players.GetPlayers = function() return {replacement, two} end
    players.PlayerAdded.fire(replacement)
    assert(join(replacement))
    runtime.leave(one)
    deferred[#deferred]()
    assert(publish(one) == false and publish(replacement) == false)
    local before = #snapshots
    drain()
    assert(#snapshots == before + 1 and writes == 2)
    local paid = snapshots[#snapshots]
    assert(paid.owner == replacement and paid.value.gold == 40 and paid.value.level == 2 and paid.value.xp == 8)
    for i = 1, before do assert(snapshots[i].value.gold == 0) end
    assert(runtime.service.GetProfile(two).gold == 0 and runtime.service.GetProfile(one) == nil)
    assert(runs[#runs].value.phase == "Returned")
    drain()
    now += 31
    heartbeat.fire()
    assert(#timers == 0 and writes == 2 and #snapshots == before + 1)
    retry:Disconnect()
    leaving:Disconnect()
    assert(failures == 3 and #unexpected == 0, table.concat(unexpected, ", "))
    runtime.stop()
    session.disconnectNetwork()
    print("Idle join recovery passed after two schedule rejections and cancelled stale owner retry")
    print("Delayed B01 refresh passed after Returned and same-owner reconnect without RequestSnapshot")
    return
end
