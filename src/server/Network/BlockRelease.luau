--!strict
-- C16 field validation only. The adapter must still validate the rest of the
-- request, enforce the rate limit and derive the player from the server event.
local function isValid(actionId: unknown, released: unknown): boolean
    return released == nil or (actionId == "Block" and type(released) == "boolean")
end

return table.freeze({ isValid = isValid })
