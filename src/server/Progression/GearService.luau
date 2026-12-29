--!strict
-- Owns which armor a player bought and which set they wear. Gold stays with DataService, which refuses to
-- charge the same chest twice. Memory only, like the profile: a server restart loses everything (B01, B03).
-- Nothing here yields, so checking the balance and paying cannot be interrupted.
type Player = any
type Chest = { id: string, price: number, armorId: string }
type Boost = { dealt: number, taken: number }
export type Catalog = {
    armor: { [string]: any },
    chestById: (id: string) -> Chest?,
    boost: (level: number, armorId: string?) -> Boost,
}
type Profile = { level: number, gold: number }
export type Dependencies = {
    catalog: Catalog,
    getProfile: (player: Player) -> Profile?,
    -- DataService.applyGrant.
    applyGrant: (player: Player, kind: any, amount: number, transactionId: string, change: (profile: any) -> ()) -> any,
    isInRun: (player: Player) -> boolean,
}
export type Reason = "Invalid" | "InRun" | "Owned" | "NotOwned" | "NotEnoughGold"
export type Result = { ok: true, armorId: string } | { ok: false, reason: Reason }
export type Gear = { owned: { [string]: boolean }, worn: string? }
-- `token` numbers a player's tries. The server only sends it back, so a late answer can be told from a new one.
export type Request = { action: "Buy" | "Wear", id: string, token: number }
export type GearService = {
    Buy: (player: Player, chestId: string) -> Result,
    Wear: (player: Player, armorId: string) -> Result,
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
        local record: Gear = { owned = {}, worn = nil }
        records[userId] = record
        return record
    end

    local service = {}

    function service.Buy(player: Player, chestId: string): Result
        local chest = catalog.chestById(chestId)
        local profile = deps.getProfile(player)
        if not chest or not profile then
            return fail("Invalid")
        elseif deps.isInRun(player) then
            return fail("InRun")
        end
        local record = recordOf(player)
        if record.owned[chest.armorId] then
            return fail("Owned")
        elseif profile.gold < chest.price then
            return fail("NotEnoughGold")
        end
        local paid = deps.applyGrant(player, "Gold", chest.price, "chest:" .. chest.id, function(latest)
            latest.gold -= chest.price
        end)
        if not paid.ok then
            return fail(if paid.reason == "Duplicate" then "Owned" else "Invalid")
        end
        record.owned[chest.armorId] = true
        record.worn = chest.armorId
        return { ok = true, armorId = chest.armorId }
    end

    function service.Wear(player: Player, armorId: string): Result
        if not catalog.armor[armorId] or not deps.getProfile(player) then
            return fail("Invalid")
        elseif deps.isInRun(player) then
            return fail("InRun")
        end
        local record = recordOf(player)
        if not record.owned[armorId] then
            return fail("NotOwned")
        end
        record.worn = armorId
        return { ok = true, armorId = armorId }
    end

    function service.Get(player: Player): Gear
        local record = recordOf(player)
        return { owned = table.clone(record.owned), worn = record.worn }
    end

    function service.GetBoost(player: Player): Boost
        local profile = deps.getProfile(player)
        return catalog.boost(if profile then profile.level else 1, recordOf(player).worn)
    end

    return service
end

return table.freeze({ new = new, parse = parse })
