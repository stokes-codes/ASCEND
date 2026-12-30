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
}
export type Sword = { id: string, name: string, line: string, price: number, power: number, sharpTo: number }
-- `blade` is only for the sword itself, not for skills.
export type Boost = { dealt: number, taken: number, blade: number }

local LEVEL_POWER = 0.03
local LAST_LEVEL = 100
-- Joshua, 2026-12-30: the first sword does less to higher enemies, so players want armor and swords. Every sword is sharp up
-- to a floor and loses a share of its damage on each one above. The Gold of a first climb pays for each in time. Provisional.
local STARTER_SHARP_TO = 5
local DULL_PER_FLOOR, DULL_LEAST = 0.05, 0.40

local chests: { Chest } = {
    { id = "cinder-cache", name = "Cinder Cache", price = 80, armorId = "ashen_guard" },
    { id = "keeper-reliquary", name = "Keeper Reliquary", price = 150, armorId = "sanctuary_iron" },
    { id = "depths-strongbox", name = "Depths Strongbox", price = 300, armorId = "sentinel_plate" },
}

local armor: { [string]: Armor } = {
    ashen_guard = {
        id = "ashen_guard", name = "Ashen Guard", line = "Soot-dark plate from the lower halls.",
        protection = 0.10, power = 0,
    },
    sanctuary_iron = {
        id = "sanctuary_iron", name = "Sanctuary Iron", line = "Forged for those who went back up.",
        protection = 0.10, power = 0.08,
    },
    sentinel_plate = {
        id = "sentinel_plate", name = "Sentinel Plate", line = "Cut from the same cold iron as the Sentinel.",
        protection = 0.15, power = 0.15,
    },
}

-- Bought as they are, without a chest. Names are provisional too.
local swords: { Sword } = {
    { id = "cinder_edge", name = "Cinder Edge", line = "Still warm from the first floor.", price = 120, power = 0.10, sharpTo = 12 },
    { id = "keepers_oath", name = "Keeper's Oath", line = "Carried by those who guard the gate.", price = 260, power = 0.20, sharpTo = 25 },
    { id = "hollowfang", name = "Hollowfang", line = "It remembers every Stalker it cut.", price = 600, power = 0.35, sharpTo = 45 },
    -- No price above 1000: that is the most the Gold store moves at once (maxGrant in server/Data/Tuning).
    { id = "vaultsplitter", name = "Vaultsplitter", line = "It opened walls that were never meant to open.", price = 800, power = 0.55, sharpTo = 70 },
    { id = "crownless", name = "Crownless", line = "Made for the one who would not sit down.", price = 1000, power = 0.80, sharpTo = 100 },
}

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
    return nil
end

local function levelPower(level: number): number
    return LEVEL_POWER * math.clamp(level - 1, 0, LAST_LEVEL - 1)
end

-- The share of its damage a sword still does on a floor. No sword is the one everybody starts with, no floor the Sanctuary.
local function keenness(swordId: string?, floor: number?): number
    local held = if swordId then swordById(swordId) else nil
    local above = (floor or 0) - (if held then held.sharpTo else STARTER_SHARP_TO)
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
    chestById = chestById,
    swordById = swordById,
    levelPower = levelPower,
    keenness = keenness,
    boost = boost,
})
