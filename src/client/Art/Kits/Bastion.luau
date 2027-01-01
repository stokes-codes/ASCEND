--!strict
-- Gemini's models: the Cliffside Bastion, the lobby (ART-12C). Written by tools/kits/gen.py, like FloorLayout.
-- Studs, Y up, as the artist made them. `mesh` is a Roblox asset id, the textures are in KitSurfaces.model.json.
local looks = {
    BannerCampaign = { surface = "lobby_c_banner_campaign" },
    BannerCold = { surface = "lobby_c_banner_cold" },
    BannerWarm = { surface = "lobby_c_banner_warm" },
    Cloth = { surface = "lobby_c_cloth" },
    FloorStone = { surface = "lobby_c_floor" },
    GateBlood = { color = { 190, 14, 24 }, glow = true },
    GateBloodShard = { color = { 150, 10, 18 }, glow = true },
    GlowCampaign = { color = { 148, 86, 230 }, glow = true },
    GlowCampaignShard = { color = { 172, 116, 240 }, glow = true },
    GlowLimitless = { color = { 214, 42, 36 }, glow = true },
    GlowLimitlessShard = { color = { 232, 84, 44 }, glow = true },
    GlowWarm = { color = { 242, 162, 74 }, glow = true },
    Iron = { surface = "lobby_c_iron" },
    Obsidian = { surface = "lobby_c_obsidian" },
    Rock = { surface = "lobby_c_rock" },
    TrimStone = { surface = "lobby_c_trim" },
    WallStone = { surface = "lobby_c_wall" },
    Wood = { surface = "lobby_c_wood" },
}

local assets = {
    bell_arch = {
        Iron_Iron = { mesh = 123818029875001, look = "Iron", at = { 0, 5.36, 0 }, size = { 6.8, 9.28, 1.9 } },
        TrimStone_TrimStone = { mesh = 140609465298538, look = "TrimStone", at = { 0, 10.15, 0 }, size = { 7.2, 0.35, 0.7 } },
        WallStone_WallStone = { mesh = 135955782483157, look = "WallStone", at = { 0, 4.81, 0 }, size = { 8.3, 9.78, 1.9 } },
    },
    campaign_label = {
        GlowCampaign_GlowCampaign = { mesh = 73391452521255, look = "GlowCampaign", at = { 0, 16.413, 6.463 }, size = { 7.2, 2.165, 0.145 } },
        Iron_Iron = { mesh = 135852389478902, look = "Iron", at = { 0, 16.953, 6.165 }, size = { 9.4, 3.455, 0.31 } },
    },
    campaign_portal = {
        GlowCampaignShard_GlowCampaignShard = { mesh = 125356590324929, look = "GlowCampaignShard", at = { 0, 6.249, 7.46 }, size = { 7.52, 8.948, 0.2 } },
        GlowCampaign_GlowCampaign = { mesh = 113395515295356, look = "GlowCampaign", at = { -0.017, 6.565, 7.53 }, size = { 5.963, 12.771, 4.7 } },
        Iron_Iron = { mesh = 73003838463737, look = "Iron", at = { 0, 6.615, 5.88 }, size = { 8.9, 5.51, 0.18 } },
        Obsidian_Obsidian = { mesh = 131340595354530, look = "Obsidian", at = { 0, 6.947, 6.27 }, size = { 9.34, 13.295, 2.1 } },
    },
    dummy_ring = {
        Iron_Iron = { mesh = 137986603844144, look = "Iron", at = { 0, 1.515, 0 }, size = { 15.32, 3.19, 17.843 } },
        Wood_Wood = { mesh = 117069598207164, look = "Wood", at = { 0, 0.05, 0 }, size = { 16, 0.14, 16 } },
    },
    info_lectern = {
        TrimStone_TrimStone = { mesh = 90885840165944, look = "TrimStone", at = { 0, 2.415, 0 }, size = { 2.7, 4.15, 1.85 } },
        Wood_Wood = { mesh = 85987134226723, look = "Wood", at = { 0, 2.16, 0.05 }, size = { 2.6, 4.48, 1.7 } },
    },
    info_stele = {
        Iron_Iron = { mesh = 86704816710412, look = "Iron", at = { 0, 3.195, 0.01 }, size = { 2.1, 3.59, 0.72 } },
        Obsidian_Obsidian = { mesh = 113033487772691, look = "Obsidian", at = { 0, 3.035, 0 }, size = { 2.6, 6.23, 1.4 } },
    },
    limitless_bay_1 = {
        GlowLimitless_GlowLimitless = { mesh = 89330279891240, look = "GlowLimitless", at = { 0.013, 4.05, -4.65 }, size = { 0.494, 1, 0.507 } },
        Iron_Iron = { mesh = 98005372796307, look = "Iron", at = { 0, 1.76, -4.65 }, size = { 0.96, 3.68, 0.96 } },
        Obsidian_Obsidian = { mesh = 103996276290207, look = "Obsidian", at = { 0, 0.05, 0 }, size = { 7, 0.14, 7 } },
    },
    limitless_bay_2 = {
        GlowLimitless_GlowLimitless = { mesh = 137245513784452, look = "GlowLimitless", at = { 0.013, 4.05, -4.65 }, size = { 2.644, 1, 0.507 } },
        Iron_Iron = { mesh = 118072275344822, look = "Iron", at = { 0, 1.76, -4.65 }, size = { 3.11, 3.68, 0.96 } },
        Obsidian_Obsidian = { mesh = 103996276290207, look = "Obsidian", at = { 0, 0.05, 0 }, size = { 7, 0.14, 7 } },
    },
    limitless_bay_3 = {
        GlowLimitless_GlowLimitless = { mesh = 91278304126090, look = "GlowLimitless", at = { 0.013, 4.05, -4.65 }, size = { 4.794, 1, 0.507 } },
        Iron_Iron = { mesh = 136692472437284, look = "Iron", at = { 0, 1.76, -4.65 }, size = { 5.26, 3.68, 0.96 } },
        Obsidian_Obsidian = { mesh = 103996276290207, look = "Obsidian", at = { 0, 0.05, 0 }, size = { 7, 0.14, 7 } },
    },
    limitless_bay_4 = {
        GlowLimitless_GlowLimitless = { mesh = 132317360488345, look = "GlowLimitless", at = { 0.013, 4.05, -4.65 }, size = { 6.944, 1, 0.507 } },
        Iron_Iron = { mesh = 115847856202830, look = "Iron", at = { 0, 1.76, -4.65 }, size = { 7.41, 3.68, 0.96 } },
        Obsidian_Obsidian = { mesh = 103996276290207, look = "Obsidian", at = { 0, 0.05, 0 }, size = { 7, 0.14, 7 } },
    },
    limitless_label = {
        GlowLimitless_GlowLimitless = { mesh = 89007318604562, look = "GlowLimitless", at = { 0, 15.812, 9.863 }, size = { 7.2, 2.165, 0.145 } },
        Iron_Iron = { mesh = 115976769479548, look = "Iron", at = { 0, 16.352, 9.565 }, size = { 9.4, 3.455, 0.31 } },
    },
    limitless_observatory = {
        GlowLimitless_GlowLimitless = { mesh = 98619357252735, look = "GlowLimitless", at = { 0.039, 7.025, 0.208 }, size = { 21.011, 9.65, 17.564 } },
        Iron_Iron = { mesh = 116503628195070, look = "Iron", at = { 0, 12.355, -0.115 }, size = { 20.02, 24.51, 19.79 } },
        Obsidian_Obsidian = { mesh = 97535696685207, look = "Obsidian", at = { -0.048, 12.625, -0.048 }, size = { 20.396, 25.35, 20.396 } },
        TrimStone_TrimStone = { mesh = 103350317998026, look = "TrimStone", at = { 0, 6.89, -0.929 }, size = { 23.068, 11.28, 17.219 } },
    },
    limitless_portal = {
        GlowLimitlessShard_GlowLimitlessShard = { mesh = 116821477018599, look = "GateBloodShard", at = { -0.519, 6.148, 10.16 }, size = { 6.067, 7.706, 0.062 } },
        GlowLimitless_GlowLimitless = { mesh = 74396128468411, look = "GateBlood", at = { 0.098, 5.348, 10.83 }, size = { 7.067, 10.336, 4.7 } },
        Iron_Iron = { mesh = 102135366695168, look = "Iron", at = { 0.109, 6.564, 9.35 }, size = { 9.378, 10.214, 1.68 } },
    },
    shop_stall = {
        Cloth_Cloth = { mesh = 117381233118746, look = "Cloth", at = { 0, 5.482, 3.2 }, size = { 12.4, 6.215, 14.4 } },
        GlowWarm_GlowWarm = { mesh = 139648009638228, look = "GlowWarm", at = { 0, 3.5, 2.8 }, size = { 9.6, 0.8, 0.4 } },
        WallStone_WallStone = { mesh = 84983426156481, look = "WallStone", at = { 0, 2.71, 0 }, size = { 12, 5.58, 8 } },
        Wood_Wood = { mesh = 101165843420989, look = "Wood", at = { -0.005, 4.16, 0.05 }, size = { 11.29, 8.08, 7.6 } },
    },
    terrace_floor = {
        FloorStone_FloorStone = { mesh = 121809701071598, look = "FloorStone", at = { 0, -1, 0 }, size = { 144, 2, 100 } },
    },
    terrace_parapet = {
        BannerCold_BannerCold = { mesh = 86561476515741, look = "BannerCold", at = { 28, 1.95, -49.76 }, size = { 1.8, 2.4, 0.04 } },
        BannerWarm_BannerWarm = { mesh = 73857454421534, look = "BannerWarm", at = { -28, 1.95, -49.76 }, size = { 1.8, 2.4, 0.04 } },
        Iron_Iron = { mesh = 75392465622812, look = "Iron", at = { 0, 1.705, -0.058 }, size = { 143.96, 3.11, 100.075 } },
        Rock_Rock = { mesh = 93661095410350, look = "Rock", at = { -0.054, 2.812, -3.305 }, size = { 174.465, 20.845, 137.389 } },
        TrimStone_TrimStone = { mesh = 103786384740301, look = "TrimStone", at = { 0, 4.265, 0 }, size = { 148.2, 1.41, 104.16 } },
        WallStone_WallStone = { mesh = 140275020799829, look = "WallStone", at = { 0, 1.71, 0 }, size = { 148, 3.58, 105.8 } },
        Wood_Wood = { mesh = 79156641617463, look = "Wood", at = { 0, 1.555, -49.78 }, size = { 106.4, 2.81, 0.22 } },
    },
    tower_bay_1 = {
        FloorStone_FloorStone = { mesh = 103996276290207, look = "FloorStone", at = { 0, 0.05, 0 }, size = { 7, 0.14, 7 } },
        GlowCampaign_GlowCampaign = { mesh = 83372535881491, look = "GlowCampaign", at = { 0, 3.77, -4.65 }, size = { 0.56, 0.18, 0.533 } },
        TrimStone_TrimStone = { mesh = 101793522667584, look = "TrimStone", at = { 0, 1.96, -4.65 }, size = { 1.6, 4.08, 1.6 } },
    },
    tower_bay_2 = {
        FloorStone_FloorStone = { mesh = 103996276290207, look = "FloorStone", at = { 0, 0.05, 0 }, size = { 7, 0.14, 7 } },
        GlowCampaign_GlowCampaign = { mesh = 76124432500951, look = "GlowCampaign", at = { 0, 3.77, -4.65 }, size = { 2.71, 0.18, 0.533 } },
        TrimStone_TrimStone = { mesh = 102975972962270, look = "TrimStone", at = { 0, 1.96, -4.65 }, size = { 3.75, 4.08, 1.6 } },
    },
    tower_bay_3 = {
        FloorStone_FloorStone = { mesh = 103996276290207, look = "FloorStone", at = { 0, 0.05, 0 }, size = { 7, 0.14, 7 } },
        GlowCampaign_GlowCampaign = { mesh = 118689435133049, look = "GlowCampaign", at = { 0, 3.77, -4.65 }, size = { 4.86, 0.18, 0.533 } },
        TrimStone_TrimStone = { mesh = 101581846928379, look = "TrimStone", at = { 0, 1.96, -4.65 }, size = { 5.9, 4.08, 1.6 } },
    },
    tower_bay_4 = {
        FloorStone_FloorStone = { mesh = 103996276290207, look = "FloorStone", at = { 0, 0.05, 0 }, size = { 7, 0.14, 7 } },
        GlowCampaign_GlowCampaign = { mesh = 81280295637771, look = "GlowCampaign", at = { 0, 3.77, -4.65 }, size = { 7.01, 0.18, 0.533 } },
        TrimStone_TrimStone = { mesh = 103859982349922, look = "TrimStone", at = { 0, 1.96, -4.65 }, size = { 8.05, 4.08, 1.6 } },
    },
    tower_gatehouse = {
        BannerCampaign_BannerCampaign = { mesh = 83783946475608, look = "BannerCampaign", at = { 0, 19.7, 5.62 }, size = { 18.9, 5.4, 0.04 } },
        GlowCampaign_GlowCampaign = { mesh = 131347570381877, look = "GlowCampaign", at = { 0, 13.4, 0.185 }, size = { 17.58, 10.7, 11.25 } },
        Iron_Iron = { mesh = 104356813987725, look = "Iron", at = { 0, 11.56, -0.1 }, size = { 21.64, 16.48, 12.823 } },
        TrimStone_TrimStone = { mesh = 81499782382588, look = "TrimStone", at = { 0, 13.395, -0.1 }, size = { 21.7, 26.59, 13.1 } },
        WallStone_WallStone = { mesh = 80725923733426, look = "WallStone", at = { 0, 16.175, -0.1 }, size = { 21.9, 32.45, 13.3 } },
        Wood_Wood = { mesh = 107920325651297, look = "Wood", at = { 0, 15.245, 5.535 }, size = { 11.4, 4.51, 0.35 } },
    },
    training_dummy = {
        Cloth_Cloth = { mesh = 101974781899134, look = "Cloth", at = { 0, 3.4, 0 }, size = { 1.5, 2.4, 0.85 } },
        Wood_Wood = { mesh = 111826427341179, look = "Wood", at = { 0, 2.73, 0 }, size = { 3.4, 5.62, 1.8 } },
    },
    vista_tower = {
        BannerWarm_BannerWarm = { mesh = 105588357406890, look = "BannerWarm", at = { 0, 30.8, 6.82 }, size = { 12.4, 6.4, 0.04 } },
        GlowWarm_GlowWarm = { mesh = 93958753259528, look = "GlowWarm", at = { 0, 28.9, 0 }, size = { 13.84, 47.65, 13.84 } },
        Iron_Iron = { mesh = 101675791414959, look = "Iron", at = { 0, 37.245, 0.18 }, size = { 13.52, 58.71, 13.16 } },
        Rock_Rock = { mesh = 72549471856753, look = "Rock", at = { 0.091, -3.689, 1.4 }, size = { 37.077, 8.8, 22.4 } },
        TrimStone_TrimStone = { mesh = 75414071918949, look = "TrimStone", at = { 0, 31.025, 0.946 }, size = { 52.7, 53.15, 38.609 } },
        WallStone_WallStone = { mesh = 126490185888453, look = "WallStone", at = { 0, 32.7, 0.45 }, size = { 52.2, 65.4, 39.1 } },
    },
}

return table.freeze({ looks = looks, assets = assets }) :: any
