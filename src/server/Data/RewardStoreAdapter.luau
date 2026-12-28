--!strict
-- B01 storage boundary. No service lookup, store selection or activation here.
-- Inject a dedicated standard DataStore, Instance.new and a non-yielding
-- function(kind) returning DataStoreService:GetRequestBudgetForRequestType(
-- Enum.DataStoreRequestType[kind]). Do not cache the returned number. Use one
-- shared Journal.new(adapter.update, nil, adapter.read) per server so live
-- grants and recovery use the same per-user reservations.
type Budget = ("StandardRead" | "StandardWrite") -> number
-- Private identity distinguishes a shared budget denial from a per-key
-- backend failure. Unknown errors must not suppress unrelated receipts.
local DENIED = table.freeze({})
local function isBudgetDenied(reason: any): boolean
    return rawequal(reason, DENIED)
end

local function new(store: any, create: (string) -> any, budget: Budget)
    assert(type(budget) == "function", "reward store requires a request budget probe")
    -- A snapshot is advisory, not a reservation. Backend throttles can still
    -- race us. Denial and probe errors follow the journal's Unavailable path.
    local function requireBudget(kind: "StandardRead" | "StandardWrite")
        local ok, available = pcall(budget, kind)
        if not ok or type(available) ~= "number" or not (available >= 1 and available < math.huge) then
            error(DENIED)
        end
    end

    local options = create("DataStoreGetOptions")
    options.UseCache = false

    local function read(key: string): any
        -- GetAsync also returns key info. Keep it out of the journal transform.
        requireBudget("StandardRead")
        local value = store:GetAsync(key, options)
        return value
    end

    local function update(key: string, transform: (any) -> any): any
        -- Let errors propagate to the journal. An outage is not an absent key.
        local function candidate(old: any, info: any): (any, {number}?, any)
            local nextValue = transform(old)
            if nextValue == nil then return nil, nil, nil end
            -- The backend can re-run this callback on a newer version. Preserve
            -- that version's associations and metadata, never an earlier copy.
            if info then
                return nextValue, info:GetUserIds(), info:GetMetadata()
            end
            if old ~= nil then error("existing reward profile lacks key info") end
            local uid = tonumber(string.match(key, "^profile/(%-?%d+)$") or "")
            if not uid or uid == 0 or math.abs(uid) > 9007199254740991 then
                error("invalid reward profile key")
            end
            -- Studio test players have negative ids, not real account links.
            local users: {number} = if uid > 0 then { uid } else {}
            return nextValue, users, {}
        end
        -- A canceled transform returns nil normally. Distinguish it from a
        -- backend returning without invoking or completing the final callback.
        local completed = false
        -- One check per request, outside the re-entrant transform.
        requireBudget("StandardRead")
        requireBudget("StandardWrite")
        local saved = store:UpdateAsync(key, function(old: any, info: any)
            completed = false
            local value, users, metadata = candidate(old, info)
            completed = true
            return value, users, metadata
        end)
        if not completed then error("incomplete reward store update") end
        return saved
    end

    return table.freeze({ read = read, update = update })
end

return table.freeze({ new = new, isBudgetDenied = isBudgetDenied })
