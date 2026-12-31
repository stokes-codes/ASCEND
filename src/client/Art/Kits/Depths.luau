--!strict
-- Gemini's models: the special rooms of Floors 6 to 25 (ART-08). Written by tools/kits/gen.py, like FloorLayout.
-- Studs, Y up, as the artist made them. `mesh` is a Roblox asset id, the textures are in KitSurfaces.model.json.
local looks = {
    f6_25_ash_well_rotunda_accent = { color = { 201, 106, 59 }, glow = true },
    f6_25_ash_well_rotunda_floor = { surface = "f6_25_ash_well_rotunda_floor" },
    f6_25_ash_well_rotunda_main = { surface = "f6_25_ash_well_rotunda_main" },
    f6_25_ash_well_rotunda_roof = { surface = "f6_25_ash_well_rotunda_roof" },
    f6_25_ash_well_rotunda_trim = { surface = "f6_25_ash_well_rotunda_trim" },
    f6_25_broken_kiln_roof_accent = { color = { 212, 122, 76 }, glow = true },
    f6_25_broken_kiln_roof_floor = { surface = "f6_25_broken_kiln_roof_floor" },
    f6_25_broken_kiln_roof_main = { surface = "f6_25_broken_kiln_roof_main" },
    f6_25_broken_kiln_roof_roof = { surface = "f6_25_broken_kiln_roof_roof" },
    f6_25_broken_kiln_roof_trim = { surface = "f6_25_broken_kiln_roof_trim" },
    f6_25_kiln_stair_hall_accent = { color = { 206, 104, 56 }, glow = true },
    f6_25_kiln_stair_hall_floor = { surface = "f6_25_kiln_stair_hall_floor" },
    f6_25_kiln_stair_hall_main = { surface = "f6_25_kiln_stair_hall_main" },
    f6_25_kiln_stair_hall_roof = { surface = "f6_25_kiln_stair_hall_roof" },
    f6_25_kiln_stair_hall_trim = { surface = "f6_25_kiln_stair_hall_trim" },
    f6_25_slag_bridge_accent = { color = { 217, 102, 52 }, glow = true },
    f6_25_slag_bridge_floor = { surface = "f6_25_slag_bridge_floor" },
    f6_25_slag_bridge_main = { surface = "f6_25_slag_bridge_main" },
    f6_25_slag_bridge_roof = { surface = "f6_25_slag_bridge_roof" },
    f6_25_slag_bridge_trim = { surface = "f6_25_slag_bridge_trim" },
}

local assets = {
    f6_25_ash_well_rotunda = {
        Floor_floor = { mesh = 137010577623616, look = "f6_25_ash_well_rotunda_floor", at = { 0, -1, 0 }, size = { 98, 2, 98 } },
        Floor_trim = { mesh = 121510241657714, look = "f6_25_ash_well_rotunda_trim", at = { 0, 0.08, 0 }, size = { 24.56, 0.96, 24.187 } },
        ShellAndRingPiers_accent = { mesh = 108358104703492, look = "f6_25_ash_well_rotunda_accent", at = { -0.291, 13.075, 0.238 }, size = { 71.14, 1.45, 72.807 } },
        ShellAndRingPiers_main = { mesh = 88855296562044, look = "f6_25_ash_well_rotunda_main", at = { 0, 16, 0 }, size = { 90.384, 32, 90.384 } },
        ShellAndRingPiers_trim = { mesh = 126856027219264, look = "f6_25_ash_well_rotunda_trim", at = { -0.301, 13.78, 3.308 }, size = { 73.8, 27.56, 81.784 } },
    },
    f6_25_ash_well_rotunda_roof = {
        CupolaAndChandelier_roof = { mesh = 139686776913568, look = "f6_25_ash_well_rotunda_roof", at = { 0, 34.2, 0 }, size = { 96, 10, 96 } },
        CupolaAndChandelier_trim = { mesh = 137923993711732, look = "f6_25_ash_well_rotunda_trim", at = { 0, 27.22, 0 }, size = { 64.7, 12.08, 63.717 } },
    },
    f6_25_broken_kiln_roof = {
        FallenCraneLandmark_accent = { mesh = 119867746545322, look = "f6_25_broken_kiln_roof_accent", at = { -18.5, 8.491, -18.2 }, size = { 7.841, 4.863, 7.312 } },
        FallenCraneLandmark_trim = { mesh = 119905759766677, look = "f6_25_broken_kiln_roof_trim", at = { -24.722, 13.124, -23.381 }, size = { 25.91, 26.248, 21.071 } },
        Floor_floor = { mesh = 80400696518683, look = "f6_25_broken_kiln_roof_floor", at = { 0, -1, 0 }, size = { 84, 2, 94 } },
        NorthRuinedKiln_accent = { mesh = 87583147194774, look = "f6_25_broken_kiln_roof_accent", at = { 0, 9.242, -39.8 }, size = { 12.6, 12.8, 1.8 } },
        NorthRuinedKiln_main = { mesh = 120571732822134, look = "f6_25_broken_kiln_roof_main", at = { 0, 13.542, -42.2 }, size = { 30, 27, 7.2 } },
        NorthRuinedKiln_trim = { mesh = 112831988420580, look = "f6_25_broken_kiln_roof_trim", at = { 0, 14.921, -40.75 }, size = { 33.6, 29.842, 8.5 } },
        ShellAndRubble_accent = { mesh = 107311260671555, look = "f6_25_broken_kiln_roof_accent", at = { 0, 13.075, -2 }, size = { 74.4, 1.45, 48.866 } },
        ShellAndRubble_main = { mesh = 117441889412811, look = "f6_25_broken_kiln_roof_main", at = { 0, 16, 0.05 }, size = { 84.4, 32, 94.3 } },
        ShellAndRubble_trim = { mesh = 77916446963407, look = "f6_25_broken_kiln_roof_trim", at = { 0, 15, 1.55 }, size = { 79.4, 30, 89.1 } },
    },
    f6_25_broken_kiln_roof_roof = {
        BrokenVault_roof = { mesh = 95732241103054, look = "f6_25_broken_kiln_roof_roof", at = { 0, 30.4, 0 }, size = { 87, 2.4, 97.4 } },
        BrokenVault_trim = { mesh = 80487352305676, look = "f6_25_broken_kiln_roof_trim", at = { 0.018, 27.34, -1 }, size = { 78.602, 7.216, 61 } },
    },
    f6_25_kiln_stair_hall = {
        FloorAndTerrace_floor = { mesh = 108431596737660, look = "f6_25_kiln_stair_hall_floor", at = { 0, 1, 0 }, size = { 76, 6, 100 } },
        FloorAndTerrace_trim = { mesh = 72162774281156, look = "f6_25_kiln_stair_hall_trim", at = { 0, 1.75, -7 }, size = { 50, 4.5, 14 } },
        NorthBelfryBell_main = { mesh = 85142450749070, look = "f6_25_kiln_stair_hall_main", at = { 0, 12.2, -44 }, size = { 24, 24, 6.8 } },
        NorthBelfryBell_trim = { mesh = 100512662897940, look = "f6_25_kiln_stair_hall_trim", at = { 0, 11.452, -40.6 }, size = { 21.4, 22.904, 11.348 } },
        ShellAndPiers_accent = { mesh = 105053927164370, look = "f6_25_kiln_stair_hall_accent", at = { 0, 10.75, 0 }, size = { 66.4, 7.1, 52.866 } },
        ShellAndPiers_main = { mesh = 118458962187510, look = "f6_25_kiln_stair_hall_main", at = { 0, 16, 0.05 }, size = { 76.4, 32, 100.3 } },
        ShellAndPiers_trim = { mesh = 125305700423987, look = "f6_25_kiln_stair_hall_trim", at = { 0, 15, 1.55 }, size = { 71.4, 30, 95.1 } },
    },
    f6_25_kiln_stair_hall_roof = {
        StairVault_roof = { mesh = 136710894352459, look = "f6_25_kiln_stair_hall_roof", at = { 0, 30.6, 0 }, size = { 79, 2.4, 103 } },
        StairVault_trim = { mesh = 137310211575055, look = "f6_25_kiln_stair_hall_trim", at = { 0, 27.491, 4 }, size = { 70.606, 7.509, 55.8 } },
    },
    f6_25_slag_bridge = {
        Floor_floor = { mesh = 122722718503114, look = "f6_25_slag_bridge_floor", at = { 0, -3, 0 }, size = { 56, 6, 102 } },
        Floor_main = { mesh = 74994303947204, look = "f6_25_slag_bridge_main", at = { 0, -3, 0 }, size = { 59.4, 7, 103 } },
        Floor_trim = { mesh = 136281208711404, look = "f6_25_slag_bridge_trim", at = { 0, -3.05, 0 }, size = { 24.6, 6.3, 102 } },
        NorthSlagSpout_accent = { mesh = 131812987564931, look = "f6_25_slag_bridge_accent", at = { 0, 10, -36 }, size = { 1.905, 15, 2.2 } },
        NorthSlagSpout_main = { mesh = 74389096577728, look = "f6_25_slag_bridge_main", at = { 0, 13.5, -44.2 }, size = { 19, 27, 7.8 } },
        NorthSlagSpout_trim = { mesh = 91885318106427, look = "f6_25_slag_bridge_trim", at = { 0, 21.798, -40.041 }, size = { 11.184, 10.878, 10.038 } },
        ShellAndRails_accent = { mesh = 111845143986844, look = "f6_25_slag_bridge_accent", at = { 0, 13.075, 0 }, size = { 48.4, 1.45, 48.866 } },
        ShellAndRails_main = { mesh = 89541167994390, look = "f6_25_slag_bridge_main", at = { 0, 15, 0.05 }, size = { 58.4, 30, 102.3 } },
        ShellAndRails_trim = { mesh = 138810012619986, look = "f6_25_slag_bridge_trim", at = { 0, 14, 1.55 }, size = { 53.4, 28, 97.1 } },
    },
    f6_25_slag_bridge_roof = {
        BridgeVault_roof = { mesh = 96256271445914, look = "f6_25_slag_bridge_roof", at = { 0, 28.4, 0 }, size = { 61, 2.4, 105 } },
        BridgeVault_trim = { mesh = 133819927667513, look = "f6_25_slag_bridge_trim", at = { 0, 25.501, -2 }, size = { 52.732, 7.315, 71.6 } },
    },
}

return table.freeze({ looks = looks, assets = assets }) :: any
