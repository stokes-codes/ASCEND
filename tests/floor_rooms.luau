--!strict
-- The uploaded rooms have to be complete and have solid ground, or a player would see holes or fall.
local Layout = require("../src/client/Art/FloorLayout") :: any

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

    -- Solid ground at height 0 under the entrance.
    local ground = false
    for _, solid in floor.solids do
        local at, size = solid.at, solid.size
        assert(size[1] > 0 and size[2] > 0 and size[3] > 0, solid.name .. " is flat")
        if math.abs(at[2] + size[2] / 2) < 0.001 then
            ground = ground or (math.abs(floor.entry[1] - at[1]) < size[1] / 2 and math.abs(floor.entry[3] - at[3]) < size[3] / 2)
        end
    end
    assert(ground, `nothing to stand on at the entrance of floor {number}`)
    assert(#floor.lamps == 5, `floor {number} has {#floor.lamps} lamps`)
end

print("floor rooms passed")
