--!strict
-- The timing of a crate: it lands and shakes while its light climbs from Common up to what is inside, then the lid flies up
-- and the look takes its place. Plain numbers, so tests can check every moment.
local ChestMotion = require("./ChestMotion")
local MotionMath = require("./MotionMath")

-- Longer than a chest for Gold: here the player waits to see how rare it is.
local SLOW = 1.9
local OPENS = ChestMotion.OPENS * SLOW
local ITEM = 0.35
local SECONDS = OPENS + 1.3
local STARTS = ChestMotion.LANDS * SLOW

export type Look = {
    chest: number, lid: number, shake: number, glow: number,
    -- The rarity the light shows now, 1 for Common.
    rarity: number,
    -- 0 inside the crate, 1 in full size.
    item: number,
}

local function sample(age: number, rarity: number, reduced: boolean): Look
    local plain = ChestMotion.sample(math.min(age, OPENS) / SLOW + math.max(age - OPENS, 0), reduced)
    local climbed = math.clamp((age - STARTS) / (OPENS - STARTS), 0, 1)
    local item = MotionMath.smooth((age - OPENS - 0.2) / ITEM)
    return {
        chest = MotionMath.smooth(age / STARTS) * (1 - item), lid = plain.lid, shake = plain.shake, glow = math.max(plain.glow, 0.35 * climbed),
        rarity = math.clamp(1 + math.floor(climbed * rarity), 1, rarity), item = item,
    }
end

return table.freeze({ OPENS = OPENS, SECONDS = SECONDS, sample = sample })
