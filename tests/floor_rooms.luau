--!strict
-- The uploaded rooms have to be complete and have solid ground, or a player would see holes or fall.
local Layout = require("../src/client/Art/FloorLayout") :: any
local Plans = require("../src/server/Tower/FloorPlans") :: any
local Gates = require("../src/server/Tower/Gates") :: any
local Enemies = require("../src/server/Enemies/Tuning") :: any

local titles = { [2] = "Muted Nave", [3] = "Reliquary Span", [4] = "Hollow Choir", [5] = "Sentinel Well" }
local placedCounts = { [2] = 205, [3] = 138, [4] = 132, [5] = 129 }
local used: { [number]: string } = {}

for number, title in titles do
    local floor = Layout.floors[number]
    assert(floor and floor.title == title, `floor {number} is not {title}`)

    -- Every piece has its own upload and a look that exists.
    for name, piece in floor.pieces do
        local label = `floor {number} {name}`
        assert(piece.mesh > 0 and not used[piece.mesh], `{label} shares a mesh with {used[piece.mesh]}`)
        used[piece.mesh] = label
        local look = floor.looks[piece.look]
        assert(look and (look.surface ~= nil) ~= (look.color ~= nil), `{label} needs a texture or a color, not both`)
        assert(#piece.size == 3 and #piece.center == 3, label .. " has no size or center")
    end

    -- Every piece stands somewhere, and nothing refers to a missing piece.
    local count, seen = 0, {}
    for _, placed in floor.placed do
        local a = placed.at
        assert(#a == 7, "a place needs a position and a rotation")
        assert(math.abs(a[4] ^ 2 + a[5] ^ 2 + a[6] ^ 2 + a[7] ^ 2 - 1) < 0.001, "a rotation is broken")
        for _, name in placed.pieces do
            assert(floor.pieces[name], `floor {number} has no {name}`)
            seen[name] = true
            count += 1
        end
    end
    assert(count == placedCounts[number], `floor {number} shows {count} pieces`)
    for name in floor.pieces do
        assert(seen[name], `floor {number} never shows {name}`)
    end

    -- The top of the block under a point, and how far the nearest other block is at body height.
    local plan = Plans[number]
    local function look(point: { number }): (number?, number)
        local ground: number?, clear = nil, math.huge
        for _, solid in plan.solids do
            local at, size, turn = solid.at, solid.size, math.rad(solid.turn)
            assert(size[1] > 0 and size[2] > 0 and size[3] > 0, solid.name .. " is flat")
            local dx, dz = point[1] - at[1], point[3] - at[3]
            local x = math.abs(dx * math.cos(turn) - dz * math.sin(turn)) - size[1] / 2
            local z = math.abs(dx * math.sin(turn) + dz * math.cos(turn)) - size[3] / 2
            local top = at[2] + size[2] / 2
            if top > point[2] + 0.001 then
                clear = math.min(clear, math.sqrt(math.max(x, 0) ^ 2 + math.max(z, 0) ^ 2))
            elseif x < 0 and z < 0 then
                ground = math.max(ground or -math.huge, top)
            end
        end
        return ground, clear
    end
    local ground, clear = look(plan.entry)
    assert(ground and math.abs(ground - plan.entry[2]) < 0.001, `nothing to stand on at the entrance of floor {number}`)
    assert(clear >= 3, `the entrance of floor {number} is {clear} studs from a block`)

    -- Every enemy of a wave needs its own free spot, away from the arriving player.
    for _, wave in Enemies.encounters[number].waves do
        assert(#plan.spawns >= wave.count, `floor {number} has too few places for {wave.count} enemies`)
    end
    for index, spawn in plan.spawns do
        local label = `floor {number} spawn {index}`
        local under, free = look(spawn)
        assert(under and math.abs(under - spawn[2]) < 0.001, label .. " is not on the ground")
        assert(free >= 3, `{label} is {free} studs from a block`)
        local away = math.sqrt((spawn[1] - plan.entry[1]) ^ 2 + (spawn[3] - plan.entry[3]) ^ 2)
        assert(away >= Enemies.minSpawnDistance, `{label} is {away} studs from the entrance`)
    end
    -- The way up stands on the ground, free of blocks, and nobody arrives in it. Nothing is above Floor 5.
    local gate = Gates[number]
    assert((gate ~= nil) == (number < 5), `floor {number} has the wrong gate`)
    if gate then
        local under, free = look(gate)
        assert(under and math.abs(under - gate[2]) < 0.001, `the gate of floor {number} is not on the ground`)
        assert(free >= 3, `the gate of floor {number} is {free} studs from a block`)
        local away = math.sqrt((gate[1] - plan.entry[1]) ^ 2 + (gate[3] - plan.entry[3]) ^ 2)
        assert(away >= 30, `the gate of floor {number} is {away} studs from the entrance`)
    end
    assert(#floor.lamps == 5, `floor {number} has {#floor.lamps} lamps`)
end

print("floor rooms passed")
