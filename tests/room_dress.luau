--!strict
-- The uploaded pieces of Floors 2 to 5 cover the 95 mixed rooms without gaps. Run: luau tests/room_dress.luau
local RoomDress = require("../src/client/Art/RoomDress") :: any
local RoomPlans = require("../src/server/Tower/RoomPlans") :: any
local RoomMix = require("../src/server/Tower/RoomMix") :: any
local Layout = require("../src/client/Art/FloorLayout") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then error(label, 2) end
end

check(RoomDress.kitOf(5) == nil and RoomDress.kitOf(101) == nil, "only for mixed rooms")
local most, kits = 0, {}
for floor = 6, 100 do
    local plan = RoomPlans.of(floor)
    local kit = RoomDress.kitOf(floor)
    local label = `floor {floor} {RoomMix.of(floor).layout} {kit}`
    check(kit ~= nil and kit ~= RoomDress.kitOf(floor - 1), label .. " has the walls of the floor before")
    kits[kit] = true
    local placed = RoomDress.plan(plan.solids, floor)

    -- Everything that is needed can be loaded.
    local wanted = RoomDress.pieces(floor)
    local listed: { [string]: boolean } = {}
    for _, want in wanted do
        check(Layout.floors[want.floor].pieces[want.name] ~= nil, `{label}: no {want.floor} {want.name}`)
        listed[want.floor .. want.name] = true
    end
    local parts, covered, walls, pillars = 0, {} :: { [string]: number }, 0, 0
    for _, item in placed do
        parts += #item.pieces
        for _, name in item.pieces do
            check(listed[item.floor .. name], `{label}: {name} is not loaded`)
        end
        for axis = 1, 3 do
            check(item.scale[axis] >= 0.3 and item.scale[axis] <= 2.6, `{label}: {item.on} is stretched {item.scale[axis]} times`)
        end
        if item.kind == "Wall" then
            check(item.scale[1] >= 0.6 and item.scale[1] <= 1.6, `{label}: a wall bay on {item.on} is {item.scale[1]} wide`)
            covered[item.on] = (covered[item.on] or 0) + item.width
            walls += 1
        elseif item.kind == "Pillar" then
            pillars += 1
        end
    end
    -- The four outer walls, over their whole length, and facing in.
    for _, solid in plan.solids do
        if string.find(solid.name, "^%a+Wall$") then
            local length = solid.size[1]
            check(math.abs((covered[solid.name] or 0) - length) < 0.01, `{label}: {solid.name} is covered for {covered[solid.name]} of {length}`)
        end
    end
    for _, item in placed do
        if item.kind == "Wall" and string.find(item.on, "Wall$") then
            local turn = math.rad(item.turn)
            local inward = item.at[1] * math.sin(turn) + item.at[3] * math.cos(turn)
            check(inward < 0, `{label}: a bay on {item.on} faces out`)
        end
    end
    most = math.max(most, parts)
    check(parts <= 330, `{label}: {parts} parts`)
    check(walls >= 10, `{label}: {walls} bays`)
    check(#RoomDress.hidden(plan.solids) >= 1 or RoomMix.of(floor).cover == "Open", label)
end
local different = 0
for _ in kits do different += 1 end
check(different >= 4, `{different} kinds of walls`)
print(`Room dress checks passed ({count}), at most {most} parts`)
