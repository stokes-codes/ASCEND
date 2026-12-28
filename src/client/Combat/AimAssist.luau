--!strict
-- Picks where an attack points. The pointer or stick chooses, and the attack then turns fully toward a Stalker
-- that is close enough to hit. The server still tests reach and arc itself.
local MIN_FLAT = 1e-3
-- A Stalker this far from the pointer direction still counts as the one you mean.
local CONE_DEGREES = 60
-- A long, thin shot follows the camera, so only a Stalker almost in line gets this much help.
local NARROW_DEGREES = 8
-- Studs past the reach where turning already helps, because both sides keep moving.
local APPROACH = 4

local function flatUnit(value: vector): vector?
    local flat = vector.create(value.x, 0, value.z)
    return if vector.magnitude(flat) >= MIN_FLAT then vector.normalize(flat) else nil
end

-- `onlyPointed` keeps a carefully aimed skill from turning to a Stalker that is merely close.
local function pick(
    origin: vector, desired: vector, targets: { vector }, reach: number, fallback: vector?, onlyPointed: boolean?,
    coneDegrees: number?
): vector
    local wanted = flatUnit(desired) or (if fallback then flatUnit(fallback) else nil) or vector.create(0, 0, -1)
    local best: vector? = nil
    local bestScore = math.huge
    for _, target in targets do
        local direction = flatUnit(target - origin)
        local distance = vector.magnitude(target - origin)
        if direction and distance <= reach + APPROACH then
            local angle = math.deg(math.acos(math.clamp(vector.dot(wanted, direction), -1, 1)))
            local pointed = angle <= (coneDegrees or CONE_DEGREES)
            if pointed or (distance <= reach and not onlyPointed) then
                -- Anyone near the pointer comes before anyone who is only close.
                local score = angle / 180 + distance / (reach + APPROACH) * 0.5 + (if pointed then 0 else 10)
                if score < bestScore then
                    best, bestScore = direction, score
                end
            end
        end
    end
    return best or wanted
end

-- For a shot that must go where the camera looks.
local function along(origin: vector, camera: vector, targets: { vector }, reach: number, fallback: vector?): vector
    return pick(origin, camera, targets, reach, fallback, true, NARROW_DEGREES)
end

return table.freeze({ pick = pick, along = along })
