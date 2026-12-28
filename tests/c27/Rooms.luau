--!strict
-- Feet in studs, north is -Z. Blocks are staging geometry, never import instructions.
type Point = {number}
export type Room = {size: Point, entry: Point, waves: {{Point}}, blocks: {{number}}}
-- Accept the frozen Layout.arena across both Luau solvers.
local function build(arena: any): {Room}
    local function slot(i: number): Point
        local p = arena.spawnOffsets[i]
        return {p.x, p.y, p.z}
    end
    -- Center, size, optional yaw in degrees, optional 1 for a wedge. Blender (x,y,z) maps to (x,z,-y).
    local rooms: {Room} = {
        {size={arena.width,arena.depth}, entry={arena.entranceOffset.x,0,arena.entranceOffset.z},
            waves={{slot(1),slot(2)},{slot(3),slot(4)}},
            blocks={{0,-1,0,arena.width,2,arena.depth}}},
        -- #103 50942d2
        {size={52,96}, entry={0,0,36},
            waves={{{-6,0,14},{6,0,14}},{{-8,2,-35},{6,2,-35}}},
            blocks={
                {0,-1,0,52,2,96}, -- Floor
                {-16,1,0,12,2,4}, -- WestPew
                {-16,1,18,12,2,4}, -- WestPew_2
                {-16,1,-13,12,2,4}, -- WestPew_3
                {16,1,0,12,2,4}, -- EastPew
                {16,1,18,12,2,4}, -- EastPew_2
                {16,2,-13,8,4,10}, -- EastCollapsedColumn
                {0,3.05,-31,2,2.1,1.8}, -- DaisLectern
                {0,1,-24,24,2,8,180,1}, -- DaisRamp
                {0,1,-38,52,2,20}, -- NorthDais
                {-24.2,12,0,2,24,96}, -- WestWall
                {24.2,12,0,2,24,96}, -- EastWall
                {0,12,-46.9,50.4,24,2}, -- NorthWall
                {0,12,46.6,50.4,24,2}, -- SouthWall
            }},
        -- #106 33b48c0
        {size={72,72}, entry={0,0,28},
            waves={{{-22,0,0},{22,0,0},{0,0,0}}},
            blocks={
                {0,-1,0,24,2,72}, -- Floor_NS
                {0,-1,0,72,2,24}, -- Floor_EW
                {-12.5,12,-24,1,24,24}, -- BridgeEdge_NorthWest
                {12.5,12,-24,1,24,24}, -- BridgeEdge_NorthEast
                {-12.5,12,24,1,24,24}, -- BridgeEdge_SouthWest
                {12.5,12,24,1,24,24}, -- BridgeEdge_SouthEast
                {-24,12,-12.5,24,24,1}, -- BridgeEdge_WestNorth
                {-24,12,12.5,24,24,1}, -- BridgeEdge_WestSouth
                {24,12,-12.5,24,24,1}, -- BridgeEdge_EastNorth
                {24,12,12.5,24,24,1}, -- BridgeEdge_EastSouth
                {-10.2,1.1,-10.2,2.2,2.2,2.2}, -- ReliquaryPost_NW
                {10.2,1.1,-10.2,2.2,2.2,2.2}, -- ReliquaryPost_NE
                {-10.2,1.1,10.2,2.2,2.2,2.2}, -- ReliquaryPost_SW
                {10.2,1.1,10.2,2.2,2.2,2.2}, -- ReliquaryPost_SE
                {-33,1.1,-7.5,2,2.2,4.6}, -- ReliquaryBier_WestNorth
                {-33,1.1,7.5,2,2.2,4.6}, -- ReliquaryBier_WestSouth
                {33,1.1,-7.5,2,2.2,4.6}, -- ReliquaryBier_EastNorth
                {33,1.1,7.5,2,2.2,4.6}, -- ReliquaryBier_EastSouth
                {0,12,-34.8,72,24,2}, -- NorthWall
                {0,12,34.6,72,24,2}, -- SouthWall
                {-34.8,12,0,2,24,72}, -- WestWall
                {34.8,12,0,2,24,72}, -- EastWall
            }},
        -- #112 ed36c3b
        {size={84,84}, entry={0,0,31},
            waves={{{-5,0,17},{5,0,17}},{{-28,3,0},{28,3,0},{0,0,-12}}},
            blocks={
                {0,-1,0,84,2,84}, -- CenterFloor
                {-33,1.5,0,18,3,40}, -- WestGallery
                {33,1.5,0,18,3,40}, -- EastGallery
                {-18,1.5,-12,12,3,12,-90,1}, -- WestRamp_N
                {-18,1.5,12,12,3,12,-90,1}, -- WestRamp_S
                {18,1.5,-12,12,3,12,90,1}, -- EastRamp_N
                {18,1.5,12,12,3,12,90,1}, -- EastRamp_S
                {-29.5,5.25,-20.5,11,4.5,1}, -- WestGalleryEdge_N
                {-29.5,5.25,20.5,11,4.5,1}, -- WestGalleryEdge_S
                {29.5,5.25,-20.5,11,4.5,1}, -- EastGalleryEdge_N
                {29.5,5.25,20.5,11,4.5,1}, -- EastGalleryEdge_S
                {-8.5,1.1,-9.5,3.2,2.2,3.2}, -- ChoirStone_NW
                {8.5,1.1,-9.5,3.2,2.2,3.2}, -- ChoirStone_NE
                {-8.5,1.1,9.5,3.2,2.2,3.2}, -- ChoirStone_SW
                {8.5,1.1,9.5,3.2,2.2,3.2}, -- ChoirStone_SE
            }},
        -- #115 05b6768
        {size={90,90}, entry={0,0,30},
            waves={{{0,0,-18}}},
            blocks={
                {0,-1,0,90,2,90}, -- Floor
                {0,14,-45,92,28,2}, -- NorthWall
                {0,14,45,92,28,2}, -- SouthWall
                {-45,14,0,2,28,92}, -- WestWall
                {45,14,0,2,28,92}, -- EastWall
                {-44,14,-44,6,28,6}, -- Corner_NW
                {44,14,-44,6,28,6}, -- Corner_NE
                {-44,14,44,6,28,6}, -- Corner_SW
                {44,14,44,6,28,6}, -- Corner_SE
            }},
    }
    -- Kit coordinates are rounded to the nearest thousandth before conversion.
    local function bay(index: number, radius: number, height: number, length: number)
        local yaw = index * 22.5
        local angle = math.rad(yaw)
        local x = math.round(radius * math.cos(angle) * 1000) / 1000
        local z = -math.round(radius * math.sin(angle) * 1000) / 1000
        table.insert(rooms[4].blocks, {x,height/2,z,2,height,length,yaw})
    end
    for i = 0, 15 do bay(i,41,24,18) end
    for _, i in {1,3,6,9,14} do bay(i,38.9,20,8) end
    for _, z in {-22,22} do
        for _, x in {-22,22} do
            table.insert(rooms[5].blocks, {x,12,z,6,24,6})
        end
    end
    return rooms
end
return build
