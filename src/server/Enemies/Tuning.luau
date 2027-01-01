--!strict
-- Slice 0 enemy values from docs/SLICE_0_VERTICAL_SLICE.md, and the waves of Floors 2 to 5. Server only.
-- Times are seconds, distances are studs, arcs are full angles in degrees.
-- places are the spawn points of the room this enemy may take, by number. Without them it takes any.
local Climb = require("../Tower/Climb")
local WaveMix = require("./WaveMix")

export type Slot = { kind: string, places: { number }? }
-- How hard the enemies of one floor push. Health, damage and warning times are not in here.
export type Pressure = {
    -- The wait between two attacks of one enemy. Without it each kind uses its own.
    idle: { min: number, max: number }?,
    -- How often a blow is followed by a second one, 0 to 1. A parry always ends a Stalker's.
    chain: number,
    -- How far bolts, hymns and lunges aim ahead of a player who keeps running, 0 to 1.
    lead: number,
    -- How wide Stalkers swing out to come from both sides, 0 to 1.
    flank: number,
    -- The most attacks in the air at once.
    together: number,
    -- How well the monsters above Floor 5 work together, 0 to 1: how wide they spread out on the way in, and how often one
    -- that waits walks around the player instead of standing still. Without it 0.
    craft: number?,
    -- Without these a Stalker uses its own.
    stalkerSpeed: number?,
    lungeCooldown: number?,
    -- How many times longer a Stalker warns. Without it 1.
    warning: number?,
}
-- Without slots a wave is Hollow Stalkers. `pressure` holds from this wave on, instead of the floor's, and `health` is a
-- multiplier.
export type Wave = { count: number, spawnAfter: number, slots: { Slot }?, pressure: Pressure?, health: number? }
export type Encounter = { waves: { Wave } }

-- A wave arrives spawnAfter seconds into the encounter, or as soon as every earlier enemy is dead.
-- The enemies of Floors 2 and 3 have this share of their health. Floor 1 only teaches:
-- a Stalker falls after three blows (Joshua, 2027-01-01: "make level one super easy and just the tutiorial type stage").
local START_HEALTH = 0.9
local FIRST_HEALTH = 0.5
-- Floor 4 brings every kind at once, and was a steep step after Floor 3. Joshua, 2027-01-01: "Make it easier".
local FOURTH_HEALTH = 0.8
local floorOne: Encounter = {
    waves = table.freeze({
        table.freeze({ count = 2, spawnAfter = 0, health = FIRST_HEALTH }),
        table.freeze({ count = 3, spawnAfter = 5, health = FIRST_HEALTH }),
    }) :: any,
}
local function slot(kind: string, ...: number): Slot
    return table.freeze({ kind = kind, places = table.freeze({ ... }) }) :: any
end
-- The enemies come from docs/MILESTONE_1_FIVE_FLOOR.md, their split into waves from tests/solo/Catalog.
-- `after` is when the second wave comes.
local function mixed(after: number, health: number?, ...: { Slot }): Encounter
    local waves: { Wave } = {}
    for index, slots in { ... } do
        table.insert(waves, table.freeze({ count = #slots, spawnAfter = after * (index - 1), slots = table.freeze(slots), health = health }) :: any)
    end
    return table.freeze({ waves = table.freeze(waves) }) :: any
end
local encounters: { [number]: Encounter } = {
    [1] = table.freeze(floorOne) :: any,
    [2] = mixed(
        8, START_HEALTH,
        { slot("HollowStalker", 2, 3, 4, 5), slot("HollowStalker", 2, 3, 4, 5), slot("HollowStalker", 2, 3, 4, 5) },
        { slot("HollowStalker", 2, 3, 4, 5), slot("HollowStalker", 2, 3, 4, 5), slot("AshCantor", 1) }
    ),
    -- The Cantors stand on the side arms and shoot across the gaps.
    [3] = mixed(
        8, START_HEALTH,
        { slot("AshCantor", 4), slot("AshCantor", 5), slot("HollowStalker", 2, 3) },
        { slot("VaultWarden", 1), slot("HollowStalker", 2, 3) }
    ),
    -- The Cantors stand on the galleries.
    [4] = mixed(
        12, FOURTH_HEALTH,
        { slot("HollowStalker", 1, 2, 3, 4, 5), slot("HollowStalker", 1, 2, 3, 4, 5), slot("HollowStalker", 1, 2, 3, 4, 5) },
        { slot("AshCantor", 6), slot("AshCantor", 7), slot("VaultWarden", 1, 2, 3) }
    ),
    [5] = mixed(0, nil, { slot("HollowSentinel", 1) }),
}

-- For a floor without its own: the documented numbers and nothing extra.
local calm: Pressure = table.freeze({ chain = 0, lead = 0, flank = 0, together = math.huge }) :: any
-- Provisional: every number here. Joshua found Floors 1 to 4 too easy with the documented ones, and later wanted them slightly
-- easier than what came of that: fewer second blows, longer waits and less health, but nobody walks slower (tests/tempo).
local function pressure(idleMin: number, idleMax: number, chain: number, lead: number, flank: number, together: number, stalkerSpeed: number, lungeCooldown: number): Pressure
    return table.freeze({
        idle = table.freeze({ min = idleMin, max = idleMax }) :: any,
        chain = chain, lead = lead, flank = flank, together = together, stalkerSpeed = stalkerSpeed, lungeCooldown = lungeCooldown,
    }) :: any
end
local pressures: { [number]: Pressure } = {
    [1] = pressure(0.90, 1.40, 0, 0, 0, 1, 14, 8),
    [2] = pressure(0.55, 0.90, 0.20, 0.5, 1.0, 2, 16, 5.5),
    [3] = pressure(0.50, 0.85, 0.20, 0.6, 1.0, 2, 16, 5.5),
    [4] = pressure(0.65, 1.05, 0.20, 0.6, 1.0, 2, 16, 5.5),
}
-- Where the climb above Floor 5 begins. An easier start does not make it easier.
local CLIMB_PRESSURE = pressure(0.40, 0.70, 0.35, 0.8, 1.0, 2, 16, 5)

-- Floors above 5 --
-- The first two waves as on Floors 2 to 4, then the extra ones. They come by the clock, so a slow fight gets crowded.
local ANSWER_AFTER, AGAIN_AFTER = 10, 14
-- A boss has its floor to itself. None of these is a stand-in any more.
local BOSSES: { [number]: string } = { [25] = "Cinderlock", [50] = "Glasscrown", [75] = "Riftmason", [100] = "Uncrowned" }
local function encounterAt(floor: number): Encounter?
    if floor <= Climb.BUILT or floor > Climb.TOP then
        return encounters[floor]
    end
    if BOSSES[floor] then
        return mixed(0, nil, { { kind = BOSSES[floor] } })
    end
    local waves: { Wave } = {}
    for index, kinds in WaveMix.of(floor, Climb.extraWaves(floor)) do
        local slots: { Slot } = {}
        for _, kind in kinds do
            table.insert(slots, { kind = kind })
        end
        local after = if index == 1 then 0 else ANSWER_AFTER + AGAIN_AFTER * (index - 2)
        table.insert(waves, { count = #slots, spawnAfter = after, slots = slots })
    end
    return { waves = waves }
end

-- From the pressure of the climb to the hardest at Floor 70. Warnings keep their length on every floor: the design documents
-- say a higher floor must not be harder to read.
local PEAK = 70
local PEAK_PRESSURE = pressure(0.25, 0.45, 0.60, 1.0, 1.0, 3, 17, 3.5)
-- They get smarter with the floors, not only faster (Joshua, 2026-12-31).
local FIRST_CRAFT = 0.3
local function pressureAt(floor: number): Pressure?
    if floor <= Climb.BUILT or floor > Climb.TOP then
        return pressures[floor]
    end
    local from, to = CLIMB_PRESSURE, PEAK_PRESSURE
    local part = math.clamp((floor - Climb.BUILT) / (PEAK - Climb.BUILT), 0, 1)
    local function mix(low: any, high: any): number
        return low + (high - low) * part
    end
    local now = table.clone(pressure(
        mix((from.idle :: any).min, (to.idle :: any).min), mix((from.idle :: any).max, (to.idle :: any).max),
        mix(from.chain, to.chain), mix(from.lead, to.lead), 1, math.floor(mix(from.together, to.together) + 1e-6),
        mix(from.stalkerSpeed, to.stalkerSpeed), mix(from.lungeCooldown, to.lungeCooldown)
    ))
    now.craft = mix(FIRST_CRAFT, 1)
    return table.freeze(now) :: any
end

-- The first floor of somebody who has never cleared one: three Stalkers one by one in slow motion, each there for one way to
-- defend, then two at the normal speed. Each comes when the one before is dead. They are weak on purpose: the first used to
-- have four times its health, and only took long. Provisional numbers.
local function lesson(count: number, warning: number, idle: number, health: number): Wave
    return table.freeze({
        count = count, spawnAfter = math.huge, health = health,
        pressure = table.freeze({
            idle = table.freeze({ min = idle, max = idle + 0.4 }) :: any,
            chain = 0, lead = 0, flank = 0, together = 1, stalkerSpeed = 10, lungeCooldown = 9, warning = warning,
        }) :: any,
    }) :: any
end

return table.freeze({
    firstRun = table.freeze({
        waves = table.freeze({ lesson(1, 4, 0.6, 1), lesson(1, 3, 0.6, 0.8), lesson(1, 2, 0.6, 0.8), lesson(2, 1, 0.8, 0.6) }) :: any,
    }) :: any,
    pressure = table.freeze(pressures),
    pressureAt = function(floor: number): Pressure
        return pressureAt(floor) or calm
    end,
    calm = calm,
    encounterAt = encounterAt,
    -- From one blow to the warning of the second. Long enough to see the first.
    chainGap = 0.25,
    -- How far outside a swipe the player may be and still get the second one.
    chainReach = 2,
    -- Flanking stops this near the player, and swings out no further than this.
    flankFrom = 9,
    flankWidth = 10,
    encounters = table.freeze(encounters),
    minSpawnDistance = 16,
    -- Two enemies of one encounter never start the same tell closer together than this.
    tellSpacing = 0.20,
    tellSpacingJitter = 0.10,
    -- In a crowd, an enemy that was ready this long and got no turn has the next one. Provisional.
    patience = 1.5,
    -- Every enemy of an encounter hunts, from any distance, once the player walked this far or used an action.
    wakeDistance = 1,
    -- A longer jump between two steps is the player being placed, not walking.
    placedDistance = 8,
    HollowStalker = table.freeze({
        maxHealth = 60,
        moveSpeed = 14,
        aggroRange = 40,
        idle = table.freeze({ min = 0.70, max = 1.10 }),
        recover = 0.45,
        Swipe = table.freeze({ windup = 0.55, reach = 7, arcDegrees = 90, damage = 12 }),
        Lunge = table.freeze({
            windup = 0.80,
            minRange = 8,
            maxRange = 14,
            distance = 14,
            duration = 0.28,
            -- Half the width of the lunge line. The Slice 0 doc gives no number.
            hitRadius = 3,
            damage = 18,
            cooldown = 6,
        }),
    }),
})
