--!strict
-- Slice 0 enemy values from docs/SLICE_0_VERTICAL_SLICE.md. Server only.
-- Times are seconds, distances are studs, arcs are full angles in degrees.
export type Wave = { count: number, spawnAfter: number }
export type Encounter = { waves: { Wave } }

-- A wave arrives spawnAfter seconds into the encounter, or as soon as every earlier enemy is dead.
local floorOne: Encounter = {
    waves = table.freeze({
        table.freeze({ count = 2, spawnAfter = 0 }),
        table.freeze({ count = 2, spawnAfter = 8 }),
    }) :: any,
}
-- Stand-ins until AshCantor, VaultWarden and HollowSentinel can fight.
local function stalkers(...: number): Encounter
    local waves: { Wave } = {}
    for index, count in { ... } do
        table.insert(waves, table.freeze({ count = count, spawnAfter = 8 * (index - 1) }) :: any)
    end
    return table.freeze({ waves = table.freeze(waves) }) :: any
end
local encounters: { [number]: Encounter } = {
    [1] = table.freeze(floorOne) :: any,
    [2] = stalkers(2, 2),
    [3] = stalkers(3),
    [4] = stalkers(3, 2),
    [5] = stalkers(3, 3),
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
