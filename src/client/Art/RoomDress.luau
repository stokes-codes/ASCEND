--!strict
-- Which uploaded pieces cover the plain blocks of a mixed room, and where. Numbers only; RoomDresser makes them.
-- Every floor wears Gemini's kit of its realm. Joshua, 2027-01-01, on violet walls in the forge: "on floor 11 some of the
-- graphics are weird". Every third floor wore the pieces of Floors 2 to 5 until then.
local KitIndex = require("./KitIndex")

export type Solid = { name: string, at: { number }, size: { number }, turn: number }
-- `at` is the foot of the piece, `turn` in degrees. `on` is the block it covers, `width` how much of a wall. `asset`: one of
-- Gemini's models. Details are left out where there is no power to spare.
export type Placed = {
    kind: "Wall" | "Pillar" | "Floor" | "Cover" | "Stair" | "Light" | "Detail", on: string,
    at: { number }, turn: number, scale: { number }, width: number, asset: string,
}
-- One of them, as big as it was made.
type Group = { size: { number }, asset: string, middle: { number } }
-- What a realm is built from. `walls` take turns from floor to floor, `accents` along one wall. The low cover is for blocks
-- up to LOW studs high.
type Realm = {
    name: string, walls: { string }, accents: { string }, pillars: { string }, floors: { string }, low: { string }, tall: { string },
    stair: string, sconce: string, lantern: string, detail: string,
}
local FIRST, TOP, REALM = 6, 100, 25
local REALMS: { Realm } = {
    {
        name = "Depths", walls = { "wall_riveted", "wall_furnace_bay", "wall_buttress", "wall_arch_opening" },
        accents = { "wall_broken", "wall_arch_opening", "wall_furnace_bay", "wall_buttress" }, pillars = { "col_whole", "col_chained" },
        floors = { "floor_slate", "floor_cobble_seam", "floor_iron_plate", "floor_grate" }, low = { "cover_slag_bin", "cover_iron_brazier_wall" },
        tall = { "cover_bellows_rack", "cover_anvil_block", "col_broken" }, stair = "stair_2stud", sconce = "light_wall_sconce",
        lantern = "light_floor_brazier", detail = "high_forgotten_depths",
    },
    {
        name = "Crimson", walls = { "wall_lancet_pane", "wall_mirrored_rib", "wall_pointed_arch", "wall_rose_window" },
        accents = { "wall_rose_window", "wall_shattered_pane", "wall_lancet_pane", "wall_mirrored_rib" },
        pillars = { "col_clustered_pier", "col_ribbon_banner" },
        floors = { "floor_checker_marble", "floor_mirror_hex", "floor_vein_trim", "floor_glass_grate" }, low = { "cover_mirror_pew", "cover_reliquary_rail" },
        tall = { "cover_lectern_plinth", "cover_shard_cluster", "col_shattered_spire" }, stair = "stair_2stud_grand", sconce = "light_lancet_sconce",
        lantern = "light_prism_candelabra", detail = "high_crimson_abyss",
    },
    {
        name = "Shattered", walls = { "wall_ashlar_rift", "wall_keystone_bay", "wall_surveyor_gauge", "wall_rift_arch" },
        accents = { "wall_sheared_breach", "wall_rift_arch", "wall_ashlar_rift", "wall_keystone_bay" },
        pillars = { "col_floating_keystone", "col_plumb_column", "col_surveyor_pillar" },
        floors = { "floor_survey_grid", "floor_shifted_slab", "floor_rift_channel", "floor_chasm_grate" }, low = { "cover_datum_block", "cover_transit_table" },
        tall = { "cover_wedge_barricade", "cover_fallen_lintel" }, stair = "stair_2stud_offset", sconce = "light_plumb_sconce",
        lantern = "light_beacon_pylon", detail = "high_shattered_realm",
    },
    {
        name = "Fallen", walls = { "wall_royal_panel", "wall_crown_niche", "wall_bastion_arch", "wall_crenelated_parapet" },
        accents = { "wall_crown_niche", "wall_royal_panel", "wall_fallen_battlement", "wall_bastion_arch" },
        pillars = { "col_fluted_royal", "col_banner_standard" },
        floors = { "floor_pale_parquet", "floor_crest_border", "floor_cracked_hall", "floor_drain_portcullis" },
        low = { "cover_sarcophagus_low", "cover_shield_rail" }, tall = { "cover_lion_plinth", "cover_crown_brazier", "col_broken_crown" },
        stair = "stair_2stud_swept", sconce = "light_crown_sconce", lantern = "light_honor_lantern", detail = "high_fallen_kingdom",
    },
}
-- The blocks under Gemini's walls are twice as high as the walls are. The face of a wall is this far before its middle, less a hair.
local TWICE, SUNK = 2, 0.75
-- Floor tiles about this wide, and what counts as low.
local TILE = 15
local LOW: { number } = { 3, 3, 4, 3 }
-- A lamp this near to a wall hangs on it. The models of the lamps are made for smaller rooms.
local NEAR_WALL, LAMP = 3.5, 1.7
-- Lower blocks would squash a wall bay, narrower ones have no room for it.
local WALL_HEIGHT, WALL_WIDTH = 20, 7

local function realmOf(floor: number): Realm?
    return if floor >= FIRST and floor <= TOP then REALMS[math.ceil(floor / REALM)] else nil
end
-- What its walls are made of, nil for a floor that is not mixed.
local function kitOf(floor: number): string?
    local realm = realmOf(floor)
    return if realm then `{realm.name} {floor % #realm.walls + 1}` else nil
end
local function pick(list: { string }, number: number): string
    return list[number % #list + 1]
end

-- One of Gemini's models with its own size.
local models: { [string]: Group } = {}
local function model(asset: string): Group
    local known = models[asset]
    if known then
        return known
    end
    local low, high = { math.huge, math.huge, math.huge }, { -math.huge, -math.huge, -math.huge }
    local found = KitIndex.find(asset)
    assert(found, asset)
    for _, piece in found.pieces do
        for axis = 1, 3 do
            low[axis] = math.min(low[axis], piece.at[axis] - piece.size[axis] / 2)
            high[axis] = math.max(high[axis], piece.at[axis] + piece.size[axis] / 2)
        end
    end
    local made: Group = {
        asset = asset, size = { high[1] - low[1], high[2] - low[2], high[3] - low[3] },
        middle = { (low[1] + high[1]) / 2, 0, (low[3] + high[3]) / 2 },
    }
    models[asset] = made
    return made
end

local function isPillar(name: string): boolean
    return string.find(name, "^Pier") ~= nil or string.find(name, "^Column") ~= nil or string.find(name, "^Great") ~= nil
        or string.find(name, "^Arcade") ~= nil or string.find(name, "^Post") ~= nil
end
local function isGround(name: string): boolean
    return name == "Floor" or name == "Terrace"
end

-- Every model of Gemini's a floor needs.
local function assets(floor: number): { string }
    local realm = realmOf(floor)
    if not realm then
        return {}
    end
    local list = {
        pick(realm.walls, floor), pick(realm.accents, floor), pick(realm.floors, floor), pick(realm.floors, floor + 1),
        realm.stair, realm.sconce, realm.lantern, realm.detail .. "_cornice_crown_trim", realm.detail .. "_wall_relief_panel",
        realm.detail .. "_pillar_filigree_collar", realm.detail .. "_sconce_bracket_accent",
    }
    for _, several in { realm.pillars, realm.low, realm.tall } do
        for _, asset in several do
            table.insert(list, asset)
        end
    end
    return list
end

-- `lamps` is where the server wants light. `power`: there is some to spare.
local function plan(solids: { Solid }, floor: number, lamps: { { number } }, power: boolean): { Placed }
    local realm = assert(realmOf(floor), "not a mixed floor")
    local stair = model(realm.stair)
    local placed: { Placed } = {}
    local columnsSoFar = 0
    local halfX, halfZ = 0, 0
    for _, solid in solids do
        if solid.name == "Floor" then
            halfX, halfZ = solid.size[1] / 2 - 2, solid.size[3] / 2 - 2
        end
    end
    local function put(kind: any, on: Solid, what: Group, x: number, y: number, z: number, turn: number, scale: { number }, width: number)
        table.insert(placed, {
            kind = kind, on = on.name,
            at = { x, y, z }, turn = turn, scale = scale, width = width, asset = what.asset,
        } :: Placed)
    end
    -- One of Gemini's models around the middle of a block.
    local function fit(kind: any, on: Solid, asset: string, y: number, scale: { number })
        local what = model(asset)
        local middle, turn = what.middle, math.rad(on.turn)
        local side, front = middle[1] * scale[1], middle[3] * scale[3]
        put(kind, on, what, on.at[1] - side * math.cos(turn) - front * math.sin(turn), y, on.at[3] + side * math.sin(turn) - front * math.cos(turn),
            on.turn, scale, 0)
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
        local up = solid.size[2] / 12
        local wide = if length < 8 * TWICE then 8 else 8 * TWICE
        local bays = math.max(1, math.floor(length / wide + 0.7))
        local width = length / bays
        for index = 1, bays do
            local along = (index - (bays + 1) / 2) * width
            local function hang(kind: any, asset: string, out: number, turned: number, scale: { number })
                put(kind, solid, model(asset), x + outZ * along + outX * out, solid.at[2] - solid.size[2] / 2, z - outX * along + outZ * out,
                    solid.turn + side + turned, scale, if kind == "Wall" then width else 0)
            end
            local isAccent = index % 3 == 2
            hang("Wall", pick(if isAccent then realm.accents else realm.walls, floor), -SUNK, 0, { width / 8, up, 1 })
            if power and wide > 8 then
                -- The details face the other way.
                hang("Detail", realm.detail .. "_cornice_crown_trim", 0, 180, { width / 8.4, up, 1 })
                if index % 3 == 0 then
                    hang("Detail", realm.detail .. "_wall_relief_panel", 0, 180, { width / 12, up * 0.8, 1 })
                end
            end
        end
    end

    for _, solid in solids do
        local size, foot = solid.size, solid.at[2] - solid.size[2] / 2
        if string.find(solid.name, "Ramp") then
            -- Flights of steps, each two studs high.
            local across, flights = math.max(1, math.round(size[1] / 6)), math.max(1, math.round(size[2] / 2))
            local turn = math.rad(solid.turn)
            for step = 1, flights do
                local along = ((step - 0.5) / flights - 0.5) * size[3]
                for index = 1, across do
                    local aside = ((index - 0.5) / across - 0.5) * size[1]
                    put("Stair", solid, stair, solid.at[1] + math.cos(turn) * aside + math.sin(turn) * along, foot + (step - 1) * size[2] / flights,
                        solid.at[3] - math.sin(turn) * aside + math.cos(turn) * along, solid.turn + 180,
                        { size[1] / across / 4, size[2] / flights / 2, size[3] / flights / 4 }, 0)
                end
            end
        elseif isGround(solid.name) then
            local columns, rows = math.max(1, math.round(size[1] / TILE)), math.max(1, math.round(size[3] / TILE))
            for column = 1, columns do
                for row = 1, rows do
                    -- A border of the floor's other pattern.
                    local isEdge = column == 1 or row == 1 or column == columns or row == rows
                    put("Floor", solid, model(pick(realm.floors, if isEdge then floor + 1 else floor)),
                        solid.at[1] + ((column - 0.5) / columns - 0.5) * size[1], solid.at[2] + size[2] / 2 + 0.03,
                        solid.at[3] + ((row - 0.5) / rows - 0.5) * size[3], 0, { size[1] / columns / 4, 1, size[3] / rows / 4 }, 0)
                end
            end
        elseif isPillar(solid.name) then
            -- They take turns in pairs, one on each side.
            local asset = pick(realm.pillars, floor + columnsSoFar // 2)
            columnsSoFar += 1
            -- What hangs off one side of a column does not count.
            local wide = math.min(model(asset).size[1], model(asset).size[3])
            local scale = { size[1] * 1.15 / wide, size[2] / 12, size[3] * 1.15 / wide }
            put("Pillar", solid, model(asset), solid.at[1], foot, solid.at[3], solid.turn, scale, 0)
            if string.find(solid.name, "^Post") then
                -- They end below the ceiling and carry a light.
                put("Light", solid, model(realm.lantern), solid.at[1], foot + size[2], solid.at[3], solid.turn, { 1.3, 1.3, 1.3 }, 0)
            end
            if power then
                fit("Detail", solid, realm.detail .. "_pillar_filigree_collar", foot, { size[1] * 1.3 / 2.28, size[2] / 12, size[3] * 1.3 / 2.28 })
            end
        elseif string.find(solid.name, "^Cover") then
            local number = (tonumber(string.match(solid.name, "%d+")) or 0) // 2 + floor
            local asset = pick(if size[2] > LOW[math.ceil(floor / REALM)] then realm.tall else realm.low, number)
            local own = model(asset).size
            fit("Cover", solid, asset, foot, { size[1] / own[1], size[2] / own[2], size[3] / own[3] })
        elseif size[2] >= WALL_HEIGHT and not string.find(solid.name, "^Landmark") then
            face(solid, 0, size[1], size[3])
            face(solid, 180, size[1], size[3])
            face(solid, 90, size[3], size[1])
            face(solid, -90, size[3], size[1])
        end
    end
    local bays = table.clone(placed)
    for index, lamp in lamps do
        local best: Placed?, nearest, bestAlong = nil, NEAR_WALL, 0
        for _, bay in bays do
            if bay.kind == "Wall" then
                local turn = math.rad(bay.turn)
                local dx, dz = lamp[1] - bay.at[1], lamp[3] - bay.at[3]
                local out, along = dx * math.sin(turn) + dz * math.cos(turn) - SUNK, dx * math.cos(turn) - dz * math.sin(turn)
                if out > -1 and out < nearest and math.abs(along) <= bay.width / 2 + 0.01 then
                    best, nearest, bestAlong = bay, out, along
                end
            end
        end
        if best then
            local turn = math.rad(best.turn)
            local out = SUNK + 0.35
            local x = best.at[1] + math.sin(turn) * out + math.cos(turn) * bestAlong
            local z = best.at[3] + math.cos(turn) * out - math.sin(turn) * bestAlong
            local on = { name = "Lamp" .. index, at = lamp, size = { 1, 1, 1 }, turn = 0 }
            -- The flame is where the light is.
            put("Light", on, model(realm.sconce), x + math.sin(turn) * 0.5 * LAMP, lamp[2] - 1.2 * LAMP, z + math.cos(turn) * 0.5 * LAMP, best.turn, { LAMP, LAMP, LAMP }, 0)
            if power then
                put("Detail", on, model(realm.detail .. "_sconce_bracket_accent"), x, lamp[2] - 9, z, best.turn + 180, { 1, 1, 1 }, 0)
            end
        end
    end
    -- Two that stand beside the way in, at the south wall.
    for _, side in { -1, 1 } do
        local on = { name = "Lantern" .. side, at = { side * 6.5, 0, halfZ - 1.8 }, size = { 1, 1, 1 }, turn = 0 }
        put("Light", on, model(realm.lantern), on.at[1], 0, on.at[3], 180, { 1.3, 1.3, 1.3 }, 0)
    end
    return placed
end

-- The blocks that are not seen once their piece is there. Walls and floors stay behind theirs.
local function hidden(solids: { Solid }): { string }
    local names = {}
    for _, solid in solids do
        if isPillar(solid.name) or string.find(solid.name, "^Cover") or string.find(solid.name, "Ramp") then
            table.insert(names, solid.name)
        end
    end
    return names
end

return table.freeze({ kitOf = kitOf, assets = assets, plan = plan, hidden = hidden })
