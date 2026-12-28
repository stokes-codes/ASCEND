--!strict
local nave = require("./Nave")
local layout = nave.layout
local function keys(run: nave.Run): {string}
    local ids = {}
    for id in run.actors do table.insert(ids, id) end
    return ids
end

-- Reserve 8 studs either side of center and 12 above the raised walking surface.
assert(layout.size.y - 2 >= 12)
for _, solid in layout.solids do
    if solid.name:find("pew") or solid.name == "column" then
        assert(math.abs(solid.center.x) - solid.size.x / 2 >= 8)
    end
end
for _, positions in layout.slots do
    assert(vector.magnitude(positions[1] - positions[2]) >= 6)
    for _, p in positions do
        assert(math.abs(p.x) + 3 <= layout.size.x/2 and math.abs(p.z) + 3 <= layout.size.z/2)
        assert(p.y == (if p.z <= -28 then 2 else 0))
        for _, solid in layout.solids do
            if solid.center.y + solid.size.y/2 > p.y then
                assert(math.abs(p.x-solid.center.x) >= solid.size.x/2 + 3
                    or math.abs(p.z-solid.center.z) >= solid.size.z/2 + 3)
            end
        end
    end
end

local function phase(run: nave.Run): string
    return run.phase
end

local ledger = {}
local sim = nave.new(ledger)
assert(not sim.enter(11, 1, 0, {}))
local a = assert(sim.enter(11, 1, 1, {}))
local b = assert(sim.enter(22, 1, 1, {HollowStalker = "Greybox"}))
assert(not sim.enter(11, 2, 1, {}))
assert(#keys(a) == 2 and #keys(b) == 2)
sim.step(b, 7.99, keys(a), false)
assert(b.wave == 1 and #keys(b) == 2)
sim.step(b, 8, {}, false)
sim.step(b, 9, {}, false)
assert(#keys(b) == 4 and b.wave == 2)
assert(b.actors[b.id.."/2/2"].visual == "Box")
assert(b.actors[b.id.."/2/1"].visual == "Greybox")
sim.step(a, 1, keys(a), false)
assert(phase(a) == "Combat" and #keys(a) == 2 and not sim.settle(a, false))
assert(a.actors[a.id.."/2/2"].kind == "AshCantor")
sim.step(a, 2, keys(a), true)
assert(phase(a) == "Cleared" and not next(a.actors))
assert(not sim.settle(a, true) and ledger[a.id])
local committed = ledger[a.id]
local retry = nave.new(ledger)
local receipt = assert(retry.settle(a, false))
assert(receipt == committed)
assert(receipt.owner == 11 and receipt.nextFloor == 3 and retry.settle(a, false) == receipt)
assert(not retry.enter(11, 1, 1, {}))
sim.step(b, 10, {b.id.."/2/2"}, false)
assert(phase(b) == "Combat" and #keys(b) == 3)
sim.step(b, 11, {}, true)
assert(phase(b) == "Defeat" and not next(b.actors) and not sim.settle(b, false))
assert(not ledger[b.id])
local win = assert(sim.enter(11, 2, 1, {}))
sim.step(win, 8, keys(win), false)
sim.step(win, 9, keys(win), false)
sim.step(win, 10, {}, true)
local second = assert(sim.settle(win, false))
assert(second ~= receipt and ledger[a.id] == receipt and ledger[win.id] == second)
for i = 2, 21 do
    local fresh = assert(sim.enter(22, i, 1, {}))
    sim.leave(b)
    sim.step(b, 12, {}, true)
    sim.step(fresh, 1, keys(fresh), false)
    assert(fresh.wave == 2 and #keys(fresh) == 2)
    sim.leave(fresh)
    sim.leave(fresh)
    assert(fresh.phase == "Sanctuary" and not next(fresh.actors) and not sim.settle(fresh, false))
end
print("C24 Muted Nave checks passed")
