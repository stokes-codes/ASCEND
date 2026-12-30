--!strict
-- The bosses at the end of every 25 floors, from docs/FUTURE_ATTACK_LIBRARY.md. Fighter plays them. Every number is provisional.
local Moves = require("./Moves")
local fan, circle, line, wave = Moves.fan, Moves.circle, Moves.line, Moves.wave

local bosses: { [string]: Moves.Info } = {
    -- Floor 25, "dodge and punish". The smith who forged the locks of the Depths, chained to his own anvil. His armor lets
    -- little through, until his hammer sticks in the floor and the furnace in his chest stands open.
    Cinderlock = {
        prefix = "Forge", maxHealth = 900, moveSpeed = 10, idle = { min = 0.7, max = 1.1 }, recover = 0.9, staggers = false,
        armor = 0.7, phases = { 0.66, 0.33 }, breaks = 1.8, pace = 0.75,
        moves = {
            fan("ForgeCrescent", 0.85, 13, 150, 20, { follow = "ForgeBackhand" }),
            fan("ForgeBackhand", 0.6, 13, 110, 16, { follows = true, from = 2 }),
            line("ForgeLunge", 0.9, 9, 24, 0.4, 22, 5, { hitRadius = 3.5 }),
            circle("ForgeBreaker", 1.25, 12, 32, 8, { recover = 2.2, opens = 1.6 }),
            wave("ForgeEmbers", 1.2, 30, 1.8, 65, 100, 20, 10, { from = 2, follow = "ForgeFlare" }),
            wave("ForgeFlare", 0.95, 30, 1.8, 65, -170, 20, 0, { from = 3, follows = true, keepsAim = true }),
        },
    },
}
return bosses
