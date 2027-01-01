--!strict
-- AshCantor, VaultWarden and HollowSentinel values from docs/MILESTONE_1_FIVE_FLOOR.md. Floors 2 to 5 use them.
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
        edgeLook = 2, -- Provisional. How far ahead it looks for the end of the floor.
        hymnShare = 0.4, -- Provisional. How often it picks Hymn when both casts are allowed.
        -- Provisional: speed and hitRadius.
        Bolt = table.freeze({ windup = 0.70, range = 28, damage = 14, speed = 28, hitRadius = 1.5 }),
        Hymn = table.freeze({
            windup = 1.00, hold = 0.35, radius = 8, damage = 20,
            lead = 0.45, -- Provisional. Seconds ahead of a runner: 7 studs, inside the radius.
        }),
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
    -- Authored for Floor 5, so these do not scale.
    HollowSentinel = table.freeze({
        maxHealth = 900,
        -- Health share where phase 2 and phase 3 begin.
        phaseAt = table.freeze({ 0.66, 0.33 }),
        kneel = 1.50,
        moveSpeed = 12, -- Provisional.
        rise = 5.0, -- Provisional. It kneels when the floor begins and gets up. client/Effects/EnemyClips follows this.
        firstWait = 1.0, -- Provisional. From when it stands to its first attack.
        recover = table.freeze({ 0.90, 0.65, 0.65 }),
        Cleave = table.freeze({ windup = table.freeze({ 0.80, 0.80, 0.60 }), reach = 12, arcDegrees = 120, damage = 20 }),
        Pulse = table.freeze({ windup = 1.10, radius = 14, damage = 22 }),
        -- Provisional: range, the arena's half diagonal would be 64.
        Glyph = table.freeze({ windup = 1.20, hold = 0.50, radius = 10, damage = 24, range = 40 }),
        -- Provisional: duration (the Stalker's lunge speed) and hitRadius (the Stalker's).
        Rush = table.freeze({ windup = 0.70, distance = 18, duration = 0.36, hitRadius = 3, damage = 26, recover = 1.10 }),
        -- Provisional. A kneel lasts until its shardlings are beaten, but never longer than `shielded`. Beaten, or after so many
        -- parries (a tenth of its health counts like one), it lies there for `down` seconds and takes `downShare` of a hit.
        shielded = 14, poise = 5, down = 3.5, downShare = 1.6,
        -- Provisional, from the plan Joshua approved on 2026-12-29. `clearance` keeps them off the Sentinel and each other.
        -- `blowSpacing` is the time between a blow of the Sentinel and one of theirs, so each can be parried.
        Summon = table.freeze({ kind = "SentinelShardling", count = 2, most = 2, mark = 1.0, radius = 2.2, clearance = 6, blowSpacing = 0.6 }),
    }),
    -- Provisional, from the plan Joshua approved on 2026-12-29. Does not scale. It brings no XP or Gold of its own.
    SentinelShardling = table.freeze({
        maxHealth = 20,
        moveSpeed = 11,
        firstWait = 0.8,
        idle = table.freeze({ min = 0.90, max = 1.40 }),
        recover = 0.70,
        Swipe = table.freeze({ windup = 0.90, startRange = 4, reach = 5, arcDegrees = 80, damage = 8 }),
    }),
})
