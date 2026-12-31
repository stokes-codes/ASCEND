--!strict
-- Gemini's models: the building pieces and landmarks of Floors 6 to 100 (ART-08). Written by tools/kits/gen.py, like FloorLayout.
-- Studs, Y up, as the artist made them. `mesh` is a Roblox asset id, the textures are in KitSurfaces.model.json.
local looks = {
    crimson_light = { color = { 226, 58, 96 }, glow = true },
    depths_light = { color = { 224, 100, 48 }, glow = true },
    f26_50_marble = { surface = "f26_50_marble" },
    f26_50_trim = { surface = "f26_50_trim" },
    f51_75_pewter = { surface = "f51_75_pewter" },
    f51_75_slate = { surface = "f51_75_slate" },
    f6_25_iron = { surface = "f6_25_iron" },
    f6_25_stone = { surface = "f6_25_stone" },
    f76_100_iron = { surface = "f76_100_iron" },
    f76_100_marble = { surface = "f76_100_marble" },
    fallen_light = { color = { 158, 192, 240 }, glow = true },
    shattered_light = { color = { 150, 112, 240 }, glow = true },
}

local assets = {
    col_banner_standard = {
        Body_iron = { mesh = 114633059152133, look = "f76_100_iron", at = { 0, 6.499, 0 }, size = { 3.15, 11.002, 2.912 } },
        Body_marble = { mesh = 118582037503265, look = "f76_100_marble", at = { 0, 5.5, 0 }, size = { 2.6, 11, 2.6 } },
    },
    col_broken = {
        Body_iron = { mesh = 85896337218688, look = "f6_25_iron", at = { -0.01, 6.75, 0.13 }, size = { 1.18, 1.1, 1.08 } },
        Body_stone = { mesh = 120630448326948, look = "f6_25_stone", at = { 0, 3.1, 0 }, size = { 2.4, 6.2, 2.4 } },
    },
    col_broken_crown = {
        Body_iron = { mesh = 124269359162713, look = "f76_100_iron", at = { -0.028, 6.888, 0.003 }, size = { 2.119, 1.414, 2.057 } },
        Body_marble = { mesh = 86100042629828, look = "f76_100_marble", at = { 0, 3.1, 0 }, size = { 2.6, 6.2, 2.6 } },
    },
    col_chained = {
        Body_iron = { mesh = 96209939810384, look = "f6_25_iron", at = { 0, 7.424, 0 }, size = { 2.592, 9.153, 2.592 } },
        Body_stone = { mesh = 123481270929594, look = "f6_25_stone", at = { 0, 5.5, 0 }, size = { 2.4, 11, 2.4 } },
    },
    col_clustered_pier = {
        Body_marble = { mesh = 97574263709779, look = "f26_50_marble", at = { 0, 5.5, 0 }, size = { 2.7, 11, 2.7 } },
        Body_trim = { mesh = 122733947373762, look = "f26_50_trim", at = { 0, 11.4, 0 }, size = { 2.76, 1.2, 2.76 } },
    },
    col_floating_keystone = {
        Body_pewter = { mesh = 89453065458612, look = "f51_75_pewter", at = { 0, 6.1, 0 }, size = { 1.9, 2.6, 1.8 } },
        Body_slate = { mesh = 139799627843328, look = "f51_75_slate", at = { 0, 6, 0 }, size = { 2.4, 12, 2.4 } },
    },
    col_fluted_royal = {
        Body_iron = { mesh = 131244786138628, look = "f76_100_iron", at = { 0, 6.499, 0 }, size = { 2.912, 11.002, 2.912 } },
        Body_marble = { mesh = 118582037503265, look = "f76_100_marble", at = { 0, 5.5, 0 }, size = { 2.6, 11, 2.6 } },
    },
    col_plumb_column = {
        Body_pewter = { mesh = 86767490349328, look = "f51_75_pewter", at = { 0.58, 7.75, 0 }, size = { 3.8, 8.5, 2.64 } },
        Body_slate = { mesh = 71015039796416, look = "f51_75_slate", at = { 0, 5.4, 0 }, size = { 2.5, 10.8, 2.5 } },
    },
    col_ribbon_banner = {
        Body_marble = { mesh = 97574263709779, look = "f26_50_marble", at = { 0, 5.5, 0 }, size = { 2.7, 11, 2.7 } },
        Body_trim = { mesh = 107017436126329, look = "f26_50_trim", at = { 0.002, 7.432, 0 }, size = { 2.908, 9.136, 2.76 } },
    },
    col_shattered_spire = {
        Body_marble = { mesh = 89833537301442, look = "f26_50_marble", at = { 0, 2.8, 0 }, size = { 2.7, 5.6, 2.7 } },
        Body_trim = { mesh = 106058170665991, look = "f26_50_trim", at = { 0.018, 6.579, 0.075 }, size = { 1.104, 2.203, 1.083 } },
    },
    col_surveyor_pillar = {
        Body_pewter = { mesh = 104744895375651, look = "f51_75_pewter", at = { 0, 7.75, 0 }, size = { 2.64, 8.5, 2.64 } },
        Body_slate = { mesh = 71015039796416, look = "f51_75_slate", at = { 0, 5.4, 0 }, size = { 2.5, 10.8, 2.5 } },
    },
    col_whole = {
        Body_iron = { mesh = 119783567831091, look = "f6_25_iron", at = { 0, 7.443, 0 }, size = { 2.592, 9.114, 2.592 } },
        Body_stone = { mesh = 123481270929594, look = "f6_25_stone", at = { 0, 5.5, 0 }, size = { 2.4, 11, 2.4 } },
    },
    cover_anvil_block = {
        Body_iron = { mesh = 108802254752051, look = "f6_25_iron", at = { 0, 2.05, 0.423 }, size = { 1.652, 0.9, 3.654 } },
        Body_stone = { mesh = 121536257271674, look = "f6_25_stone", at = { 0, 0.8, 0 }, size = { 2.64, 1.6, 2.64 } },
    },
    cover_bellows_rack = {
        Body_iron = { mesh = 88128682901866, look = "f6_25_iron", at = { 0, 1.6, 0 }, size = { 3.42, 3.2, 2 } },
        Body_stone = { mesh = 88947970078150, look = "f6_25_stone", at = { 0, 2.07, -0.122 }, size = { 2.8, 1.534, 1.789 } },
    },
    cover_crown_brazier = {
        Body_iron = { mesh = 114448797436273, look = "f76_100_iron", at = { 0.001, 2.829, 0 }, size = { 2.591, 1.024, 2.58 } },
        Body_marble = { mesh = 72168904077842, look = "f76_100_marble", at = { 0, 1.1, 0 }, size = { 2.8, 2.2, 2.8 } },
    },
    cover_datum_block = {
        Body_pewter = { mesh = 92385457872796, look = "f51_75_pewter", at = { 0, 1.3, 0 }, size = { 2.68, 2.68, 2.32 } },
        Body_slate = { mesh = 135006627190102, look = "f51_75_slate", at = { 0, 1.3, 0 }, size = { 3.8, 2.6, 2.2 } },
    },
    cover_fallen_lintel = {
        Body_pewter = { mesh = 129006628516262, look = "f51_75_pewter", at = { 0, 2.1, 0 }, size = { 4.312, 1.675, 1.5 } },
        Body_slate = { mesh = 112705995625720, look = "f51_75_slate", at = { -0.05, 0.8, 0 }, size = { 4.1, 1.6, 1.8 } },
    },
    cover_iron_brazier_wall = {
        Body_iron = { mesh = 139400708126513, look = "f6_25_iron", at = { 0, 3.263, 0 }, size = { 4, 0.925, 1.4 } },
        Body_stone = { mesh = 78982072751680, look = "f6_25_stone", at = { 0, 1.4, 0 }, size = { 3.8, 2.8, 1.2 } },
    },
    cover_lectern_plinth = {
        Body_marble = { mesh = 74899851911529, look = "f26_50_marble", at = { 0, 1.2, 0 }, size = { 2.2, 2.4, 1.6 } },
        Body_trim = { mesh = 131555757489373, look = "f26_50_trim", at = { 0.002, 2.378, 0 }, size = { 3.465, 2.135, 1.62 } },
    },
    cover_lion_plinth = {
        Body_iron = { mesh = 84310143602206, look = "f76_100_iron", at = { 0, 2.55, 0 }, size = { 1.8, 1.2, 1.1 } },
        Body_marble = { mesh = 140652984675922, look = "f76_100_marble", at = { 0, 1.05, 0 }, size = { 3.6, 2.1, 2.4 } },
    },
    cover_mirror_pew = {
        Body_marble = { mesh = 118857994628669, look = "f26_50_marble", at = { 0, 1.4, 0 }, size = { 3.8, 2.8, 1.8 } },
        Body_trim = { mesh = 123651076902549, look = "f26_50_trim", at = { 0.021, 1.68, 0 }, size = { 4.198, 3.36, 2 } },
    },
    cover_reliquary_rail = {
        Body_marble = { mesh = 103867522803743, look = "f26_50_marble", at = { 0, 1.1, 0 }, size = { 4, 2.2, 1.2 } },
        Body_trim = { mesh = 125817681830505, look = "f26_50_trim", at = { 0, 2.545, 0 }, size = { 4, 0.95, 0.9 } },
    },
    cover_sarcophagus_low = {
        Body_iron = { mesh = 139181130734840, look = "f76_100_iron", at = { 0, 1.8, 0 }, size = { 4.24, 1.82, 2.2 } },
        Body_marble = { mesh = 117518608118866, look = "f76_100_marble", at = { 0, 1, 0 }, size = { 4.028, 2, 2.12 } },
    },
    cover_shard_cluster = {
        Body_marble = { mesh = 106833062511965, look = "f26_50_marble", at = { 0, 0.35, 0 }, size = { 3.5, 0.7, 3.031 } },
        Body_trim = { mesh = 70609260941103, look = "f26_50_trim", at = { -0.009, 1.76, -0.005 }, size = { 2.474, 3.075, 2.392 } },
    },
    cover_shield_rail = {
        Body_iron = { mesh = 93192090982927, look = "f76_100_iron", at = { 0, 1.603, 0.102 }, size = { 4, 1.455, 1.055 } },
        Body_marble = { mesh = 111088543428683, look = "f76_100_marble", at = { 0, 0.45, 0 }, size = { 4, 0.9, 1.2 } },
    },
    cover_slag_bin = {
        Body_iron = { mesh = 128918891653000, look = "f6_25_iron", at = { 0, 2.4, 0 }, size = { 4.2, 0.24, 2.7 } },
        Body_stone = { mesh = 101894727242871, look = "f6_25_stone", at = { 0, 1.395, 0 }, size = { 4.256, 2.79, 2.592 } },
    },
    cover_transit_table = {
        Body_pewter = { mesh = 88350888621253, look = "f51_75_pewter", at = { 0, 2.953, 0 }, size = { 3.4, 1.545, 1.8 } },
        Body_slate = { mesh = 87516593343729, look = "f51_75_slate", at = { 0, 1.1, 0 }, size = { 2.9, 2.2, 2.9 } },
    },
    cover_wedge_barricade = {
        Body_pewter = { mesh = 80241233173846, look = "f51_75_pewter", at = { 0, 1.5, 0 }, size = { 3.9, 0.28, 1.78 } },
        Body_slate = { mesh = 136753680719826, look = "f51_75_slate", at = { 0, 1.55, 0 }, size = { 3.65, 3.1, 1.6 } },
    },
    floor_chasm_grate = {
        Body_pewter = { mesh = 84672036641443, look = "f51_75_pewter", at = { 0, -0.02, 0 }, size = { 3.68, 0.32, 3.68 } },
        Body_slate = { mesh = 72209109130782, look = "f51_75_slate", at = { 0, -0.34, 0 }, size = { 4, 0.32, 4 } },
    },
    floor_checker_marble = {
        Body_marble = { mesh = 131282017014472, look = "f26_50_marble", at = { 0, -0.21, 0 }, size = { 4, 0.58, 4 } },
        Body_trim = { mesh = 94216042897128, look = "f26_50_trim", at = { 0, 0.02, 0 }, size = { 3.536, 0.08, 3.536 } },
    },
    floor_cobble_seam = {
        Body_iron = { mesh = 88930195683881, look = "f6_25_iron", at = { 0, 0.02, 0 }, size = { 3.92, 0.08, 3.92 } },
        Body_stone = { mesh = 80079410237564, look = "f6_25_stone", at = { 0, -0.25, 0 }, size = { 4, 0.5, 4 } },
    },
    floor_cracked_hall = {
        Body_iron = { mesh = 79455281472309, look = "f76_100_iron", at = { 0.9, 0.04, 0.1 }, size = { 2.038, 0.08, 3.888 } },
        Body_marble = { mesh = 74238002658313, look = "f76_100_marble", at = { 0, -0.22, -0.026 }, size = { 4, 0.56, 4.052 } },
    },
    floor_crest_border = {
        Body_iron = { mesh = 120513537444455, look = "f76_100_iron", at = { 0, 0.033, 0 }, size = { 4, 0.095, 4 } },
        Body_marble = { mesh = 80079410237564, look = "f76_100_marble", at = { 0, -0.25, 0 }, size = { 4, 0.5, 4 } },
    },
    floor_drain_portcullis = {
        Body_iron = { mesh = 93024144222092, look = "f76_100_iron", at = { 0, -0.02, 0 }, size = { 3.6, 0.18, 3.6 } },
        Body_marble = { mesh = 83498862038409, look = "f76_100_marble", at = { 0, -0.22, 0 }, size = { 4, 0.56, 4 } },
    },
    floor_glass_grate = {
        Body_marble = { mesh = 72209109130782, look = "f26_50_marble", at = { 0, -0.34, 0 }, size = { 4, 0.32, 4 } },
        Body_trim = { mesh = 117494662487303, look = "f26_50_trim", at = { 0, -0.05, 0 }, size = { 4, 0.26, 4 } },
    },
    floor_grate = {
        Body_iron = { mesh = 106642508895026, look = "f6_25_iron", at = { 0, -0.055, 0 }, size = { 4, 0.25, 4 } },
        Body_stone = { mesh = 72209109130782, look = "f6_25_stone", at = { 0, -0.34, 0 }, size = { 4, 0.32, 4 } },
    },
    floor_iron_plate = {
        Body_iron = { mesh = 89342679067604, look = "f6_25_iron", at = { 0, -0.21, 0 }, size = { 4, 0.58, 4 } },
    },
    floor_mirror_hex = {
        Body_marble = { mesh = 86599139187459, look = "f26_50_marble", at = { 0, -0.21, 0 }, size = { 4, 0.58, 4 } },
        Body_trim = { mesh = 73911854224533, look = "f26_50_trim", at = { 0, 0.02, 0 }, size = { 3.3, 0.08, 2.858 } },
    },
    floor_pale_parquet = {
        Body_iron = { mesh = 92866304115459, look = "f76_100_iron", at = { 0, 0.03, 0 }, size = { 3.7, 0.08, 3.7 } },
        Body_marble = { mesh = 72736197101183, look = "f76_100_marble", at = { 0, -0.22, 0 }, size = { 4, 0.56, 4 } },
    },
    floor_rift_channel = {
        Body_pewter = { mesh = 139546451621844, look = "f51_75_pewter", at = { 0, -0.22, 0 }, size = { 1.4, 0.56, 4 } },
        Body_slate = { mesh = 137702921016161, look = "f51_75_slate", at = { 0, -0.25, 0 }, size = { 4, 0.5, 4 } },
    },
    floor_shifted_slab = {
        Body_pewter = { mesh = 135347046548401, look = "f51_75_pewter", at = { 1, 0.05, -0.8 }, size = { 1.8, 0.09, 2.2 } },
        Body_slate = { mesh = 77775277670159, look = "f51_75_slate", at = { 0, -0.212, 0 }, size = { 4, 0.575, 4 } },
    },
    floor_slate = {
        Body_stone = { mesh = 126379784574945, look = "f6_25_stone", at = { 0, -0.22, 0 }, size = { 4, 0.56, 4 } },
    },
    floor_survey_grid = {
        Body_pewter = { mesh = 114028408262121, look = "f51_75_pewter", at = { 0, 0.04, 0 }, size = { 3.8, 0.12, 3.8 } },
        Body_slate = { mesh = 80079410237564, look = "f51_75_slate", at = { 0, -0.25, 0 }, size = { 4, 0.5, 4 } },
    },
    floor_vein_trim = {
        Body_marble = { mesh = 80079410237564, look = "f26_50_marble", at = { 0, -0.25, 0 }, size = { 4, 0.5, 4 } },
        Body_trim = { mesh = 133236642039013, look = "f26_50_trim", at = { 0, 0.02, 0 }, size = { 3.94, 0.08, 3.94 } },
    },
    landmark_broken_crown = {
        Body_iron = { mesh = 126247584555696, look = "f76_100_iron", at = { -0.489, 8.648, 0.278 }, size = { 10.321, 9.56, 4.252 } },
        Body_marble = { mesh = 76301772650686, look = "f76_100_marble", at = { 0, 1.422, 0 }, size = { 13.2, 2.844, 5.28 } },
    },
    landmark_cold_furnace = {
        Body_iron = { mesh = 108482943284315, look = "f6_25_iron", at = { 0, 10.388, 0.595 }, size = { 9.475, 17.294, 5.25 } },
        Body_stone = { mesh = 88988999565459, look = "f6_25_stone", at = { 0, 6.987, 0 }, size = { 12.972, 13.974, 6.216 } },
    },
    landmark_collapsed_crane = {
        Body_iron = { mesh = 117564840021107, look = "f6_25_iron", at = { 2.141, 6.881, 0 }, size = { 16.568, 7.207, 1.949 } },
        Body_stone = { mesh = 133053182088152, look = "f6_25_stone", at = { -0.092, 2.964, 0 }, size = { 14.168, 5.928, 5.104 } },
    },
    landmark_collapsed_viaduct = {
        Body_pewter = { mesh = 78522732214791, look = "f51_75_pewter", at = { 6.09, 6.427, 1.45 }, size = { 1.044, 8.069, 1.044 } },
        Body_slate = { mesh = 114861021157935, look = "f51_75_slate", at = { 0.29, 5.735, 0 }, size = { 12.778, 11.471, 4.64 } },
    },
    landmark_crimson_font = {
        Body_marble = { mesh = 103098816281838, look = "f26_50_marble", at = { 0, 3.335, 0 }, size = { 10.44, 6.67, 4.24 } },
        Body_trim = { mesh = 122346705577790, look = "f26_50_trim", at = { 0, 10.585, 0 }, size = { 8.758, 8.7, 4.107 } },
    },
    landmark_empty_dais = {
        Body_iron = { mesh = 137550351624577, look = "f76_100_iron", at = { 0, 12.024, -0.388 }, size = { 11.012, 18.165, 2.91 } },
        Body_marble = { mesh = 101395903471068, look = "f76_100_marble", at = { 0, 8.909, 0 }, size = { 14.022, 17.819, 6.014 } },
    },
    landmark_fallen_colonnade = {
        Body_iron = { mesh = 130476976578966, look = "f76_100_iron", at = { 0, 13.334, 0 }, size = { 12.672, 8.109, 3.48 } },
        Body_marble = { mesh = 94775301824294, look = "f76_100_marble", at = { 0, 7.105, 0 }, size = { 12.76, 14.21, 3.48 } },
    },
    landmark_fallen_rose = {
        Body_marble = { mesh = 75145005434472, look = "f26_50_marble", at = { 0, 1.015, 0 }, size = { 11.6, 2.03, 4 } },
        Body_trim = { mesh = 137641377066661, look = "f26_50_trim", at = { -0.007, 6.637, -0.104 }, size = { 11.913, 11.615, 1.291 } },
    },
    landmark_glass_organ = {
        Body_marble = { mesh = 121088787300752, look = "f26_50_marble", at = { 0, 3.456, 0 }, size = { 12.312, 6.912, 4.316 } },
        Body_trim = { mesh = 78993502816477, look = "f26_50_trim", at = { 0, 14.436, 0 }, size = { 12.96, 15.048, 4.814 } },
    },
    landmark_grand_mirror = {
        Body_marble = { mesh = 94639554767540, look = "f26_50_marble", at = { 0, 6.156, 0 }, size = { 13.024, 12.312, 4.488 } },
        Body_trim = { mesh = 118061005440065, look = "f26_50_trim", at = { 0, 11.759, 0 }, size = { 11.733, 16.001, 0.428 } },
    },
    landmark_hanging_bell = {
        Body_iron = { mesh = 74228790146330, look = "f6_25_iron", at = { 0, 11.594, 0 }, size = { 14.964, 11.135, 6.386 } },
        Body_stone = { mesh = 86565448804221, look = "f6_25_stone", at = { 0, 8.515, 0 }, size = { 14.094, 17.03, 1.31 } },
    },
    landmark_heraldic_arch = {
        Body_iron = { mesh = 113283999911069, look = "f76_100_iron", at = { 0, 17.076, 0 }, size = { 11.572, 7.263, 4.379 } },
        Body_marble = { mesh = 114280865110355, look = "f76_100_marble", at = { 0, 7.54, 0 }, size = { 12.76, 15.08, 3.77 } },
    },
    landmark_monolith_altar = {
        Body_pewter = { mesh = 89453855346227, look = "f51_75_pewter", at = { 0, 9.23, 0 }, size = { 6.81, 4.115, 2.301 } },
        Body_slate = { mesh = 78308634179813, look = "f51_75_slate", at = { 0, 6.324, 0 }, size = { 12.18, 12.647, 4.116 } },
    },
    landmark_plumbline_frame = {
        Body_pewter = { mesh = 79968425528814, look = "f51_75_pewter", at = { 0, 9.186, 0 }, size = { 6.438, 16.573, 2.664 } },
        Body_slate = { mesh = 123344907138646, look = "f51_75_slate", at = { 0, 8.303, 0 }, size = { 10.419, 16.606, 4.08 } },
    },
    landmark_prayer_wall = {
        Body_iron = { mesh = 79499254804544, look = "f6_25_iron", at = { 0, 5.106, 0.81 }, size = { 11.904, 4.884, 0.999 } },
        Body_stone = { mesh = 90444563931632, look = "f6_25_stone", at = { 0, 6.604, 0.077 }, size = { 15.996, 13.209, 4.805 } },
    },
    landmark_rift_obelisk = {
        Body_pewter = { mesh = 117634652351664, look = "f51_75_pewter", at = { 0.02, 9.871, -0.006 }, size = { 6.986, 2.373, 4.106 } },
        Body_slate = { mesh = 101856130236619, look = "f51_75_slate", at = { 0, 9.036, 0 }, size = { 6.96, 18.073, 4.128 } },
    },
    landmark_royal_sarcophagus = {
        Body_iron = { mesh = 136355752361638, look = "f76_100_iron", at = { 0, 6.851, 0 }, size = { 14.947, 8.842, 4.808 } },
        Body_marble = { mesh = 124372431275651, look = "f76_100_marble", at = { 0, 4.455, 0 }, size = { 16.416, 8.91, 5.616 } },
    },
    landmark_slag_fall = {
        Body_iron = { mesh = 105844731387306, look = "f6_25_iron", at = { 0, 8.418, 0.174 }, size = { 5.344, 14.245, 2.823 } },
        Body_stone = { mesh = 116572234340934, look = "f6_25_stone", at = { 0, 9.72, 0.526 }, size = { 12.024, 19.44, 5.322 } },
    },
    landmark_suspended_arch = {
        Body_pewter = { mesh = 79850780910752, look = "f51_75_pewter", at = { 0, 15.616, 0 }, size = { 3.956, 3.328, 3.045 } },
        Body_slate = { mesh = 123428569973603, look = "f51_75_slate", at = { 0, 7.554, 0 }, size = { 15.48, 15.109, 3.19 } },
    },
    landmark_veiled_throne = {
        Body_marble = { mesh = 81449895273514, look = "f26_50_marble", at = { 0, 7.685, 0 }, size = { 9.86, 15.37, 4.16 } },
        Body_trim = { mesh = 88775249152466, look = "f26_50_trim", at = { 0.008, 12.322, -0.72 }, size = { 11.121, 15.666, 0.799 } },
    },
    light_beacon_pylon = {
        Body_pewter = { mesh = 114121547474906, look = "f51_75_pewter", at = { 0, 3.6, 0 }, size = { 1.92, 0.678, 1.733 } },
        Body_slate = { mesh = 101202404926422, look = "f51_75_slate", at = { 0.261, 1.494, -0.016 }, size = { 1.914, 3.056, 2.142 } },
        LightCore_core = { mesh = 109609770025433, look = "shattered_light", at = { 0, 3.6, 0 }, size = { 0.46, 0.96, 0.46 } },
    },
    light_crown_sconce = {
        Body_iron = { mesh = 86620731979722, look = "f76_100_iron", at = { 0, 0.815, 0.386 }, size = { 0.806, 1.43, 1.793 } },
        LightCore_core = { mesh = 85690045276516, look = "fallen_light", at = { 0, 1.25, 0.88 }, size = { 0.4, 0.52, 0.346 } },
    },
    light_floor_brazier = {
        Body_iron = { mesh = 131799846610555, look = "f6_25_iron", at = { 0, 1.547, 0 }, size = { 2.56, 3.137, 2.435 } },
        LightCore_core = { mesh = 107019357552801, look = "depths_light", at = { 0, 3.02, 0 }, size = { 1.72, 0.48, 1.72 } },
    },
    light_honor_lantern = {
        Body_iron = { mesh = 73732750348120, look = "f76_100_iron", at = { 0, 3.674, 0 }, size = { 1.266, 0.782, 1.26 } },
        Body_marble = { mesh = 74962092197365, look = "f76_100_marble", at = { 0, 1.65, 0 }, size = { 1.92, 3.3, 1.92 } },
        LightCore_core = { mesh = 109030379085363, look = "fallen_light", at = { 0, 3.62, 0 }, size = { 0.68, 0.72, 0.589 } },
    },
    light_lancet_sconce = {
        Body_trim = { mesh = 93166500715089, look = "f26_50_trim", at = { 0, 0.8, 0.391 }, size = { 0.79, 1.6, 1.848 } },
        LightCore_core = { mesh = 103729821034043, look = "crimson_light", at = { 0.019, 0.72, 0.92 }, size = { 0.362, 0.62, 0.38 } },
    },
    light_plumb_sconce = {
        Body_pewter = { mesh = 109722214811296, look = "f51_75_pewter", at = { 0, 0.9, 0.38 }, size = { 0.78, 1.2, 1.78 } },
        LightCore_core = { mesh = 70839147359912, look = "shattered_light", at = { 0, 0.35, 0.88 }, size = { 0.28, 0.64, 0.28 } },
    },
    light_prism_candelabra = {
        Body_marble = { mesh = 122289217230636, look = "f26_50_marble", at = { 0, 0.35, 0 }, size = { 2.1, 0.7, 1.819 } },
        Body_trim = { mesh = 84457921596151, look = "f26_50_trim", at = { 0.228, 2.008, -0.002 }, size = { 1.494, 3.015, 1.704 } },
        LightCore_core = { mesh = 118281313604895, look = "crimson_light", at = { 0.247, 3.85, 0 }, size = { 1.706, 0.56, 1.936 } },
    },
    light_wall_sconce = {
        Body_iron = { mesh = 136687380019198, look = "f6_25_iron", at = { 0, 0.8, 0.361 }, size = { 0.72, 1.4, 1.742 } },
        LightCore_core = { mesh = 137241222274186, look = "depths_light", at = { 0, 0.75, 0.92 }, size = { 0.44, 0.62, 0.381 } },
    },
    stair_2stud = {
        Body_iron = { mesh = 119095459254282, look = "f6_25_iron", at = { 0, 1.19, 0.44 }, size = { 4, 1.62, 3.18 } },
        Body_stone = { mesh = 97116233003522, look = "f6_25_stone", at = { 0, 1, 0 }, size = { 4, 2, 4.04 } },
    },
    stair_2stud_grand = {
        Body_iron = { mesh = 122532002505572, look = "f76_100_iron", at = { 0, 1.23, 0 }, size = { 1.4, 1.58, 4.08 } },
        Body_marble = { mesh = 97116233003522, look = "f76_100_marble", at = { 0, 1, 0 }, size = { 4, 2, 4.04 } },
    },
    stair_2stud_offset = {
        Body_pewter = { mesh = 102948398114061, look = "f51_75_pewter", at = { 0, 0.85, 0 }, size = { 0.72, 1.7, 4 } },
        Body_slate = { mesh = 85805788136649, look = "f51_75_slate", at = { 0, 1.11, 0 }, size = { 4, 1.78, 3.96 } },
    },
    stair_2stud_swept = {
        Body_marble = { mesh = 123409753912783, look = "f26_50_marble", at = { 0, 1, 0 }, size = { 3.4, 2, 4.04 } },
        Body_trim = { mesh = 82654131768066, look = "f26_50_trim", at = { 0, 1.05, 0 }, size = { 4, 2.1, 4 } },
    },
    wall_arch_opening = {
        Body_iron = { mesh = 94810235839791, look = "f6_25_iron", at = { 0, 8.607, 0 }, size = { 4.992, 2.21, 0.72 } },
        Body_stone = { mesh = 104599618027103, look = "f6_25_stone", at = { 0, 6, 0 }, size = { 8, 12, 2 } },
    },
    wall_ashlar_rift = {
        Body_pewter = { mesh = 126381449423918, look = "f51_75_pewter", at = { 0, 6.5, 0.25 }, size = { 1.841, 8.867, 1.5 } },
        Body_slate = { mesh = 70555222917765, look = "f51_75_slate", at = { 0, 6, 0 }, size = { 8, 12, 1.8 } },
    },
    wall_bastion_arch = {
        Body_iron = { mesh = 110413507923788, look = "f76_100_iron", at = { 0, 8.676, 0.415 }, size = { 5.251, 5.049, 1.59 } },
        Body_marble = { mesh = 79870903685449, look = "f76_100_marble", at = { 0, 6, 0 }, size = { 8, 12, 2.2 } },
    },
    wall_broken = {
        Body_iron = { mesh = 90011039597037, look = "f6_25_iron", at = { 0.092, 4.65, -0.035 }, size = { 3.24, 2.516, 0.239 } },
        Body_stone = { mesh = 120620767768762, look = "f6_25_stone", at = { 0, 5.95, 0 }, size = { 8, 11.9, 1.8 } },
    },
    wall_buttress = {
        Body_iron = { mesh = 118594591944181, look = "f6_25_iron", at = { 0, 9.775, 0.8 }, size = { 7.9, 2.45, 1.3 } },
        Body_stone = { mesh = 103527647213703, look = "f6_25_stone", at = { 0, 6, 0.175 }, size = { 8, 12, 2.45 } },
    },
    wall_crenelated_parapet = {
        Body_iron = { mesh = 116828392021066, look = "f76_100_iron", at = { 0, 9.76, 0.065 }, size = { 8, 4.72, 2.33 } },
        Body_marble = { mesh = 116974801317713, look = "f76_100_marble", at = { 0, 6, 0 }, size = { 8, 12, 2.1 } },
    },
    wall_crown_niche = {
        Body_iron = { mesh = 94724410486095, look = "f76_100_iron", at = { 0.001, 6.6, 1.323 }, size = { 2.527, 2.509, 0.746 } },
        Body_marble = { mesh = 70386292337656, look = "f76_100_marble", at = { 0, 6, 0.26 }, size = { 8, 12, 2.32 } },
    },
    wall_fallen_battlement = {
        Body_iron = { mesh = 131124716591634, look = "f76_100_iron", at = { -1.244, 7.997, 0 }, size = { 5.312, 6.807, 2 } },
        Body_marble = { mesh = 78443754411835, look = "f76_100_marble", at = { 0, 4.95, 0 }, size = { 8, 9.9, 1.8 } },
    },
    wall_furnace_bay = {
        Body_iron = { mesh = 134430586584944, look = "f6_25_iron", at = { 0, 5.717, 1.01 }, size = { 4.8, 8.635, 0.698 } },
        Body_stone = { mesh = 113327827754184, look = "f6_25_stone", at = { 0, 6, 0 }, size = { 8, 12, 1.8 } },
    },
    wall_keystone_bay = {
        Body_pewter = { mesh = 102725782373397, look = "f51_75_pewter", at = { -0.009, 6.703, 1.232 }, size = { 5.424, 6.34, 0.937 } },
        Body_slate = { mesh = 85268670671317, look = "f51_75_slate", at = { 0, 6, 0 }, size = { 8, 12, 2.2 } },
    },
    wall_lancet_pane = {
        Body_marble = { mesh = 94361636112130, look = "f26_50_marble", at = { 0, 6, 0 }, size = { 8, 12, 2.2 } },
        Body_trim = { mesh = 98471530008801, look = "f26_50_trim", at = { 0, 6.9, 0.045 }, size = { 8, 10.2, 2.291 } },
    },
    wall_mirrored_rib = {
        Body_marble = { mesh = 130032703525581, look = "f26_50_marble", at = { 0, 6, 0 }, size = { 8, 12, 1.7 } },
        Body_trim = { mesh = 127077674844860, look = "f26_50_trim", at = { 0.01, 6.125, 0.92 }, size = { 7.3, 10.85, 0.685 } },
    },
    wall_pointed_arch = {
        Body_marble = { mesh = 137762481941794, look = "f26_50_marble", at = { 0, 6, 0 }, size = { 8, 12, 2 } },
        Body_trim = { mesh = 78250197829803, look = "f26_50_trim", at = { 0, 8.803, 0.434 }, size = { 4.982, 5.294, 1.547 } },
    },
    wall_rift_arch = {
        Body_pewter = { mesh = 87717585458475, look = "f51_75_pewter", at = { 0, 9.1, 0.2 }, size = { 1.7, 1.35, 2.1 } },
        Body_slate = { mesh = 116801385108229, look = "f51_75_slate", at = { 0, 6, 0 }, size = { 8, 12, 2 } },
    },
    wall_riveted = {
        Body_iron = { mesh = 132473003662788, look = "f6_25_iron", at = { 0, 6.55, 0 }, size = { 8, 10.9, 2.2 } },
        Body_stone = { mesh = 71242220968620, look = "f6_25_stone", at = { 0, 6, 0 }, size = { 8, 12, 2.2 } },
    },
    wall_rose_window = {
        Body_marble = { mesh = 113327827754184, look = "f26_50_marble", at = { 0, 6, 0 }, size = { 8, 12, 1.8 } },
        Body_trim = { mesh = 81895505104638, look = "f26_50_trim", at = { 0, 6.8, 0.979 }, size = { 5.418, 5.283, 0.398 } },
    },
    wall_royal_panel = {
        Body_iron = { mesh = 114960987311486, look = "f76_100_iron", at = { 0, 8.891, 0.145 }, size = { 8, 6.217, 2.49 } },
        Body_marble = { mesh = 94559054535016, look = "f76_100_marble", at = { 0, 6, 0.14 }, size = { 8, 12, 2.48 } },
    },
    wall_shattered_pane = {
        Body_marble = { mesh = 110727274756176, look = "f26_50_marble", at = { 0, 6, 0 }, size = { 8, 12, 1.8 } },
        Body_trim = { mesh = 115969452630701, look = "f26_50_trim", at = { 0.068, 6.906, 0.1 }, size = { 4.328, 7.838, 0.457 } },
    },
    wall_sheared_breach = {
        Body_pewter = { mesh = 136322832917921, look = "f51_75_pewter", at = { -0.201, 6.653, 0.017 }, size = { 2.105, 4.253, 1.044 } },
        Body_slate = { mesh = 91965014428606, look = "f51_75_slate", at = { 0, 6, 0 }, size = { 8, 12, 1.8 } },
    },
    wall_surveyor_gauge = {
        Body_pewter = { mesh = 81371976583226, look = "f51_75_pewter", at = { 0, 6, 0.98 }, size = { 6.9, 11.4, 0.36 } },
        Body_slate = { mesh = 113327827754184, look = "f51_75_slate", at = { 0, 6, 0 }, size = { 8, 12, 1.8 } },
    },
}

return table.freeze({ looks = looks, assets = assets }) :: any
