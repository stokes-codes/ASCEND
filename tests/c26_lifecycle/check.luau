--!strict
-- Offline acceptance model. No DataStore, balances, remotes or production grants.
local catalog = require("../solo/Catalog")
local trace = require("../solo/Trace")

local model = require("./Model")(function(floor: number): boolean
    return catalog.floors[floor].temporaryBoss == true
end)
local start, detach, key = model.start, model.detach, model.key
local resolve, reconcile, acknowledge = model.resolve, model.reconcile, model.acknowledge
local sessions, records, events = model.sessions, model.records, model.events

local function win(s: typeof(start(0)))
    local id = key(s)
    local before = model.writes()
    assert(resolve(s, id, true))
    assert(not resolve(s, id, false) and not acknowledge(s, id))
    assert(not reconcile(s.owner+1, id, false))
    assert(not reconcile(s.owner, id, true))
    assert(reconcile(s.owner, id, false) and model.writes() == before + 1)
    assert(acknowledge(s, id))
    assert(not acknowledge(s, id) and not resolve(s, id, true))
end

for loss = 1, #catalog.floors do
    local first = start(10)
    for _ = 1, loss-1 do win(first) end
    local stale = key(first)
    assert(resolve(first, stale, false) and not records[stale])
    local retry = start(10)
    assert(not resolve(first, stale, true) and not resolve(retry, stale, true))
    for _ = 1, #catalog.floors do win(retry) end
    assert(not retry.live)
end
trace(events)
assert(model.writes() == 35) -- 10 retained pre-defeat clears plus 25 successful retry floors

-- Disconnect traces are intentionally incomplete and are outside Trace's grammar.
table.clear(events)
for _, afterCommit in {false, true} do
    for floor = 1, #catalog.floors do
        local old = start(20)
        for _ = 1, floor-1 do win(old) end
        local id = key(old)
        local before = model.writes()
        assert(resolve(old, id, true))
        if afterCommit then assert(not reconcile(old.owner, id, true)) end
        detach(old)
        if not afterCommit then assert(not pcall(start, old.owner)) end
        -- Rediscover by owner without a retained session or client-supplied encounter ID.
        local found = 0
        for savedId, record in records do
            if record.owner == old.owner and not record.confirmed then
                found += 1
                assert(reconcile(old.owner, savedId, false))
            end
        end
        assert(found == (if afterCommit then 0 else 1))
        assert(reconcile(old.owner, id, false) and model.writes() == before + 1)
        local fresh = start(old.owner)
        assert(fresh.floor == 1 and not acknowledge(old, id) and not resolve(fresh, id, true))
        detach(old)
        assert(resolve(fresh, key(fresh), false))
    end
end

local abandoned = start(30)
local stale = key(abandoned)
detach(abandoned)
local fresh = start(30)
assert(not resolve(abandoned, stale, true) and not records[stale])
assert(not reconcile(30, stale, false) and fresh.floor == 1)
assert(model.writes() == 65)

-- Keep a second owner mid-receipt while the first disconnects and rejoins.
local pairedStart = model.writes()
local cases = 0
for _, afterCommit in {false, true} do
    for left = 1, #catalog.floors do
        for right = 1, #catalog.floors do
            local old, peer = start(41), start(42)
            for _ = 2, left do win(old) end
            for _ = 2, right do win(peer) end
            local x, y = key(old), key(peer)
            local before = model.writes()
            assert(resolve(old, x, true) and resolve(peer, y, true))
            assert(not reconcile(peer.owner, x, false) and not reconcile(old.owner, y, false))
            assert(not records[x].confirmed and not records[y].confirmed)
            if afterCommit then assert(not reconcile(old.owner, x, true)) end
            -- A lost connection may still own its session until removal arrives.
            local eventCount = #events
            assert(not pcall(start, old.owner), "accepted overlapping session")
            assert(#events == eventCount and sessions[old.owner] == old and old.live)
            assert(old.pending == x and records[x].confirmed == afterCommit)
            assert(model.writes() == before + (if afterCommit then 1 else 0))
            detach(old)
            if not afterCommit then assert(not pcall(start, old.owner)) end
            assert(reconcile(old.owner, x, false))
            local replacement = start(old.owner)
            assert(not acknowledge(old, x) and not acknowledge(peer, x) and not acknowledge(replacement, x))
            detach(old)
            assert(sessions[old.owner] == replacement and replacement.floor == 1)
            assert(peer.live and peer.pending == y and peer.floor == right and not records[y].confirmed)
            assert(reconcile(peer.owner, y, false) and acknowledge(peer, y))
            assert(model.writes() == before + 2 and not acknowledge(peer, y))
            assert(if catalog.floors[right].temporaryBoss then not peer.live else peer.live and peer.floor == right + 1)
            detach(peer)
            detach(replacement)
            cases += 1
        end
    end
end
assert(cases == 50 and model.writes() - pairedStart == 300)
print("C26 passed five defeat/retry pairs, ten disconnect windows and 50 paired cases (365 fake settlements)")
