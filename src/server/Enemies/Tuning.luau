--!strict
-- Slice 0 enemy values from docs/SLICE_0_VERTICAL_SLICE.md, and the waves of Floors 2 to 5. Server only.
-- Times are seconds, distances are studs, arcs are full angles in degrees.
-- places are the spawn points of the room this enemy may take, by number. Without them it takes any.
export type Slot = { kind: string, places: { number }? }
-- Without slots a wave is Hollow Stalkers.
export type Wave = { count: number, spawnAfter: number, slots: { Slot }? }
export type Encounter = { waves: { Wave } }

-- A wave arrives spawnAfter seconds into the encounter, or as soon as every earlier enemy is dead.
local floorOne: Encounter = {
    waves = table.freeze({
        table.freeze({ count = 2, spawnAfter = 0 }),
        table.freeze({ count = 2, spawnAfter = 8 }),
    }) :: any,
}
local function slot(kind: string, ...: number): Slot
    return table.freeze({ kind = kind, places = table.freeze({ ... }) }) :: any
end
-- The enemies come from docs/MILESTONE_1_FIVE_FLOOR.md, their split into waves from tests/solo/Catalog.
local function mixed(...: { Slot }): Encounter
    local waves: { Wave } = {}
    for index, slots in { ... } do
        table.insert(waves, table.freeze({ count = #slots, spawnAfter = 8 * (index - 1), slots = table.freeze(slots) }) :: any)
    end
    return table.freeze({ waves = table.freeze(waves) }) :: any
end
local encounters: { [number]: Encounter } = {
    [1] = table.freeze(floorOne) :: any,
    [2] = mixed(
        { slot("HollowStalker", 2, 3, 4, 5), slot("HollowStalker", 2, 3, 4, 5) },
        { slot("HollowStalker", 2, 3, 4, 5), slot("AshCantor", 1) }
    ),
    -- The Cantors stand on the side arms and shoot across the gaps.
    [3] = mixed({ slot("AshCantor", 4), slot("AshCantor", 5), slot("VaultWarden", 1) }),
    -- The Cantors stand on the galleries.
    [4] = mixed(
        { slot("HollowStalker", 1, 2, 3, 4, 5), slot("HollowStalker", 1, 2, 3, 4, 5) },
        { slot("AshCantor", 6), slot("AshCantor", 7), slot("VaultWarden", 1, 2, 3) }
    ),
    [5] = mixed({ slot("HollowSentinel", 1) }),
}

return table.freeze({
    encounters = table.freeze(encounters),
    minSpawnDistance = 16,
    -- Two enemies of one encounter never start the same tell closer together than this.
    tellSpacing = 0.20,
    tellSpacingJitter = 0.10,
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
