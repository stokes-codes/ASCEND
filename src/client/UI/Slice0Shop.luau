--!strict
-- Client-only shop mockup catalog. Offers are fixed and priced in earned Gold.
-- This module is a local catalog only. It does not sell coins or grant items.

local Shop = {}

export type ShopTab = "PowerChests" | "Cosmetics" | "Inventory" | "BuyCoins"

export type ShopOffer = {
    id: string,
    tab: ShopTab,
    name: string,
    detail: string,
    priceGold: number,
    contents: { string },
    selectable: boolean,
    cosmetic: boolean,
}

Shop.tabs = table.freeze({
    { id = "PowerChests", label = "Power Chests" },
    { id = "Cosmetics", label = "Cosmetics" },
    { id = "Inventory", label = "Inventory" },
    { id = "BuyCoins", label = "Buy Coins" },
})

local OFFERS: { ShopOffer } = {
    {
        id = "cinder-cache",
        tab = "PowerChests",
        name = "Cinder Cache",
        detail = "Fixed contents. Choose nothing at random.",
        priceGold = 40,
        contents = { "Ember Draught x1", "Ash Cloth x1" },
        selectable = false,
        cosmetic = false,
    },
    {
        id = "keeper-reliquary",
        tab = "PowerChests",
        name = "Keeper Reliquary",
        detail = "Pick one listed reward. Contents stay visible.",
        priceGold = 80,
        contents = { "Flame Sigil", "Iron Charm" },
        selectable = true,
        cosmetic = false,
    },
    {
        id = "depths-strongbox",
        tab = "PowerChests",
        name = "Depths Strongbox",
        detail = "Fixed contents for the next climb.",
        priceGold = 120,
        contents = { "Tower Ration x2", "Gold-thread Wrap x1" },
        selectable = false,
        cosmetic = false,
    },
    {
        id = "obsidian-cloak",
        tab = "Cosmetics",
        name = "Obsidian Cloak",
        detail = "Cosmetic only. No combat change.",
        priceGold = 60,
        contents = { "Cloak appearance" },
        selectable = false,
        cosmetic = true,
    },
    {
        id = "brushed-gold-trim",
        tab = "Cosmetics",
        name = "Brushed Gold Trim",
        detail = "Cosmetic trim for Sanctuary wear.",
        priceGold = 45,
        contents = { "Trim appearance" },
        selectable = false,
        cosmetic = true,
    },
    {
        id = "hollow-ember-aura",
        tab = "Cosmetics",
        name = "Hollow Ember Aura",
        detail = "Cosmetic aura. No damage or defense.",
        priceGold = 90,
        contents = { "Aura appearance" },
        selectable = false,
        cosmetic = true,
    },
}

function Shop.offersForTab(tab: string): { ShopOffer }
    local list: { ShopOffer } = {}
    for _, offer in ipairs(OFFERS) do
        if offer.tab == tab then
            table.insert(list, offer)
        end
    end
    return list
end

function Shop.offerById(offerId: string): ShopOffer?
    for _, offer in ipairs(OFFERS) do
        if offer.id == offerId then
            return offer
        end
    end
    return nil
end

function Shop.isKnownTab(tab: string): boolean
    for _, entry in ipairs(Shop.tabs) do
        if entry.id == tab then
            return true
        end
    end
    return false
end

function Shop.buyCoinsCopy(): { title: string, body: string, action: string }
    return {
        title = "Buy Coins",
        body = "Concept mockup only. Coin packs are not for sale. This panel does not open a purchase, spend currency, or grant Gold.",
        action = "Unavailable",
    }
end

function Shop.previewOnlyCopy(): string
    return "Preview only. Purchases stay server-owned and are not wired."
end

function Shop.insufficientCopy(): string
    return "Not enough Gold."
end

function Shop.formatPrice(priceGold: number): string
    if type(priceGold) ~= "number" or priceGold ~= priceGold then
        return "-- Gold"
    end
    return tostring(math.max(0, math.floor(priceGold))) .. " Gold"
end

function Shop.contentsLine(offer: ShopOffer): string
    if offer.selectable then
        return "Choose one: " .. table.concat(offer.contents, "  ·  ")
    end
    return "Contains: " .. table.concat(offer.contents, ", ")
end

return table.freeze(Shop)
