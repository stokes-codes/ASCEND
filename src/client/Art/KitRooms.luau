--!strict
-- Where Gemini's models stand in the lobby and in the arena of Limitless. Studs from the middle of the floor, north is -Z.
-- `turn` is in degrees around the up axis. `high`: only where there is power to spare (the artist's HighOnly pieces).
export type Item = { asset: string, at: { number }, turn: number?, high: boolean? }

-- The floors lie a hair above the server's, which carries the players, so the two never flicker.
local LIFT = 0.03

local lobby: { Item } = {
    { asset = "lobby_floor", at = { 0, LIFT, 0 } },
    { asset = "lobby_walls", at = { 0, 0, 0 } },
    { asset = "lobby_ceiling", at = { 0, 0, 0 } },
    { asset = "gate_solo", at = { -14, 0, -19 } },
    { asset = "gate_limitless", at = { 14, 0, -19 } },
    { asset = "robux_shop_alcove", at = { 37, 0, 4 } },
}

local arena: { Item } = {
    { asset = "limitless_floor", at = { 0, LIFT, 0 } },
    { asset = "limitless_walls", at = { 0, 0, 0 } },
    { asset = "limitless_spawn_rings", at = { 0, LIFT, 0 } },
}
-- The server's arches stand here (server/Tower/RoomPlans.arena), one behind each ring, the first in the north.
local WAYS, OUT = 8, 45.5
for index = 0, WAYS - 1 do
    local angle = index * 2 * math.pi / WAYS
    table.insert(arena, { asset = "gate_limitless", at = { math.sin(angle) * OUT, 0, -math.cos(angle) * OUT }, turn = -math.deg(angle) })
end
-- On each wall, between the gates and the corners.
local WALL = 49.9
for side = 0, 3 do
    local angle = side * math.pi / 2
    for _, piece in { { "limitless_high_wall_relief", -22 }, { "limitless_high_wall_relief", 22 }, { "limitless_high_sconce_brazier", -13 }, { "limitless_high_sconce_brazier", 13 }, { "limitless_high_broken_crown", 0 } } :: { { any } } do
        local along: number = piece[2]
        table.insert(arena, {
            asset = piece[1], turn = -math.deg(angle), high = true,
            at = { math.sin(angle) * WALL + math.cos(angle) * along, 0, -math.cos(angle) * WALL + math.sin(angle) * along },
        })
    end
end

local rooms: { [string]: { Item } } = { Lobby = lobby, Limitless = arena }
return rooms
