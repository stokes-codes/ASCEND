--!strict
-- Gemini's models: the special rooms of Floors 26 to 50 (ART-08). Written by tools/kits/gen.py, like FloorLayout.
-- Studs, Y up, as the artist made them. `mesh` is a Roblox asset id, the textures are in KitSurfaces.model.json.
local looks = {
    f26_50_mirror_gallery_accent = { color = { 224, 74, 122 }, glow = true },
    f26_50_mirror_gallery_floor = { surface = "f26_50_mirror_gallery_floor" },
    f26_50_mirror_gallery_main = { surface = "f26_50_mirror_gallery_main" },
    f26_50_mirror_gallery_roof = { surface = "f26_50_mirror_gallery_roof" },
    f26_50_mirror_gallery_trim = { surface = "f26_50_mirror_gallery_trim" },
    f26_50_prism_cistern_accent = { color = { 224, 74, 122 }, glow = true },
    f26_50_prism_cistern_floor = { surface = "f26_50_prism_cistern_floor" },
    f26_50_prism_cistern_main = { surface = "f26_50_prism_cistern_main" },
    f26_50_prism_cistern_roof = { surface = "f26_50_prism_cistern_roof" },
    f26_50_prism_cistern_trim = { surface = "f26_50_prism_cistern_trim" },
    f26_50_shard_amphitheater_accent = { color = { 224, 74, 122 }, glow = true },
    f26_50_shard_amphitheater_floor = { surface = "f26_50_shard_amphitheater_floor" },
    f26_50_shard_amphitheater_main = { surface = "f26_50_shard_amphitheater_main" },
    f26_50_shard_amphitheater_roof = { surface = "f26_50_shard_amphitheater_roof" },
    f26_50_shard_amphitheater_trim = { surface = "f26_50_shard_amphitheater_trim" },
    f26_50_stained_transept_accent = { color = { 224, 74, 122 }, glow = true },
    f26_50_stained_transept_floor = { surface = "f26_50_stained_transept_floor" },
    f26_50_stained_transept_main = { surface = "f26_50_stained_transept_main" },
    f26_50_stained_transept_roof = { surface = "f26_50_stained_transept_roof" },
    f26_50_stained_transept_trim = { surface = "f26_50_stained_transept_trim" },
}

local assets = {
    f26_50_mirror_gallery = {
        Floor_floor = { mesh = 140335880395264, look = "f26_50_mirror_gallery_floor", at = { 0, -1, 0 }, size = { 62, 2, 106 } },
        Floor_trim = { mesh = 72742235484107, look = "f26_50_mirror_gallery_trim", at = { 0, 0.1, 0 }, size = { 30.4, 0.2, 88 } },
        NorthVanityRose_accent = { mesh = 134393421867356, look = "f26_50_mirror_gallery_accent", at = { 0, 16.5, -43.2 }, size = { 4.8, 7, 2.078 } },
        NorthVanityRose_main = { mesh = 109732267929448, look = "f26_50_mirror_gallery_main", at = { 0, 15, -46.2 }, size = { 26, 30, 4.8 } },
        NorthVanityRose_trim = { mesh = 114917581068448, look = "f26_50_mirror_gallery_trim", at = { 0, 16.5, -43.3 }, size = { 24.797, 24.42, 1.899 } },
        ShellAndColonnade_accent = { mesh = 86462864186356, look = "f26_50_mirror_gallery_accent", at = { 0, 13.25, 0 }, size = { 52.24, 2.3, 52.84 } },
        ShellAndColonnade_main = { mesh = 124606794576403, look = "f26_50_mirror_gallery_main", at = { 0, 16, 0.05 }, size = { 62.4, 32, 106.3 } },
        ShellAndColonnade_trim = { mesh = 130195708931311, look = "f26_50_mirror_gallery_trim", at = { 0, 14.074, 1.55 }, size = { 57.2, 28.149, 101.1 } },
    },
    f26_50_mirror_gallery_roof = {
        GalleryVault_roof = { mesh = 105836882282510, look = "f26_50_mirror_gallery_roof", at = { 0, 30.4, 0 }, size = { 65, 2.4, 109 } },
        GalleryVault_trim = { mesh = 96921678013885, look = "f26_50_mirror_gallery_trim", at = { 0, 27.917, 0.129 }, size = { 36.607, 5.535, 70.442 } },
    },
    f26_50_prism_cistern = {
        Floor_floor = { mesh = 83058926923253, look = "f26_50_prism_cistern_floor", at = { 0, -3, 0 }, size = { 80, 6, 98 } },
        Floor_main = { mesh = 117721149363595, look = "f26_50_prism_cistern_main", at = { 0, -3, 0 }, size = { 83.4, 7, 99 } },
        Floor_trim = { mesh = 120994084059623, look = "f26_50_prism_cistern_trim", at = { 0, -3.05, 0 }, size = { 47.6, 6.3, 98 } },
        NorthPrismShrine_accent = { mesh = 124930079508571, look = "f26_50_prism_cistern_accent", at = { 0, 8.512, -38 }, size = { 16.2, 11.025, 1.8 } },
        NorthPrismShrine_main = { mesh = 95746243922041, look = "f26_50_prism_cistern_main", at = { 0, 13.5, -42.6 }, size = { 24, 27, 6 } },
        NorthPrismShrine_trim = { mesh = 94628688478303, look = "f26_50_prism_cistern_trim", at = { 0, 12.75, -39.2 }, size = { 19.2, 25.5, 4.8 } },
        ShellAndShrine_accent = { mesh = 102150091294232, look = "f26_50_prism_cistern_accent", at = { 0, 9.6, 0 }, size = { 72.24, 9.6, 49.1 } },
        ShellAndShrine_main = { mesh = 82361028161121, look = "f26_50_prism_cistern_main", at = { 0, 16, 0.05 }, size = { 82.4, 32, 98.3 } },
        ShellAndShrine_trim = { mesh = 81855263063576, look = "f26_50_prism_cistern_trim", at = { 0, 9.798, 1.55 }, size = { 77.2, 19.596, 93.1 } },
    },
    f26_50_prism_cistern_roof = {
        CisternRoofAndChandelier_accent = { mesh = 123419273818933, look = "f26_50_prism_cistern_accent", at = { 0, 19.9, 0 }, size = { 19.56, 4.2, 17.095 } },
        CisternRoofAndChandelier_roof = { mesh = 137997823752365, look = "f26_50_prism_cistern_roof", at = { 0, 30.4, 0 }, size = { 85, 2.4, 101 } },
        CisternRoofAndChandelier_trim = { mesh = 78484105617659, look = "f26_50_prism_cistern_trim", at = { 0, 24.16, 0 }, size = { 19.76, 12.08, 19.76 } },
    },
    f26_50_shard_amphitheater = {
        Floor_floor = { mesh = 127787935323293, look = "f26_50_shard_amphitheater_floor", at = { 0, -1, 0 }, size = { 98, 2, 98 } },
        NorthGlassOrgan_accent = { mesh = 121196691585871, look = "f26_50_shard_amphitheater_accent", at = { 0, 19.45, -37 }, size = { 19.44, 13.9, 1.44 } },
        NorthGlassOrgan_trim = { mesh = 107777153049857, look = "f26_50_shard_amphitheater_trim", at = { 0, 12, -37.8 }, size = { 20.3, 24, 2.3 } },
        ShellAndApse_accent = { mesh = 98760723470916, look = "f26_50_shard_amphitheater_accent", at = { 0, 13.25, 2.35 }, size = { 73.24, 2.3, 36.139 } },
        ShellAndApse_main = { mesh = 81124520669882, look = "f26_50_shard_amphitheater_main", at = { 0, 16, -3.627 }, size = { 91.308, 32, 84.054 } },
        ShellAndApse_trim = { mesh = 120428653383217, look = "f26_50_shard_amphitheater_trim", at = { 0, 14.2, -2.297 }, size = { 85.188, 28.4, 80.594 } },
    },
    f26_50_shard_amphitheater_roof = {
        HalfDomeRoof_roof = { mesh = 79925518186456, look = "f26_50_shard_amphitheater_roof", at = { 0, 34.8, 0 }, size = { 98, 11.2, 97 } },
        HalfDomeRoof_trim = { mesh = 111934902127190, look = "f26_50_shard_amphitheater_trim", at = { 0, 28.6, 0 }, size = { 81.2, 2.283, 79.966 } },
    },
    f26_50_stained_transept = {
        Floor_floor = { mesh = 94334720454384, look = "f26_50_stained_transept_floor", at = { 0, -1, 0 }, size = { 90, 2, 98 } },
        Floor_trim = { mesh = 89899003734405, look = "f26_50_stained_transept_trim", at = { 0, 0.1, 0 }, size = { 78, 0.2, 86 } },
        ShellAndCrossWings_accent = { mesh = 75322404101277, look = "f26_50_stained_transept_accent", at = { 0, 13.75, 0 }, size = { 41.24, 2.3, 48.84 } },
        ShellAndCrossWings_main = { mesh = 115928148941925, look = "f26_50_stained_transept_main", at = { 0, 17, 0.05 }, size = { 90.4, 34, 98.3 } },
        ShellAndCrossWings_trim = { mesh = 74601291161445, look = "f26_50_stained_transept_trim", at = { 0, 15.4, 1.55 }, size = { 85.2, 30.8, 93.1 } },
    },
    f26_50_stained_transept_roof = {
        TranseptVaultAndCenser_accent = { mesh = 106245781413742, look = "f26_50_stained_transept_accent", at = { 0, 16.4, 0 }, size = { 2.858, 3.2, 3.3 } },
        TranseptVaultAndCenser_roof = { mesh = 137417276074027, look = "f26_50_stained_transept_roof", at = { 0, 32.4, 0 }, size = { 93, 2.4, 101 } },
        TranseptVaultAndCenser_trim = { mesh = 114585979271394, look = "f26_50_stained_transept_trim", at = { 0, 24.9, 0 }, size = { 84, 14.2, 84 } },
    },
}

return table.freeze({ looks = looks, assets = assets }) :: any
