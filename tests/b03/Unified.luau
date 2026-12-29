--!strict
-- Offline candidate. Bind one authenticated account to one atomic profile key.
-- Inject #45's journal factory. All writers must use this boundary after migration.
local Chest = require("./Chest")
type Ledger = {[string]: Chest.Ticket}
type Edit = (any) -> any
type Update = (string, Edit) -> any

local function bind(factory:any, uid:number, issued:Ledger, update:Update)
    assert(uid > 0 and uid <= 9007199254740991 and uid % 1 == 0)
    local key = "profile/" .. string.format("%.0f", uid)

    -- Run #45's actual validator against a local value. No nested backend access.
    local function decode(raw:any): (any, Chest.Profile)
        assert(type(raw) == "table")
        local journal = raw
        local inventory:any = {owned={}, permanent={}, claims={}}
        if raw.schema == 2 then
            for k in pairs(raw) do
                assert(k=="schema" or k=="owner" or k=="journal" or k=="inventory")
            end
            assert(raw.owner == uid and type(raw.inventory) == "table")
            journal, inventory = raw.journal, raw.inventory
            for k in pairs(inventory) do
                assert(k=="owned" or k=="permanent" or k=="claims")
            end
        end
        assert(type(journal) == "table" and journal.schema == 1)
        local validator = factory(function() error("unexpected write") end, nil,
            function() return journal end)
        local ok, p = validator.load(uid)
        assert(ok.ok and p, "invalid reward record")
        -- Gold exists only in journal.profile. Chest receives a transient view.
        local chest = assert(Chest.migrate({
            version=2, owner=uid, gold=p.gold, owned=inventory.owned,
            permanent=inventory.permanent, claims=inventory.claims,
        }, issued), "invalid inventory")
        return journal, chest
    end

    local function pack(journal:any, chest:Chest.Profile):any
        return {schema=2, owner=uid, journal=journal, inventory={
            owned=chest.owned, permanent=chest.permanent, claims=chest.claims,
        }}
    end

    local function migrate()
        return update(key, function(raw:any):any
            local journal, chest = decode(raw)
            if raw.schema == 2 then return nil end
            return pack(journal, chest)
        end)
    end

    local function rewardUpdate(requested:string, edit:Edit):any
        assert(requested == key)
        local saved = update(key, function(raw:any):any
            if raw == nil then
                local first = edit(nil)
                if not first then return nil end
                local journal, chest = decode(first)
                return pack(journal, chest)
            end
            local journal, chest = decode(raw)
            local nextJournal = edit(journal)
            if not nextJournal then return nil end
            return pack(nextJournal, chest)
        end)
        return if saved then saved.journal else nil
    end

    -- A thrown update has unknown outcome. Reload and retry the original ID.
    -- Recompute on every conflict, including a concurrent settlement.
    local function claim(id:string, catalog:Ledger):string
        local result = "Unavailable"
        local proposed = false
        local saved = update(key, function(raw:any):any
            local journal, chest = decode(raw)
            local candidate, answer = Chest.claim(chest, uid, id, issued, catalog)
            result = answer
            proposed = candidate ~= chest
            if not proposed then return nil end
            local changed = table.clone(journal)
            changed.profile = table.clone(journal.profile)
            changed.profile.gold = candidate.gold
            return pack(changed, candidate)
        end)
        -- A session change can cancel after the transform ran. Only a
        -- read-only replay may report its result without a committed value.
        if proposed and not saved then return "Unavailable" end
        return result
    end
    return {migrate=migrate, journal=factory(rewardUpdate), claim=claim}
end
return table.freeze({bind=bind})
