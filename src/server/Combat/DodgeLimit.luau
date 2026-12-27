--!strict
-- The owning client moves its own character, so a dodge starts without waiting for the server. This caps how much
-- ground it may cover: the approved distance, normal walking around it and a little room for network delay.
local Tuning = require("./Tuning")

local SLACK = 4
-- Half the body, matching the client's dodge wall gap so a pull-back stays out of the wall.
local GAP = 1

-- Where the character belongs when it went too far, or nil when it did not.
local function clamp(from: vector, to: vector, elapsed: number): vector?
    local offset = vector.create(to.x - from.x, 0, to.z - from.z)
    local travelled = vector.magnitude(offset)
    local allowed = Tuning.Dodge.distance + Tuning.Player.walkSpeed * elapsed + SLACK
    if travelled <= allowed then
        return nil
    end
    local scale = allowed / travelled
    return vector.create(from.x + offset.x * scale, to.y, from.z + offset.z * scale)
end

-- After clamp, keep the pull-back on the current side of a wall. `hitDistance` is how far a ray from `current`
-- toward `allowed` travels before a wall, or nil when the way is clear.
local function stopBeforeWall(current: vector, allowed: vector, hitDistance: number?): vector
    local offset = vector.create(allowed.x - current.x, 0, allowed.z - current.z)
    local travel = vector.magnitude(offset)
    if travel < 1e-4 then
        return vector.create(current.x, allowed.y, current.z)
    end
    local limit = travel
    if type(hitDistance) == "number" then
        limit = math.max(0, math.min(travel, hitDistance - GAP))
    end
    local scale = limit / travel
    return vector.create(current.x + offset.x * scale, allowed.y, current.z + offset.z * scale)
end

return table.freeze({ clamp = clamp, stopBeforeWall = stopBeforeWall })
