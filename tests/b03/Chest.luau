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

local function matches(a: Ticket, b: Ticket): boolean
    return a.owner == b.owner and a.offer == b.offer and a.revision == b.revision
        and a.price == b.price and a.cosmetic == b.cosmetic and a.unlock == b.unlock
end

-- Persist only the terms understood by receipt validation. The trusted
-- issuer may attach operational metadata unrelated to the purchase.
local function copyTerms(t: Ticket): Ticket
    return {owner=t.owner, offer=t.offer, revision=t.revision, price=t.price,
        cosmetic=t.cosmetic, unlock=t.unlock}
end

local function flags(raw: any): {[string]: boolean}?
    if type(raw) ~= "table" then return nil end
    local copy: {[string]: boolean} = {}
    for key, value in pairs(raw) do
        if type(key) ~= "string" or key == "" or value ~= true then return nil end
        copy[key] = true
    end
    return copy
end

-- Check historical terms against issuance, never today's catalog.
local function receipt(raw: any, t: Ticket?, owner: number): Receipt?
    if not t or t.owner ~= owner or not valid(t.price) or not valid(t.revision)
        or t.offer == "" or t.cosmetic == "" or t.unlock == "" then return nil end
    if type(raw) ~= "table" or type(raw.ticket) ~= "table" then return nil end
    for k in pairs(raw) do
        if k ~= "ticket" and k ~= "result" then return nil end
    end
    for k in pairs(raw.ticket) do
        if k ~= "owner" and k ~= "offer" and k ~= "revision" and k ~= "price"
            and k ~= "cosmetic" and k ~= "unlock" then return nil end
    end
    if not matches(raw.ticket, t) then return nil end
    if type(raw.result) ~= "string" then return nil end
    local result: string = raw.result
    if result ~= "Granted" and (t.price == 0 or
        (result ~= "Stale" and result ~= "InsufficientGold" and result ~= "Owned")) then return nil end
    return {ticket=copyTerms(t), result=result :: string}
end

-- Synthetic v1 predates chests. Never interpret a missing v2 ledger as empty.
local function migrate(p: any, issued: Ledger?): Profile?
    if type(p) ~= "table" or type(p.gold) ~= "number" or not valid(p.gold)
        or type(p.owner) ~= "number" or not valid(p.owner) or p.owner == 0 then return nil end
    for k in pairs(p) do
        if k ~= "version" and k ~= "owner" and k ~= "gold" and k ~= "owned"
            and k ~= "permanent" and k ~= "claims" then return nil end
    end
    local owned = flags(p.owned)
    if not owned then return nil end
    local out: Profile = {version=2, owner=p.owner, gold=p.gold, owned=owned, permanent={}, claims={}}
    if p.version == 1 and p.claims == nil and p.permanent == nil then return out end
    if p.version ~= 2 or type(p.claims) ~= "table" then return nil end
    local permanent = flags(p.permanent)
    if not permanent then return nil end
    out.permanent = permanent
    local charged: {[string]: boolean} = {}
    local unlocked: {[string]: boolean} = {}
    for id, raw in pairs(p.claims) do
        if type(id) ~= "string" or id == "" or not issued then return nil end
        local entry = receipt(raw, issued[id], out.owner)
        if not entry then return nil end
        local t = entry.ticket
        local ability = t.unlock
        if entry.result == "Granted" then
            if not owned[t.cosmetic] or (ability and not permanent[ability]) then return nil end
            if t.price > 0 then
                if charged[t.cosmetic] or (ability and unlocked[ability]) then return nil end
                charged[t.cosmetic] = true
                if ability then unlocked[ability] = true end
            end
        end
        out.claims[id] = entry
    end
    return out
end

-- Transform only the latest committed snapshot. Return one complete
-- candidate or the unchanged input. No external effect before commit.
local function claim(p: Profile, owner: number, id: string, issued: Ledger, catalog: Ledger): (Profile, string)
    local t = issued[id]
    if p.version ~= 2 or p.owner ~= owner or id == "" or not t or t.owner ~= owner
        or not valid(t.revision) or t.offer == "" or t.unlock == ""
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
    candidate.claims[id] = {ticket=copyTerms(t), result=result}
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
