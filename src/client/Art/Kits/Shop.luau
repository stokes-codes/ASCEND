--!strict
-- Gemini's models: the lobby, the Limitless arena (ART-11) and the Robux looks (COS-02). Written by tools/kits/gen.py, like FloorLayout.
-- Studs, Y up, as the artist made them. `mesh` is a Roblox asset id, the textures are in KitSurfaces.model.json.
local looks = {
    gate_limitless_accent = { color = { 224, 74, 122 }, glow = true },
    gate_limitless_body = { surface = "art11a_sanctuary_stone" },
    gate_limitless_trim = { color = { 156, 138, 114 }, metal = true },
    gate_solo_accent = { color = { 156, 120, 255 }, glow = true },
    gate_solo_body = { surface = "art11a_sanctuary_stone" },
    gate_solo_trim = { color = { 156, 138, 114 }, metal = true },
    limitless_floor_body = { surface = "art11d_floor" },
    limitless_high_broken_crown_accent = { color = { 224, 74, 122 }, glow = true },
    limitless_high_broken_crown_body = { surface = "art11d_wall" },
    limitless_high_broken_crown_trim = { color = { 143, 127, 114 }, metal = true },
    limitless_high_sconce_brazier_accent = { color = { 224, 74, 122 }, glow = true },
    limitless_high_sconce_brazier_trim = { color = { 143, 127, 114 }, metal = true },
    limitless_high_wall_relief_accent = { color = { 224, 74, 122 }, glow = true },
    limitless_high_wall_relief_body = { surface = "art11d_wall" },
    limitless_high_wall_relief_trim = { color = { 143, 127, 114 }, metal = true },
    limitless_spawn_rings_accent = { color = { 224, 74, 122 }, glow = true },
    limitless_walls_accent = { color = { 224, 74, 122 }, glow = true },
    limitless_walls_body = { surface = "art11d_wall" },
    limitless_walls_trim = { color = { 143, 127, 114 }, metal = true },
    lobby_ceiling_body = { surface = "art11a_sanctuary_stone" },
    lobby_ceiling_trim = { color = { 156, 138, 114 }, metal = true },
    lobby_floor_body = { surface = "art11a_sanctuary_floor" },
    lobby_floor_trim = { color = { 156, 138, 114 }, metal = true },
    lobby_walls_body = { surface = "art11a_sanctuary_stone" },
    lobby_walls_trim = { color = { 156, 138, 114 }, metal = true },
    rbx_abyssal_pyre_cape_accent = { color = { 255, 74, 110 }, glow = true },
    rbx_abyssal_pyre_cape_body = { surface = "rbx_abyssal_pyre_cape_body" },
    rbx_abyssal_pyre_cape_trim = { color = { 168, 124, 104 }, metal = true },
    rbx_abyssal_pyre_sword_accent = { color = { 255, 74, 110 }, glow = true },
    rbx_abyssal_pyre_sword_body = { surface = "rbx_abyssal_pyre_sword_body" },
    rbx_abyssal_pyre_sword_trim = { color = { 168, 124, 104 }, metal = true },
    rbx_eclipse_seraph_cape_accent = { color = { 120, 206, 255 }, glow = true },
    rbx_eclipse_seraph_cape_body = { surface = "rbx_eclipse_seraph_cape_body" },
    rbx_eclipse_seraph_cape_trim = { color = { 203, 214, 232 }, metal = true },
    rbx_eclipse_seraph_sword_accent = { color = { 120, 206, 255 }, glow = true },
    rbx_eclipse_seraph_sword_body = { surface = "rbx_eclipse_seraph_sword_body" },
    rbx_eclipse_seraph_sword_trim = { color = { 203, 214, 232 }, metal = true },
    rbx_vip_sovereign_cape_accent = { color = { 184, 212, 255 }, glow = true },
    rbx_vip_sovereign_cape_body = { surface = "rbx_vip_sovereign_cape_body" },
    rbx_vip_sovereign_cape_trim = { color = { 216, 196, 150 }, metal = true },
    rbx_vip_sovereign_halo_accent = { color = { 184, 212, 255 }, glow = true },
    rbx_vip_sovereign_halo_body = { surface = "rbx_vip_sovereign_halo_body" },
    rbx_vip_sovereign_halo_trim = { color = { 216, 196, 150 }, metal = true },
    rbx_vip_sovereign_sword_accent = { color = { 184, 212, 255 }, glow = true },
    rbx_vip_sovereign_sword_body = { surface = "rbx_vip_sovereign_sword_body" },
    rbx_vip_sovereign_sword_trim = { color = { 216, 196, 150 }, metal = true },
    robux_shop_alcove_accent = { color = { 200, 179, 136 }, glow = true },
    robux_shop_alcove_body = { surface = "art11a_sanctuary_stone" },
    robux_shop_alcove_trim = { color = { 156, 138, 114 }, metal = true },
}

local assets = {
    gate_limitless = {
        Body_accent = { mesh = 139078696701528, look = "gate_limitless_accent", at = { 0, 7.655, 0.225 }, size = { 8.18, 12.509, 1.29 } },
        Body_body = { mesh = 132857739631939, look = "gate_limitless_body", at = { 0, 7.114, 0 }, size = { 9, 12.428, 1.56 } },
        Body_trim = { mesh = 82671222532581, look = "gate_limitless_trim", at = { 0, 6.555, 0 }, size = { 9.24, 13.11, 1.84 } },
    },
    gate_solo = {
        Body_accent = { mesh = 84717366841762, look = "gate_solo_accent", at = { 0, 7.64, 0.36 }, size = { 8.18, 12.48, 1.02 } },
        Body_body = { mesh = 106580462373689, look = "gate_solo_body", at = { 0, 6.385, 0 }, size = { 9.2, 10.97, 1.78 } },
        Body_trim = { mesh = 106684209371660, look = "gate_solo_trim", at = { 0, 5.875, 0 }, size = { 9.5, 11.75, 1.92 } },
    },
    limitless_floor = {
        Body_body = { mesh = 79396526230572, look = "limitless_floor_body", at = { 0, -0.5, 0 }, size = { 104, 1, 104 } },
    },
    limitless_high_broken_crown = {
        Body_accent = { mesh = 128097912704582, look = "limitless_high_broken_crown_accent", at = { 0, 18.4, 0.68 }, size = { 0.78, 0.64, 0.68 } },
        Body_body = { mesh = 96472836907564, look = "limitless_high_broken_crown_body", at = { 0, 19.2, 0.42 }, size = { 9.6, 1.2, 0.84 } },
        Body_trim = { mesh = 109968411304461, look = "limitless_high_broken_crown_trim", at = { 0, 19.128, 0.64 }, size = { 9.8, 2.095, 1.28 } },
    },
    limitless_high_sconce_brazier = {
        Body_accent = { mesh = 110061496739235, look = "limitless_high_sconce_brazier_accent", at = { 0, 10.95, 0.92 }, size = { 0.594, 0.96, 0.594 } },
        Body_trim = { mesh = 109578986537015, look = "limitless_high_sconce_brazier_trim", at = { 0, 10.5, 0.6 }, size = { 1.4, 2.8, 1.2 } },
    },
    limitless_high_wall_relief = {
        Body_accent = { mesh = 137034681870178, look = "limitless_high_wall_relief_accent", at = { 0, 8.2, 0.72 }, size = { 0.56, 6.2, 0.42 } },
        Body_body = { mesh = 87117623247847, look = "limitless_high_wall_relief_body", at = { 0, 8, 0.2 }, size = { 8.2, 10, 0.4 } },
        Body_trim = { mesh = 132458061425309, look = "limitless_high_wall_relief_trim", at = { 0, 8, 0.57 }, size = { 8.4, 10.4, 0.66 } },
    },
    limitless_spawn_rings = {
        Body_accent = { mesh = 88886550332430, look = "limitless_spawn_rings_accent", at = { 0, 0.035, 0 }, size = { 81.94, 0.06, 82.159 } },
    },
    limitless_walls = {
        Body_accent = { mesh = 86781894715576, look = "limitless_walls_accent", at = { -0.06, 10.028, 0.03 }, size = { 99.72, 20.388, 99.9 } },
        Body_body = { mesh = 96386607124820, look = "limitless_walls_body", at = { 0, 12.9, 0 }, size = { 104.8, 25.8, 104.8 } },
        Body_trim = { mesh = 122198985577444, look = "limitless_walls_trim", at = { 0.408, 12.794, 0 }, size = { 103.184, 26.412, 102.368 } },
    },
    lobby_ceiling = {
        Body_body = { mesh = 77913028372561, look = "lobby_ceiling_body", at = { 0, 20.5, 0 }, size = { 82.4, 1, 42.4 } },
        Body_trim = { mesh = 132690098901589, look = "lobby_ceiling_trim", at = { 0, 19.55, 0 }, size = { 57.25, 0.9, 39.6 } },
    },
    lobby_floor = {
        Body_body = { mesh = 77550699551657, look = "lobby_floor_body", at = { 0, -0.3, 0 }, size = { 80, 0.6, 40 } },
        Body_trim = { mesh = 124661063592566, look = "lobby_floor_trim", at = { 0, -0.02, -3.5 }, size = { 4.6, 0.04, 24 } },
    },
    lobby_walls = {
        Body_body = { mesh = 82334910672018, look = "lobby_walls_body", at = { 0, 10, 0 }, size = { 82.4, 20, 42.4 } },
        Body_trim = { mesh = 113733282559223, look = "lobby_walls_trim", at = { -2.225, 10, 0 }, size = { 75.55, 20, 40 } },
    },
    rbx_abyssal_pyre_cape = {
        Body_accent = { mesh = 72812238473973, look = "rbx_abyssal_pyre_cape_accent", at = { 0.02, -1.35, -1.256 }, size = { 1.3, 2.02, 0.479 } },
        Body_body = { mesh = 128104685389511, look = "rbx_abyssal_pyre_cape_body", at = { 0, -0.853, -0.994 }, size = { 2.42, 3.106, 0.797 } },
        Body_trim = { mesh = 115903030904642, look = "rbx_abyssal_pyre_cape_trim", at = { 0, 0.44, -0.821 }, size = { 2.596, 2.112, 0.762 } },
    },
    rbx_abyssal_pyre_sword = {
        Body_accent = { mesh = 127112159251587, look = "rbx_abyssal_pyre_sword_accent", at = { 0, 2.214, 0 }, size = { 0.874, 2.453, 0.36 } },
        Body_body = { mesh = 127143013170579, look = "rbx_abyssal_pyre_sword_body", at = { 0, 1.8, 0 }, size = { 0.38, 2.58, 0.12 } },
        Body_trim = { mesh = 122431015627492, look = "rbx_abyssal_pyre_sword_trim", at = { 0, 0.08, 0 }, size = { 1.747, 1.641, 0.339 } },
    },
    rbx_eclipse_seraph_cape = {
        Body_accent = { mesh = 97691917944278, look = "rbx_eclipse_seraph_cape_accent", at = { 0, 0.02, -0.996 }, size = { 2.52, 1.36, 0.332 } },
        Body_body = { mesh = 108982303618204, look = "rbx_eclipse_seraph_cape_body", at = { 0, -0.808, -1.145 }, size = { 2.68, 3.015, 1.097 } },
        Body_trim = { mesh = 97318026997490, look = "rbx_eclipse_seraph_cape_trim", at = { 0, -0.62, -1.037 }, size = { 1.36, 2.94, 1.174 } },
    },
    rbx_eclipse_seraph_sword = {
        Body_accent = { mesh = 108914603347073, look = "rbx_eclipse_seraph_sword_accent", at = { 0.04, 1.19, 0 }, size = { 0.52, 3.98, 0.128 } },
        Body_body = { mesh = 76151660498609, look = "rbx_eclipse_seraph_sword_body", at = { 0.115, 1.96, 0 }, size = { 0.59, 2.92, 0.096 } },
        Body_trim = { mesh = 139709485361578, look = "rbx_eclipse_seraph_sword_trim", at = { 0, 1.5, 0 }, size = { 0.91, 3.84, 0.164 } },
    },
    rbx_vip_sovereign_cape = {
        Body_accent = { mesh = 114055635768014, look = "rbx_vip_sovereign_cape_accent", at = { 0, -0.265, -1.15 }, size = { 2.755, 3.323, 1.063 } },
        Body_body = { mesh = 80294811821742, look = "rbx_vip_sovereign_cape_body", at = { 0, -0.951, -1.002 }, size = { 2.36, 3.303, 0.814 } },
        Body_trim = { mesh = 123857447813774, look = "rbx_vip_sovereign_cape_trim", at = { 0, 0.206, -0.46 }, size = { 2.283, 1.528, 1.7 } },
    },
    rbx_vip_sovereign_halo = {
        Body_accent = { mesh = 75115436761250, look = "rbx_vip_sovereign_halo_accent", at = { 0, 0.64, -0.34 }, size = { 2.76, 2.92, 0.19 } },
        Body_body = { mesh = 72287682336252, look = "rbx_vip_sovereign_halo_body", at = { 0, 0.56, -0.34 }, size = { 1.498, 1.498, 0.09 } },
        Body_trim = { mesh = 94670678939692, look = "rbx_vip_sovereign_halo_trim", at = { 0, 0.56, -0.34 }, size = { 2.11, 2.057, 0.19 } },
    },
    rbx_vip_sovereign_sword = {
        Body_accent = { mesh = 105814296470439, look = "rbx_vip_sovereign_sword_accent", at = { 0, 0.995, 0 }, size = { 1.883, 3.55, 0.32 } },
        Body_body = { mesh = 105810856555419, look = "rbx_vip_sovereign_sword_body", at = { 0, 1.82, 0 }, size = { 0.46, 2.52, 0.11 } },
        Body_trim = { mesh = 130702603611250, look = "rbx_vip_sovereign_sword_trim", at = { 0, 1.5, 0 }, size = { 1.549, 3.88, 0.4 } },
    },
    robux_shop_alcove = {
        Body_accent = { mesh = 127463287693705, look = "robux_shop_alcove_accent", at = { -0.48, 5.787, 0 }, size = { 3.78, 10.607, 10.01 } },
        Body_body = { mesh = 72615539212543, look = "robux_shop_alcove_body", at = { 0.05, 5.75, 0 }, size = { 4.7, 11.5, 15.4 } },
        Body_trim = { mesh = 88462701744947, look = "robux_shop_alcove_trim", at = { -0.025, 5.795, 0 }, size = { 4.65, 11.59, 15.54 } },
    },
}

return table.freeze({ looks = looks, assets = assets }) :: any
