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
    -- Center, size, optional wedge yaw in degrees. Blender (x,y,z) maps to (x,z,-y).
    return {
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
                {0,1,-24,24,2,8,180}, -- DaisRamp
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
        -- #112 050aa92
        {size={84,84}, entry={0,0,31},
            waves={{{-5,0,17},{5,0,17}},{{-28,3,0},{28,3,0},{0,0,-12}}},
            blocks={
                {0,-1,0,84,2,84}, -- CenterFloor
                {-33,1.5,0,18,3,40}, -- WestGallery
                {33,1.5,0,18,3,40}, -- EastGallery
                {-18,1.5,-12,12,3,12,-90}, -- WestRamp_N
                {-18,1.5,12,12,3,12,-90}, -- WestRamp_S
                {18,1.5,-12,12,3,12,90}, -- EastRamp_N
                {18,1.5,12,12,3,12,90}, -- EastRamp_S
                {-29.5,5.25,-20.5,11,4.5,1}, -- WestGalleryEdge_N
                {-29.5,5.25,20.5,11,4.5,1}, -- WestGalleryEdge_S
                {29.5,5.25,-20.5,11,4.5,1}, -- EastGalleryEdge_N
                {29.5,5.25,20.5,11,4.5,1}, -- EastGalleryEdge_S
                {-8.5,1.1,-9.5,3.2,2.2,3.2}, -- ChoirStone_NW
                {8.5,1.1,-9.5,3.2,2.2,3.2}, -- ChoirStone_NE
                {-8.5,1.1,9.5,3.2,2.2,3.2}, -- ChoirStone_SW
                {8.5,1.1,9.5,3.2,2.2,3.2}, -- ChoirStone_SE
            }},
        -- #115 0f0e945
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
end
return build
