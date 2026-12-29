--!strict
-- Optional B01 overlay. Only the hand-driven test server opts in to five floors.
local harness = require("../tower_service")
local Journal = require("../../src/server/Data/RewardJournal")

for _, delay in { 0, 6, 10, 11 } do
    local t = harness.tower({ lastFloor = 5, gate = "Through" })
    t.player.UserId = 101
    local disk: {[string]: any} = {}
    local writes = 0
    local journal = Journal.new(function(key, edit)
        local value = edit(disk[key])
        if value then
            disk[key] = value
            writes += 1
            if writes == 1 then coroutine.yield() end
        end
        return value
    end)
    t.onGrant = function()
        local grant = t.grants[#t.grants]
        t.grantResult = journal.grantEncounterRewards(grant.player, grant.id, grant.xp, grant.gold)
    end
    t.begin()
    for floor = 1, 5 do
        local fight = harness.last(t)
        assert(fight.floor == floor and fight.phase == "Combat")
        t.service.OnEncounterCleared(fight.encounterId)
        assert(harness.last(t).phase == "Securing")
        if floor == 1 then
            local worker = coroutine.create(t.service.Step)
            assert(coroutine.resume(worker))
            assert(coroutine.status(worker) == "suspended")
            t.now += delay
            t.service.Step()
            assert(t.count("gate") == 0)
            assert(coroutine.resume(worker))
            assert(coroutine.status(worker) == "dead")
        else
            t.service.Step()
        end
        local receipt = disk["profile/101"].encounters[fight.encounterId]
        assert(receipt.xpDone and receipt.goldDone and writes == floor * 2)
        local result = harness.last(t)
        if delay >= 10 then
            assert(result.phase == "Returned" and #t.returned == 1 and t.count("gate") == 0)
            break
        end
        assert(result.phase == "Cleared")
        if floor == 5 then
            assert(result.returnsAt == t.now + 5)
            assert(t.service.SkipReturn(t.player, fight.runId).ok)
            assert(#t.returned == 1 and t.count("gate") == 4)
        else
            assert(result.returnsAt == nil and not t.service.SkipReturn(t.player, fight.runId).ok)
            t.play(t.now + 3.95)
            assert(t.count("gate") == floor - 1)
            -- Slow frames and duplicate steps must not repeat a transfer.
            for frame = 1, 4 do
                t.now += 0.469
                t.service.Step()
                t.service.Step()
                assert(t.count("gate") == floor and #t.grants == floor)
                assert(harness.last(t).floor == (if frame < 4 then floor else floor + 1))
            end
        end
    end
    print("Five-floor settlement passed", delay, writes)
end
