--!strict
-- One passive sweep of a dedicated, single-scope profile store. No index
-- write to lose after admission. An authorized coordinator must pace steps,
-- gate requests on budget/worker capacity and avoid duplicate sweep owners.
-- Queued means accepted by the worker, never proof of payment. Repeat sweeps
-- from the beginning after restart to revisit newly added or interrupted work.
local PAGE_SIZE = 32
type Status = "Queued" | "More" | "Done" | "Busy" | "ListBlocked" | "WorkerBlocked" | "CursorCycle" | "Unavailable"

local function userId(key: string): number?
    local uid = tonumber(string.match(key, "^profile/(%-?%d+)$") or "")
    if not uid or uid == 0 or math.abs(uid) > 9007199254740991 then return nil end
    if key ~= "profile/" .. string.format("%.0f", uid) then return nil end
    return uid
end

local function new(store: any, listBudget: () -> number, admit: (number) -> boolean)
    local cursor = ""
    -- Track successful page transitions only. A cycle aborts this sweep.
    -- The coordinator must back off before constructing another sweep.
    local visited: {[string]: boolean} = {}
    local aborted = false
    local finished = false
    local busy = false
    local pending: {number} = {}
    local index = 1

    -- At most one listing and one admission per step. A rejected handoff
    -- leaves the current user at the front for a later attempt.
    local function advance(): Status
        if index > #pending then
            if aborted then return "CursorCycle" end
            if finished then return "Done" end
            local budget = listBudget()
            if not (budget >= 1 and budget < math.huge) then return "ListBlocked" end
            local page = store:ListKeysAsync("profile/", PAGE_SIZE, cursor, true)
            local nextCursor = page.Cursor
            if type(nextCursor) ~= "string" then return "Unavailable" end
            local batch: {number} = {}
            for _, item in ipairs(page:GetCurrentPage()) do
                local uid = userId(item.KeyName)
                if uid then table.insert(batch, uid) end
            end
            -- The continuation can loop even when this page contains new
            -- debt. Drain it under normal backpressure, then stop listing.
            if nextCursor ~= "" then
                aborted = visited[nextCursor] == true
                visited[nextCursor] = true
            end
            pending, index = batch, 1
            cursor = nextCursor
            finished = cursor == ""
            -- Excluding deleted keys can produce an empty nonterminal page.
            if #pending == 0 then
                if aborted then return "CursorCycle" end
                return if finished then "Done" else "More"
            end
        end
        if not admit(pending[index]) then return "WorkerBlocked" end
        index += 1
        return "Queued"
    end

    local function step(): Status
        if busy then return "Busy" end
        busy = true
        local ok, status = pcall(advance)
        busy = false
        if not ok then return "Unavailable" end
        return status :: Status
    end
    return table.freeze({ step = step })
end

return table.freeze({ new = new })
