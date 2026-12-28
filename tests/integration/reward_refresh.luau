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
    local runtime = require("../../Data/RewardRuntime").new(journal, function(_, job)
        table.insert(timers, job)
    end, publish, function(_, reason) error(reason) end)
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
    assert(runtime.join(one) and runtime.join(two))
    drain()
    local net = root.Network
    local snapshots, runs = net.StateChanged.messages, net.RunChanged.messages
    net.ChoosePower.OnServerEvent.fire(one, {powerId = "Flame"})
    net.StartRun.OnServerEvent.fire(one, {modeId = "Solo"})
    hooks.onCleared(runs[1].value.encounterId)
    heartbeat.fire()
    assert(writes == 1 and runs[#runs].value.phase == "Securing")
    assert(publish(one) == false)
    -- Do not drain B01's refresh queue until the old session has gone.
    now += 10.1
    heartbeat.fire()
    assert(runs[#runs].value.phase == "Returned" and writes == 2)
    players.PlayerRemoving.fire(one)
    one.Parent = nil
    local replacement = player()
    replacement.UserId = one.UserId
    replacement.Character.IsDescendantOf = function() return true end
    replacement.Character.PivotTo = function() end
    track(replacement)
    players.GetPlayers = function() return {replacement, two} end
    players.PlayerAdded.fire(replacement)
    assert(runtime.join(replacement))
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
    runtime.stop()
    session.disconnectNetwork()
    print("Delayed B01 refresh passed after Returned and same-owner reconnect without RequestSnapshot")
    return
end
