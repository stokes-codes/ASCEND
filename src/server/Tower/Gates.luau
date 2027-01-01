--!strict
-- Where the way up opens after a win, on the ground, from the middle of each room. North is -Z.
local RoomPlans = require("./RoomPlans")

local gates: { [number]: { number } } = {
    [1] = { 0, 0, -20 },
    [2] = { 0, 2, -40 },
    [3] = { 0, 0, -28 },
    [4] = { 0, 0, -30 },
    [5] = { 0, 0, -36 },
}

local function of(floor: number): { number }
    local plan = RoomPlans.of(floor)
    return if plan then plan.gate else gates[floor]
end

return table.freeze({ built = table.freeze(gates) :: any, of = of })
