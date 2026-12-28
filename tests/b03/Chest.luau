--!strict
-- Offline proposal only. The caller supplies an immutable, trusted issue
-- ledger and the authenticated owner. The requester supplies only an ID.
export type Ticket = {
    owner: number, offer: string, revision: number, price: number,
    cosmetic: string, unlock: string?,
}
export type Receipt = {ticket: Ticket, result: string}
export type Profile = {
    version: number, owner: number, gold: number,
    owned: {[string]: boolean}, permanent: {[string]: boolean},
    claims: {[string]: Receipt},
}
type Ledger = {[string]: Ticket}
local function valid(n: number): boolean
    return n >= 0 and n <= 9007199254740991 and n % 1 == 0
end

-- Synthetic v1 predates chests. Never interpret a missing v2 ledger as empty.
local function migrate(p: any): Profile?
    if type(p) ~= "table" or type(p.gold) ~= "number" or not valid(p.gold)
        or type(p.owner) ~= "number" or not valid(p.owner) or p.owner == 0
        or type(p.owned) ~= "table" then return nil end
    if p.version == 2 then
        if type(p.claims) ~= "table" or type(p.permanent) ~= "table" then return nil end
        return p
    end
    if p.version ~= 1 or p.claims ~= nil or p.permanent ~= nil then return nil end
    local upgraded = table.clone(p)
    upgraded.version = 2
    upgraded.claims = {}
    upgraded.permanent = {}
    return upgraded
end

local function matches(a: Ticket, b: Ticket): boolean
    return a.owner == b.owner and a.offer == b.offer and a.revision == b.revision
        and a.price == b.price and a.cosmetic == b.cosmetic and a.unlock == b.unlock
end

-- Transform only the latest committed snapshot. Return one complete
-- candidate or the unchanged input. No external effect before commit.
local function claim(p: Profile, owner: number, id: string, issued: Ledger, catalog: Ledger): (Profile, string)
    local t = issued[id]
    if p.version ~= 2 or p.owner ~= owner or not t or t.owner ~= owner
        or not valid(p.gold) or not valid(t.price) or t.cosmetic == "" then
        return p, "Invalid"
    end
    local receipt = p.claims[id]
    if receipt then
        if not matches(receipt.ticket, t) then return p, "Conflict" end
        return p, if receipt.result == "Granted" then "Duplicate" else receipt.result
    end
    local result = "Granted"
    -- Free earned entitlements retain their exact server-issued contents.
    -- Paid confirmations expire when any disclosed term changes.
    if t.price > 0 and (not catalog[t.offer] or not matches(t, catalog[t.offer])) then
        result = "Stale"
    elseif t.price > 0 and (p.owned[t.cosmetic] or (t.unlock and p.permanent[t.unlock])) then
        result = "Owned"
    elseif p.gold < t.price then
        result = "InsufficientGold"
    end
    local candidate = table.clone(p)
    candidate.claims = table.clone(p.claims)
    candidate.claims[id] = {ticket=table.clone(t), result=result}
    if result == "Granted" then
        candidate.gold -= t.price
        candidate.owned = table.clone(p.owned)
        candidate.owned[t.cosmetic] = true
        if t.unlock then
            candidate.permanent = table.clone(p.permanent)
            candidate.permanent[t.unlock] = true
        end
    end
    return candidate, result
end
return table.freeze({claim=claim, migrate=migrate})
