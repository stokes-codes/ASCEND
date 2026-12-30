--!strict
-- Which uploaded pieces of Floors 2 to 5 cover the plain blocks of a mixed room, and where. Numbers only; RoomDresser
-- makes them. Joshua approved these pieces for their own floors, and that rooms may be mixed from what exists.
local FloorLayout = require("./FloorLayout")

export type Solid = { name: string, at: { number }, size: { number }, turn: number }
-- `at` is the foot of the piece, `turn` in degrees. `on` is the block it covers, `width` how much of a wall.
export type Placed = {
    kind: "Wall" | "Pillar" | "Floor" | "Cover", on: string, floor: number, pieces: { string },
    at: { number }, turn: number, scale: { number }, width: number,
}
-- A group of pieces that belong together, as big as it was made.
type Group = { floor: number, pieces: { string }, size: { number } }
type Kit = { wall: Group, pillar: Group, ground: Group, low: Group, tall: Group }

local function group(floor: number, name: string, width: number, height: number, depth: number): Group
    local pieces: { string } = {}
    for piece in FloorLayout.floors[floor].pieces do
        if string.match(piece, "^(.-)_%d+$") == name then
            table.insert(pieces, piece)
        end
    end
    table.sort(pieces)
    return { floor = floor, pieces = pieces, size = { width, height, depth } }
end

local GREAT_PILLAR, SLIM_PILLAR = group(5, "M4", 6.1, 24, 6.1), group(2, "M4", 2.6, 24, 2.6)
local SANCTUM, NAVE = group(5, "M8", 90, 2, 90), group(2, "M7", 52, 2, 96)
local TOMB, CUBE = group(3, "M7", 4.6, 2.2, 2), group(3, "M8", 2.2, 2.2, 2.2)
local PEW, FONT = group(2, "M3", 11.6, 2.2, 3.4), group(4, "M1", 3.2, 2.2, 3.2)
local KITS: { [string]: Kit } = {
    Well = { wall = group(5, "M2", 30, 28, 1), pillar = GREAT_PILLAR, ground = SANCTUM, low = TOMB, tall = CUBE },
    Nave = { wall = group(2, "M1", 12, 24, 1), pillar = SLIM_PILLAR, ground = NAVE, low = PEW, tall = FONT },
    Choir = { wall = group(4, "M8", 17, 24, 1), pillar = GREAT_PILLAR, ground = SANCTUM, low = PEW, tall = FONT },
    Span = { wall = group(3, "M3", 24, 24, 1), pillar = GREAT_PILLAR, ground = SANCTUM, low = TOMB, tall = CUBE },
}
-- Ashen Forge, Crimson Abyss, Shattered Realm, Fallen Kingdom. Floor by floor from one to the next.
local REALM_KITS = { { "Well", "Nave", "Span" }, { "Choir", "Nave", "Well" }, { "Span", "Well", "Choir" }, { "Nave", "Choir", "Span" } }
local FIRST, TOP, REALM = 6, 100, 25
-- Lower blocks would squash a wall bay, narrower ones have no room for it.
local WALL_HEIGHT, WALL_WIDTH = 20, 7
-- A bay squeezed further than this gives way to the narrow one, and a slim pillar this wide to the great one.
local SQUEEZED, WIDE_PILLAR = 0.6, 5

local function kitOf(floor: number): string?
    if floor < FIRST or floor > TOP then
        return nil
    end
    local kits = REALM_KITS[math.ceil(floor / REALM)]
    return kits[floor % #kits + 1]
end

local function isPillar(name: string): boolean
    return string.find(name, "^Pier") ~= nil or string.find(name, "^Column") ~= nil or string.find(name, "^Great") ~= nil
        or string.find(name, "^Arcade") ~= nil
end
local function isGround(name: string): boolean
    return name == "Floor" or name == "Terrace"
end

-- Wall bays of this floor were made facing +x.
local function isSideways(floor: number): boolean
    return floor == KITS.Nave.wall.floor
end

-- Every piece a floor needs.
local function pieces(floor: number): { { floor: number, name: string } }
    local kit = KITS[kitOf(floor) :: string]
    local list, listed = {}, {} :: { [Group]: boolean }
    for _, part in { kit.wall, KITS.Nave.wall, kit.pillar, GREAT_PILLAR, kit.ground, kit.low, kit.tall } do
        if not listed[part] then
            listed[part] = true
            for _, name in part.pieces do
                table.insert(list, { floor = part.floor, name = name })
            end
        end
    end
    return list
end

local function plan(solids: { Solid }, floor: number): { Placed }
    local kit = KITS[kitOf(floor) :: string]
    local placed: { Placed } = {}
    local halfX, halfZ = 0, 0
    for _, solid in solids do
        if solid.name == "Floor" then
            halfX, halfZ = solid.size[1] / 2 - 2, solid.size[3] / 2 - 2
        end
    end
    local function put(kind: any, on: Solid, what: Group, x: number, y: number, z: number, turn: number, scale: { number }, width: number)
        table.insert(placed, {
            kind = kind, on = on.name, floor = what.floor, pieces = what.pieces,
            at = { x, y, z }, turn = turn, scale = scale, width = width,
        } :: Placed)
    end

    -- The side of a block, if a player can see it.
    local function face(solid: Solid, side: number, length: number, thick: number)
        if length < WALL_WIDTH then
            return
        end
        local turn = math.rad(solid.turn + side)
        local outX, outZ = math.sin(turn), math.cos(turn)
        local x, z = solid.at[1] + outX * thick / 2, solid.at[3] + outZ * thick / 2
        if math.abs(x + outX) > halfX or math.abs(z + outZ) > halfZ then
            return
        end
        local bay = if length / kit.wall.size[1] < SQUEEZED then KITS.Nave.wall else kit.wall
        local bays = math.max(1, math.round(length / bay.size[1]))
        local width = length / bays
        for index = 1, bays do
            local along = (index - (bays + 1) / 2) * width
            -- A hair in front of the block, so the two never flicker.
            put("Wall", solid, bay, x + outZ * along + outX * 0.05, solid.at[2] - solid.size[2] / 2, z - outX * along + outZ * 0.05,
                solid.turn + side, { width / bay.size[1], solid.size[2] / bay.size[2], 1 }, width)
        end
    end

    for _, solid in solids do
        local size, foot = solid.size, solid.at[2] - solid.size[2] / 2
        if isGround(solid.name) then
            local what = kit.ground
            put("Floor", solid, what, solid.at[1], solid.at[2] + size[2] / 2 + 0.02, solid.at[3], solid.turn,
                { size[1] / what.size[1], 1, size[3] / what.size[3] }, 0)
        elseif isPillar(solid.name) then
            local what = if size[1] > WIDE_PILLAR then GREAT_PILLAR else kit.pillar
            put("Pillar", solid, what, solid.at[1], foot, solid.at[3], solid.turn,
                { size[1] * 1.15 / what.size[1], size[2] / what.size[2], size[3] * 1.15 / what.size[3] }, 0)
        elseif string.find(solid.name, "^Cover") then
            local what = if size[2] > 3 then kit.tall else kit.low
            put("Cover", solid, what, solid.at[1], foot, solid.at[3], solid.turn,
                { size[1] / what.size[1], size[2] / what.size[2], size[3] / what.size[3] }, 0)
        elseif size[2] >= WALL_HEIGHT and not string.find(solid.name, "^Landmark") then
            face(solid, 0, size[1], size[3])
            face(solid, 180, size[1], size[3])
            face(solid, 90, size[3], size[1])
            face(solid, -90, size[3], size[1])
        end
    end
    return placed
end

-- The blocks that are not seen once their piece is there. Walls and floors stay behind theirs.
local function hidden(solids: { Solid }): { string }
    local names = {}
    for _, solid in solids do
        if isPillar(solid.name) or string.find(solid.name, "^Cover") then
            table.insert(names, solid.name)
        end
    end
    return names
end

return table.freeze({ kitOf = kitOf, plan = plan, pieces = pieces, hidden = hidden, isSideways = isSideways })
