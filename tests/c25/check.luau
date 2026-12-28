--!strict
-- Offline proposal only. One simulated solo owner per session.
local catalog = require("../solo/Catalog")
local v = vector.create
local slots: {[number]: {{vector}}} = {
    [3] = {{v(-22,0,0), v(22,0,0), v(0,0,0)}},
    [4] = {{v(-5,0,17), v(5,0,17)}, {v(-28,3,0), v(28,3,0), v(0,0,-12)}},
    [5] = {{v(0,0,-18)}},
}
-- #112 at 77d2a00, Blender (x,y,z) converted to Roblox (x,z,-y).
local stones = {v(-9,0,-11), v(11,0,-8), v(-11,0,8), v(9,0,11)}
local function choirSlot(p: vector): boolean
    local x, z = math.abs(p.x), math.abs(p.z)
    if x*x + z*z > 39*39 then return false end
    -- Require a three-stud footprint inside a level surface, away from ramps.
    if p.y == 3 then return x >= 27 and z <= 17 end
    if p.y ~= 0 or (x > 21 and z < 23) or (x > 12 and z > 3 and z < 21) then
        return false
    end
    for _, stone in stones do
        if math.abs(p.x-stone.x) < 4.6 and math.abs(p.z-stone.z) < 4.6 then return false end
    end
    return true
end
assert(not choirSlot(v(6,0,12)) and not choirSlot(v(24,3,0)))
assert(not choirSlot(v(-21,0,12)) and not choirSlot(v(28,3,19)))

local function fits(floor: number, p: vector): boolean
    local x, z = math.abs(p.x), math.abs(p.z)
    if floor == 3 then
        return math.max(x,z) <= 33 and math.min(x,z) <= 9 and p.y == 0
    elseif floor == 4 then
        return choirSlot(p)
    end
    return floor == 5 and math.max(x,z) <= 42 and p.y == 0
end
type Actor = {kind: string, visual: string, feet: vector}
local function session(models: {[string]: string})
    local live: {[string]: Actor} = {}
    local floor, wave, generation = 0, 0, 0
    local unlocked = 3 -- synthetic Floor 2 clear
    local function spawn()
        wave += 1
        local kinds = catalog.floors[floor].waves[wave]
        assert(#kinds == #slots[floor][wave])
        for i, kind in kinds do
            local feet = slots[floor][wave][i]
            assert(fits(floor, feet))
            for _, other in live do assert(vector.magnitude(feet - other.feet) >= 6) end
            live[`{generation}/{wave}/{i}`] = {kind = kind, visual = models[kind] or "Box", feet = feet}
        end
    end
    local function enter(n: number): boolean
        if floor ~= 0 or n ~= unlocked or not slots[n] then return false end
        generation += 1
        floor, wave = n, 0
        spawn()
        return true
    end
    local function exit()
        table.clear(live)
        floor, unlocked = 0, 3
    end
    local function step(token: number, elapsed: number, kills: {string})
        if floor == 0 or token ~= generation then return end
        for _, id in kills do live[id] = nil end
        if wave < #catalog.floors[floor].waves then
            if not next(live) or elapsed >= catalog.secondWaveAt then spawn() end
        elseif not next(live) then
            unlocked, floor = floor + 1, 0
        end
    end
    local function ids()
        local result: {string} = {}
        for id in live do table.insert(result, id) end
        return result
    end
    return {token=function() return generation end, enter=enter, exit=exit, step=step, ids=ids, live=live}
end

assert(not fits(3, v(24,0,24)) and not fits(4, v(35,3,35)) and not fits(5, v(0,0,46)))
assert(catalog.floors[5].temporaryBoss)
local a = session({AshCantor="Mock"})
local b = session({})
assert(b.enter(3))
for attempt = 1, 10 do
    assert(not a.enter(4) and a.enter(3) and not a.enter(3))
    local stale = a.ids()
    a.exit()
    assert(not next(a.live) and a.enter(3))
    a.step(a.token(), 1, stale)
    assert(#a.ids() == 3)
    for _, actor in a.live do
        assert(actor.visual == (if actor.kind == "AshCantor" then "Mock" else "Box"))
    end
    a.step(a.token(), 2, a.ids())
    assert(not a.enter(5) and a.enter(4))
    a.step(a.token() - 1, 99, a.ids())
    a.step(a.token(), 7.99, {})
    assert(#a.ids() == 2)
    if attempt % 2 == 0 then
        a.step(a.token(), 8, {})
        a.step(a.token(), 9, {})
        assert(#a.ids() == 5)
    else
        a.step(a.token(), 7.99, a.ids())
        assert(#a.ids() == 3)
    end
    assert(not a.enter(5))
    a.step(a.token(), 10, a.ids())
    assert(a.enter(5) and #a.ids() == 1)
    local boss = a.live[a.ids()[1]]
    assert(boss.kind == "HollowSentinel" and boss.visual == "Box")
    a.step(a.token(), 11, a.ids())
    assert(not next(a.live) and not a.enter(6) and not a.enter(5))
    a.exit()
    assert(#b.ids() == 3)
end
b.exit()
assert(not next(b.live))
print("C25 offline Floors 3-5 passed")

-- Proposed collision rails on the exposed edges of the cross, never across
-- a bridge mouth. Each row is a center and full size, in studs.
local rails: {{vector}} = {}
for _, sign in {-1, 1} do
    for _, side in {-1, 1} do
        table.insert(rails, {v(24*sign,2,12.5*side), v(24,4,1)})
        table.insert(rails, {v(12.5*side,2,24*sign), v(1,4,24)})
    end
    table.insert(rails, {v(36.5*sign,2,0), v(1,4,24)})
    table.insert(rails, {v(0,2,36.5*sign), v(24,4,1)})
end
local function blocked(p: vector): boolean
    for _, rail in rails do
        local d, half = p - rail[1], rail[2] * 0.5
        if math.abs(d.x) <= half.x and math.abs(d.y) <= half.y and math.abs(d.z) <= half.z then
            return true
        end
    end
    return false
end
for _, sign in {-1, 1} do
    for offset = -35, 35 do
        assert(not blocked(v(offset,2,0)) and not blocked(v(0,2,offset)))
        local edge = if math.abs(offset) <= 12 then 36.5 else 12.5
        for _, y in {0,2,4} do
            assert(blocked(v(offset,y,sign*edge)) and blocked(v(sign*edge,y,offset)))
        end
    end
    local retreat = v(sign*32,0,0)
    assert(fits(3, retreat) and not blocked(retreat))
end
print("C26 proposed Floor 3 rail checks passed")
