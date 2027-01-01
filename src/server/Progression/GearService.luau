--!strict
-- Owns which armor and swords a player bought, which set they wear and which sword they hold. Gold stays with DataService, which refuses to
-- charge the same chest twice. Memory only, like the profile: a server restart loses everything (B01, B03).
-- Nothing here yields, so checking the balance and paying cannot be interrupted.
type Player = any
type Chest = { id: string, price: number, armorId: string }
type Sword = { id: string, price: number, isPremium: boolean? }
type Boost = { dealt: number, taken: number, blade: number }
export type Catalog = {
    armor: { [string]: any },
    chestById: (id: string) -> Chest?,
    swordById: (id: string) -> Sword?,
    -- The sword everybody has from the start.
    starter: Sword,
    boost: (level: number, armorId: string?, swordId: string?, floor: number?) -> Boost,
}
type Profile = { level: number, gold: number }
export type Dependencies = {
    catalog: Catalog,
    getProfile: (player: Player) -> Profile?,
    -- DataService.applyGrant.
    applyGrant: (player: Player, kind: any, amount: number, transactionId: string, change: (profile: any) -> ()) -> any,
    -- In the Sanctuary and between floors.
    isShopOpen: (player: Player) -> boolean,
    -- Nothing in the Sanctuary. Swords go dull on high floors.
    getFloor: ((player: Player) -> number?)?,
}
export type Reason = "Invalid" | "InRun" | "Owned" | "NotOwned" | "NotEnoughGold"
-- `armorId` is also the sword, when it was one.
export type Result = { ok: true, armorId: string } | { ok: false, reason: Reason }
export type Gear = { owned: { [string]: boolean }, worn: string?, sword: string? }
-- `token` numbers a player's tries. The server only sends it back, so a late answer can be told from a new one.
export type Request = { action: "Buy" | "Wear", id: string, token: number }
export type GearService = {
    Buy: (player: Player, chestId: string) -> Result,
    Wear: (player: Player, armorId: string) -> Result,
    -- What belongs to a player because Roblox says so. Anything that is not sold for Robux is refused. True when it changed.
    SetPremium: (player: Player, itemId: string, owns: boolean) -> boolean,
    -- A detached copy.
    Get: (player: Player) -> Gear,
    GetBoost: (player: Player) -> Boost,
}

local MAX_ID = 36
local MAX_TOKEN = 1e9

local function fail(reason: Reason): Result
    return { ok = false, reason = reason }
end

-- A payload with exactly an action, an ID and a token. Anything else, a price for example, is refused whole.
local function parse(payload: any): Request?
    if type(payload) ~= "table" then
        return nil
    end
    for key in pairs(payload) do
        if key ~= "action" and key ~= "id" and key ~= "token" then
            return nil
        end
    end
    local action, id, token = rawget(payload, "action"), rawget(payload, "id"), rawget(payload, "token")
    if type(id) ~= "string" or #id > MAX_ID then
        return nil
    elseif type(token) ~= "number" or not (token >= 1 and token <= MAX_TOKEN) or token % 1 ~= 0 then
        return nil
    elseif action == "Buy" then
        return { action = "Buy", id = id, token = token }
    elseif action == "Wear" then
        return { action = "Wear", id = id, token = token }
    end
    return nil
end

local function new(deps: Dependencies): GearService
    local catalog = deps.catalog
    -- By UserId, so armor survives a new body and a rejoin.
    local records: { [number]: Gear } = {}

    local function recordOf(player: Player): Gear
        local userId = player.UserId
        local known = records[userId]
        if known then
            return known
        end
        local first = catalog.starter.id
        local record: Gear = { owned = { [first] = true }, worn = nil, sword = first }
        records[userId] = record
        return record
    end

    local service = {}

    function service.Buy(player: Player, offerId: string): Result
        local chest, sword = catalog.chestById(offerId), catalog.swordById(offerId)
        local offer: Sword? = sword or chest :: any
        local itemId = if chest then chest.armorId else offerId
        local profile = deps.getProfile(player)
        if not offer or offer.isPremium or not profile then
            return fail("Invalid")
        elseif not deps.isShopOpen(player) then
            return fail("InRun")
        end
        local record = recordOf(player)
        if record.owned[itemId] then
            return fail("Owned")
        elseif profile.gold < offer.price then
            return fail("NotEnoughGold")
        end
        local paid = deps.applyGrant(player, "Gold", offer.price, (if sword then "sword:" else "chest:") .. offerId, function(latest)
            latest.gold -= offer.price
        end)
        if not paid.ok then
            return fail(if paid.reason == "Duplicate" then "Owned" else "Invalid")
        end
        record.owned[itemId] = true
        if sword then
            record.sword = itemId
        else
            record.worn = itemId
        end
        return { ok = true, armorId = itemId }
    end

    function service.Wear(player: Player, armorId: string): Result
        local sword = catalog.swordById(armorId)
        if not (catalog.armor[armorId] or sword) or not deps.getProfile(player) then
            return fail("Invalid")
        elseif not deps.isShopOpen(player) then
            return fail("InRun")
        end
        local record = recordOf(player)
        if not record.owned[armorId] then
            return fail("NotOwned")
        end
        if sword then
            record.sword = armorId
        else
            record.worn = armorId
        end
        return { ok = true, armorId = armorId }
    end

    function service.SetPremium(player: Player, itemId: string, owns: boolean): boolean
        local sword, set = catalog.swordById(itemId), catalog.armor[itemId]
        local record = recordOf(player)
        local offered: { isPremium: boolean? }? = (sword or set) :: any
        if not offered or not offered.isPremium or (record.owned[itemId] == true) == owns then
            return false
        end
        if owns then
            record.owned[itemId] = true
        else
            record.owned[itemId] = nil
        end
        if sword then
            record.sword = if owns then itemId elseif record.sword == itemId then catalog.starter.id else record.sword
        else
            record.worn = if owns then itemId elseif record.worn == itemId then nil else record.worn
        end
        return true
    end

    function service.Get(player: Player): Gear
        local record = recordOf(player)
        return { owned = table.clone(record.owned), worn = record.worn, sword = record.sword }
    end

    function service.GetBoost(player: Player): Boost
        local profile = deps.getProfile(player)
        local record = recordOf(player)
        return catalog.boost(if profile then profile.level else 1, record.worn, record.sword, if deps.getFloor then deps.getFloor(player) else nil)
    end

    return service
end

return table.freeze({ new = new, parse = parse })
