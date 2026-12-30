--!strict
-- What an attack of an enemy that Fighter plays is made of. Times are seconds, distances are studs, arcs are full angles in
-- degrees, health and damage are those of Floor 1.

-- Fan and Circle go off around the enemy, Line is a dash, Ring lies on the floor where the player was going. Mend hurts
-- nobody: it gives hurt enemies within `radius` a `share` of their full health back, `most` times in a fight.
-- Guard hurts nobody either: hit it from the front while it lasts, and only `share` gets through and `follow` comes at once.
export type Move = {
    id: string, shape: "Fan" | "Circle" | "Line" | "Ring" | "Mend" | "Guard", windup: number, damage: number,
    -- How far away the player may be for it to begin.
    minRange: number, maxRange: number,
    reach: number?, arcDegrees: number?, radius: number?, distance: number?, duration: number?, hitRadius: number?,
    cooldown: number?, recover: number?,
    -- The attack that always comes after it. That one has `follows` and is never chosen on its own.
    follow: string?, follows: boolean?,
    share: number?, most: number?,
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
local function circle(id: string, windup: number, radius: number, damage: number, cooldown: number, more: any?): Move
    local move: any = { id = id, shape = "Circle", windup = windup, minRange = 0, maxRange = radius - 2, radius = radius, damage = damage, cooldown = cooldown }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end
local function line(id: string, windup: number, minRange: number, distance: number, duration: number, damage: number, cooldown: number, more: any?): Move
    local move: any = {
        id = id, shape = "Line", windup = windup, minRange = minRange, maxRange = distance, distance = distance, duration = duration,
        hitRadius = 2.5, damage = damage, cooldown = cooldown,
    }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end
local function ring(id: string, windup: number, radius: number, damage: number, more: any?): Move
    local move: any = { id = id, shape = "Ring", windup = windup, minRange = 0, maxRange = 30, radius = radius, damage = damage }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end

return table.freeze({ fan = fan, circle = circle, line = line, ring = ring })
