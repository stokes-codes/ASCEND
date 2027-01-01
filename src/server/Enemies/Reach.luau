--!strict
-- Aim and travel tests shared by AshCantor, VaultWarden and HollowSentinel.

-- A warning on the ground that stays where it is. It bursts `duration` seconds after it appears.
-- `move` is the attack it belongs to. `pulls` draws whoever is within its radius to the middle, so many studs a second.
export type Pull = { radius: number, speed: number }
export type Ring = { center: vector, radius: number, duration: number, move: string?, pulls: Pull? }

-- Somebody who can be hit. `who` is only compared.
export type Person = { who: any, position: vector, velocity: vector? }

-- The player an enemy is after, first, and the teammates in the same room.
local function everybody(senses: any): { Person }
    local people: { Person } = {}
    if senses.target then
        people[1] = { who = senses.who or "prey", position = senses.target, velocity = senses.velocity }
    end
    for _, other in senses.others or {} do
        table.insert(people, other)
    end
    return people
end

-- The level direction from one point to another, or `fallback` when one is right above the other.
local function flatDirection(from: vector, to: vector, fallback: vector): vector
    local flat = vector.create(to.x - from.x, 0, to.z - from.z)
    return if vector.magnitude(flat) >= 1e-3 then vector.normalize(flat) else fallback
end

-- Whether something that moved between two points came within `radius` of `target`. Checks the whole path, so a slow
-- frame cannot skip past them.
local function passes(from: vector, to: vector, target: vector, radius: number): boolean
    local path = to - from
    local lengthSquared = vector.dot(path, path)
    local along = if lengthSquared > 0 then math.clamp(vector.dot(target - from, path) / lengthSquared, 0, 1) else 0
    return vector.magnitude(target - (from + path * along)) <= radius
end

-- Where a running player will be in `seconds`. `lead` is the share of that way to aim at.
local function ahead(target: vector, velocity: vector?, seconds: number, lead: number): vector
    return if velocity then target + velocity * (seconds * lead) else target
end

-- Whether `target` stands on one of four strips that go out from `from`, the first one `turn` degrees off `aim`.
local function inCross(from: vector, aim: vector, target: vector, reach: number, width: number, turn: number): boolean
    local way = vector.create(target.x - from.x, 0, target.z - from.z)
    local cos, sin = math.cos(math.rad(turn)), math.sin(math.rad(turn))
    local arm = vector.create(aim.x * cos - aim.z * sin, 0, aim.x * sin + aim.z * cos)
    local along, aside = math.abs(vector.dot(way, arm)), math.abs(way.x * arm.z - way.z * arm.x)
    return math.max(along, aside) <= reach and math.min(along, aside) <= width / 2
end
-- Which square of a chessboard `target` stands on: 0 for the color of the square ahead on the right, 1 for the other. Nil when
-- it is more than `reach` away on either side. `from` is a corner of four squares.
local function tileAt(from: vector, aim: vector, target: vector, tile: number, reach: number): number?
    local way = vector.create(target.x - from.x, 0, target.z - from.z)
    local along, aside = vector.dot(way, aim), way.z * aim.x - way.x * aim.z
    if math.max(math.abs(along), math.abs(aside)) > reach then
        return nil
    end
    return (math.floor(along / tile) + math.floor(aside / tile)) % 2
end

-- A place `width` studs beside `target`, to the right of the way there or to the left when it is negative. Nil when a wall or
-- the end of the floor is in between. `body` is the World of EnemyService.
local function beside(body: any, position: vector, target: vector, aim: vector, width: number): vector?
    local way = flatDirection(position, target, aim)
    local spot = target + vector.create(-way.z, 0, way.x) * width
    -- Without it there are no edges.
    local hasFloor: ((from: vector, to: vector) -> boolean)? = body.hasFloor
    local isOpen = body.isPathClear(target, spot) and (not hasFloor or hasFloor(target, spot))
    return if isOpen then spot else nil
end

return table.freeze({ beside = beside, everybody = everybody, tileAt = tileAt, inCross = inCross, ahead = ahead, flatDirection = flatDirection, passes = passes })
