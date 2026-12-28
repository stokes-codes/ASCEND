--!strict
-- Where the way up opens after a win, on the ground, from the middle of each room. North is -Z.
-- Floor 5 is the end for now.
local gates: { [number]: { number } } = {
    [1] = { 0, 0, -20 },
    [2] = { 0, 2, -40 },
    [3] = { 0, 0, -28 },
    [4] = { 0, 0, -30 },
}

return table.freeze(gates)
