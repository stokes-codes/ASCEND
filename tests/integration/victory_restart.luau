--!strict
-- Optional combined checkout only. See docs/TASKS.md for B01 prerequisites.
local harness = require("../tower_service")
local tower, equal, last = harness.tower, harness.equal, harness.last
local Journal = require("../../src/server/Data/RewardJournal")
local Runtime = require("../../src/server/Data/RewardRuntime")
local Progression = require("../../src/server/Progression/ProgressionService")
for _, fault in {"pre", "admitted", "partial", "lost"} do
    local disk: {[string]: any} = {}
    local writes = 0
    local function boot(crash: boolean)
        local t = tower()
        local timers: {() -> ()} = {}
        local owners: {any} = {}
        t.player.UserId = 101
        local journal = Journal.new(function(key, edit)
            if crash and fault == "pre" then error("before admission") end
            local nextValue = edit(disk[key])
            if nextValue then
                writes += 1
                disk[key] = nextValue
                if crash and writes == (if fault == "lost" then 2 else 1) then error("lost reply") end
            end
            return nextValue
        end, nil, function(key) return disk[key] end)
        local runtime = Runtime.new(journal, function(_, job) table.insert(timers, job) end,
            function(player)
                table.insert(owners, player)
                return true
            end,
            function(_, why) error(why) end)
        t.onGrant = function()
            local request = t.grants[#t.grants]
            t.grantResult = runtime.grantEncounterRewards(request.player, request.id, request.xp, request.gold)
        end
        local function drain()
            for i = 1, 20 do
                if #timers == 0 then return end
                local job = assert(table.remove(timers, 1))
                job()
            end
            error("recovery did not quiesce")
        end
        assert(runtime.join(t.player))
        drain()
        equal(#owners, 1)
        equal(owners[1], t.player)
        return t, runtime, journal, drain, owners
    end
    local function loseProcess()
        local t, _, journal = boot(true)
        local id = t.begin()
        t.service.OnEncounterCleared(id)
        t.service.Step()
        equal(last(t).phase, "Securing")
        equal(last(t).returnsAt, nil)
        if fault == "partial" then
            assert(Progression.new(journal.applyGrant).GrantExperience(t.player, 48, id).ok)
        end
        if fault == "pre" then equal(disk["profile/101"], nil)
        else
            local e = disk["profile/101"].encounters[id]
            equal(e.xpDone, fault == "partial" or fault == "lost")
            equal(e.goldDone, fault == "lost")
        end
        -- Abandon the Tower, pending callbacks and runtime without graceful shutdown.
        return id
    end
    local old = loseProcess()
    local paid = fault ~= "pre"
    for cycle = 1, 2 do
        local t, runtime, _, drain, owners = boot(false)
        t.ids = cycle
        local current = t.begin()
        assert(current ~= old)
        local function check(player: any)
            local p = assert(runtime.service.GetProfile(player))
            equal(p.level, if paid then 2 else 1)
            equal(p.xp, if paid then 8 else 0)
            equal(p.gold, if paid then 40 else 0)
        end
        check(t.player)
        local replacement = {UserId = 101}
        assert(runtime.recover(101))
        assert(runtime.join(replacement))
        runtime.leave(t.player)
        drain()
        equal(runtime.service.GetProfile(t.player), nil)
        check(replacement)
        for i = 2, #owners do equal(owners[i], replacement) end
        assert(#owners >= 2)
        t.play(112)
        equal(last(t).phase, "Combat")
        equal(last(t).encounterId, current)
        equal(#t.sent, 1)
        equal(#t.grants, 0)
        if paid then
            local e = disk["profile/101"].encounters[old]
            assert(e.xpDone and e.goldDone)
        end
        runtime.stop()
    end
    equal(writes, if fault == "pre" then 0 elseif fault == "partial" then 3 else 2)
    print("Restart passed", fault, writes)
end
