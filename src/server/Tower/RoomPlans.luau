--!strict
-- Turns a recipe of RoomMix into a room: what is solid, what only decorates, where players arrive, where enemies stand and
-- where the way up opens. Data only; Roblox/RoomBuilder makes the parts. No dice, so a floor is the same for everybody.
-- Studs, north is -Z, the middle of the floor is 0, 0, 0. tests/room_plans.luau walks through all 95.
local RoomLandmarks = require("./RoomLandmarks")
local RoomMix = require("./RoomMix")
local WholeRooms = require("./WholeRooms")

-- `look` names a color of RoomMoods. `ground` can be stood on.
export type Solid = {
    name: string, at: { number }, size: { number }, turn: number, look: string, ramp: boolean?, ground: boolean?,
}
-- Not solid. `tilt` turns it over sideways, in degrees.
-- `plain` ones make way for the uploaded pieces.
export type Decor = { at: { number }, size: { number }, turn: number, tilt: number, look: string, plain: boolean?, torch: boolean? }
export type Plan = {
    entry: { number }, gate: { number }, spawns: { { number } },
    solids: { Solid }, decor: { Decor }, lamps: { { number } }, lampColors: { { number } }?,
    -- Light without a flame: over the way in, over the middle, and on the landmark.
    beams: { { number } },
    -- The uploaded model that covers the whole room, or the one that stands in it: its foot.
    whole: string?,
    landmark: { asset: string, at: { number } }?,
}
type Room = Plan & { width: number, depth: number, free: { { number } } }

local WALL, THICK = 24, 2
-- Where an enemy would like to stand, as shares of half the room. The last two are for those who shoot.
local PLACES = { { 0, -0.2 }, { -0.42, -0.05 }, { 0.42, -0.05 }, { -0.6, -0.4 }, { 0.6, -0.4 }, { -0.4, -0.62 }, { 0.4, -0.62 } }
local COVER_AT: { [string]: { { number } } } = {
    Open = {},
    Scattered = { { -0.55, 0.3 }, { 0.5, 0.12 }, { -0.3, -0.38 }, { 0.62, -0.52 }, { 0.12, 0.42 }, { -0.72, -0.1 }, { 0.25, -0.16 }, { -0.2, 0.1 } },
    Rows = { { -0.36, 0.34 }, { 0.36, 0.34 }, { -0.36, 0 }, { 0.36, 0 }, { -0.36, -0.36 }, { 0.36, -0.36 }, { -0.68, 0.17 }, { 0.68, 0.17 } },
    Corners = { { -0.66, 0.48 }, { 0.66, 0.48 }, { -0.66, -0.48 }, { 0.66, -0.48 }, { -0.4, 0.2 }, { 0.4, 0.2 }, { -0.4, -0.25 }, { 0.4, -0.25 } },
    Centre = { { 0, 0.24 }, { -0.26, 0.04 }, { 0.26, 0.04 }, { -0.15, -0.36 }, { 0.15, -0.36 }, { -0.46, 0.28 }, { 0.46, 0.28 }, { 0, -0.1 } },
}
-- Broken walls, crates, tombs, blocks of stone. One kind to a realm, in two sizes.
local COVER_SIZE = {
    { { 5, 2.6, 2.6 }, { 3.4, 4.2, 3.4 } },
    { { 7, 2.2, 2.2 }, { 2.6, 5.4, 2.6 } },
    { { 4.4, 3.4, 4.4 }, { 5, 5, 2.4 } },
    { { 6.6, 2.8, 3 }, { 3, 5.4, 3 } },
}

local function add(room: Room, name: string, x: number, y: number, z: number, sx: number, sy: number, sz: number, look: string, turn: number?): Solid
    local solid: Solid = { name = name, at = { x, y, z }, size = { sx, sy, sz }, turn = turn or 0, look = look }
    table.insert(room.solids, solid)
    return solid
end
local function adorn(room: Room, x: number, y: number, z: number, sx: number, sy: number, sz: number, look: string, turn: number?, tilt: number?)
    table.insert(room.decor, { at = { x, y, z }, size = { sx, sy, sz }, turn = turn or 0, tilt = tilt or 0, look = look })
end

-- A wall with a foot, a cap, and pillars that hold lights.
local function wall(room: Room, name: string, x: number, z: number, length: number, turn: number)
    add(room, name, x, WALL / 2, z, length, WALL, THICK, "stone", turn)
    adorn(room, x, 0.6, z, length, 1.2, THICK + 1, "trim", turn)
    adorn(room, x, 15, z, length, 1, THICK + 0.8, "trim", turn)
    adorn(room, x, WALL, z, length, 1.4, THICK + 1.6, "trim", turn)
    local along = math.rad(turn)
    local count = math.max(1, math.floor(length / 16))
    for index = 1, count do
        local offset = (index - (count + 1) / 2) * length / count
        adorn(room, x + math.cos(along) * offset, 8, z - math.sin(along) * offset, 2, 16, THICK + 1.8, "trim", turn)
    end
end
-- A flame in an iron bowl on a wall. The builder puts a light in the first few.
local function lamp(room: Room, x: number, z: number, y: number?)
    local height = y or 9
    adorn(room, x, height - 0.8, z, 1.5, 0.5, 1.5, "metal")
    room.decor[#room.decor].torch = true
    adorn(room, x, height, z, 0.8, 1.1, 0.8, "glow", 45)
    room.decor[#room.decor].torch = true
    table.insert(room.lamps, { x, height + 0.6, z })
end

-- A rectangle of floor and four walls around it.
local function shell(width: number, depth: number): Room
    local room: Room = {
        width = width, depth = depth, free = {}, solids = {}, decor = {}, lamps = {}, beams = {}, spawns = {},
        entry = { 0, 0, depth / 2 - 8 }, gate = { 0, 0, -depth / 2 + 14 },
    }
    add(room, "Floor", 0, -1, 0, width + 4, 2, depth + 4, "stone").ground = true
    wall(room, "NorthWall", 0, -depth / 2 - 1, width + 4, 0)
    wall(room, "SouthWall", 0, depth / 2 + 1, width + 4, 0)
    wall(room, "WestWall", -width / 2 - 1, 0, depth, 90)
    wall(room, "EastWall", width / 2 + 1, 0, depth, 90)
    -- A path in the floor that shows the way, and lights along the long sides.
    adorn(room, 0, 0.02, 0, 7, 0.06, depth - 6, "trim")
    for _, z in { -0.62, 0, 0.62 } do
        lamp(room, -width / 2 + 1.6, z * depth / 2)
        lamp(room, width / 2 - 1.6, z * depth / 2)
    end
    return room
end

type Shape = { build: () -> Room, landmark: { number } }
-- `landmark` is where the big piece stands: x and z in studs.
local shapes: { [string]: Shape } = {
    LongHall = { landmark = { 0, -46 }, build = function()
        local room = shell(42, 100)
        for index, z in { 26, 6, -14 } do
            for _, side in { -1, 1 } do
                add(room, `Pier{index}{if side < 0 then "W" else "E"}`, side * 19, 9, z, 4, 18, 4, "trim")
            end
            adorn(room, 0, 20, z, 42, 2.4, 2.4, "stone")
        end
        room.gate[3] = -30
        return room
    end },
    Cross = { landmark = { 0, -40 }, build = function()
        local room = shell(86, 88)
        for _, x in { -1, 1 } do
            for _, z in { -1, 1 } do
                local name = `{if z < 0 then "North" else "South"}{if x < 0 then "West" else "East"}`
                add(room, name .. "Block", x * 32, WALL / 2, z * 33, 22, WALL, 22, "stone")
                adorn(room, x * 32, 15, z * 33, 23, 1, 23, "trim")
                adorn(room, x * 32, 0.6, z * 33, 23, 1.2, 23, "trim")
            end
        end
        room.lamps = {}
        for _, x in { -1, 1 } do
            for _, z in { -1, 1 } do lamp(room, x * 20, z * 27) end
            lamp(room, x * 41, 0)
        end
        room.gate[3] = -24
        return room
    end },
    Pillars = { landmark = { 0, 0 }, build = function()
        local room = shell(72, 86)
        for index, z in { 27, 9, -9, -27 } do
            for _, x in { -24, -12, 12, 24 } do
                if math.abs(z) > 9 or math.abs(x) > 12 then
                    add(room, `Column{index}_{x + 24}`, x, 10, z, 3.4, 20, 3.4, "trim", 45)
                    adorn(room, x, 0.7, z, 4.6, 1.4, 4.6, "stone")
                    adorn(room, x, 20, z, 5, 1.4, 5, "stone")
                end
            end
        end
        return room
    end },
    TwoLevels = { landmark = { 0, -42 }, build = function()
        local room = shell(68, 92)
        add(room, "Terrace", 0, 2, -28, 68, 4, 36, "stone").ground = true
        adorn(room, 0, 4.03, -10.6, 68, 0.3, 1.4, "trim")
        for _, x in { -20, 20 } do
            add(room, if x < 0 then "WestRamp" else "EastRamp", x, 2, -3, 13, 4, 14, "trim", 180).ramp = true
        end
        room.gate = { 0, 4, -28 }
        return room
    end },
    Ring = { landmark = { 0, 0 }, build = function()
        local room = shell(84, 84)
        for index = 0, 3 do
            local turn = math.rad(45 + index * 90)
            add(room, `Post{index}`, math.cos(turn) * 15, 7, math.sin(turn) * 15, 3, 14, 3, "metal", 45)
            adorn(room, math.cos(turn) * 15, 14.6, math.sin(turn) * 15, 1.6, 2, 1.6, "glow", 45)
            room.decor[#room.decor].torch = true
        end
        return room
    end },
    SplitWall = { landmark = { 0, -40 }, build = function()
        local room = shell(76, 88)
        add(room, "MiddleBlock", 0, 10, 2, 26, 20, 4, "stone")
        add(room, "WestBlock", -33, 10, 2, 10, 20, 4, "stone")
        add(room, "EastBlock", 33, 10, 2, 10, 20, 4, "stone")
        for _, piece in { { 0, 27 }, { -33, 11 }, { 33, 11 } } do
            adorn(room, piece[1], 20.3, 2, piece[2], 1, 5, "trim")
        end
        adorn(room, -9, 21.4, 2, 5, 3, 3.6, "stone", 0, 9)
        lamp(room, -13, 5.4, 7)
        lamp(room, 13, 5.4, 7)
        room.gate[3] = -26
        return room
    end },
    Courtyard = { landmark = { 0, 2 }, build = function()
        local room = shell(92, 76)
        for index, x in { -34, -17, 17, 34 } do
            for _, z in { -30, 30 } do
                add(room, `Arcade{index}{if z < 0 then "N" else "S"}`, x, 6, z, 2.6, 12, 2.6, "trim")
            end
        end
        for _, z in { -30, 30 } do
            adorn(room, -25.5, 12.7, z, 20, 1.6, 3.2, "stone")
            adorn(room, 25.5, 12.7, z, 20, 1.6, 3.2, "stone")
        end
        return room
    end },
    Diagonal = { landmark = { 0, -41 }, build = function()
        local room = shell(80, 90)
        add(room, "WestSlant", -30, WALL / 2, 26, 44, WALL, 14, "stone", -50)
        add(room, "EastSlant", 30, WALL / 2, -26, 44, WALL, 14, "stone", -50)
        room.lamps = {}
        for _, side in { -1, 1 } do
            lamp(room, side * 38.4, side * -26)
            lamp(room, side * 38.4, side * 0)
            lamp(room, side * 38.4, side * -36)
        end
        room.entry[1], room.gate = 8, { -8, 0, -26 }
        return room
    end },
    Narrows = { landmark = { 0, -42 }, build = function()
        local room = shell(76, 92)
        for _, side in { -1, 1 } do
            add(room, if side < 0 then "WestNarrow" else "EastNarrow", side * 27, WALL / 2, 28, 22, WALL, 36, "stone")
            adorn(room, side * 27, 15, 28, 23, 1, 37, "trim")
            adorn(room, side * 15.6, 8, 10.6, 1.4, 16, 1.4, "trim")
        end
        room.lamps = {}
        for _, side in { -1, 1 } do
            lamp(room, side * 14.8, 36)
            lamp(room, side * 14.8, 16)
            lamp(room, side * 36.4, -8)
            lamp(room, side * 36.4, -34)
        end
        room.gate[3] = -28
        return room
    end },
    Arena = { landmark = { 0, -38 }, build = function()
        local room = shell(84, 84)
        for _, x in { -1, 1 } do
            for _, z in { -1, 1 } do
                local name = `{if z < 0 then "North" else "South"}{if x < 0 then "West" else "East"}Corner`
                add(room, name, x * 35, WALL / 2, z * 35, 40, WALL, 8, "stone", x * z * 45)
                adorn(room, x * 35, 15, z * 35, 40, 1, 9, "trim", x * z * 45)
            end
        end
        for ring, width in { 44, 30 } do
            adorn(room, 0, 0.03 + ring * 0.02, 0, width, 0.06, width, if ring == 1 then "trim" else "stone", 45)
        end
        room.lamps = {}
        for _, x in { -1, 1 } do
            for _, z in { -1, 1 } do lamp(room, x * 31, z * 31) end
            lamp(room, x * 40.4, 0)
        end
        room.gate[3] = -24
        return room
    end },
}

-- How far a point is from the outside of a block.
local function away(solid: Solid, x: number, z: number): number
    local turn = math.rad(solid.turn)
    local dx, dz = x - solid.at[1], z - solid.at[3]
    local outX = math.max(math.abs(dx * math.cos(turn) - dz * math.sin(turn)) - solid.size[1] / 2, 0)
    local outZ = math.max(math.abs(dx * math.sin(turn) + dz * math.cos(turn)) - solid.size[3] / 2, 0)
    return math.sqrt(outX * outX + outZ * outZ)
end
-- The ground at a point with nothing else within `room` studs, or nil.
local function standAt(plan: Room, x: number, z: number, room: number): number?
    local ground = 0
    for _, solid in plan.solids do
        if solid.ground and away(solid, x, z) == 0 then
            ground = math.max(ground, solid.at[2] + solid.size[2] / 2)
        end
    end
    for _, solid in plan.solids do
        local top = solid.at[2] + solid.size[2] / 2
        -- An edge counts too: nobody arrives half over one.
        if (solid.ramp or top > ground or (solid.ground and top < ground and top > 0)) and away(solid, x, z) < room then
            return nil
        end
    end
    if ground > 0 then
        for _, corner in { { room, 0 }, { -room, 0 }, { 0, room }, { 0, -room } } do
            local held = false
            for _, solid in plan.solids do
                held = held or (solid.ground == true and solid.at[2] + solid.size[2] / 2 == ground and away(solid, x + corner[1], z + corner[2]) == 0)
            end
            if not held then
                return nil
            end
        end
    end
    return ground
end
local function isAway(points: { { number } }, x: number, z: number, room: number): boolean
    for _, point in points do
        if (point[1] - x) ^ 2 + (point[3] - z) ^ 2 < room * room then
            return false
        end
    end
    return true
end
-- The free point nearest to a wish, searched in squares around it.
local function near(plan: Room, x: number, z: number, room: number, fits: (number, number) -> boolean): { number }?
    local best: { number }?, shortest = nil, math.huge
    for dx = -16, 16, 2 do
        for dz = -16, 16, 2 do
            local far = dx * dx + dz * dz
            local ground = if far < shortest and fits(x + dx, z + dz) then standAt(plan, x + dx, z + dz, room) else nil
            if ground then
                best, shortest = { x + dx, ground, z + dz }, far
            end
        end
    end
    return best
end

local ENTRY_ROOM, PLACE_ROOM, PLACES_APART, GATE_ROOM = 18, 3.6, 6, 9
local COVER_ROOM, COVER_APART = 7.4, 10

-- Where enemies stand.
local function fill(room: Room)
    for _, wish in PLACES do
        local spot = near(room, math.round(wish[1] * room.width / 2), math.round(wish[2] * room.depth / 2), PLACE_ROOM, function(x, z)
            return isAway({ room.entry }, x, z, ENTRY_ROOM) and isAway({ room.gate }, x, z, 7) and isAway(room.spawns, x, z, PLACES_APART)
        end)
        table.insert(room.spawns, spot or { 0, 0, 0 })
    end
end

local function whole(of: WholeRooms.Whole): Plan
    local room: Room = {
        width = of.width, depth = of.depth, free = {}, solids = {}, decor = {}, lamps = {}, beams = {}, spawns = {},
        entry = table.clone(of.entry), gate = table.clone(of.gate), whole = of.asset,
    }
    for _, solid in of.solids do
        local made = add(room, solid.name, solid.at[1], solid.at[2], solid.at[3], solid.size[1], solid.size[2], solid.size[3], "stone", solid.turn)
        made.ground, made.ramp = solid.kind == "ground", solid.kind == "ramp"
    end
    local colors: { { number } } = {}
    room.lampColors = colors
    for _, light in of.lights do
        table.insert(if light.isKey then room.beams else room.lamps, light.at)
        if not light.isKey then
            table.insert(colors, light.color)
        end
    end
    for _, place in of.places do
        table.insert(room.spawns, table.clone(place))
    end
    return room
end

local function of(floor: number): Plan?
    local mix = RoomMix.of(floor)
    if not mix then
        return nil
    elseif WholeRooms[floor] then
        return whole(WholeRooms[floor])
    end
    local shape = shapes[mix.layout]
    local room = shape.build()
    for _, piece in room.decor do
        piece.plain = piece.look == "trim"
    end

    -- The landmark itself is never mirrored, only its place.
    local landmark, side = RoomLandmarks[mix.landmark], if mix.mirrored then -1 else 1
    room.landmark = { asset = landmark.asset, at = { shape.landmark[1] * side, 0, shape.landmark[2] } }
    for index, box in landmark.boxes do
        add(room, `Landmark{index}`, shape.landmark[1] + box[1] * side, box[4] / 2, shape.landmark[2] + box[2], box[3], box[4], box[5], "trim")
    end

    local halfX, halfZ = room.width / 2, room.depth / 2
    room.beams = {
        { room.entry[1], 17, room.entry[3] - 8 }, { 0, 19, if shape.landmark[2] > -10 then -20 else -2 },
        { shape.landmark[1], 12, shape.landmark[2] + 13 },
    }
    fill(room)

    -- Cover goes where it leaves the way free for the widest enemy.
    local sizes, placed = COVER_SIZE[mix.realm], {} :: { { number } }
    for index, wish in COVER_AT[mix.cover] do
        local size = sizes[(index + floor) % #sizes + 1]
        local half = math.sqrt(size[1] ^ 2 + size[3] ^ 2) / 2
        -- A step aside that differs from floor to floor.
        local x = wish[1] * halfX + (floor * 7 + index * 3) % 5 - 2
        local z = wish[2] * halfZ + (floor * 3 + index * 5) % 5 - 2
        local spot = near(room, math.round(x), math.round(z), half + COVER_ROOM, function(px, pz)
            return isAway({ room.entry }, px, pz, 11) and isAway({ room.gate }, px, pz, GATE_ROOM + half)
                and isAway(room.spawns, px, pz, half + 3.4) and isAway(placed, px, pz, COVER_APART)
        end)
        if spot and #placed < 6 then
            table.insert(placed, spot)
            local turn = ((floor * 5 + index * 2) % 4) * 15 - 22.5
            add(room, `Cover{index}`, spot[1], spot[2] + size[2] / 2, spot[3], size[1], size[2], size[3], if index % 2 == 0 then "trim" else "stone", turn)
            adorn(room, spot[1], spot[2] + size[2], spot[3], size[1] + 0.5, 0.4, size[3] + 0.5, "trim", turn)
            room.decor[#room.decor].plain = true
        end
    end

    if mix.mirrored then
        for _, list in { room.solids, room.decor } :: { { any } } do
            for _, piece in list do
                piece.at[1], piece.turn = -piece.at[1], -piece.turn
                if piece.tilt then piece.tilt = -piece.tilt end
            end
        end
        for _, list in { room.spawns, room.lamps, room.beams, { room.entry, room.gate } } do
            for _, point in list do point[1] = -point[1] end
        end
    end
    return room
end

-- The arena of Limitless: a flat square with eight ways in for the enemies and the player in the middle. Nothing solid stands
-- within 42 studs of the middle, so any fight and any boss has room. Gemini's model will cover it.
local ARENA_SIZE, WAYS, WAY_AT, ARCH_AT = 100, 8, 38, 45.5
local function arena(): Plan
    local room = shell(ARENA_SIZE, ARENA_SIZE)
    room.entry, room.gate = { 0, 0, 0 }, { 0, 0, 0 }
    for index = 0, WAYS - 1 do
        local angle = index * 2 * math.pi / WAYS
        local x, z = math.sin(angle), -math.cos(angle)
        -- A piece `side` studs along the arch, turned like it.
        local turn = -math.deg(angle)
        local function at(out: number, side: number): (number, number)
            return x * out + math.cos(angle) * side, z * out + math.sin(angle) * side
        end
        table.insert(room.spawns, { x * WAY_AT, 0, z * WAY_AT })
        for _, side in { -1, 1 } do
            local px, pz = at(ARCH_AT, side * 4.6)
            add(room, `Arch{index}{if side < 0 then "L" else "R"}`, px, 6.5, pz, 2, 13, 2, "trim", turn)
            local gx, gz = at(ARCH_AT - 1.05, side * 3.5)
            adorn(room, gx, 6, gz, 0.3, 11, 0.3, "glow", turn)
        end
        local lx, lz = at(ARCH_AT, 0)
        adorn(room, lx, 13.6, lz, 12.4, 1.8, 2.4, "trim", turn)
        adorn(room, lx, 15, lz, 5, 1.4, 1.6, "metal", turn)
        local sx, sz = at(ARCH_AT - 1.05, 0)
        adorn(room, sx, 11.7, sz, 7.3, 0.3, 0.3, "glow", turn)
        -- The way in on the floor, up to the ring.
        local wx, wz = at(31, 0)
        adorn(room, wx, 0.03, wz, 5, 0.06, 22, "trim", turn)
    end
    -- Two rings in the floor, so a player always sees how far the middle is.
    for _, ring in { { 20, 24, "glow", 0.25 }, { 12, 16, "trim", 1.4 } } :: { { any } } do
        local radius: number, pieces: number, look: string, width: number = ring[1], ring[2], ring[3], ring[4]
        for index = 0, pieces - 1 do
            local angle = index * 2 * math.pi / pieces
            adorn(room, math.sin(angle) * radius, 0.05, -math.cos(angle) * radius, 2 * math.pi * radius / pieces + 0.1, 0.06, width, look, -math.deg(angle))
        end
    end
    room.beams = { { 0, 19, 0 }, { 26, 17, 26 }, { -26, 17, -26 } }
    return room
end

-- The names of the uploaded models a floor needs from the server: the whole room, or its landmark.
local function models(floor: number): { string }
    local plan = of(floor)
    if not plan then
        return {}
    end
    return if plan.whole then { plan.whole, plan.whole .. "_roof" } elseif plan.landmark then { plan.landmark.asset } else {}
end

return table.freeze({ of = of, arena = arena, models = models })
