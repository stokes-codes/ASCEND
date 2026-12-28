--!strict
-- Offline design fixture. All values come from synthetic profiles.
type Offer = { id: string, name: string, slot: string, priceGold: number }
type Receipt = { requestId: string, paid: number, catalogVersion: number }
export type Profile = {
    version: number, lastConfirmation: number, gold: number, level: number, xp: number,
    owned: {[string]: Receipt}, equipped: {[string]: string},
}
local catalogVersion = 1
-- Revision zero is synthetic historical data for the migration test.
local historical: {[number]: {[string]: number}} = {
    [0] = { ["obsidian-cloak"]=50, ["brushed-gold-trim"]=40, ["hollow-ember-aura"]=85 },
}
local offers: {Offer} = {
    {id="obsidian-cloak", name="Obsidian Cloak", slot="cloak", priceGold=60},
    {id="brushed-gold-trim", name="Brushed Gold Trim", slot="trim", priceGold=45},
    {id="hollow-ember-aura", name="Hollow Ember Aura", slot="aura", priceGold=90},
}
local byId: {[string]: Offer} = {}
for _, offer in offers do
    assert(not byId[offer.id] and offer.priceGold > 0)
    byId[offer.id] = offer
    table.freeze(offer)
end
table.freeze(offers)
table.freeze(byId)

local function integer(n: any): boolean
    return type(n) == "number" and n >= 0 and n <= 9007199254740991 and n % 1 == 0
end

local function token(id: any): boolean
    return type(id) == "string" and #id >= 1 and #id <= 64 and string.match(id, "^[%w_-]+$") ~= nil
end

local function seal(p: Profile): Profile
    if not table.isfrozen(p.owned) then table.freeze(p.owned) end
    if not table.isfrozen(p.equipped) then table.freeze(p.equipped) end
    local snapshot = p
    table.freeze(snapshot)
    return p
end

-- Simulate server-issued increasing IDs. A late lower ID cannot spend.
local function serial(id: string): number?
    local digits = string.match(id, "^r([1-9]%d*)$")
    local n = if digits then tonumber(digits) else nil
    return if n and integer(n) then n else nil
end

-- Only accepts this fixture's flat v1/v2/v3 shapes. Never pass a journal record.
local function migrate(raw: any): Profile?
    if type(raw) ~= "table" or (raw.version ~= 1 and raw.version ~= 2 and raw.version ~= 3)
        or not integer(raw.gold) or not integer(raw.xp) or not integer(raw.level) or raw.level < 1 then return nil end
    for field in pairs(raw) do
        if field == "version" or field == "gold" or field == "level" or field == "xp" then continue end
        if raw.version == 3 and field == "lastConfirmation" then continue end
        if raw.version == 1 or (field ~= "owned" and field ~= "equipped") then return nil end
    end
    if raw.version == 3 and not integer(raw.lastConfirmation) then return nil end
    local p: Profile = {version=3, lastConfirmation=raw.lastConfirmation or 0, level=raw.level, xp=raw.xp, gold=raw.gold, owned={}, equipped={}}
    if raw.version == 1 then return seal(p) end
    if type(raw.owned) ~= "table" or type(raw.equipped) ~= "table" then return nil end
    local used: {[string]: boolean} = {}
    for id, value in pairs(raw.owned :: {[string]: any}) do
        if type(id) ~= "string" or type(value) ~= "table" then return nil end
        local r: any = value
        local item = byId[id]
        if not item or not token(r.requestId) or used[r.requestId] or not integer(r.catalogVersion) then return nil end
        local prices = historical[r.catalogVersion]
        local expected = if r.catalogVersion == catalogVersion then item.priceGold elseif prices then prices[id] else nil
        if expected == nil or r.paid ~= expected then return nil end
        local sequence = serial(r.requestId)
        if sequence and sequence > p.lastConfirmation then
            if raw.version == 3 then return nil end
            p.lastConfirmation = sequence
        end
        for k in pairs(r) do
            if k ~= "requestId" and k ~= "paid" and k ~= "catalogVersion" then return nil end
        end
        used[r.requestId] = true
        p.owned[id] = {requestId=r.requestId, paid=r.paid, catalogVersion=r.catalogVersion}
        table.freeze(p.owned[id])
    end
    for slot, id in pairs(raw.equipped :: {[string]: string}) do
        if type(slot) ~= "string" or type(id) ~= "string" then return nil end
        if not p.owned[id] or byId[id].slot ~= slot then return nil end
        p.equipped[slot] = id
    end
    return seal(p)
end

-- One copy-on-write transition on the latest validated snapshot. Never
-- accept a balance, item contents or a price from the requester.
local function purchase(p: Profile, id: string, revision: number, requestId: string): (Profile, string)
    local item = byId[id]
    if not item or not token(requestId) then return p, "Invalid" end
    for ownedId, receipt in p.owned do
        if receipt.requestId == requestId then
            if ownedId == id and receipt.catalogVersion == revision then return p, "Duplicate" end
            return p, "Conflict"
        end
    end
    if p.owned[id] then return p, "Owned" end
    if revision ~= catalogVersion then return p, "StaleOffer" end
    local sequence = serial(requestId)
    if not sequence then return p, "Invalid" end
    if sequence <= p.lastConfirmation then return p, "Expired" end
    local nextProfile = table.clone(p)
    nextProfile.lastConfirmation = sequence
    -- The refusal is committed too, with no change to balance or ownership.
    if p.gold < item.priceGold then return seal(nextProfile), "InsufficientGold" end
    nextProfile.owned = table.clone(p.owned)
    nextProfile.owned[id] = {requestId=requestId, paid=item.priceGold, catalogVersion=revision}
    table.freeze(nextProfile.owned[id])
    nextProfile.gold -= item.priceGold
    return seal(nextProfile), "Purchased"
end

local function equip(p: Profile, slot: string, id: string?): (Profile, string)
    if id == nil then
        if not p.equipped[slot] then return p, "Unchanged" end
    else
        local item = byId[id]
        if not item or item.slot ~= slot then return p, "Invalid" end
        if not p.owned[id] then return p, "NotOwned" end
        if p.equipped[slot] == id then return p, "Unchanged" end
    end
    local nextProfile = table.clone(p)
    nextProfile.equipped = table.clone(p.equipped)
    if id then nextProfile.equipped[slot] = id else nextProfile.equipped[slot] = nil end
    return seal(nextProfile), "Updated"
end

return table.freeze({offers=offers, catalogVersion=catalogVersion, migrate=migrate, purchase=purchase, equip=equip})
