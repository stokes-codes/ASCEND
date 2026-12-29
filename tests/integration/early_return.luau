--!strict
-- Requires the optional #45 Reward modules in a disposable checkout.
local h = require("../tower_service")
local Journal = require("../../src/server/Data/RewardJournal")

local function check(delay: number, fault: string, resumeFirst: boolean)
    local t = h.tower({ lastFloor = 5 })
    t.player.UserId = 101
    local disk: {[string]: any} = {}
    local writes = 0
    local journal = Journal.new(function(key, edit)
        local value = edit(disk[key])
        if value then
            disk[key] = value
            writes += 1
            if writes == 1 then coroutine.yield() end
            if (fault == "admission" and writes == 1) or (fault == "settlement" and writes == 2) then
                error("lost write acknowledgement")
            end
        end
        return value
    end)
    t.onGrant = function()
        local g = t.grants[#t.grants]
        t.grantResult = journal.grantEncounterRewards(g.player, g.id, g.xp, g.gold)
    end
    local key = t.begin()
    t.service.OnEncounterCleared(key)
    local worker = coroutine.create(t.service.Step)
    assert(coroutine.resume(worker) and coroutine.status(worker) == "suspended")
    t.play(t.now + delay)
    assert(h.last(t).phase == "Securing")
    t.deadEncounter = key
    if resumeFirst then assert(coroutine.resume(worker)) end
    t.service.Step()
    assert(h.last(t).phase == "Returned" and #t.returned == 1)
    local fresh = t.begin()
    if not resumeFirst then assert(coroutine.resume(worker)) end
    assert(coroutine.status(worker) == "dead")
    t.play(t.now + 20)
    assert(h.last(t).encounterId == fresh and h.last(t).phase == "Combat")
    assert(#t.returned == 1 and t.count("gate") == 0 and t.count("spawn") == 1)
    for _, snapshot in t.sent do assert(snapshot.phase ~= "Cleared") end
    local receipt = disk["profile/101"].encounters[key]
    assert(receipt.goldDone and receipt.xpDone and writes == 2)
    local replay = journal.grantEncounterRewards(t.player, key, t.grants[1].xp, t.grants[1].gold)
    assert(not replay.ok and replay.reason == "Duplicate" and writes == 2)
end

for _, fault in { "none", "admission", "settlement" } do
    for _, delay in { 0, 2, 9.9 } do
        check(delay, fault, true)
        check(delay, fault, false)
    end
end
print("Early return during settlement passed (18)")
