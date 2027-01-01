--!strict
-- What the Robux shop sells, the looks that only climbing gives and those that only crates give (shared/Crates). Only
-- the sword and the armor that Joshua ordered change a fight, and their cards say how. Nothing that costs Robux is random.
-- Everything is a Roblox game pass, so Roblox remembers who owns it. Joshua makes the passes and sets the prices.
-- `passId` is 0 until then: a live game does not show the item, a test place gives it away. Names and colors are proposals.
-- `model` is one of Gemini's (client/Art/Kits).
export type Look = { slot: string, main: { number }, core: { number }, model: string? }
export type Pass = { id: string, name: string, line: string, passId: number, picture: number, gives: { string }, floor: number?, rarity: string?, gear: string? }
export type Art = { header: number, vipRibbon: number }

local slots = table.freeze({ "Cape", "Halo", "Aura", "Trail", "Sword", "Armor" })

local looks: { [string]: Look } = {
    VipCape = { slot = "Cape", main = { 74, 24, 128 }, core = { 214, 150, 255 }, model = "rbx_vip_sovereign_cape" },
    VipHalo = { slot = "Halo", main = { 190, 120, 255 }, core = { 240, 220, 255 }, model = "rbx_vip_sovereign_halo" },
    VipAura = { slot = "Aura", main = { 150, 80, 255 }, core = { 226, 196, 255 } },
    VipSword = { slot = "Sword", main = { 58, 30, 92 }, core = { 206, 140, 255 }, model = "rbx_vip_sovereign_sword" },
    FrostCape = { slot = "Cape", main = { 38, 92, 140 }, core = { 170, 232, 255 }, model = "rbx_eclipse_seraph_cape" },
    FrostTrail = { slot = "Trail", main = { 90, 180, 240 }, core = { 226, 248, 255 } },
    FrostSword = { slot = "Sword", main = { 70, 120, 160 }, core = { 170, 236, 255 }, model = "rbx_eclipse_seraph_sword" },
    RoseCape = { slot = "Cape", main = { 110, 16, 44 }, core = { 255, 120, 160 }, model = "rbx_abyssal_pyre_cape" },
    RoseTrail = { slot = "Trail", main = { 226, 60, 110 }, core = { 255, 196, 214 } },
    RoseSword = { slot = "Sword", main = { 96, 20, 40 }, core = { 255, 104, 146 }, model = "rbx_abyssal_pyre_sword" },
    -- Earned ones (COS-01).
    cape_cinder_tatter = { slot = "Cape", main = { 91, 75, 72 }, core = { 232, 90, 58 }, model = "cape_cinder_tatter" },
    halo_smelter_ring = { slot = "Halo", main = { 94, 84, 80 }, core = { 232, 90, 58 }, model = "halo_smelter_ring" },
    halo_ashen_eclipse = { slot = "Halo", main = { 78, 74, 86 }, core = { 120, 206, 255 }, model = "halo_ashen_eclipse" },
    aura_ember_drift = { slot = "Aura", main = { 232, 90, 58 }, core = { 168, 99, 68 } },
    trail_cinder_ribbon = { slot = "Trail", main = { 232, 90, 58 }, core = { 200, 107, 68 } },
    aura_frost_breath = { slot = "Aura", main = { 120, 206, 255 }, core = { 207, 228, 248 } },
    skin_sword_bellows_falchion = { slot = "Sword", main = { 100, 90, 86 }, core = { 232, 90, 58 }, model = "skin_sword_bellows_falchion" },
    skin_armor_emberforged = { slot = "Armor", main = { 98, 86, 82 }, core = { 232, 90, 58 }, model = "skin_armor_emberforged" },
    cape_mirror_shroud = { slot = "Cape", main = { 110, 63, 84 }, core = { 224, 74, 122 }, model = "cape_mirror_shroud" },
    aura_crimson_prism = { slot = "Aura", main = { 224, 74, 122 }, core = { 210, 220, 235 } },
    trail_glacier_arc = { slot = "Trail", main = { 120, 206, 255 }, core = { 220, 238, 255 } },
    trail_mirror_streak = { slot = "Trail", main = { 224, 74, 122 }, core = { 220, 230, 245 } },
    skin_sword_facet_rapier = { slot = "Sword", main = { 136, 93, 112 }, core = { 224, 74, 122 }, model = "skin_sword_facet_rapier" },
    skin_armor_keeper_ward = { slot = "Armor", main = { 78, 74, 88 }, core = { 156, 120, 255 }, model = "skin_armor_keeper_ward" },
    halo_prism_crown = { slot = "Halo", main = { 188, 30, 60 }, core = { 224, 74, 122 }, model = "halo_prism_crown" },
    skin_armor_roseglass = { slot = "Armor", main = { 136, 93, 112 }, core = { 224, 74, 122 }, model = "skin_armor_roseglass" },
    cape_rift_surveyor = { slot = "Cape", main = { 78, 83, 104 }, core = { 164, 91, 255 }, model = "cape_rift_surveyor" },
    aura_rift_motes = { slot = "Aura", main = { 164, 91, 255 }, core = { 196, 174, 132 } },
    cape_lantern_veil = { slot = "Cape", main = { 71, 68, 82 }, core = { 156, 120, 255 }, model = "cape_lantern_veil" },
    trail_void_seam = { slot = "Trail", main = { 164, 91, 255 }, core = { 154, 132, 200 } },
    skin_sword_keystone_edge = { slot = "Sword", main = { 86, 91, 114 }, core = { 164, 91, 255 }, model = "skin_sword_keystone_edge" },
    skin_sword_lantern_sabre = { slot = "Sword", main = { 74, 70, 86 }, core = { 156, 120, 255 }, model = "skin_sword_lantern_sabre" },
    halo_plumb_orrery = { slot = "Halo", main = { 86, 91, 114 }, core = { 164, 91, 255 }, model = "halo_plumb_orrery" },
    skin_armor_astrolabe = { slot = "Armor", main = { 90, 95, 120 }, core = { 164, 91, 255 }, model = "skin_armor_astrolabe" },
    cape_oath_pennant = { slot = "Cape", main = { 154, 160, 176 }, core = { 184, 212, 255 }, model = "cape_oath_pennant" },
    aura_storm_static = { slot = "Aura", main = { 156, 120, 255 }, core = { 185, 168, 220 } },
    halo_broken_diadem = { slot = "Halo", main = { 168, 174, 188 }, core = { 184, 212, 255 }, model = "halo_broken_diadem" },
    skin_armor_regent_marble = { slot = "Armor", main = { 166, 172, 186 }, core = { 184, 212, 255 }, model = "skin_armor_regent_marble" },
    trail_tempest_line = { slot = "Trail", main = { 156, 120, 255 }, core = { 200, 184, 242 } },
    skin_sword_oath_claymore = { slot = "Sword", main = { 166, 172, 186 }, core = { 184, 212, 255 }, model = "skin_sword_oath_claymore" },
    -- Out of crates. Those with a model are finishes (client/Art/Finishes).
    crate_ash_trail = { slot = "Trail", main = { 150, 150, 160 }, core = { 214, 214, 224 } },
    crate_moss_trail = { slot = "Trail", main = { 70, 150, 84 }, core = { 126, 240, 150 } },
    crate_tide_trail = { slot = "Trail", main = { 40, 110, 200 }, core = { 110, 200, 255 } },
    crate_dusk_trail = { slot = "Trail", main = { 112, 72, 160 }, core = { 214, 150, 220 } },
    crate_ash_aura = { slot = "Aura", main = { 150, 150, 160 }, core = { 214, 214, 224 } },
    crate_moss_aura = { slot = "Aura", main = { 70, 150, 84 }, core = { 126, 240, 150 } },
    crate_tide_aura = { slot = "Aura", main = { 40, 110, 200 }, core = { 110, 200, 255 } },
    crate_dusk_aura = { slot = "Aura", main = { 112, 72, 160 }, core = { 214, 150, 220 } },
    crate_moss_cape = { slot = "Cape", main = { 70, 150, 84 }, core = { 126, 240, 150 }, model = "crate_moss_cape" },
    crate_moss_halo = { slot = "Halo", main = { 70, 150, 84 }, core = { 126, 240, 150 }, model = "crate_moss_halo" },
    crate_moss_sword = { slot = "Sword", main = { 70, 150, 84 }, core = { 126, 240, 150 }, model = "crate_moss_sword" },
    crate_tide_cape = { slot = "Cape", main = { 40, 110, 200 }, core = { 110, 200, 255 }, model = "crate_tide_cape" },
    crate_tide_halo = { slot = "Halo", main = { 40, 110, 200 }, core = { 110, 200, 255 }, model = "crate_tide_halo" },
    crate_tide_sword = { slot = "Sword", main = { 40, 110, 200 }, core = { 110, 200, 255 }, model = "crate_tide_sword" },
    crate_venom_sword = { slot = "Sword", main = { 86, 130, 40 }, core = { 186, 255, 84 }, model = "crate_venom_sword" },
    crate_venom_armor = { slot = "Armor", main = { 86, 130, 40 }, core = { 186, 255, 84 }, model = "crate_venom_armor" },
    crate_blood_cape = { slot = "Cape", main = { 150, 24, 40 }, core = { 255, 64, 80 }, model = "crate_blood_cape" },
    crate_blood_halo = { slot = "Halo", main = { 150, 24, 40 }, core = { 255, 64, 80 }, model = "crate_blood_halo" },
    crate_blood_armor = { slot = "Armor", main = { 150, 24, 40 }, core = { 255, 64, 80 }, model = "crate_blood_armor" },
    crate_starlit_cape = { slot = "Cape", main = { 110, 150, 230 }, core = { 170, 244, 255 }, model = "crate_starlit_cape" },
    crate_starlit_halo = { slot = "Halo", main = { 110, 150, 230 }, core = { 170, 244, 255 }, model = "crate_starlit_halo" },
    crate_starlit_sword = { slot = "Sword", main = { 110, 150, 230 }, core = { 170, 244, 255 }, model = "crate_starlit_sword" },
    crate_starlit_armor = { slot = "Armor", main = { 110, 150, 230 }, core = { 170, 244, 255 }, model = "crate_starlit_armor" },
    crate_void_sword = { slot = "Sword", main = { 96, 40, 140 }, core = { 255, 110, 220 }, model = "crate_void_sword" },
    crate_void_sword_trail = { slot = "Trail", main = { 96, 40, 140 }, core = { 255, 110, 220 } },
    crate_void_armor = { slot = "Armor", main = { 96, 40, 140 }, core = { 255, 110, 220 }, model = "crate_void_armor" },
    crate_void_armor_aura = { slot = "Aura", main = { 96, 40, 140 }, core = { 255, 110, 220 } },
}

-- For the card of something in shared/Gear, which is no look.
local arms: { [string]: Look } = {
    eclipse_blade = { slot = "Sword", main = { 52, 46, 74 }, core = { 236, 220, 255 }, model = "eclipse_blade" },
    eclipse_plate = { slot = "Armor", main = { 52, 46, 74 }, core = { 236, 220, 255 }, model = "eclipse_plate" },
}

local passes: { Pass } = {
    { id = "Vip", name = "VIP", line = "Cape, halo, aura and sword look.", passId = 0, picture = 115368653905808, gives = { "VipCape", "VipHalo", "VipAura", "VipSword" } },
    { id = "EclipseBlade", name = "Eclipse Blade", line = "+340% damage, never dull. Campaign and Limitless.", passId = 0, picture = 0, gives = {}, gear = "eclipse_blade" },
    { id = "EclipsePlate", name = "Eclipse Plate", line = "80% less damage taken, +36% dealt. Campaign and Limitless.", passId = 0, picture = 0, gives = {}, gear = "eclipse_plate" },
    { id = "FrostCape", name = "Winterglass Cape", line = "A cape of pale blue ice.", passId = 0, picture = 134848031258903, gives = { "FrostCape" } },
    { id = "FrostTrail", name = "Winterglass Trail", line = "Cold light follows your steps.", passId = 0, picture = 104154265759803, gives = { "FrostTrail" } },
    { id = "FrostSword", name = "Winterglass Blade", line = "Any sword you hold turns to ice.", passId = 0, picture = 70775367358828, gives = { "FrostSword" } },
    { id = "RoseCape", name = "Thornrose Cape", line = "A deep red cape with a bright hem.", passId = 0, picture = 130463287567351, gives = { "RoseCape" } },
    { id = "RoseTrail", name = "Thornrose Trail", line = "Rose light follows your steps.", passId = 0, picture = 133702779822391, gives = { "RoseTrail" } },
    { id = "RoseSword", name = "Thornrose Blade", line = "Any sword you hold turns to rose.", passId = 0, picture = 124073630087765, gives = { "RoseSword" } },
}

-- Gemini's COS-01 looks. Never for sale: clearing `floor` in the Campaign gives one. Floors are provisional.
local earned: { Pass } = {
    { id = "cape_cinder_tatter", name = "Cinder Tatter Cape", line = "A cape for the climb.", passId = 0, picture = 0, floor = 4, gives = { "cape_cinder_tatter" } },
    { id = "halo_smelter_ring", name = "Smelter Ring Halo", line = "Floats behind your head.", passId = 0, picture = 0, floor = 8, gives = { "halo_smelter_ring" } },
    { id = "halo_ashen_eclipse", name = "Ashen Eclipse Halo", line = "Floats behind your head.", passId = 0, picture = 0, floor = 9, gives = { "halo_ashen_eclipse" } },
    { id = "aura_ember_drift", name = "Ember Drift Aura", line = "Drifts around you.", passId = 0, picture = 0, floor = 12, gives = { "aura_ember_drift" } },
    { id = "trail_cinder_ribbon", name = "Cinder Ribbon Trail", line = "Follows your steps.", passId = 0, picture = 0, floor = 17, gives = { "trail_cinder_ribbon" } },
    { id = "aura_frost_breath", name = "Frost Breath Aura", line = "Drifts around you.", passId = 0, picture = 0, floor = 20, gives = { "aura_frost_breath" } },
    { id = "skin_sword_bellows_falchion", name = "Bellows Falchion", line = "Covers whatever weapon you hold.", passId = 0, picture = 0, floor = 21, gives = { "skin_sword_bellows_falchion" } },
    { id = "skin_armor_emberforged", name = "Emberforged Regalia", line = "Covers whatever armor you wear.", passId = 0, picture = 0, floor = 25, gives = { "skin_armor_emberforged" } },
    { id = "cape_mirror_shroud", name = "Mirror Shroud Mantle", line = "A cape for the climb.", passId = 0, picture = 0, floor = 28, gives = { "cape_mirror_shroud" } },
    { id = "aura_crimson_prism", name = "Crimson Prism Aura", line = "Drifts around you.", passId = 0, picture = 0, floor = 32, gives = { "aura_crimson_prism" } },
    { id = "trail_glacier_arc", name = "Glacier Arc Trail", line = "Follows your steps.", passId = 0, picture = 0, floor = 33, gives = { "trail_glacier_arc" } },
    { id = "trail_mirror_streak", name = "Mirror Streak Trail", line = "Follows your steps.", passId = 0, picture = 0, floor = 37, gives = { "trail_mirror_streak" } },
    { id = "skin_sword_facet_rapier", name = "Facet Rapier", line = "Covers whatever weapon you hold.", passId = 0, picture = 0, floor = 41, gives = { "skin_sword_facet_rapier" } },
    { id = "skin_armor_keeper_ward", name = "Keeper's Ward", line = "Covers whatever armor you wear.", passId = 0, picture = 0, floor = 45, gives = { "skin_armor_keeper_ward" } },
    { id = "halo_prism_crown", name = "Prism Crown Halo", line = "Floats behind your head.", passId = 0, picture = 0, floor = 46, gives = { "halo_prism_crown" } },
    { id = "skin_armor_roseglass", name = "Roseglass Vestments", line = "Covers whatever armor you wear.", passId = 0, picture = 0, floor = 50, gives = { "skin_armor_roseglass" } },
    { id = "cape_rift_surveyor", name = "Rift Surveyor Drape", line = "A cape for the climb.", passId = 0, picture = 0, floor = 53, gives = { "cape_rift_surveyor" } },
    { id = "aura_rift_motes", name = "Rift Motes Aura", line = "Drifts around you.", passId = 0, picture = 0, floor = 57, gives = { "aura_rift_motes" } },
    { id = "cape_lantern_veil", name = "Lantern Veil Shroud", line = "A cape for the climb.", passId = 0, picture = 0, floor = 58, gives = { "cape_lantern_veil" } },
    { id = "trail_void_seam", name = "Void Seam Trail", line = "Follows your steps.", passId = 0, picture = 0, floor = 62, gives = { "trail_void_seam" } },
    { id = "skin_sword_keystone_edge", name = "Keystone Edge", line = "Covers whatever weapon you hold.", passId = 0, picture = 0, floor = 66, gives = { "skin_sword_keystone_edge" } },
    { id = "skin_sword_lantern_sabre", name = "Lantern Sabre", line = "Covers whatever weapon you hold.", passId = 0, picture = 0, floor = 69, gives = { "skin_sword_lantern_sabre" } },
    { id = "halo_plumb_orrery", name = "Plumb Orrery Halo", line = "Floats behind your head.", passId = 0, picture = 0, floor = 71, gives = { "halo_plumb_orrery" } },
    { id = "skin_armor_astrolabe", name = "Astrolabe Plate", line = "Covers whatever armor you wear.", passId = 0, picture = 0, floor = 75, gives = { "skin_armor_astrolabe" } },
    { id = "cape_oath_pennant", name = "Oath Pennant Cloak", line = "A cape for the climb.", passId = 0, picture = 0, floor = 78, gives = { "cape_oath_pennant" } },
    { id = "aura_storm_static", name = "Storm Static Aura", line = "Drifts around you.", passId = 0, picture = 0, floor = 82, gives = { "aura_storm_static" } },
    { id = "halo_broken_diadem", name = "Broken Diadem Halo", line = "Floats behind your head.", passId = 0, picture = 0, floor = 85, gives = { "halo_broken_diadem" } },
    { id = "skin_armor_regent_marble", name = "Regent Marble Plate", line = "Covers whatever armor you wear.", passId = 0, picture = 0, floor = 92, gives = { "skin_armor_regent_marble" } },
    { id = "trail_tempest_line", name = "Tempest Line Trail", line = "Follows your steps.", passId = 0, picture = 0, floor = 94, gives = { "trail_tempest_line" } },
    { id = "skin_sword_oath_claymore", name = "Oath Ceremonial", line = "Covers whatever weapon you hold.", passId = 0, picture = 0, floor = 99, gives = { "skin_sword_oath_claymore" } },
}

-- Never for sale and not earned on a floor: only a crate gives one.
local crated: { Pass } = {
    { id = "crate_ash_trail", name = "Ashfall Trail", line = "Follows your steps.", passId = 0, picture = 0, rarity = "Common", gives = { "crate_ash_trail" } },
    { id = "crate_moss_trail", name = "Mossfire Trail", line = "Follows your steps.", passId = 0, picture = 0, rarity = "Common", gives = { "crate_moss_trail" } },
    { id = "crate_tide_trail", name = "Tidewater Trail", line = "Follows your steps.", passId = 0, picture = 0, rarity = "Common", gives = { "crate_tide_trail" } },
    { id = "crate_dusk_trail", name = "Duskpetal Trail", line = "Follows your steps.", passId = 0, picture = 0, rarity = "Common", gives = { "crate_dusk_trail" } },
    { id = "crate_ash_aura", name = "Ashfall Aura", line = "Drifts around you.", passId = 0, picture = 0, rarity = "Common", gives = { "crate_ash_aura" } },
    { id = "crate_moss_aura", name = "Mossfire Aura", line = "Drifts around you.", passId = 0, picture = 0, rarity = "Common", gives = { "crate_moss_aura" } },
    { id = "crate_tide_aura", name = "Tidewater Aura", line = "Drifts around you.", passId = 0, picture = 0, rarity = "Common", gives = { "crate_tide_aura" } },
    { id = "crate_dusk_aura", name = "Duskpetal Aura", line = "Drifts around you.", passId = 0, picture = 0, rarity = "Common", gives = { "crate_dusk_aura" } },
    { id = "crate_moss_cape", name = "Mossfire Cape", line = "A cape out of a crate.", passId = 0, picture = 0, rarity = "Rare", gives = { "crate_moss_cape" } },
    { id = "crate_moss_halo", name = "Mossfire Halo", line = "Floats behind your head.", passId = 0, picture = 0, rarity = "Rare", gives = { "crate_moss_halo" } },
    { id = "crate_moss_sword", name = "Mossfire Falchion", line = "Covers whatever weapon you hold.", passId = 0, picture = 0, rarity = "Rare", gives = { "crate_moss_sword" } },
    { id = "crate_tide_cape", name = "Tidewater Cloak", line = "A cape out of a crate.", passId = 0, picture = 0, rarity = "Rare", gives = { "crate_tide_cape" } },
    { id = "crate_tide_halo", name = "Tidewater Halo", line = "Floats behind your head.", passId = 0, picture = 0, rarity = "Rare", gives = { "crate_tide_halo" } },
    { id = "crate_tide_sword", name = "Tidewater Rapier", line = "Covers whatever weapon you hold.", passId = 0, picture = 0, rarity = "Rare", gives = { "crate_tide_sword" } },
    { id = "crate_venom_sword", name = "Venomglass Sabre", line = "Covers whatever weapon you hold.", passId = 0, picture = 0, rarity = "Epic", gives = { "crate_venom_sword" } },
    { id = "crate_venom_armor", name = "Venomglass Plate", line = "Covers whatever armor you wear.", passId = 0, picture = 0, rarity = "Epic", gives = { "crate_venom_armor" } },
    { id = "crate_blood_cape", name = "Bloodmoon Drape", line = "A cape out of a crate.", passId = 0, picture = 0, rarity = "Epic", gives = { "crate_blood_cape" } },
    { id = "crate_blood_halo", name = "Bloodmoon Halo", line = "Floats behind your head.", passId = 0, picture = 0, rarity = "Epic", gives = { "crate_blood_halo" } },
    { id = "crate_blood_armor", name = "Bloodmoon Ward", line = "Covers whatever armor you wear.", passId = 0, picture = 0, rarity = "Epic", gives = { "crate_blood_armor" } },
    { id = "crate_starlit_cape", name = "Starlit Veil", line = "A cape out of a crate.", passId = 0, picture = 0, rarity = "Legendary", gives = { "crate_starlit_cape" } },
    { id = "crate_starlit_halo", name = "Starlit Crown", line = "Floats behind your head.", passId = 0, picture = 0, rarity = "Legendary", gives = { "crate_starlit_halo" } },
    { id = "crate_starlit_sword", name = "Starlit Edge", line = "Covers whatever weapon you hold.", passId = 0, picture = 0, rarity = "Legendary", gives = { "crate_starlit_sword" } },
    { id = "crate_starlit_armor", name = "Starlit Plate", line = "Covers whatever armor you wear.", passId = 0, picture = 0, rarity = "Legendary", gives = { "crate_starlit_armor" } },
    { id = "crate_void_sword", name = "Voidlight Claymore", line = "Covers your weapon and leaves a trail.", passId = 0, picture = 0, rarity = "Mythic", gives = { "crate_void_sword", "crate_void_sword_trail" } },
    { id = "crate_void_armor", name = "Voidlight Regalia", line = "Covers your armor and lights the air.", passId = 0, picture = 0, rarity = "Mythic", gives = { "crate_void_armor", "crate_void_armor_aura" } },
}
local all = table.clone(passes)
table.move(earned, 1, #earned, #all + 1, all)
table.move(crated, 1, #crated, #all + 1, all)

-- What the card shows and where it is worn: the first look of a pass, or its piece of gear.
local function lookOf(pass: Pass): Look
    return if pass.gear then arms[pass.gear] else looks[pass.gives[1]]
end
local function gearOf(passId: string): string?
    for _, pass in passes do
        if pass.id == passId then
            return pass.gear
        end
    end
    return nil
end

-- The shop's own pictures. Like `picture` above: Gemini paints them, and 0 means not uploaded yet, so a plain look stays.
local art: Art = { header = 138484616183857, vipRibbon = 80973535699867 }

return table.freeze({ art = art, slots = slots, looks = table.freeze(looks), passes = table.freeze(passes),
    earned = table.freeze(earned), crated = table.freeze(crated), all = table.freeze(all), lookOf = lookOf, gearOf = gearOf,
})
