--!strict
-- How far a dodge moves during one frame. It starts at 1.5 times the average speed and ends at half of it, so it
-- feels sharp and runs straight into walking. The frames always add up to the full distance.
local Dodge = require("./Timing").Dodge

-- Studs kept between the body and a wall.
local GAP = 0.05
local MIN_MOVE = 1e-4

local function travelled(elapsed: number): number
    local part = math.clamp(elapsed / Dodge.duration, 0, 1)
    return Dodge.distance * (1.5 * part - 0.5 * part * part)
end

local function advance(elapsed: number, deltaTime: number): number
    return travelled(elapsed + deltaTime) - travelled(elapsed)
end

-- The free distance ahead and the direction the wall faces, or nothing when the way is clear.
export type Cast = (from: vector, move: vector) -> (number?, vector?)

-- The ground a dodge covers this frame. It stops in front of a wall it meets and slides along a slanted one.
-- `height` is where the body is now, not where the dodge began: a ramp it already climbed is no wall.
local function step(
    position: vector, height: number, direction: vector, elapsed: number, deltaTime: number, cast: Cast
): vector
    local from = vector.create(position.x, height, position.z)
    local moved = vector.zero
    local remaining = direction * advance(elapsed, deltaTime)
    -- Twice is enough for a corner: the second wall ends the move.
    for _ = 1, 2 do
        local length = vector.magnitude(remaining)
        if length < MIN_MOVE then
            break
        end
        local forward = remaining / length
        local free, normal = cast(from + moved, remaining)
        if not free or not normal then
            return moved + remaining
        end
        local ahead = math.max(0, math.min(free, length) - GAP)
        moved += forward * ahead
        -- With the gap it kept. Losing that on every frame made a dodge stick to walls on a fast screen.
        local rest = forward * (length - ahead)
        local flat = vector.create(normal.x, 0, normal.z)
        if vector.magnitude(flat) < MIN_MOVE then
            break
        end
        local facing = vector.normalize(flat)
        remaining = rest - facing * vector.dot(rest, facing)
    end
    return moved
end

return table.freeze({ advance = advance, step = step })
