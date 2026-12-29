--!strict
-- How much of a warning is over. Plain numbers, no Roblox instances.
-- It is even in time, so a player can judge how long is left, and full at the moment the attack lands.
local function fill(age: number, seconds: number): number
    return math.clamp(age / math.max(seconds, 1e-3), 0, 1)
end

return table.freeze({ fill = fill })
