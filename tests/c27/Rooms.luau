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
    local nave: Room = {
        size = {52,96}, entry = {0,0,36},
        waves = {{{-6,0,14},{6,0,14}}, {{-8,2,-35},{6,2,-35}}},
        -- #103 9d1f396. Floor comes from size. The seventh value marks a north-up wedge.
        blocks = {
            {-16,1,0,12,2,4}, {-16,1,18,12,2,4}, {-16,1,-13,12,2,4},
            {16,1,0,12,2,4}, {16,1,18,12,2,4}, {16,2,-13,8,4,10},
            {0,3.05,-31,2,2.1,1.8}, {0,1,-24,24,2,8,1}, {0,1,-38,52,2,20},
            {-24.2,12,0,2,24,96}, {24.2,12,0,2,24,96},
            {0,12,-46.9,50.4,24,2}, {0,12,46.6,50.4,24,2},
        },
    }
    return {
        {size={arena.width,arena.depth}, entry={arena.entranceOffset.x,0,arena.entranceOffset.z},
            waves={{slot(1),slot(2)},{slot(3),slot(4)}}, blocks={}},
        nave,
        {size={72,72}, entry={0,0,28}, waves={{{-22,0,0},{22,0,0},{0,0,0}}}, blocks={}},
        {size={80,80}, entry={0,0,31},
            waves={{{-5,0,17},{5,0,17}},{{-28,3,0},{28,3,0},{0,0,-12}}},
            blocks={{-30,1.5,0,12,3,36},{30,1.5,0,12,3,36},
                {-9,1,-11,3,2,3},{11,1,-8,3,2,3},{-11,1,8,3,2,3},{9,1,11,3,2,3}}},
        {size={90,90}, entry={0,0,30}, waves={{{0,0,-18}}}, blocks={}},
    }
end
return build
