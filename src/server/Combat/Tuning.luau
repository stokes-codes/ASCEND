--!strict
-- Slice 0 combat values from docs/SLICE_0_VERTICAL_SLICE.md. Server only: clients never need them to act.
-- Times are seconds, distances are studs, arcs are full angles in degrees.
export type Burn = { damagePerTick: number, tickInterval: number, ticks: number }
export type Attack = {
    damage: number,
    reach: number,
    arcDegrees: number,
    windup: number,
    active: number,
    burn: Burn?,
}

local combo: { Attack } = {
    { damage = 10, reach = 8, arcDegrees = 50, windup = 0.08, active = 0.12 },
    { damage = 12, reach = 8, arcDegrees = 50, windup = 0.08, active = 0.12 },
    { damage = 18, reach = 10, arcDegrees = 80, windup = 0.12, active = 0.16 },
}
local cinderSweep: Attack = {
    damage = 22,
    reach = 16,
    arcDegrees = 70,
    windup = 0.18,
    active = 0.10,
    burn = { damagePerTick = 4, tickInterval = 1, ticks = 3 },
}
for _, attack in { combo[1], combo[2], combo[3], cinderSweep } do
    if attack.burn then
        table.freeze(attack.burn)
    end
    table.freeze(attack)
end

return table.freeze({
    Player = table.freeze({
        maxHealth = 100,
        -- From here on every level adds health, in step with the damage of the floors above Floor 5. Provisional.
        healthGrowsFrom = 5,
        maxHealthPerLevel = 8,
        lastLevel = 100,
        walkSpeed = 16,
        -- Joshua, 2026-12-29: too high for a first run. Clearing the five floors once reaches level 6. Provisional.
        maxManaAtFirstLevel = 50,
        maxManaPerLevel = 10,
        maxMana = 100,
        manaRegenPerSecond = 8,
        manaRegenDelay = 0.60,
        hitInvulnerability = 0.35,
        -- Block and Parry only stop hits from this arc in front of the player.
        guardArcDegrees = 180,
        actionsPerSecond = 8,
    }),
    Basic = table.freeze({ combo = table.freeze(combo), cooldown = 0.28, comboReset = 0.70 }),
    Skill1 = table.freeze({ attack = cinderSweep, manaCost = 22, cooldown = 5 }),
    Dodge = table.freeze({
        distance = 12,
        duration = 0.28,
        manaCost = 10,
        cooldown = 1.10,
        invulnerabilityDelay = 0.04,
        invulnerability = 0.22,
    }),
    Parry = table.freeze({
        window = 0.18,
        maxLatencyGrace = 0.10,
        stagger = 0.80,
        manaRestored = 8,
        failRecovery = 0.35,
        cooldown = 1.40,
    }),
    Block = table.freeze({ damageMultiplier = 0.50, moveMultiplier = 0.45, manaPerSecond = 8 }),
})
