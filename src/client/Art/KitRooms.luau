--!strict
-- Where Gemini's models stand in the lobby and in the arena of Limitless. Studs from the middle of the floor, north is -Z.
-- `turn` is in degrees around the up axis. `high`: only where there is power to spare (the artist's HighOnly pieces).
-- `isLate`: comes when it has loaded. The room does not wait for it, and stands without it.
export type Item = { asset: string, at: { number }, turn: number?, high: boolean?, isLate: boolean? }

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

-- The Bastion (shared/Bastion): the artist's places (assets/blender/lobby_c/lobby_layout.json), which are the server's.
local bastion: { Item } = {
    { asset = "terrace_floor", at = { 0, LIFT, 0 } },
    { asset = "terrace_parapet", at = { 0, 0, 0 } },
    { asset = "vista_tower", at = { 0, 0, -92 } },
    { asset = "tower_gatehouse", at = { -40, 0, -28 } },
    { asset = "campaign_portal", at = { -40, 0, -28 } },
    -- Over the point of the arch, which would cut through the name.
    { asset = "campaign_label", at = { -40, 3.4, -27.6 } },
    { asset = "limitless_observatory", at = { 40, 0, -28 } },
    { asset = "limitless_portal", at = { 40, 0, -28 } },
    { asset = "limitless_label", at = { 40, 0, -28 } },
    { asset = "info_lectern", at = { -24, 0, -4 } },
    { asset = "info_stele", at = { 24, 0, -4 } },
    { asset = "shop_stall", at = { -52, 0, 24 } },
    { asset = "dummy_ring", at = { 48, LIFT, 24 } },
    { asset = "training_dummy", at = { 44, 0, 24 } },
    { asset = "training_dummy", at = { 52, 0, 24 } },
    { asset = "bell_arch", at = { 12, 0, 8 } },
}
-- What the shop sells, on the cloth at the back of its stall (server/Art/LobbyBuilder). A cape turns its back to the buyer.
for _, ware in { { "rbx_eclipse_seraph_sword", -4.5 }, { "rbx_eclipse_seraph_cape", -2.6 }, { "rbx_vip_sovereign_sword", -0.3 }, { "rbx_abyssal_pyre_cape", 2.05 }, { "rbx_abyssal_pyre_sword", 4.3 } } :: { { any } } do
    local isCape = string.match(ware[1], "_cape$") ~= nil
    table.insert(bastion, { asset = ware[1], at = { -52 + ware[2], if isCape then 5.2 else 3.3, 24 - 2.7 }, turn = if isCape then 180 else 0, isLate = true })
end
for world, spots in { tower = { { -52, -8 }, { -44, -12 }, { -36, -12 }, { -28, -8 } }, limitless = { { 28, -8 }, { 36, -12 }, { 44, -12 }, { 52, -8 } } } :: { [string]: { { number } } } do
    for size, at in spots do
        table.insert(bastion, { asset = `{world}_bay_{size}`, at = { at[1], LIFT, at[2] } })
    end
end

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

local rooms: { [string]: { Item } } = { Lobby = lobby, Bastion = bastion, Limitless = arena }
return rooms
