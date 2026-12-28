--!strict
-- AshCantor and VaultWarden values from docs/MILESTONE_1_FIVE_FLOOR.md. Not used by the running game yet.
-- Times are seconds, distances are studs, arcs are full angles in degrees.
-- "Provisional" marks a number the docs do not give. Joshua has not approved those.
return table.freeze({
    AshCantor = table.freeze({
        maxHealth = 45,
        minRange = 18,
        preferredRange = 22,
        maxRange = 28,
        moveSpeed = 12, -- Provisional. Between the Warden's 9 and the Stalker's 14.
        aggroRange = 40, -- Provisional. Same as the Stalker.
        idle = table.freeze({ min = 0.70, max = 1.10 }), -- Provisional. Same as the Stalker.
        recover = 0.45, -- Provisional. Same as the Stalker.
        spacingTime = 1.0, -- Provisional. Longest walk to make room before it casts anyway.
        hymnShare = 0.4, -- Provisional. How often it picks Hymn when both casts are allowed.
        -- Provisional: speed and hitRadius.
        Bolt = table.freeze({ windup = 0.70, range = 28, damage = 14, speed = 28, hitRadius = 1.5 }),
        Hymn = table.freeze({ windup = 1.00, hold = 0.35, radius = 8, damage = 20 }),
        -- Provisional: duration.
        Retreat = table.freeze({ windup = 0.40, range = 10, distance = 10, meleeTime = 2, duration = 0.30 }),
    }),
    VaultWarden = table.freeze({
        maxHealth = 140,
        moveSpeed = 9,
        aggroRange = 40, -- Provisional. Same as the Stalker.
        idle = table.freeze({ min = 0.70, max = 1.10 }), -- Provisional. Same as the Stalker.
        recover = 0.80, -- Provisional. Longer than the Stalker, for the documented high commitment.
        slamShare = 0.5, -- Provisional. How often it picks Slam over Sweep.
        Slam = table.freeze({ windup = 0.95, radius = 10, damage = 24 }),
        Sweep = table.freeze({ windup = 0.75, reach = 9, arcDegrees = 140, damage = 18 }),
        -- Provisional: cooldown.
        Guard = table.freeze({ windup = 0.50, duration = 1.20, damageMultiplier = 0.40, cooldown = 6 }),
    }),
})
