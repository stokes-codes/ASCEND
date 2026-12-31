--!strict
-- Who comes in Limitless: wave after wave, without an end. No Roblox, no state: the same run, wave and level give the same
-- enemies, so the server can load the next ones ahead. Every number is provisional.
local EnemyService = require("../Enemies/EnemyService")
local Tuning = require("../Enemies/Tuning")
local WaveMix = require("../Enemies/WaveMix")
local Climb = require("../Tower/Climb")

export type Wave = { kind: "Wave" | "Elite" | "Boss", number: number, strength: number, kinds: { string } }

-- Enemies in one wave.
local MOST = 6
local ELITE_EVERY, BOSS_EVERY = 5, 10
-- One enemy more after this many waves.
local GROWS_AFTER = 3
-- How many floors one wave is worth. A player starts at half of their level.
local STEP, START_SHARE = 2, 0.5
-- The tower has no groups below its Floor 6, and bosses on every 25th.
local FIRST, LAST, BOSS_FLOOR = 6, 99, 25
-- A wave looks for its groups on this many floors below its strength. Above the tower it takes any.
local LOOK_BACK = 25
local EARLY: { { string } } = {
    { "HollowStalker", "HollowStalker" }, { "HollowStalker", "AshCantor" }, { "HollowStalker", "VaultWarden" },
}
-- From the weakest to the strongest, with the strength from which they come.
local ELITES: { string } = { "IroncladFlayer", "FurnacePrecentor", "GlassTribune", "SurveyorArchon", "RegentHollow" }
local ELITE_FROM: { number } = { 1, 15, 28, 52, 78 }
-- How many of the strongest ones it may be.
local ELITE_CHOICE = 3
-- The Sentinel has the same strength on every floor, so it is only for the lowest.
local FIRST_BOSS, FIRST_BOSS_UNTIL = "HollowSentinel", 25
local BOSSES: { string } = { "Cinderlock", "Glasscrown", "Riftmason", "Uncrowned" }

local function strengthOf(number: number, level: number): number
    return 1 + math.floor((level - 1) * START_SHARE) + STEP * (number - 1)
end

local function groupFor(strength: number, random: (number, number) -> number): { string }
    local function pick(low: number, high: number): number
        return math.min(high, math.floor(random(low, high + 1)))
    end
    if strength < FIRST then
        return EARLY[pick(1, math.min(#EARLY, strength))]
    end
    local floor = pick(if strength > LAST then FIRST else math.max(FIRST, strength - LOOK_BACK), math.min(strength, LAST))
    if floor % BOSS_FLOOR == 0 then
        floor -= 1
    end
    local groups = WaveMix.of(floor, Climb.extraWaves(floor))
    return groups[pick(1, #groups)]
end

local function at(number: number, level: number, seed: number): Wave
    local strength = strengthOf(number, level)
    local random = EnemyService.seededRandom(seed + number * 7919)
    if number % BOSS_EVERY == 0 then
        local boss = if strength < FIRST_BOSS_UNTIL then FIRST_BOSS else BOSSES[(number // BOSS_EVERY - 1) % #BOSSES + 1]
        return { kind = "Boss", number = number, strength = strength, kinds = { boss } }
    end
    local isElite = number % ELITE_EVERY == 0
    local wanted = math.min(MOST, 2 + (number - 1) // GROWS_AFTER)
    local kinds: { string } = {}
    if isElite then
        local known = 0
        for index, from in ELITE_FROM do
            known = if strength >= from then index else known
        end
        local lowest = math.max(1, known - ELITE_CHOICE + 1)
        table.insert(kinds, ELITES[math.min(known, math.floor(random(lowest, known + 1)))])
        -- It counts for two.
        wanted = math.max(2, wanted - 1)
    end
    while #kinds < wanted do
        for _, kind in groupFor(strength, random) do
            if #kinds < wanted and not table.find(ELITES, kind) then
                table.insert(kinds, kind)
            end
        end
    end
    return { kind = if isElite then "Elite" else "Wave", number = number, strength = strength, kinds = kinds }
end

-- Joshua, 2026-12-31: weak at first, then gradually harder. The first wave has about a third of the health that the tower
-- gives the same enemies, and wave 11 has all of it. From there on the strength alone carries it. Provisional.
local FIRST_SHARE, SHARE_STEP = 0.35, 0.065

-- The same wave for EnemyService.
local function encounter(wave: Wave): Tuning.Wave
    local slots: { Tuning.Slot } = {}
    for _, kind in wave.kinds do
        table.insert(slots, { kind = kind, places = nil })
    end
    return {
        count = #slots, spawnAfter = 0, slots = slots, health = math.min(1, FIRST_SHARE + SHARE_STEP * (wave.number - 1)),
        pressure = Tuning.pressureAt(math.min(wave.strength, LAST)),
    }
end

return table.freeze({ at = at, encounter = encounter, MOST = MOST, ELITES = ELITES })
