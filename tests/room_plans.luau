--!strict
-- All 95 generated rooms: a body can stand, arrive, fight and leave in every one of them. Run: luau tests/room_plans.luau
local RoomPlans = require("../src/server/Tower/RoomPlans") :: any
local RoomMix = require("../src/server/Tower/RoomMix") :: any
local Moods = require("../src/server/Tower/RoomMoods") :: any
local Camera = require("../src/client/Art/RoomCamera") :: any
local Enemies = require("../src/server/Enemies/Tuning") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end

-- The height of a solid's top at a point, and how far the point is outside of it.
local function over(solid: any, x: number, z: number): (number, number)
    local turn = math.rad(solid.turn)
    local dx, dz = x - solid.at[1], z - solid.at[3]
    local sideways, along = dx * math.cos(turn) - dz * math.sin(turn), dx * math.sin(turn) + dz * math.cos(turn)
    local outX, outZ = math.max(math.abs(sideways) - solid.size[1] / 2, 0), math.max(math.abs(along) - solid.size[3] / 2, 0)
    local bottom = solid.at[2] - solid.size[2] / 2
    local rise = if solid.ramp then math.clamp(along / solid.size[3] + 0.5, 0, 1) else 1
    return bottom + solid.size[2] * rise, math.sqrt(outX * outX + outZ * outZ)
end
local function groundAt(plan: any, x: number, z: number): number?
    local best: number? = nil
    for _, solid in plan.solids do
        local top, out = over(solid, x, z)
        -- Walls and cover are not ground.
        if out == 0 and top <= 6 and (solid.ground or solid.ramp) and (not best or top > best) then
            best = top
        end
    end
    return best
end
local STEP_UP = 1.3
local function isClear(plan: any, x: number, y: number, z: number, room: number): boolean
    for _, solid in plan.solids do
        local top, out = over(solid, x, z)
        if out < room and top > y + STEP_UP and solid.at[2] - solid.size[2] / 2 < y + 7 then
            return false
        end
    end
    return true
end
local function key(x: number, z: number): number
    return (x + 200) * 1000 + z + 200
end

local CELL, BODY = 2, 2.6
local function reach(plan: any): { [number]: boolean }
    local seen: { [number]: boolean } = {}
    local startX, startZ = math.round(plan.entry[1] / CELL) * CELL, math.round(plan.entry[3] / CELL) * CELL
    local queue = { { startX, plan.entry[2], startZ } }
    seen[key(startX, startZ)] = true
    local at = 1
    while queue[at] do
        local from = queue[at]
        at += 1
        for _, step in { { CELL, 0 }, { -CELL, 0 }, { 0, CELL }, { 0, -CELL } } do
            local x, z = from[1] + step[1], from[3] + step[2]
            if not seen[key(x, z)] then
                local y = groundAt(plan, x, z)
                if y and math.abs(y - from[2]) <= STEP_UP and isClear(plan, x, y, z, BODY) then
                    seen[key(x, z)] = true
                    table.insert(queue, { x, y, z })
                end
            end
        end
    end
    return seen
end
local function reached(seen: { [number]: boolean }, point: { number }): boolean
    local x, z = math.round(point[1] / CELL) * CELL, math.round(point[3] / CELL) * CELL
    for _, dx in { 0, CELL, -CELL } do
        for _, dz in { 0, CELL, -CELL } do
            if seen[key(x + dx, z + dz)] then
                return true
            end
        end
    end
    return false
end
local function apart(a: { number }, b: { number }): number
    return math.sqrt((a[1] - b[1]) ^ 2 + (a[3] - b[3]) ^ 2)
end

for floor = 1, 5 do
    check(RoomPlans.of(floor) == nil, `Floor {floor} keeps its own room`)
end
check(RoomPlans.of(101) == nil, "nothing above the tower")

local shapes: { [string]: number } = {}
for floor = 6, 100 do
    local mix, plan = RoomMix.of(floor), RoomPlans.of(floor)
    local label = `floor {floor} {mix.layout} {mix.landmark} {mix.cover}`
    check(plan ~= nil, label)

    for name, point in { entry = plan.entry, gate = plan.gate } :: { [string]: { number } } do
        local y = groundAt(plan, point[1], point[3])
        check(y ~= nil and math.abs(y - point[2]) < 0.001, `{label}: {name} is not on the ground`)
        check(isClear(plan, point[1], point[2], point[3], if name == "gate" then 6 else 4), `{label}: {name} is blocked`)
    end
    check(plan.entry[3] > plan.gate[3], label .. ": the way up is north")
    check(apart(plan.entry, plan.gate) >= 30, label .. ": the gate is where players arrive")

    check(#plan.spawns >= 7, `{label}: {#plan.spawns} places`)
    local seen = reach(plan)
    check(reached(seen, plan.gate), label .. ": no way to the gate")
    for index, spawn in plan.spawns do
        local y = groundAt(plan, spawn[1], spawn[3])
        check(y ~= nil and math.abs(y - spawn[2]) < 0.001, `{label}: place {index} is not on the ground`)
        check(isClear(plan, spawn[1], spawn[2], spawn[3], 3), `{label}: place {index} is blocked`)
        check(apart(spawn, plan.entry) >= Enemies.minSpawnDistance, `{label}: place {index} is {apart(spawn, plan.entry)} from the entrance`)
        check(reached(seen, spawn), `{label}: place {index} cannot be reached`)
        for other = 1, index - 1 do
            check(apart(spawn, plan.spawns[other]) >= 5, `{label}: places {other} and {index} touch`)
        end
    end

    -- The room next door is 120 studs away. Names are how the camera finds the walls.
    local names: { [string]: boolean } = {}
    local cover, solids = 0, {}
    for _, solid in plan.solids do
        check(not names[solid.name], `{label}: two {solid.name}`)
        names[solid.name] = true
        check(solid.size[1] > 0 and solid.size[2] > 0 and solid.size[3] > 0, solid.name)
        check(math.abs(solid.at[1]) + solid.size[1] / 2 <= 52 or solid.turn ~= 0, `{label}: {solid.name} is too wide`)
        cover += if string.find(solid.name, "^Cover") then 1 else 0
        table.insert(solids, { name = solid.name, position = vector.create(solid.at[1], solid.at[2], solid.at[3]), size = vector.create(solid.size[1], solid.size[2], solid.size[3]) })
    end
    check(if mix.cover == "Open" then cover == 0 else cover >= 3, `{label}: {cover} pieces of cover`)
    check(#plan.solids + #plan.decor <= 170, `{label}: {#plan.solids + #plan.decor} parts`)
    check(#plan.lamps >= 4 and #plan.lamps <= 10, `{label}: {#plan.lamps} lamps`)

    -- The camera has room above every head and stays in.
    local box = Camera.box(solids, floor)
    check(box ~= nil and box.high.y >= 18, label .. ": no walls for the camera")
    local head = vector.create(plan.entry[1], plan.entry[2] + 4, plan.entry[3])
    check(vector.clamp(head, box.low, box.high) == head, label .. ": arrives outside the camera's room")

    -- The same for everybody.
    local again = RoomPlans.of(floor)
    check(#again.solids == #plan.solids and again.spawns[7][1] == plan.spawns[7][1], label .. " differs the second time")
    local mood = Moods[mix.mood]
    check(mood ~= nil, `no colors for {mix.mood}`)
    for _, name in { "stone", "trim", "metal", "glow", "cloth", "ambient", "haze" } do
        check(mood[name] and #mood[name] == 3, `{mix.mood} has no {name}`)
    end

    -- No two rooms are built the same.
    local shape = ""
    for _, solid in plan.solids do
        shape ..= `{math.round(solid.at[1] * 10)},{math.round(solid.at[3] * 10)},{math.round(solid.size[1] * 10)},{math.round(solid.size[2] * 10)};`
    end
    check(not shapes[shape], `{label} is built like floor {shapes[shape]}`)
    shapes[shape] = floor
end
-- Lamps are the first thing a weak phone leaves out. The room still has to be readable without them.
for name, mood in Moods do
    local r, g, b = table.unpack(mood.ambient)
    local light = 0.3 * r + 0.59 * g + 0.11 * b
    check(light >= 87, `{name} is too dark without its lamps: {light}`)
end
-- The arena of Limitless: eight ways in on one ring, nothing in the way of a fight, and as much room as a boss has.
do
    local arena = RoomPlans.arena()
    check(#arena.spawns == 8, `{#arena.spawns} ways in`)
    for index, at in arena.spawns do
        check(math.abs(math.sqrt(at[1] ^ 2 + at[3] ^ 2) - 38) < 1e-6 and at[2] == 0, `way {index} is off the ring`)
        local after = arena.spawns[index % 8 + 1]
        check(math.sqrt((at[1] - after[1]) ^ 2 + (at[3] - after[3]) ^ 2) > 20, `way {index} is too near to the next`)
    end
    check(arena.entry[1] == 0 and arena.entry[3] == 0, "the player starts in the middle")
    for _, solid in arena.solids do
        if not solid.ground then
            local turn, nearest = math.rad(solid.turn), math.huge
            for step = 0, 400 do
                -- Around the edge of the piece.
                local part, side = step % 100 / 100 - 0.5, step // 100
                local lx = if side < 2 then part else side - 2.5
                local lz = if side < 2 then side - 0.5 else part
                if math.abs(lx) <= 0.5 and math.abs(lz) <= 0.5 then
                    local x = solid.at[1] + math.cos(turn) * lx * solid.size[1] + math.sin(turn) * lz * solid.size[3]
                    local z = solid.at[3] - math.sin(turn) * lx * solid.size[1] + math.cos(turn) * lz * solid.size[3]
                    nearest = math.min(nearest, math.sqrt(x * x + z * z))
                end
            end
            check(nearest >= 42, `{solid.name} stands {nearest} studs from the middle`)
        end
    end
end
print(`Room plan checks passed ({count})`)
