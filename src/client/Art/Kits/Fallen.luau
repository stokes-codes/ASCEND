--!strict
-- Gemini's models: the special rooms of Floors 76 to 100 (ART-08). Written by tools/kits/gen.py, like FloorLayout.
-- Studs, Y up, as the artist made them. `mesh` is a Roblox asset id, the textures are in KitSurfaces.model.json.
local looks = {
    f76_100_bell_tribunal_accent = { color = { 158, 192, 240 }, glow = true },
    f76_100_bell_tribunal_floor = { surface = "f76_100_bell_tribunal_floor" },
    f76_100_bell_tribunal_main = { surface = "f76_100_bell_tribunal_main" },
    f76_100_bell_tribunal_roof = { surface = "f76_100_bell_tribunal_roof" },
    f76_100_bell_tribunal_trim = { surface = "f76_100_bell_tribunal_trim" },
    f76_100_crownless_cloister_accent = { color = { 158, 192, 240 }, glow = true },
    f76_100_crownless_cloister_floor = { surface = "f76_100_crownless_cloister_floor" },
    f76_100_crownless_cloister_main = { surface = "f76_100_crownless_cloister_main" },
    f76_100_crownless_cloister_roof = { surface = "f76_100_crownless_cloister_roof" },
    f76_100_crownless_cloister_trim = { surface = "f76_100_crownless_cloister_trim" },
    f76_100_empty_sepulcher_accent = { color = { 158, 192, 240 }, glow = true },
    f76_100_empty_sepulcher_floor = { surface = "f76_100_empty_sepulcher_floor" },
    f76_100_empty_sepulcher_main = { surface = "f76_100_empty_sepulcher_main" },
    f76_100_empty_sepulcher_roof = { surface = "f76_100_empty_sepulcher_roof" },
    f76_100_empty_sepulcher_trim = { surface = "f76_100_empty_sepulcher_trim" },
    f76_100_royal_processional_accent = { color = { 158, 192, 240 }, glow = true },
    f76_100_royal_processional_floor = { surface = "f76_100_royal_processional_floor" },
    f76_100_royal_processional_main = { surface = "f76_100_royal_processional_main" },
    f76_100_royal_processional_roof = { surface = "f76_100_royal_processional_roof" },
    f76_100_royal_processional_trim = { surface = "f76_100_royal_processional_trim" },
}

local assets = {
    f76_100_bell_tribunal = {
        FloorAndTerrace_floor = { mesh = 104110396948897, look = "f76_100_bell_tribunal_floor", at = { 0, 1, 0 }, size = { 86, 6, 100 } },
        FloorAndTerrace_trim = { mesh = 136551717660367, look = "f76_100_bell_tribunal_trim", at = { 0, 1.75, -7 }, size = { 60, 4.5, 14 } },
        NorthSplitCrown_accent = { mesh = 125645238108418, look = "f76_100_bell_tribunal_accent", at = { 0, 19.6, -39.2 }, size = { 4.8, 5.6, 2.078 } },
        NorthSplitCrown_main = { mesh = 135755295646756, look = "f76_100_bell_tribunal_main", at = { 0, 16, -43.2 }, size = { 26, 32, 6.2 } },
        NorthSplitCrown_trim = { mesh = 107029661863987, look = "f76_100_bell_tribunal_trim", at = { 0, 19.6, -39.288 }, size = { 20.15, 20.15, 1.664 } },
        ShellAndPiers_accent = { mesh = 138273920493809, look = "f76_100_bell_tribunal_accent", at = { 0, 14.7, 2 }, size = { 76.2, 1.6, 48.866 } },
        ShellAndPiers_main = { mesh = 127779368790828, look = "f76_100_bell_tribunal_main", at = { 0, 18, 0.05 }, size = { 86.4, 36, 100.3 } },
        ShellAndPiers_trim = { mesh = 108118480217824, look = "f76_100_bell_tribunal_trim", at = { 0, 9.898, 1.55 }, size = { 80.8, 19.796, 95.1 } },
    },
    f76_100_bell_tribunal_roof = {
        TribunalVault_roof = { mesh = 120956897916107, look = "f76_100_bell_tribunal_roof", at = { 0, 34.4, 0 }, size = { 89, 2.4, 103 } },
        TribunalVault_trim = { mesh = 119768185283795, look = "f76_100_bell_tribunal_trim", at = { 0, 32.8, 1 }, size = { 82, 2.2, 56.8 } },
    },
    f76_100_crownless_cloister = {
        Floor_floor = { mesh = 85210619570856, look = "f76_100_crownless_cloister_floor", at = { 0, -1, 0 }, size = { 94, 2, 98 } },
        Floor_main = { mesh = 109353215647460, look = "f76_100_crownless_cloister_main", at = { 0, 0.1, 0 }, size = { 80, 0.2, 84 } },
        NorthAlabasterArch_main = { mesh = 138703347898666, look = "f76_100_crownless_cloister_main", at = { 0, 16.048, -43.2 }, size = { 28, 32, 6.2 } },
        NorthAlabasterArch_trim = { mesh = 83377732150910, look = "f76_100_crownless_cloister_trim", at = { 0, 14.325, -38.6 }, size = { 26.609, 28.649, 4.4 } },
        ShellAndLoggias_accent = { mesh = 101364912738409, look = "f76_100_crownless_cloister_accent", at = { 0, 14.7, 0 }, size = { 84.2, 1.6, 48.866 } },
        ShellAndLoggias_main = { mesh = 86010077657442, look = "f76_100_crownless_cloister_main", at = { 0, 18, 0.05 }, size = { 94.4, 36, 98.3 } },
        ShellAndLoggias_trim = { mesh = 74796321310613, look = "f76_100_crownless_cloister_trim", at = { 0, 16.6, 1.55 }, size = { 88.8, 33.2, 93.1 } },
    },
    f76_100_crownless_cloister_roof = {
        CourtVault_roof = { mesh = 101540958643987, look = "f76_100_crownless_cloister_roof", at = { 0, 34.4, 0 }, size = { 97, 2.4, 101 } },
        CourtVault_trim = { mesh = 72659889459910, look = "f76_100_crownless_cloister_trim", at = { 0, 32.574, 0 }, size = { 90, 2.651, 90 } },
    },
    f76_100_empty_sepulcher = {
        Floor_floor = { mesh = 121482521523275, look = "f76_100_empty_sepulcher_floor", at = { 0, -1, 0 }, size = { 100, 2, 88 } },
        Floor_trim = { mesh = 99062424100055, look = "f76_100_empty_sepulcher_trim", at = { 0, 0.08, 0 }, size = { 24.96, 0.96, 24.96 } },
        ShellAndFlutedPiers_accent = { mesh = 75503478087391, look = "f76_100_empty_sepulcher_accent", at = { -0.283, 14.7, 0.199 }, size = { 69.394, 1.6, 60.957 } },
        ShellAndFlutedPiers_main = { mesh = 136893052772147, look = "f76_100_empty_sepulcher_main", at = { 0, 18, 0 }, size = { 92.652, 36, 80.621 } },
        ShellAndFlutedPiers_trim = { mesh = 101918701470774, look = "f76_100_empty_sepulcher_trim", at = { 0, 15.98, 2.677 }, size = { 79.03, 31.96, 73.047 } },
    },
    f76_100_empty_sepulcher_roof = {
        OvalDomeRoof_roof = { mesh = 80509199570528, look = "f76_100_empty_sepulcher_roof", at = { 0, 38.5, 0 }, size = { 100, 10.6, 88 } },
        OvalDomeRoof_trim = { mesh = 114316231753727, look = "f76_100_empty_sepulcher_trim", at = { 0, 32.6, 0 }, size = { 42, 1.902, 41.362 } },
    },
    f76_100_royal_processional = {
        Floor_floor = { mesh = 136923161412954, look = "f76_100_royal_processional_floor", at = { 0, -1, 0 }, size = { 70, 2, 108 } },
        Floor_main = { mesh = 132013575599907, look = "f76_100_royal_processional_main", at = { 0, 0.1, 0 }, size = { 18, 0.2, 92 } },
        NorthEmptyPlinth_main = { mesh = 109127546423108, look = "f76_100_royal_processional_main", at = { 0, 14, -44.6 }, size = { 24, 28, 7.6 } },
        NorthEmptyPlinth_trim = { mesh = 123018071513867, look = "f76_100_royal_processional_trim", at = { 0, 6.7, -40.2 }, size = { 14, 13.4, 6.2 } },
        ShellAndColonnade_accent = { mesh = 121170767300003, look = "f76_100_royal_processional_accent", at = { 0, 14.7, 0 }, size = { 60.2, 1.6, 54.866 } },
        ShellAndColonnade_main = { mesh = 121973773244883, look = "f76_100_royal_processional_main", at = { 0, 18, 0.05 }, size = { 70.4, 36, 108.3 } },
        ShellAndColonnade_trim = { mesh = 127676226851644, look = "f76_100_royal_processional_trim", at = { 0, 16.4, 1.55 }, size = { 64.8, 32.8, 103.1 } },
    },
    f76_100_royal_processional_roof = {
        ProcessionalVault_roof = { mesh = 83535317850596, look = "f76_100_royal_processional_roof", at = { 0, 34.4, 0 }, size = { 73, 2.4, 111 } },
        ProcessionalVault_trim = { mesh = 87252984345087, look = "f76_100_royal_processional_trim", at = { 0, 32.503, 0 }, size = { 44.558, 5.766, 75.2 } },
    },
}

return table.freeze({ looks = looks, assets = assets }) :: any
