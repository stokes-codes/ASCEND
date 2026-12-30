--!strict
-- Aim and travel tests shared by AshCantor, VaultWarden and HollowSentinel.

-- A warning on the ground that stays where it is. It bursts `duration` seconds after it appears.
export type Ring = { center: vector, radius: number, duration: number }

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

return table.freeze({ inCross = inCross, ahead = ahead, flatDirection = flatDirection, passes = passes })
