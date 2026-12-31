--!strict
-- Opens crates: takes the Gold, rolls, and gives the look. The roll is the server's alone. No Roblox instances.
-- Nothing here yields, so nobody can pay twice or for nothing. Memory only, like the Gold (B01).
type Player = any
type Crate = { id: string, price: number, back: number, odds: { [string]: number } }
type Profile = { gold: number }
export type World = {
    crates: { Crate },
    -- From common to rare. The odds of a crate add up to 10,000.
    rarities: { string },
    pool: { [string]: { string } },
    getProfile: (player: Player) -> Profile?,
    -- DataService.applyGrant.
    applyGrant: (player: Player, kind: any, amount: number, transactionId: string, change: (profile: any) -> ()) -> any,
    isShopOpen: (player: Player) -> boolean,
    -- The look is theirs from now on.
    give: (player: Player, id: string) -> (),
    -- A whole number from 1 to `most`.
    random: (most: number) -> number,
}
export type Result = { ok: boolean, reason: string?, item: string?, rarity: string?, isNew: boolean?, back: number? }
export type Request = { id: string, token: number }
type Record = { opened: number, owned: { [string]: boolean }, order: { string } }

local WHOLE = 10000
local MAX_ID, MAX_TOKEN = 24, 1e9

local function fail(reason: string): Result
    return { ok = false, reason = reason }
end

-- Exactly a crate and a token. The token only comes back, so the screen can tell a late answer from a new one.
local function parse(payload: any): Request?
    if type(payload) ~= "table" then
        return nil
    end
    for key in payload do
        if key ~= "id" and key ~= "token" then
            return nil
        end
    end
    local id, token = payload.id, payload.token
    if type(id) ~= "string" or #id > MAX_ID or type(token) ~= "number" or not (token >= 1 and token <= MAX_TOKEN) or token % 1 ~= 0 then
        return nil
    end
    return { id = id, token = token }
end

local function new(world: World)
    -- By UserId, so looks survive leaving and coming back.
    local records: { [number]: Record } = {}
    local byId: { [string]: Crate } = {}
    for _, crate in world.crates do
        byId[crate.id] = crate
    end

    local function roll(crate: Crate): string
        local left = world.random(WHOLE)
        for _, rarity in world.rarities do
            left -= crate.odds[rarity]
            if left <= 0 then
                return rarity
            end
        end
        error(`{crate.id}: the odds do not add up`)
    end

    local service = {}

    function service.Open(player: Player, crateId: string): Result
        local crate, profile = byId[crateId], world.getProfile(player)
        if not crate or not profile then
            return fail("Invalid")
        elseif not world.isShopOpen(player) then
            return fail("InRun")
        elseif profile.gold < crate.price then
            return fail("NotEnoughGold")
        end
        local record: Record = records[player.UserId] or { opened = 0, owned = {}, order = {} }
        records[player.UserId] = record
        -- Rolled before anything is paid: an error here must not cost Gold.
        local rarity = roll(crate)
        local looks = world.pool[rarity]
        local item = looks[world.random(#looks)]
        record.opened += 1
        local paid = world.applyGrant(player, "Gold", crate.price, `crate:{record.opened}`, function(latest)
            latest.gold -= crate.price
        end)
        if not paid.ok then
            return fail("Invalid")
        elseif record.owned[item] then
            world.applyGrant(player, "Gold", crate.back, `crate-back:{record.opened}`, function(latest)
                latest.gold += crate.back
            end)
            return { ok = true, item = item, rarity = rarity, isNew = false, back = crate.back }
        end
        record.owned[item] = true
        table.insert(record.order, item)
        world.give(player, item)
        return { ok = true, item = item, rarity = rarity, isNew = true, back = 0 }
    end

    -- Everything a player got out of crates.
    function service.Owned(player: Player): { string }
        local record = records[player.UserId]
        return if record then table.clone(record.order) else {}
    end

    return service
end

return table.freeze({ new = new, parse = parse })
