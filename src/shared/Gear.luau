--!strict
-- What chests hold, what armor does and what a level is worth. The server decides with these numbers and the
-- client shows the same ones, so a card never promises something else. Contents are fixed: nothing is random.
-- PROVISIONAL (2026-12-29): prices and strengths are proposals for the play copy. A full climb pays 365 Gold.
export type Chest = { id: string, name: string, price: number, armorId: string }
export type Armor = {
    id: string,
    name: string,
    line: string,
    -- Shares: 0.10 is 10 percent.
    protection: number,
    power: number,
    isPremium: boolean?,
}
export type Sword = { id: string, name: string, line: string, price: number, power: number, sharpTo: number, isPremium: boolean? }
-- `blade` is only for the sword itself, not for skills.
export type Boost = { dealt: number, taken: number, blade: number }

local LEVEL_POWER = 0.03
local LAST_LEVEL = 100
-- Joshua, 2026-12-30: the first sword does less to higher enemies, so players want armor and swords. Every sword is sharp up
-- to a floor and loses a share of its damage on each one above. The Gold of a first climb pays for each in time. Provisional.
local DULL_PER_FLOOR, DULL_LEAST = 0.05, 0.40

local chests: { Chest } = {
    { id = "cinder-cache", name = "Cinder Cache", price = 80, armorId = "ashen_guard" },
    { id = "keeper-reliquary", name = "Keeper Reliquary", price = 150, armorId = "sanctuary_iron" },
    { id = "depths-strongbox", name = "Depths Strongbox", price = 300, armorId = "sentinel_plate" },
    -- The sets Gemini made for the floors above (ART-05), one after another up the tower.
    { id = "kiln-stoker-chest", name = "Kiln Stoker Chest", price = 340, armorId = "kiln_stoker" },
    { id = "slag-warden-chest", name = "Slag Warden Chest", price = 390, armorId = "slag_warden" },
    { id = "belfry-cantor-chest", name = "Belfry Cantor Chest", price = 430, armorId = "belfry_cantor" },
    { id = "cinder-knight-chest", name = "Cinder Knight Chest", price = 480, armorId = "cinder_knight" },
    { id = "prism-acolyte-chest", name = "Prism Acolyte Chest", price = 520, armorId = "prism_acolyte" },
    { id = "mirror-duelist-chest", name = "Mirror Duelist Chest", price = 560, armorId = "mirror_duelist" },
    { id = "choir-cantor-chest", name = "Choir Cantor Chest", price = 610, armorId = "choir_cantor" },
    { id = "glass-sovereign-chest", name = "Glass Sovereign Chest", price = 650, armorId = "glass_sovereign" },
    { id = "surveyor-mason-chest", name = "Surveyor Mason Chest", price = 690, armorId = "surveyor_mason" },
    { id = "seam-cutter-chest", name = "Seam Cutter Chest", price = 740, armorId = "seam_cutter" },
    { id = "rift-binder-chest", name = "Rift Binder Chest", price = 780, armorId = "rift_binder" },
    { id = "keystone-archon-chest", name = "Keystone Archon Chest", price = 820, armorId = "keystone_archon" },
    { id = "oath-squire-chest", name = "Oath Squire Chest", price = 870, armorId = "oath_squire" },
    { id = "banner-knight-chest", name = "Banner Knight Chest", price = 910, armorId = "banner_knight" },
    { id = "throne-seneschal-chest", name = "Throne Seneschal Chest", price = 960, armorId = "throne_seneschal" },
    { id = "uncrowned-champion-chest", name = "Uncrowned Champion Chest", price = 1000, armorId = "uncrowned_champion" },
}

-- Joshua, 2027-01-01: "the higher armours should protect you more". The best set takes away 77 percent of a hit. That
-- makes it far too strong for the first floors, and just enough for the last ones: what enemies there do grew with it
-- (Enemies/FloorScaling, tests/gear_worth). The swords below follow the same idea.
local armor: { [string]: Armor } = {
    ashen_guard = {
        id = "ashen_guard", name = "Ashen Guard", line = "Soot-dark plate from the lower halls.",
        protection = 0.12, power = 0,
    },
    sanctuary_iron = {
        id = "sanctuary_iron", name = "Sanctuary Iron", line = "Forged for those who went back up.",
        protection = 0.20, power = 0.08,
    },
    sentinel_plate = {
        id = "sentinel_plate", name = "Sentinel Plate", line = "Cut from the same cold iron as the Sentinel.",
        protection = 0.27, power = 0.15,
    },
    kiln_stoker = {
        id = "kiln_stoker", name = "Kiln Stoker", line = "Soot and iron of the first forge.",
        protection = 0.33, power = 0.16,
    },
    slag_warden = {
        id = "slag_warden", name = "Slag Warden", line = "Plate that was once a floor.",
        protection = 0.38, power = 0.17,
    },
    belfry_cantor = {
        id = "belfry_cantor", name = "Belfry Cantor", line = "Robes of those who rang the bells.",
        protection = 0.43, power = 0.18,
    },
    cinder_knight = {
        id = "cinder_knight", name = "Cinder Knight", line = "Still glowing at the seams.",
        protection = 0.47, power = 0.19,
    },
    prism_acolyte = {
        id = "prism_acolyte", name = "Prism Acolyte", line = "Worn by the youngest of the choir.",
        protection = 0.51, power = 0.20,
    },
    mirror_duelist = {
        id = "mirror_duelist", name = "Mirror Duelist", line = "Light steel for a quick hand.",
        protection = 0.55, power = 0.21,
    },
    choir_cantor = {
        id = "choir_cantor", name = "Choir Cantor", line = "It carries a voice further.",
        protection = 0.58, power = 0.22,
    },
    glass_sovereign = {
        id = "glass_sovereign", name = "Glass Sovereign", line = "Red glass, set like a crown.",
        protection = 0.61, power = 0.23,
    },
    surveyor_mason = {
        id = "surveyor_mason", name = "Surveyor Mason", line = "The marks on it still measure.",
        protection = 0.63, power = 0.24,
    },
    seam_cutter = {
        id = "seam_cutter", name = "Seam Cutter", line = "Made to slip between two worlds.",
        protection = 0.65, power = 0.25,
    },
    rift_binder = {
        id = "rift_binder", name = "Rift Binder", line = "Bound together, like its maker.",
        protection = 0.67, power = 0.26,
    },
    keystone_archon = {
        id = "keystone_archon", name = "Keystone Archon", line = "Everything rests on it.",
        protection = 0.69, power = 0.27,
    },
    oath_squire = {
        id = "oath_squire", name = "Oath Squire", line = "For those who had just sworn.",
        protection = 0.71, power = 0.28,
    },
    banner_knight = {
        id = "banner_knight", name = "Banner Knight", line = "The banner outlived the king.",
        protection = 0.73, power = 0.29,
    },
    throne_seneschal = {
        id = "throne_seneschal", name = "Throne Seneschal", line = "Kept the keys of an empty hall.",
        protection = 0.75, power = 0.30,
    },
    uncrowned_champion = {
        id = "uncrowned_champion", name = "Uncrowned Champion", line = "He never asked for the crown.",
        protection = 0.77, power = 0.31,
    },
    -- For Robux, see below.
    eclipse_plate = {
        id = "eclipse_plate", name = "Eclipse Plate", line = "No light leaves it again.",
        protection = 0.80, power = 0.36, isPremium = true,
    },
}

-- Bought as they are, without a chest. Names are provisional too. Those with a model in client/Art/Kits are Gemini's (ART-16).
-- From the first to the last each one is a little stronger, sharp a little longer and dearer, so there is always a next one.
local swords: { Sword } = {
    -- No price above 1000: that is the most the Gold store moves at once (maxGrant in server/Data/Tuning).
    { id = "cinder_pick", name = "Cinder Pick", line = "Broke more stone than bone, until now.", price = 100, power = 0.10, sharpTo = 10 },
    { id = "cinder_edge", name = "Cinder Edge", line = "Still warm from the first floor.", price = 120, power = 0.14, sharpTo = 12 },
    { id = "kiln_mace", name = "Kiln Mace", line = "The head never cooled down.", price = 140, power = 0.18, sharpTo = 14 },
    { id = "forge_cleaver", name = "Forge Cleaver", line = "A tool of the lower forge.", price = 175, power = 0.24, sharpTo = 17 },
    { id = "belfry_saber", name = "Belfry Saber", line = "It hums when a bell is near.", price = 205, power = 0.30, sharpTo = 20 },
    { id = "slag_waraxe", name = "Slag Waraxe", line = "Poured, not forged.", price = 240, power = 0.36, sharpTo = 23 },
    { id = "keepers_oath", name = "Keeper's Oath", line = "Carried by those who guard the gate.", price = 260, power = 0.42, sharpTo = 25 },
    { id = "mirror_rapier", name = "Mirror Rapier", line = "You see yourself in it, a moment late.", price = 310, power = 0.50, sharpTo = 28 },
    { id = "rose_mace", name = "Rose Mace", line = "Thorns of red iron.", price = 395, power = 0.62, sharpTo = 33 },
    { id = "glass_scimitar", name = "Glass Scimitar", line = "Thin enough to look through.", price = 480, power = 0.75, sharpTo = 38 },
    { id = "prism_spear_1h", name = "Prism Spear", line = "Light bends around the point.", price = 550, power = 0.86, sharpTo = 42 },
    { id = "hollowfang", name = "Hollowfang", line = "It remembers every Stalker it cut.", price = 600, power = 0.95, sharpTo = 45 },
    { id = "crimson_estoc", name = "Crimson Estoc", line = "Made to find the gap in a plate.", price = 625, power = 1.04, sharpTo = 48 },
    { id = "seam_shortblade", name = "Seam Shortblade", line = "It cuts where two pieces meet.", price = 665, power = 1.18, sharpTo = 53 },
    { id = "surveyor_hammer", name = "Surveyor Hammer", line = "Measures twice, strikes once.", price = 705, power = 1.33, sharpTo = 58 },
    { id = "keystone_blade", name = "Keystone Blade", line = "Take it out and the arch falls.", price = 745, power = 1.48, sharpTo = 63 },
    { id = "plumb_flail_1h", name = "Plumb Flail", line = "It always hangs true.", price = 775, power = 1.61, sharpTo = 67 },
    { id = "vaultsplitter", name = "Vaultsplitter", line = "It opened walls that were never meant to open.", price = 800, power = 1.72, sharpTo = 70 },
    { id = "rift_glaive_1h", name = "Rift Glaive", line = "One edge is somewhere else.", price = 820, power = 1.84, sharpTo = 73 },
    { id = "herald_spear_1h", name = "Herald Spear", line = "Carried ahead of a king.", price = 855, power = 2.00, sharpTo = 78 },
    { id = "bastion_falchion", name = "Bastion Falchion", line = "The last wall had a blade.", price = 885, power = 2.20, sharpTo = 83 },
    { id = "crown_mace", name = "Crown Mace", line = "A crown with a handle.", price = 920, power = 2.40, sharpTo = 88 },
    { id = "royal_broadsword", name = "Royal Broadsword", line = "Never drawn in anger before.", price = 955, power = 2.60, sharpTo = 93 },
    { id = "oath_warhammer", name = "Oath Warhammer", line = "Every promise weighs something.", price = 980, power = 2.80, sharpTo = 97 },
    { id = "crownless", name = "Crownless", line = "Made for the one who would not sit down.", price = 1000, power = 3.00, sharpTo = 100 },
}

-- Joshua, 2026-12-31: "make the player spawn with them most basic sword". Everybody owns it from the start, so it is not for
-- sale. It adds nothing: it is the sword that the damage of Floor 1 is made for. The name is provisional.
local starter: Sword = {
    id = "plain_sword", name = "Plain Sword", line = "Everybody starts with one.", price = 0, power = 0, sharpTo = 5,
}
table.freeze(starter :: any)

-- Joshua, 2027-01-01: "add in a robux sword and armour that are better than all the ones that can be bought with coins and
-- will keep from campighn to limitless". One sword and one set, sold as game passes in shared/Store and never for Gold. Only a
-- step above the best of Gold, so the last floors stay a fight and nobody needs to pay to climb. Names are proposals.
local premiumSword: Sword = {
    id = "eclipse_blade", name = "Eclipse Blade", line = "Cut from the dark between two suns.",
    -- Limitless counts on above Floor 100.
    price = 0, power = 3.40, sharpTo = 1000000, isPremium = true,
}
table.freeze(premiumSword :: any)

for _, chest in chests do
    table.freeze(chest)
end
for _, sword in swords do
    table.freeze(sword)
end
for _, set in armor do
    table.freeze(set)
end

local function chestById(id: string): Chest?
    for _, chest in chests do
        if chest.id == id then
            return chest
        end
    end
    return nil
end

local function swordById(id: string): Sword?
    for _, sword in swords do
        if sword.id == id then
            return sword
        end
    end
    return if id == starter.id then starter elseif id == premiumSword.id then premiumSword else nil
end

local function levelPower(level: number): number
    return LEVEL_POWER * math.clamp(level - 1, 0, LAST_LEVEL - 1)
end

-- The share of its damage a sword still does on a floor. An empty hand counts as the first sword, no floor is the Sanctuary.
local function keenness(swordId: string?, floor: number?): number
    local held = if swordId then swordById(swordId) else nil
    local above = (floor or 0) - (if held then held.sharpTo else starter.sharpTo)
    return math.clamp(1 - DULL_PER_FLOOR * above, DULL_LEAST, 1)
end

-- What to multiply damage with, dealt and taken.
local function boost(level: number, armorId: string?, swordId: string?, floor: number?): Boost
    local held = if swordId then swordById(swordId) else nil
    local worn = if armorId then armor[armorId] else nil
    return {
        dealt = 1 + levelPower(level) + (if worn then worn.power else 0) + (if held then held.power else 0),
        taken = 1 - (if worn then worn.protection else 0),
        blade = keenness(swordId, floor),
    }
end

return table.freeze({
    chests = table.freeze(chests),
    armor = table.freeze(armor),
    swords = table.freeze(swords),
    starter = starter,
    premiumSword = premiumSword,
    chestById = chestById,
    swordById = swordById,
    levelPower = levelPower,
    keenness = keenness,
    boost = boost,
})
