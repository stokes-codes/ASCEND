--!strict
-- The practice corner of the Sanctuary, beside the altar: two targets to try a power on. The server decides with it who
-- practises, and the client shows where. Studs from the middle of the floor, x and z. The gate is at -z.
local DUMMIES: { { number } } = { { 13, -3 }, { 13, 4 } }
-- From here to the wall, and to both sides of the middle between the targets.
local NEAR, MIDDLE, HALF = 6, 0.5, 11
-- Whoever practises already leaves a little later, so nobody flickers on the edge.
local MARGIN = 2

local function isInside(x: number, z: number, margin: number): boolean
    return x >= NEAR - margin and x <= 20 and math.abs(z - MIDDLE) <= HALF + margin
end

return table.freeze({ dummies = DUMMIES, margin = MARGIN, isInside = isInside })
