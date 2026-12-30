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
export type Sword = { id: string, name: string, line: string, price: number, power: number }
export type Boost = { dealt: number, taken: number }

local LEVEL_POWER = 0.03
local LAST_LEVEL = 100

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
    { id = "cinder_edge", name = "Cinder Edge", line = "Still warm from the first floor.", price = 120, power = 0.10 },
    { id = "keepers_oath", name = "Keeper's Oath", line = "Carried by those who guard the gate.", price = 260, power = 0.20 },
    { id = "hollowfang", name = "Hollowfang", line = "It remembers every Stalker it cut.", price = 600, power = 0.35 },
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

-- What to multiply damage with, dealt and taken.
local function boost(level: number, armorId: string?, swordId: string?): Boost
    local held = if swordId then swordById(swordId) else nil
    local worn = if armorId then armor[armorId] else nil
    return {
        dealt = 1 + levelPower(level) + (if worn then worn.power else 0) + (if held then held.power else 0),
        taken = 1 - (if worn then worn.protection else 0),
    }
end

return table.freeze({
    chests = table.freeze(chests),
    armor = table.freeze(armor),
    swords = table.freeze(swords),
    chestById = chestById,
    swordById = swordById,
    levelPower = levelPower,
    boost = boost,
})
