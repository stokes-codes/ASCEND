--!strict
-- The enemies of Floors 6 to 25. Fighter plays them. Every number is provisional: Joshua has not seen these yet.
-- Times are seconds, distances are studs, arcs are full angles in degrees, health and damage are those of Floor 1.

-- Fan and Circle go off around the enemy, Line is a dash, Ring lies on the floor where the player was going.
export type Move = {
    id: string, shape: "Fan" | "Circle" | "Line" | "Ring", windup: number, damage: number,
    -- How far away the player may be for it to begin.
    minRange: number, maxRange: number,
    reach: number?, arcDegrees: number?, radius: number?, distance: number?, duration: number?, hitRadius: number?,
    cooldown: number?, recover: number?,
    -- The attack that always comes after it. That one has `follows` and is never chosen on its own.
    follow: string?, follows: boolean?,
}
export type Info = {
    -- What the names of its attacks and poses begin with.
    prefix: string,
    maxHealth: number, moveSpeed: number, idle: { min: number, max: number }, recover: number, staggers: boolean, moves: { Move },
    -- Runs around the player this far away while it waits.
    prowl: number?,
    -- Walks off when the player is nearer than this.
    keep: number?,
    -- The share of a hit that gets through from the front, and how fast it turns with the player, in degrees a second.
    shield: { share: number, arcDegrees: number, turn: number }?,
}

local function fan(id: string, windup: number, reach: number, arc: number, damage: number, more: any?): Move
    local move: any = { id = id, shape = "Fan", windup = windup, minRange = 0, maxRange = reach - 1, reach = reach, arcDegrees = arc, damage = damage }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end
local function circle(id: string, windup: number, radius: number, damage: number, cooldown: number): Move
    return { id = id, shape = "Circle", windup = windup, minRange = 0, maxRange = radius - 2, radius = radius, damage = damage, cooldown = cooldown }
end
local function line(id: string, windup: number, minRange: number, distance: number, duration: number, damage: number, cooldown: number): Move
    return {
        id = id, shape = "Line", windup = windup, minRange = minRange, maxRange = distance, distance = distance, duration = duration,
        hitRadius = 2.5, damage = damage, cooldown = cooldown,
    }
end
local function ring(id: string, windup: number, radius: number, damage: number, more: any?): Move
    local move: any = { id = id, shape = "Ring", windup = windup, minRange = 0, maxRange = 30, radius = radius, damage = damage }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end

local depths: { [string]: Info } = {
    -- Quick and weak. Runs around you, then jumps.
    CinderHound = {
        prefix = "Hound", maxHealth = 42, moveSpeed = 17, idle = { min = 0.9, max = 1.5 }, recover = 0.5, staggers = true, prowl = 9,
        moves = { line("HoundPounce", 0.6, 5, 14, 0.3, 14, 2.5), fan("HoundBite", 0.55, 6, 80, 10) },
    },
    -- One slow heavy chop, or a wide low drag for somebody who tries to get behind it.
    SootCleaver = {
        prefix = "Cleaver", maxHealth = 78, moveSpeed = 12, idle = { min = 0.6, max = 1.0 }, recover = 0.9, staggers = true,
        moves = { fan("CleaverChop", 0.95, 9, 40, 24), fan("CleaverDrag", 0.7, 7, 200, 14, { cooldown = 4 }) },
    },
    -- Throws coals to where you are, and empties both bowls around itself when you come close.
    BrazierAcolyte = {
        prefix = "Acolyte", maxHealth = 52, moveSpeed = 11, idle = { min = 0.7, max = 1.1 }, recover = 0.6, staggers = true, keep = 13,
        moves = {
            ring("AcolyteCoals", 0.95, 6, 14, { follow = "AcolyteCoalsAgain", minRange = 6 }), ring("AcolyteCoalsAgain", 0.7, 6, 14, { follows = true }),
            circle("AcolytePour", 0.9, 8, 16, 5),
        },
    },
    -- The bell on its head rings around it. Its staff rings under you.
    AshBellCantor = {
        prefix = "Bell", maxHealth = 56, moveSpeed = 10, idle = { min = 0.8, max = 1.2 }, recover = 0.7, staggers = true, keep = 14,
        moves = { ring("BellKnell", 1.1, 9, 18, { minRange = 6 }), circle("BellToll", 1.1, 12, 20, 6) },
    },
    -- Hides behind a furnace grate. Walk around it, or hit it after it swung.
    GrateBulwark = {
        prefix = "Bulwark", maxHealth = 125, moveSpeed = 8, idle = { min = 0.7, max = 1.1 }, recover = 1.1, staggers = false,
        shield = { share = 0.35, arcDegrees = 130, turn = 80 },
        moves = { line("BulwarkShove", 0.75, 4, 10, 0.28, 16, 5), fan("BulwarkSlam", 0.85, 8, 110, 20) },
    },
    -- Sows slag where you want to go.
    SlagSower = {
        prefix = "Sower", maxHealth = 60, moveSpeed = 11, idle = { min = 0.4, max = 0.7 }, recover = 0.4, staggers = true, keep = 11,
        moves = { ring("SowerSlag", 1.0, 7.5, 12, { minRange = 5 }), fan("SowerScoop", 0.65, 7, 120, 14) },
    },
    -- The elite of Floor 10: left flail, right flail, and both at once around itself.
    IroncladFlayer = {
        prefix = "Flayer", maxHealth = 300, moveSpeed = 11, idle = { min = 0.6, max = 0.9 }, recover = 1.0, staggers = false,
        moves = {
            fan("FlayerLeft", 0.8, 10, 130, 18, { follow = "FlayerRight" }), fan("FlayerRight", 0.5, 10, 130, 18, { follows = true }),
            circle("FlayerWhirl", 1.2, 12, 24, 7), line("FlayerCharge", 0.85, 10, 20, 0.45, 22, 8),
        },
    },
}
for _, info in depths do
    for _, move in info.moves do
        table.freeze(move)
    end
    table.freeze(info.moves)
    table.freeze(info)
end
return table.freeze(depths)
