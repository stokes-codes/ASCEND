--!strict
-- Gemini's models: the special rooms of Floors 51 to 75 (ART-08). Written by tools/kits/gen.py, like FloorLayout.
-- Studs, Y up, as the artist made them. `mesh` is a Roblox asset id, the textures are in KitSurfaces.model.json.
local looks = {
    f51_75_astrolabe_well_accent = { color = { 154, 82, 255 }, glow = true },
    f51_75_astrolabe_well_floor = { surface = "f51_75_astrolabe_well_floor" },
    f51_75_astrolabe_well_main = { surface = "f51_75_astrolabe_well_main" },
    f51_75_astrolabe_well_roof = { surface = "f51_75_astrolabe_well_roof" },
    f51_75_astrolabe_well_trim = { surface = "f51_75_astrolabe_well_trim" },
    f51_75_rift_causeway_accent = { color = { 154, 82, 255 }, glow = true },
    f51_75_rift_causeway_floor = { surface = "f51_75_rift_causeway_floor" },
    f51_75_rift_causeway_main = { surface = "f51_75_rift_causeway_main" },
    f51_75_rift_causeway_roof = { surface = "f51_75_rift_causeway_roof" },
    f51_75_rift_causeway_trim = { surface = "f51_75_rift_causeway_trim" },
    f51_75_shattered_cloister_accent = { color = { 154, 82, 255 }, glow = true },
    f51_75_shattered_cloister_floor = { surface = "f51_75_shattered_cloister_floor" },
    f51_75_shattered_cloister_main = { surface = "f51_75_shattered_cloister_main" },
    f51_75_shattered_cloister_roof = { surface = "f51_75_shattered_cloister_roof" },
    f51_75_shattered_cloister_trim = { surface = "f51_75_shattered_cloister_trim" },
    f51_75_surveyor_nave_accent = { color = { 154, 82, 255 }, glow = true },
    f51_75_surveyor_nave_floor = { surface = "f51_75_surveyor_nave_floor" },
    f51_75_surveyor_nave_main = { surface = "f51_75_surveyor_nave_main" },
    f51_75_surveyor_nave_roof = { surface = "f51_75_surveyor_nave_roof" },
    f51_75_surveyor_nave_trim = { surface = "f51_75_surveyor_nave_trim" },
}

local assets = {
    f51_75_astrolabe_well = {
        Floor_floor = { mesh = 122031379876201, look = "f51_75_astrolabe_well_floor", at = { 0, -1, 0 }, size = { 108, 2, 93.531 } },
        Floor_trim = { mesh = 74523166694176, look = "f51_75_astrolabe_well_trim", at = { 0, 0.08, 0 }, size = { 28.96, 0.96, 28.52 } },
        ShellAndHexPiers_accent = { mesh = 80956870478159, look = "f51_75_astrolabe_well_accent", at = { 0.02, 13.8, 0 }, size = { 61.665, 2.4, 31.138 } },
        ShellAndHexPiers_main = { mesh = 97201894409830, look = "f51_75_astrolabe_well_main", at = { 0, 17, 0 }, size = { 100.984, 34, 90.635 } },
        ShellAndHexPiers_trim = { mesh = 123135085163485, look = "f51_75_astrolabe_well_trim", at = { 0.307, 16.065, -0.107 }, size = { 94.265, 32.13, 84.012 } },
    },
    f51_75_astrolabe_well_roof = {
        HexRoofAndOrrery_accent = { mesh = 136778731417152, look = "f51_75_astrolabe_well_accent", at = { 0, 23.2, 0 }, size = { 4.2, 5.2, 3.637 } },
        HexRoofAndOrrery_roof = { mesh = 85890913015477, look = "f51_75_astrolabe_well_roof", at = { 0, 34.5, 0 }, size = { 108, 6.2, 93.531 } },
        HexRoofAndOrrery_trim = { mesh = 75816252776669, look = "f51_75_astrolabe_well_trim", at = { 0.046, 23.281, -0.083 }, size = { 23.384, 7.813, 23.033 } },
    },
    f51_75_rift_causeway = {
        Floor_floor = { mesh = 83663988772660, look = "f51_75_rift_causeway_floor", at = { 0, -3, 0 }, size = { 65, 6, 106 } },
        Floor_main = { mesh = 131962580430571, look = "f51_75_rift_causeway_main", at = { 0, -3, 0 }, size = { 69.4, 7, 107 } },
        Floor_trim = { mesh = 125467994559646, look = "f51_75_rift_causeway_trim", at = { 0, -3.05, 0 }, size = { 28.2, 6.3, 106 } },
        NorthObeliskBeacon_accent = { mesh = 110130940612489, look = "f51_75_rift_causeway_accent", at = { 0, 17, -39.2 }, size = { 6.8, 15, 4.85 } },
        NorthObeliskBeacon_main = { mesh = 80130152480891, look = "f51_75_rift_causeway_main", at = { 0, 15, -44.2 }, size = { 24, 30, 6.8 } },
        NorthObeliskBeacon_trim = { mesh = 86685871999941, look = "f51_75_rift_causeway_trim", at = { 0.001, 17.504, -39.196 }, size = { 12.407, 12.172, 3.623 } },
        ShellAndMonoliths_accent = { mesh = 133886229862242, look = "f51_75_rift_causeway_accent", at = { 0, 13.8, 0 }, size = { 58.16, 2.4, 48.96 } },
        ShellAndMonoliths_main = { mesh = 119256687209700, look = "f51_75_rift_causeway_main", at = { 0, 17, 0.05 }, size = { 68.4, 34, 106.3 } },
        ShellAndMonoliths_trim = { mesh = 102022320867844, look = "f51_75_rift_causeway_trim", at = { 0, 13.99, 1.55 }, size = { 62.8, 28.135, 101.1 } },
    },
    f51_75_rift_causeway_roof = {
        CausewayVault_roof = { mesh = 92972277105042, look = "f51_75_rift_causeway_roof", at = { 0, 32.4, 0 }, size = { 71, 2.4, 109 } },
        CausewayVault_trim = { mesh = 74946344653051, look = "f51_75_rift_causeway_trim", at = { 0, 28.851, 6 }, size = { 62.633, 8.043, 51.4 } },
    },
    f51_75_shattered_cloister = {
        Floor_floor = { mesh = 87914104842758, look = "f51_75_shattered_cloister_floor", at = { 0, -1, 0 }, size = { 90, 2, 98 } },
        NorthKeystoneArch_accent = { mesh = 102591098670094, look = "f51_75_shattered_cloister_accent", at = { 0, 24.782, -38.6 }, size = { 4.8, 5.8, 3.811 } },
        NorthKeystoneArch_main = { mesh = 132221326989863, look = "f51_75_shattered_cloister_main", at = { 0, 15.082, -42.6 }, size = { 26, 30, 5.4 } },
        NorthKeystoneArch_trim = { mesh = 96397948209113, look = "f51_75_shattered_cloister_trim", at = { 0, 13.593, -38.6 }, size = { 30.207, 27.185, 4.4 } },
        ShellAndCloister_accent = { mesh = 123579789244449, look = "f51_75_shattered_cloister_accent", at = { 0, 13.8, 0 }, size = { 80.16, 2.4, 44.96 } },
        ShellAndCloister_main = { mesh = 113328285057151, look = "f51_75_shattered_cloister_main", at = { 0, 17, 0.05 }, size = { 90.4, 34, 98.3 } },
        ShellAndCloister_trim = { mesh = 95810952653228, look = "f51_75_shattered_cloister_trim", at = { 0, 15.983, 1.55 }, size = { 84.8, 32.292, 93.1 } },
    },
    f51_75_shattered_cloister_roof = {
        CloisterRoof_roof = { mesh = 106502103194945, look = "f51_75_shattered_cloister_roof", at = { 0, 32.4, 0 }, size = { 93, 2.4, 101 } },
        CloisterRoof_trim = { mesh = 81551964402044, look = "f51_75_shattered_cloister_trim", at = { 0, 30.598, 0 }, size = { 86, 2.603, 86 } },
    },
    f51_75_surveyor_nave = {
        FloorAndTerrace_floor = { mesh = 73103477930941, look = "f51_75_surveyor_nave_floor", at = { 0, 1, 0 }, size = { 82, 6, 98 } },
        FloorAndTerrace_trim = { mesh = 111822037786982, look = "f51_75_surveyor_nave_trim", at = { 0, 1.75, -7 }, size = { 55, 4.5, 14 } },
        NorthPlumblineFrame_main = { mesh = 84204748461193, look = "f51_75_surveyor_nave_main", at = { 0, 13, -42.8 }, size = { 26, 26, 6.2 } },
        NorthPlumblineFrame_trim = { mesh = 114098143078707, look = "f51_75_surveyor_nave_trim", at = { 0, 12, -39.2 }, size = { 25.2, 24, 2.8 } },
        ShellAndPiers_accent = { mesh = 93294969357019, look = "f51_75_surveyor_nave_accent", at = { 0, 13.8, 1 }, size = { 72.16, 2.4, 46.96 } },
        ShellAndPiers_main = { mesh = 89901199699700, look = "f51_75_surveyor_nave_main", at = { 0, 17, 0.05 }, size = { 82.4, 34, 98.3 } },
        ShellAndPiers_trim = { mesh = 104539449393906, look = "f51_75_surveyor_nave_trim", at = { 0, 15.987, 1.55 }, size = { 76.8, 32.204, 93.1 } },
    },
    f51_75_surveyor_nave_roof = {
        NaveVault_roof = { mesh = 119538557920867, look = "f51_75_surveyor_nave_roof", at = { 0, 32.4, 0 }, size = { 85, 2.4, 101 } },
        NaveVault_trim = { mesh = 81811247784527, look = "f51_75_surveyor_nave_trim", at = { 0, 30.8, 1 }, size = { 78, 2.2, 52.6 } },
    },
}

return table.freeze({ looks = looks, assets = assets }) :: any
