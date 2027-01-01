--!strict
-- Gemini's models: the rooms of the four bosses (ART-08). Written by tools/kits/gen.py, like FloorLayout.
-- Studs, Y up, as the artist made them. `mesh` is a Roblox asset id, the textures are in KitSurfaces.model.json.
local looks = {
    f100_uncrowned_colonnade_accent = { color = { 158, 192, 240 }, glow = true },
    f100_uncrowned_colonnade_floor = { surface = "f100_uncrowned_colonnade_floor" },
    f100_uncrowned_colonnade_main = { surface = "f100_uncrowned_colonnade_main" },
    f100_uncrowned_colonnade_roof = { surface = "f100_uncrowned_colonnade_roof" },
    f100_uncrowned_colonnade_trim = { surface = "f100_uncrowned_colonnade_trim" },
    f25_cinderlock_foundry_accent = { color = { 224, 90, 36 }, glow = true },
    f25_cinderlock_foundry_floor = { surface = "f25_cinderlock_foundry_floor" },
    f25_cinderlock_foundry_main = { surface = "f25_cinderlock_foundry_main" },
    f25_cinderlock_foundry_roof = { surface = "f25_cinderlock_foundry_roof" },
    f25_cinderlock_foundry_trim = { surface = "f25_cinderlock_foundry_trim" },
    f50_glasscrown_rotunda_accent = { color = { 217, 30, 67 }, glow = true },
    f50_glasscrown_rotunda_floor = { surface = "f50_glasscrown_rotunda_floor" },
    f50_glasscrown_rotunda_main = { surface = "f50_glasscrown_rotunda_main" },
    f50_glasscrown_rotunda_roof = { surface = "f50_glasscrown_rotunda_roof" },
    f50_glasscrown_rotunda_trim = { surface = "f50_glasscrown_rotunda_trim" },
    f75_riftmason_orrery_accent = { color = { 154, 82, 255 }, glow = true },
    f75_riftmason_orrery_floor = { surface = "f75_riftmason_orrery_floor" },
    f75_riftmason_orrery_main = { surface = "f75_riftmason_orrery_main" },
    f75_riftmason_orrery_roof = { surface = "f75_riftmason_orrery_roof" },
    f75_riftmason_orrery_trim = { surface = "f75_riftmason_orrery_trim" },
}

local assets = {
    f100_uncrowned_colonnade = {
        Floor_floor = { mesh = 70871579705462, look = "f100_uncrowned_colonnade_floor", at = { 0, -1, 0 }, size = { 102, 2, 110 } },
        Floor_main = { mesh = 79888273293144, look = "f100_uncrowned_colonnade_main", at = { 0, 0.12, 0 }, size = { 86, 0.24, 94 } },
        NorthCrownApse_accent = { mesh = 86523009697622, look = "f100_uncrowned_colonnade_accent", at = { 0, 24.8, -46.2 }, size = { 23.76, 23.164, 0.96 } },
        NorthCrownApse_main = { mesh = 118544899522416, look = "f100_uncrowned_colonnade_main", at = { 0, 12, -43.4 }, size = { 29.6, 24, 9.6 } },
        NorthCrownApse_trim = { mesh = 122308953512874, look = "f100_uncrowned_colonnade_trim", at = { 0, 16.311, -44.3 }, size = { 20.519, 29.021, 6.6 } },
        ShellAndPiers_accent = { mesh = 127596066660142, look = "f100_uncrowned_colonnade_accent", at = { 0, 13.65, 0 }, size = { 86.5, 1.5, 36.953 } },
        ShellAndPiers_main = { mesh = 131160020532234, look = "f100_uncrowned_colonnade_main", at = { 0, 18, 0.05 }, size = { 100, 36, 106.7 } },
        ShellAndPiers_trim = { mesh = 86982199661187, look = "f100_uncrowned_colonnade_trim", at = { 0, 17.05, 0 }, size = { 89.298, 34.1, 72 } },
    },
    f100_uncrowned_colonnade_roof = {
        VaultAndOculus_accent = { mesh = 117224741558578, look = "f100_uncrowned_colonnade_accent", at = { 0, 27.6, 0 }, size = { 20.16, 0.96, 19.655 } },
        VaultAndOculus_roof = { mesh = 83589507085134, look = "f100_uncrowned_colonnade_roof", at = { 0, 34.8, 0 }, size = { 102, 2.4, 110 } },
        VaultAndOculus_trim = { mesh = 77105989274168, look = "f100_uncrowned_colonnade_trim", at = { 0, 31.503, 0 }, size = { 92.241, 7.765, 67.2 } },
    },
    f25_cinderlock_foundry = {
        Floor_floor = { mesh = 76155881241070, look = "f25_cinderlock_foundry_floor", at = { 0, -1, 0 }, size = { 106, 2, 106 } },
        Floor_main = { mesh = 76336662755738, look = "f25_cinderlock_foundry_main", at = { 0, 0.14, 0 }, size = { 92, 0.28, 92 } },
        NorthFurnaceApse_accent = { mesh = 108296375523384, look = "f25_cinderlock_foundry_accent", at = { 6.244, 12.672, -33.154 }, size = { 28.089, 22.784, 17.892 } },
        NorthFurnaceApse_main = { mesh = 84736892895100, look = "f25_cinderlock_foundry_main", at = { 0, 14.88, -44 }, size = { 34, 29.6, 8.6 } },
        NorthFurnaceApse_trim = { mesh = 117794954359361, look = "f25_cinderlock_foundry_trim", at = { 3.874, 15.94, -34.384 }, size = { 46.548, 31.88, 24.833 } },
        ShellAndPiers_accent = { mesh = 105763385281963, look = "f25_cinderlock_foundry_accent", at = { 0, 13.65, 0 }, size = { 92.5, 1.5, 32.953 } },
        ShellAndPiers_main = { mesh = 86219579424992, look = "f25_cinderlock_foundry_main", at = { 0, 17, 0 }, size = { 105.181, 34, 105.181 } },
        ShellAndPiers_trim = { mesh = 73820881622140, look = "f25_cinderlock_foundry_trim", at = { 0, 16, 0.325 }, size = { 99.1, 32, 99.75 } },
    },
    f25_cinderlock_foundry_roof = {
        VaultAndChandeliers_accent = { mesh = 71025447227190, look = "f25_cinderlock_foundry_accent", at = { 0, 23.25, 0 }, size = { 17.9, 1.9, 17.699 } },
        VaultAndChandeliers_roof = { mesh = 85705583818005, look = "f25_cinderlock_foundry_roof", at = { 0, 32.4, 0 }, size = { 106, 2.4, 106 } },
        VaultAndChandeliers_trim = { mesh = 89252322002343, look = "f25_cinderlock_foundry_trim", at = { 0, 26.878, 0 }, size = { 96.52, 11.64, 96.52 } },
    },
    f50_glasscrown_rotunda = {
        Floor_floor = { mesh = 94503172223283, look = "f50_glasscrown_rotunda_floor", at = { 0, -1, 0 }, size = { 106, 2, 106 } },
        Floor_main = { mesh = 70701668377835, look = "f50_glasscrown_rotunda_main", at = { 0, 0.14, 0 }, size = { 90.8, 2.8, 90.8 } },
        NorthMirrorApse_accent = { mesh = 79982859865850, look = "f50_glasscrown_rotunda_accent", at = { 0, 19.6, -41.8 }, size = { 19.6, 19.6, 0.8 } },
        NorthMirrorApse_main = { mesh = 123000110911916, look = "f50_glasscrown_rotunda_main", at = { 0, 1.1, -40.2 }, size = { 26, 2.2, 5.2 } },
        NorthMirrorApse_trim = { mesh = 94247580065983, look = "f50_glasscrown_rotunda_trim", at = { 0, 16.437, -40.148 }, size = { 22.95, 29.275, 2.344 } },
        ShellAndPiers_accent = { mesh = 119651973169994, look = "f50_glasscrown_rotunda_accent", at = { 0, 17.5, 11.856 }, size = { 84.96, 17, 61.248 } },
        ShellAndPiers_main = { mesh = 92911924171496, look = "f50_glasscrown_rotunda_main", at = { 0, 17, 0 }, size = { 98.2, 34, 98.2 } },
        ShellAndPiers_trim = { mesh = 75476177577174, look = "f50_glasscrown_rotunda_trim", at = { 0, 16.3, 0 }, size = { 95.85, 32.6, 95.85 } },
    },
    f50_glasscrown_rotunda_roof = {
        DomeRoofAndChandeliers_accent = { mesh = 73581386277275, look = "f50_glasscrown_rotunda_accent", at = { 0, 23.1, -7 }, size = { 44.1, 3.8, 22.1 } },
        DomeRoofAndChandeliers_roof = { mesh = 105040325757848, look = "f50_glasscrown_rotunda_roof", at = { 0, 36.9, 0 }, size = { 102, 11.4, 102 } },
        DomeRoofAndChandeliers_trim = { mesh = 125772640109934, look = "f50_glasscrown_rotunda_trim", at = { 0, 33.012, 0 }, size = { 94.777, 19.263, 94.777 } },
    },
    f75_riftmason_orrery = {
        Floor_floor = { mesh = 132988077574340, look = "f75_riftmason_orrery_floor", at = { 0, -1, 0 }, size = { 112, 2, 96.995 } },
        NorthPlumblineOrrery_accent = { mesh = 91609461533347, look = "f75_riftmason_orrery_accent", at = { 0, 18.68, -36.6 }, size = { 5.2, 9.6, 4.157 } },
        NorthPlumblineOrrery_main = { mesh = 86928674106772, look = "f75_riftmason_orrery_main", at = { 0, 14.392, -36.2 }, size = { 37.5, 28.784, 5.2 } },
        NorthPlumblineOrrery_trim = { mesh = 80103524947015, look = "f75_riftmason_orrery_trim", at = { 0, 14.09, -36.401 }, size = { 26.738, 28.019, 6.202 } },
        ShellAndPiers_accent = { mesh = 137429491717415, look = "f75_riftmason_orrery_accent", at = { 0.019, 14.15, 0 }, size = { 65.978, 1.5, 35.227 } },
        ShellAndPiers_main = { mesh = 110787548088476, look = "f75_riftmason_orrery_main", at = { 0, 17, 0 }, size = { 104.984, 34, 94.099 } },
        ShellAndPiers_trim = { mesh = 123412875560599, look = "f75_riftmason_orrery_trim", at = { 0.014, 9.62, 0 }, size = { 98.428, 19.239, 89.417 } },
    },
    f75_riftmason_orrery_roof = {
        HexVaultAndBeams_roof = { mesh = 110881443429638, look = "f75_riftmason_orrery_roof", at = { 0, 34.6, 0 }, size = { 112, 6.4, 96.995 } },
        HexVaultAndBeams_trim = { mesh = 101621071900604, look = "f75_riftmason_orrery_trim", at = { 0, 30.472, 0 }, size = { 91.2, 3.056, 80.382 } },
    },
}

return table.freeze({ looks = looks, assets = assets }) :: any
