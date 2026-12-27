--!strict
-- Server hit test: full 3D distance for reach, horizontal angle for the arc.
local EPSILON = 1e-3

local function inArc(origin: vector, forward: vector, target: vector, reach: number, arcDegrees: number): boolean
    local offset = target - origin
    if vector.magnitude(offset) > reach then
        return false
    end
    local flatForward = vector.create(forward.x, 0, forward.z)
    if vector.magnitude(flatForward) < EPSILON then
        return false
    end
    local flatOffset = vector.create(offset.x, 0, offset.z)
    if vector.magnitude(flatOffset) < EPSILON then
        return true
    end
    local cosine = vector.dot(vector.normalize(flatForward), vector.normalize(flatOffset))
    return math.deg(math.acos(math.clamp(cosine, -1, 1))) <= arcDegrees / 2
end

return table.freeze({ inArc = inArc })
