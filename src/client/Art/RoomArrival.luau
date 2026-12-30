--!strict
-- A room reaches the screen in pieces: first the model, then its parts, the lights last. Whoever lights or covers it before the
-- rest is there leaves it dark or half covered. The server says how many parts it built.

-- Yields. True when all of the room is here, false when it did not come in time or is not wanted any more.
local function wait(room: any, seconds: number, isWanted: () -> boolean, now: () -> number, step: () -> ()): boolean
    local parts = tonumber(room:GetAttribute("Parts")) or 0
    local deadline = now() + seconds
    while #room:GetChildren() < parts do
        if now() >= deadline or not isWanted() then
            return false
        end
        step()
    end
    return true
end

return table.freeze({ wait = wait })
