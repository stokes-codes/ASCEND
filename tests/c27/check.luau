--!strict
local catalog = require("../solo/Catalog")
local trace = require("../solo/Trace")
local arena = require("../../src/server/Art/Layout").arena
local build = require("./Rooms")
local rooms = build(arena)
local new = require("./Rehearsal")
local inReach = require("./Reach")
local function probe(radius: number, samples: {number}, expected: boolean, waits: number)
    local n = 0
    local function sample(): number? return samples[n+1] end
    assert(inReach(radius, sample, function() n += 1 end) == expected and n == waits)
end
probe(4, {6.1,5.2,4}, true, 2)
probe(4, {5.2}, false, 1) -- reset or another trigger consumed the marker
probe(4, {7,7,7,7,7,7,7}, false, 6)
probe(4, {7.01,3}, false, 0)
probe(9, {9.01,8}, false, 0)
probe(9, {9}, true, 0)
local function count(map: {[string]: any}): number
    local n = 0
    for _ in map do n += 1 end
    return n
end

local function exercise(loss: number)
    local run = new("solo-"..loss,catalog.floors,rooms)
    local peer = new("peer",catalog.floors,rooms)
    local previous = ""
    for n, floor in catalog.floors do
        assert(run.floor() == n and run.wave() == 1 and not run.pending())
        if n == loss then
            assert(run.defeat() and not run.active() and not next(run.live))
            assert(not run.defeat() and not run.confirm(previous,true))
            assert(count(run.receipts) == n-1)
            trace(run.events)
            return
        end
        for w, expected in floor.waves do
            assert(run.wave() == w and count(run.live) == #expected)
            for i, kind in expected do
                local key = `solo-{loss}/{n}/{w}/{i}`
                local marker = run.live[key]
                assert(marker.kind == kind and marker.feet == rooms[n].waves[w][i])
                assert(not peer.clear(key) and not run.confirm(previous,true))
                assert(run.clear(key) and not run.clear(key))
                assert((run.pending() ~= nil) == (w == #floor.waves and i == #expected))
            end
        end
        local id = assert(run.pending())
        assert(not run.defeat() and not run.confirm("peer/"..n,true))
        assert(not run.confirm(id,false) and run.pending() == id and run.floor() == n)
        assert(count(run.receipts) == n-1 and not next(run.live))
        assert(run.confirm(id,true) and not run.confirm(id,true))
        assert(run.receipts[id] and count(run.receipts) == n)
        assert(peer.floor() == 1 and count(peer.live) == 2 and not next(peer.receipts))
        previous = id
    end
    assert(not run.active() and not next(run.live) and #run.events == 11)
    trace(run.events)
end

assert(rooms[2].entry[3] == 36 and rooms[2].waves[2][2][2] == 2)
for n, expected in {1,14,22,36,13} do assert(#rooms[n].blocks == expected) end
for i = 16, 36 do
    local b = rooms[4].blocks[i]
    assert(b[8] == nil and b[4] == 2)
    local radius = if i <= 31 then 41 else 38.9
    assert(math.abs(b[1]-radius*math.cos(math.rad(b[7]))) < 0.00051)
    assert(math.abs(b[3]+radius*math.sin(math.rad(b[7]))) < 0.00051)
end
for i = 4, 7 do
    local slope = rooms[4].blocks[i]
    assert(slope[8] == 1 and slope[7] == (if slope[1] < 0 then -90 else 90))
    assert(math.abs(slope[1])+slope[4]/2 == 24 and slope[2]+slope[5]/2 == 3)
end
local ramp = rooms[2].blocks[9]
assert(ramp[8] == 1 and ramp[7] == 180 and ramp[3] - ramp[6]/2 == -28 and ramp[2] + ramp[5]/2 == 2)
local bad = build(arena)
table.remove(bad[2].waves[2])
assert(not pcall(new,"missing",catalog.floors,bad))
bad = build(arena)
bad[2].waves[1][1][1] = 30
assert(not pcall(new,"outside",catalog.floors,bad))
bad = build(arena)
bad[3].entry = {20,0,20}
assert(not pcall(new,"chasm",catalog.floors,bad))
bad = build(arena)
bad[4].waves[2][1] = {-28,0,0}
assert(not pcall(new,"under-gallery",catalog.floors,bad))
bad = build(arena)
bad[5].waves[1][1] = {42,0,0}
assert(not pcall(new,"wall",catalog.floors,bad))
bad = build(arena)
bad[4].entry = {7,0,-38}
assert(not pcall(new,"rotated-wall",catalog.floors,bad))
bad = build(arena)
bad[4].entry = {14,0,-33}
assert(not pcall(new,"pipe",catalog.floors,bad))
bad = build(arena)
bad[5].entry = {22,0,22}
assert(not pcall(new,"pillar",catalog.floors,bad))
for loss = 0, 5 do exercise(loss) end
print("C27 passed: full run, defeat on each floor, eight invalid layouts, receipt and peer checks")
