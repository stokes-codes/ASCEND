--!strict
-- Gemini's models: the weapons of Floors 6 to 100 (ART-16) and nine landmarks (ART-08). Written by tools/kits/gen.py, like FloorLayout.
-- Studs, Y up, as the artist made them. `mesh` is a Roblox asset id, the textures are in KitSurfaces.model.json.
local looks = {
    crimson_abyss_lm_stone = { surface = "crimson_abyss_lm_stone" },
    crimson_abyss_lm_trim = { surface = "crimson_abyss_lm_trim" },
    crimson_abyss_weapon_body = { surface = "crimson_abyss_weapon_body" },
    crimson_abyss_weapon_trim = { surface = "crimson_abyss_weapon_trim" },
    crimson_light = { color = { 226, 58, 96 }, glow = true },
    depths_light = { color = { 224, 100, 48 }, glow = true },
    fallen_kingdom_lm_stone = { surface = "fallen_kingdom_lm_stone" },
    fallen_kingdom_lm_trim = { surface = "fallen_kingdom_lm_trim" },
    fallen_kingdom_weapon_body = { surface = "fallen_kingdom_weapon_body" },
    fallen_kingdom_weapon_trim = { surface = "fallen_kingdom_weapon_trim" },
    fallen_light = { color = { 158, 192, 240 }, glow = true },
    forgotten_depths_weapon_body = { surface = "forgotten_depths_weapon_body" },
    forgotten_depths_weapon_trim = { surface = "forgotten_depths_weapon_trim" },
    shattered_light = { color = { 150, 112, 240 }, glow = true },
    shattered_realm_lm_stone = { surface = "shattered_realm_lm_stone" },
    shattered_realm_lm_trim = { surface = "shattered_realm_lm_trim" },
    shattered_realm_weapon_body = { surface = "shattered_realm_weapon_body" },
    shattered_realm_weapon_trim = { surface = "shattered_realm_weapon_trim" },
}

local assets = {
    GlassBridge = {
        Body_stone = { mesh = 79528369426010, look = "crimson_abyss_lm_stone", at = { 0, 5, 0 }, size = { 19, 10, 4 } },
        Body_trim = { mesh = 94780019036252, look = "crimson_abyss_lm_trim", at = { 0, 11.2, 0 }, size = { 17.2, 2.6, 1.039 } },
        Glow_glow = { mesh = 129236398792428, look = "crimson_light", at = { 0.002, 9.311, 0 }, size = { 14.842, 4.498, 3.4 } },
    },
    HaltedClock = {
        Body_stone = { mesh = 122163879437574, look = "shattered_realm_lm_stone", at = { 0.979, 11.586, -0.5 }, size = { 11.758, 11.371, 1.429 } },
        Body_trim = { mesh = 70596693560602, look = "shattered_realm_lm_trim", at = { 0, 8.481, 0 }, size = { 12.326, 16.963, 3.4 } },
        Glow_glow = { mesh = 133714665213913, look = "shattered_light", at = { 1.75, 12.95, 0.8 }, size = { 4.1, 4.9, 0.4 } },
    },
    LastGate = {
        Body_stone = { mesh = 99825065089520, look = "fallen_kingdom_lm_stone", at = { 0, 9, 0 }, size = { 18, 18, 4 } },
        Body_trim = { mesh = 115656971101816, look = "fallen_kingdom_lm_trim", at = { 0, 12.098, 0 }, size = { 18, 14.805, 4 } },
        Glow_glow = { mesh = 110028708289958, look = "fallen_light", at = { 0, 9.4, 0 }, size = { 9.2, 9.2, 0.45 } },
    },
    MasonColossus = {
        Body_stone = { mesh = 122944355093946, look = "shattered_realm_lm_stone", at = { 0, 7.878, -0.144 }, size = { 17.2, 15.756, 5.613 } },
        Body_trim = { mesh = 86006314698088, look = "shattered_realm_lm_trim", at = { 1.117, 10.618, 0.185 }, size = { 15.815, 14.807, 5.971 } },
        Glow_glow = { mesh = 99802799947704, look = "shattered_light", at = { -3, 9.5, 2.575 }, size = { 4.421, 1.63, 0.5 } },
    },
    RedWindow = {
        Body_stone = { mesh = 92726316616102, look = "crimson_abyss_lm_stone", at = { 0, 10.2, 0 }, size = { 14, 18, 2.6 } },
        Body_trim = { mesh = 102413783707871, look = "crimson_abyss_lm_trim", at = { 0, 10.1, 0 }, size = { 14, 20.2, 3 } },
        Glow_glow = { mesh = 114019511374364, look = "crimson_light", at = { 0, 10.2, 0.35 }, size = { 10, 16, 0.6 } },
    },
    RiftWell = {
        Body_stone = { mesh = 121485143303126, look = "shattered_realm_lm_stone", at = { 0, 8, 0 }, size = { 8.1, 16, 5.5 } },
        Body_trim = { mesh = 119434597619347, look = "shattered_realm_lm_trim", at = { 0, 8.974, 0 }, size = { 7.96, 16.052, 5.66 } },
        Glow_glow = { mesh = 117301056353636, look = "shattered_light", at = { 0, 7.6, 0 }, size = { 1.5, 13.6, 1.5 } },
    },
    ShardTree = {
        Body_stone = { mesh = 102704390113460, look = "crimson_abyss_lm_stone", at = { -0.051, 5.394, 0 }, size = { 2.689, 9.034, 3 } },
        Body_trim = { mesh = 138202202839260, look = "crimson_abyss_lm_trim", at = { 0.001, 9.253, 0 }, size = { 10.084, 18.506, 6.235 } },
        Glow_glow = { mesh = 121582733257698, look = "crimson_light", at = { 0.001, 13.531, 0 }, size = { 5.697, 8.537, 1.36 } },
    },
    SplitStair = {
        Body_stone = { mesh = 139364358779638, look = "shattered_realm_lm_stone", at = { 1.01, 6.279, 0 }, size = { 16.02, 12.559, 5.072 } },
        Body_trim = { mesh = 98492056144416, look = "shattered_realm_lm_trim", at = { -7.8, 5, 0 }, size = { 1.8, 10, 2 } },
        Glow_glow = { mesh = 121227838570149, look = "shattered_light", at = { 0.6, 6.2, 2 }, size = { 11.272, 8.187, 0.35 } },
    },
    TornBanners = {
        Body_stone = { mesh = 137189709239517, look = "fallen_kingdom_lm_stone", at = { 0, 9.79, 0.335 }, size = { 12.2, 13.42, 0.25 } },
        Body_trim = { mesh = 133302578512477, look = "fallen_kingdom_lm_trim", at = { 0, 9, 0 }, size = { 16.6, 18, 1.8 } },
        Glow_glow = { mesh = 90377243335529, look = "fallen_light", at = { 0, 14.2, 0.46 }, size = { 12.4, 0.42, 0.14 } },
    },
    bastion_falchion = {
        Body_body = { mesh = 114595265511194, look = "fallen_kingdom_weapon_body", at = { 0.08, 2.22, 0 }, size = { 0.586, 3.15, 0.12 } },
        Body_trim = { mesh = 128773035783358, look = "fallen_kingdom_weapon_trim", at = { -0.015, -0.075, 0 }, size = { 0.95, 1.45, 0.277 } },
        RuneGlow_glow = { mesh = 73097145780692, look = "fallen_light", at = { 0, 2.18, 0 }, size = { 0.16, 0.72, 0.139 } },
    },
    belfry_saber = {
        Body_body = { mesh = 91490719678787, look = "forgotten_depths_weapon_body", at = { 0.181, 2.261, 0 }, size = { 0.798, 3.336, 0.48 } },
        Body_trim = { mesh = 120950158257721, look = "forgotten_depths_weapon_trim", at = { -0.142, -0.075, 0 }, size = { 1.125, 1.45, 0.277 } },
        RuneGlow_glow = { mesh = 78232766521670, look = "depths_light", at = { 0, 2.15, 0 }, size = { 0.16, 0.62, 0.139 } },
    },
    cinder_pick = {
        Body_body = { mesh = 88847090130895, look = "forgotten_depths_weapon_body", at = { 0.527, 3.212, 0 }, size = { 1.097, 0.594, 0.32 } },
        Body_trim = { mesh = 114763376061532, look = "forgotten_depths_weapon_trim", at = { -0.22, 1.425, 0 }, size = { 0.84, 4.45, 0.36 } },
        RuneGlow_glow = { mesh = 118102500687766, look = "depths_light", at = { 0, 3.32, 0 }, size = { 0.24, 0.42, 0.208 } },
    },
    crimson_estoc = {
        Body_body = { mesh = 136220725899254, look = "crimson_abyss_weapon_body", at = { 0, 2.38, 0 }, size = { 0.44, 3.48, 0.44 } },
        Body_trim = { mesh = 140582805899326, look = "crimson_abyss_weapon_trim", at = { 0, 0.072, 0 }, size = { 1.57, 1.745, 0.277 } },
        RuneGlow_glow = { mesh = 105074507555854, look = "crimson_light", at = { 0, 1.95, 0 }, size = { 0.16, 0.72, 0.139 } },
    },
    crown_mace = {
        Body_body = { mesh = 75885591562605, look = "fallen_kingdom_weapon_body", at = { 0, 3.3, 0 }, size = { 0.94, 0.18, 0.94 } },
        Body_trim = { mesh = 71465626602580, look = "fallen_kingdom_weapon_trim", at = { 0, 1.492, 0 }, size = { 1.374, 4.584, 1.19 } },
        RuneGlow_glow = { mesh = 96943798324377, look = "fallen_light", at = { 0, 3.3, 0 }, size = { 0.32, 0.42, 0.277 } },
    },
    forge_cleaver = {
        Body_body = { mesh = 70547438817817, look = "forgotten_depths_weapon_body", at = { 0.18, 2.25, 0 }, size = { 0.819, 3.25, 0.12 } },
        Body_trim = { mesh = 114812520117746, look = "forgotten_depths_weapon_trim", at = { 0.123, 1.693, 0 }, size = { 0.926, 4.985, 0.277 } },
        RuneGlow_glow = { mesh = 122154004085622, look = "depths_light", at = { 0, 2.25, 0 }, size = { 0.18, 0.9, 0.156 } },
    },
    glass_scimitar = {
        Body_body = { mesh = 130373637368124, look = "crimson_abyss_weapon_body", at = { 0.242, 2.274, 0 }, size = { 0.916, 3.394, 0.52 } },
        Body_trim = { mesh = 73944495353580, look = "crimson_abyss_weapon_trim", at = { 0, 1.085, 0 }, size = { 0.88, 3.771, 0.277 } },
        RuneGlow_glow = { mesh = 74693830035146, look = "crimson_light", at = { 0, 2.05, 0 }, size = { 0.16, 0.58, 0.139 } },
    },
    herald_spear_1h = {
        Body_body = { mesh = 77941862529317, look = "fallen_kingdom_weapon_body", at = { 0, 3.55, 0 }, size = { 0.68, 1.24, 0.24 } },
        Body_trim = { mesh = 130066364175026, look = "fallen_kingdom_weapon_trim", at = { 0, 1.188, 0 }, size = { 1.532, 3.976, 0.64 } },
        RuneGlow_glow = { mesh = 82067084995970, look = "fallen_light", at = { 0, 3.38, 0 }, size = { 0.22, 0.48, 0.191 } },
    },
    keystone_blade = {
        Body_body = { mesh = 135620945654414, look = "shattered_realm_weapon_body", at = { 0, 2.15, 0 }, size = { 0.48, 3, 0.14 } },
        Body_trim = { mesh = 126417136990250, look = "shattered_realm_weapon_trim", at = { 0, 1.58, 0 }, size = { 0.98, 4.76, 0.277 } },
        RuneGlow_glow = { mesh = 107426990034984, look = "shattered_light", at = { 0, 3.6, 0 }, size = { 0.24, 0.4, 0.208 } },
    },
    kiln_mace = {
        Body_body = { mesh = 93286879000998, look = "forgotten_depths_weapon_body", at = { 0, 3.25, 0 }, size = { 0.68, 0.96, 0.589 } },
        Body_trim = { mesh = 134033403692351, look = "forgotten_depths_weapon_trim", at = { 0, 1.68, 0 }, size = { 1.2, 4.96, 1.099 } },
        RuneGlow_glow = { mesh = 78023904856436, look = "depths_light", at = { 0, 3.25, 0 }, size = { 0.36, 0.56, 0.312 } },
    },
    mirror_rapier = {
        Body_body = { mesh = 136999734825027, look = "crimson_abyss_weapon_body", at = { 0, 2.38, 0 }, size = { 0.2, 3.45, 0.1 } },
        Body_trim = { mesh = 80510598315987, look = "crimson_abyss_weapon_trim", at = { 0, -0.035, 0 }, size = { 0.82, 1.53, 0.82 } },
        RuneGlow_glow = { mesh = 82658311700771, look = "crimson_light", at = { 0, 1.55, 0 }, size = { 0.14, 0.55, 0.121 } },
    },
    oath_warhammer = {
        Body_body = { mesh = 135482419719229, look = "fallen_kingdom_weapon_body", at = { 0, 3.4, 0 }, size = { 1.18, 0.62, 0.48 } },
        Body_trim = { mesh = 128871499343305, look = "fallen_kingdom_weapon_trim", at = { 0, 1.69, 0 }, size = { 0.42, 4.98, 0.32 } },
        RuneGlow_glow = { mesh = 100588493085815, look = "fallen_light", at = { 0, 3.4, 0 }, size = { 0.4, 0.42, 0.346 } },
    },
    plumb_flail_1h = {
        Body_body = { mesh = 125373505548132, look = "shattered_realm_weapon_body", at = { 0, 3.52, 0 }, size = { 0.48, 1, 0.48 } },
        Body_trim = { mesh = 73745467020977, look = "shattered_realm_weapon_trim", at = { 0, 1.47, 0 }, size = { 0.84, 4.54, 0.277 } },
        RuneGlow_glow = { mesh = 132317637942157, look = "shattered_light", at = { 0, 3.32, 0 }, size = { 0.24, 0.38, 0.208 } },
    },
    prism_spear_1h = {
        Body_body = { mesh = 95990461792562, look = "crimson_abyss_weapon_body", at = { -0.03, 3.692, 0 }, size = { 1.039, 1.376, 0.4 } },
        Body_trim = { mesh = 77911784522491, look = "crimson_abyss_weapon_trim", at = { 0, 1.16, 0 }, size = { 0.52, 3.92, 0.45 } },
        RuneGlow_glow = { mesh = 121625720318628, look = "crimson_light", at = { 0, 3.32, 0 }, size = { 0.2, 0.52, 0.173 } },
    },
    rift_glaive_1h = {
        Body_body = { mesh = 82687904594925, look = "shattered_realm_weapon_body", at = { 0.035, 3.405, 0 }, size = { 0.584, 1.752, 0.24 } },
        Body_trim = { mesh = 79391451256273, look = "shattered_realm_weapon_trim", at = { -0.009, 1.68, 0 }, size = { 0.538, 4.96, 0.34 } },
        RuneGlow_glow = { mesh = 121319159385377, look = "shattered_light", at = { 0, 3.18, 0 }, size = { 0.18, 0.62, 0.156 } },
    },
    rose_mace = {
        Body_body = { mesh = 125838436609272, look = "crimson_abyss_weapon_body", at = { 0, 3.45, 0 }, size = { 0.98, 0.98, 0.1 } },
        Body_trim = { mesh = 105028833889017, look = "crimson_abyss_weapon_trim", at = { 0, 1.615, 0 }, size = { 1.22, 4.83, 0.277 } },
        RuneGlow_glow = { mesh = 106694280112221, look = "crimson_light", at = { 0, 3.45, 0 }, size = { 0.32, 0.36, 0.277 } },
    },
    royal_broadsword = {
        Body_body = { mesh = 79140327889045, look = "fallen_kingdom_weapon_body", at = { 0, 2.28, 0 }, size = { 0.42, 3.28, 0.14 } },
        Body_trim = { mesh = 91790979279714, look = "fallen_kingdom_weapon_trim", at = { 0, 0.925, 0 }, size = { 1.12, 3.45, 0.346 } },
        RuneGlow_glow = { mesh = 93979978018140, look = "fallen_light", at = { 0, 2.15, 0 }, size = { 0.16, 0.9, 0.139 } },
    },
    seam_shortblade = {
        Body_body = { mesh = 95764235177455, look = "shattered_realm_weapon_body", at = { 0.015, 2.178, 0 }, size = { 0.51, 3.055, 0.12 } },
        Body_trim = { mesh = 107839834878985, look = "shattered_realm_weapon_trim", at = { 0, -0.075, 0 }, size = { 0.82, 1.45, 0.277 } },
        RuneGlow_glow = { mesh = 110372843420287, look = "shattered_light", at = { 0, 2.42, 0 }, size = { 0.18, 0.48, 0.156 } },
    },
    slag_waraxe = {
        Body_body = { mesh = 78903722743607, look = "forgotten_depths_weapon_body", at = { 0.627, 3.156, 0 }, size = { 1.301, 1.507, 0.14 } },
        Body_trim = { mesh = 100496203425063, look = "forgotten_depths_weapon_trim", at = { -0.256, 1.425, 0 }, size = { 0.932, 4.45, 0.28 } },
        RuneGlow_glow = { mesh = 75890863762392, look = "depths_light", at = { 0, 3.15, 0 }, size = { 0.2, 0.58, 0.173 } },
    },
    surveyor_hammer = {
        Body_body = { mesh = 71572254062456, look = "shattered_realm_weapon_body", at = { 0, 3.35, 0 }, size = { 1.28, 0.56, 0.52 } },
        Body_trim = { mesh = 131352173372377, look = "shattered_realm_weapon_trim", at = { -0.42, 1.375, 0 }, size = { 1.24, 4.35, 0.32 } },
        RuneGlow_glow = { mesh = 114151334552144, look = "shattered_light", at = { 0, 3.35, 0 }, size = { 0.44, 0.38, 0.381 } },
    },
}

return table.freeze({ looks = looks, assets = assets }) :: any
