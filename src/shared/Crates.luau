--!strict
-- Crates: six tiers. Each opens for Gold and gives one random look out of Store.crated. Looks only, nothing here changes a fight.
-- Gold is only earned by playing. Do not sell Gold for Robux while crates take it: Roblox then counts a crate as a paid random
-- item, which some players may not use (PolicyService, ArePaidRandomItemsRestricted). The odds are on the screen either way.
-- Names, prices and odds are proposals.
export type Rarity = { id: string, color: { number } }
-- `odds` are out of 10,000. A look that somebody has already gives `back` Gold.
export type Crate = { id: string, name: string, price: number, back: number, odds: { [string]: number },
    color: { number }, light: { number } }
export type Row = { id: string, name: string, rarity: string, share: number }
type Item = { id: string, name: string, rarity: string? }

local WHOLE = 10000

local rarities: { Rarity } = {
    { id = "Common", color = { 178, 182, 194 } },
    { id = "Rare", color = { 92, 158, 255 } },
    { id = "Epic", color = { 160, 104, 255 } },
    { id = "Legendary", color = { 255, 146, 56 } },
    { id = "Mythic", color = { 255, 72, 190 } },
}

local function odds(common: number, rare: number, epic: number, legendary: number, mythic: number): { [string]: number }
    return table.freeze({ Common = common, Rare = rare, Epic = epic, Legendary = legendary, Mythic = mythic }) :: any
end

local crates: { Crate } = {
    { id = "ashen", name = "Ashen Crate", price = 50, back = 20, odds = odds(8000, 1800, 190, 10, 0), color = { 96, 92, 102 }, light = { 196, 196, 208 } },
    { id = "ember", name = "Ember Crate", price = 120, back = 48, odds = odds(6200, 3000, 700, 96, 4), color = { 150, 72, 44 }, light = { 255, 116, 66 } },
    { id = "crimson", name = "Crimson Crate", price = 250, back = 100, odds = odds(4400, 3600, 1650, 320, 30), color = { 146, 30, 52 }, light = { 255, 70, 96 } },
    { id = "rift", name = "Rift Crate", price = 450, back = 180, odds = odds(2400, 4200, 2500, 800, 100), color = { 92, 60, 160 }, light = { 170, 104, 255 } },
    { id = "oath", name = "Oath Crate", price = 700, back = 280, odds = odds(800, 3600, 3800, 1500, 300), color = { 70, 118, 170 }, light = { 128, 206, 255 } },
    { id = "throne", name = "Throne Crate", price = 1000, back = 400, odds = odds(0, 1800, 4500, 2900, 800), color = { 206, 208, 220 }, light = { 255, 240, 250 } },
}
for _, crate in crates do
    table.freeze(crate)
end

local function crateById(id: string): Crate?
    for _, crate in crates do
        if crate.id == id then
            return crate
        end
    end
    return nil
end

-- By rarity, in the order of the list.
local function pool(items: { any }): { [string]: { string } }
    local found: { [string]: { string } } = {}
    for _, rarity in rarities do
        found[rarity.id] = {}
    end
    for _, item: Item in items do
        if item.rarity then
            table.insert(found[item.rarity], item.id)
        end
    end
    return found
end

-- Out of 10,000, for one single look of that rarity.
local function share(crate: Crate, rarity: string, byRarity: { [string]: { string } }): number
    return crate.odds[rarity] / #byRarity[rarity]
end

-- What can come out, the rarest first.
local function contents(crate: Crate, items: { any }): { Row }
    local byRarity, rows = pool(items), {} :: { Row }
    for index = #rarities, 1, -1 do
        local rarity = rarities[index].id
        if crate.odds[rarity] > 0 then
            for _, item: Item in items do
                if item.rarity == rarity then
                    table.insert(rows, { id = item.id, name = item.name, rarity = rarity, share = share(crate, rarity, byRarity) })
                end
            end
        end
    end
    return rows
end

local function percent(amount: number): string
    return string.format("%.4g", amount / WHOLE * 100) .. "%"
end

return table.freeze({ WHOLE = WHOLE, rarities = table.freeze(rarities), crates = table.freeze(crates),
    crateById = crateById, pool = pool, share = share, contents = contents, percent = percent,
})
