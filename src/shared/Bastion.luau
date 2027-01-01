--!strict
-- The Cliffside Bastion, the new lobby Joshua picked on 2026-12-31 (design C of docs/art/gemini/ART12_LOBBY_CONCEPTS.md): an
-- open terrace high up, with a gate for each world and a spot for each number of players. Studs from the middle of the
-- floor, sideways and then along; -z is north. The server builds with these numbers and the client reads them.
local Modes = require("./Modes")

-- Joshua, 2027-01-01: "add that new lobby". The server builds this one instead of the room of before.
local OPEN = true

-- `front` is how far before the middle of its gate the light of a portal stands (campaign_portal and limitless_portal of ART-12C).
local gates: { { world: Modes.World, at: { number }, front: number } } = {
    { world = "Tower", at = { -40, -28 }, front = 5.4 },
    { world = "Limitless", at = { 40, -28 }, front = 8.7 },
}
local bays: { { mode: string, at: { number } } } = {
    { mode = "Solo", at = { -52, -8 } },
    { mode = "Duo", at = { -44, -12 } },
    { mode = "Trio", at = { -36, -12 } },
    { mode = "Squad", at = { -28, -8 } },
    { mode = "Limitless", at = { 28, -8 } },
    { mode = "LimitlessDuo", at = { 36, -12 } },
    { mode = "LimitlessTrio", at = { 44, -12 } },
    { mode = "LimitlessSquad", at = { 52, -8 } },
}
local SHOP = { -52, 24 }
-- The training area: two dummies, and from its middle to its sides.
local DUMMIES: { { number } } = { { 44, 24 }, { 52, 24 } }
local YARD, YARD_HALF = { 48, 24 }, { 14, 14 }
-- The middle of a spot to its rim.
local BAY_REACH = 3.5
-- Half of the way through a gate, and how far behind its middle still counts.
local GATE_HALF, GATE_BEHIND = 4, 2.5
local SHOP_NEAR = { 8, 7 }

local function isIn(at: { number }, x: number, z: number, wide: number, long: number): boolean
    return math.abs(x - at[1]) <= wide and math.abs(z - at[2]) <= long
end

-- The way to play whose spot this is.
local function bayAt(x: number, z: number): string?
    for _, bay in bays do
        if (x - bay.at[1]) ^ 2 + (z - bay.at[2]) ^ 2 <= BAY_REACH ^ 2 then
            return bay.mode
        end
    end
    return nil
end

-- The way to play alone behind this gate. How many go together is then picked on the screen.
local function gateAt(x: number, z: number): string?
    for _, gate in gates do
        local mode = Modes.of(gate.world, 1)
        local before = z - gate.at[2]
        if mode and math.abs(x - gate.at[1]) <= GATE_HALF and before <= gate.front and before >= -GATE_BEHIND then
            return mode.id
        end
    end
    return nil
end

local function isAtShop(x: number, z: number): boolean
    return isIn(SHOP, x, z, SHOP_NEAR[1], SHOP_NEAR[2])
end

-- `margin` makes it bigger, for whoever is in already.
local function isInYard(x: number, z: number, margin: number?): boolean
    local more = margin or 0
    return isIn(YARD, x, z, YARD_HALF[1] + more, YARD_HALF[2] + more)
end

return table.freeze({
    isOpen = OPEN, width = 144, depth = 100,
    spawn = { 0, 36 }, gates = gates, bays = bays, bayReach = BAY_REACH, shop = SHOP, dummies = DUMMIES,
    -- The guards of stone: their places in the row, and how high they stand.
    statues = { x = { -20, -12, -4 }, z = 8, plinth = 1.2 },
    -- Only to look at: a board for each world, the statues and the bell.
    extras = {
        boardTower = { -24, -4 }, boardLimitless = { 24, -4 }, statues = { -12, 8 }, bell = { 12, 8 },
    } :: { [string]: { number } },
    bayAt = bayAt, gateAt = gateAt, isAtShop = isAtShop, isInYard = isInYard,
})
