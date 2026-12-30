--!strict
-- The owning client moves its own character, so a dodge starts without waiting for the server. This caps how much
-- ground it may cover: the approved distance (a skill may bring its own), normal walking once the dodge is over and a little room for network
-- delay. Only the end point is checked, not the path.
local Tuning = require("./Tuning")

local SLACK = 4
-- Half the body, matching the client's dodge wall gap so a pull-back stays out of the wall.
local GAP = 1

-- Where the character belongs when it went too far, or nil when it did not.
local function clamp(from: vector, to: vector, elapsed: number, distance: number?): vector?
    local offset = vector.create(to.x - from.x, 0, to.z - from.z)
    local travelled = vector.magnitude(offset)
    local walking = Tuning.Player.walkSpeed * math.max(0, elapsed - Tuning.Dodge.duration)
    local allowed = (distance or Tuning.Dodge.distance) + walking + SLACK
    if travelled <= allowed then
        return nil
    end
    local scale = allowed / travelled
    return vector.create(from.x + offset.x * scale, to.y, from.z + offset.z * scale)
end

export type Dash = { at: number, distance: number }
-- The ground of every dash since one began. Another may start before the first is checked: a dodge and then Volt Dash.
local function ground(dashes: { Dash }, since: number): number
    local total = 0
    for _, dash in dashes do
        total += if dash.at >= since then dash.distance else 0
    end
    return total
end

-- After clamp, keep the pull-back on the dodge-start side of a wall. `hitDistance` is how far a ray from `from`
-- toward `allowed` travels before a wall, or nil when the way is clear. The result never goes past `allowed`.
local function stopBeforeWall(from: vector, allowed: vector, hitDistance: number?): vector
    local offset = vector.create(allowed.x - from.x, 0, allowed.z - from.z)
    local travel = vector.magnitude(offset)
    if travel < 1e-4 then
        return vector.create(from.x, allowed.y, from.z)
    end
    local limit = travel
    if type(hitDistance) == "number" then
        limit = math.max(0, math.min(travel, hitDistance - GAP))
    end
    local scale = limit / travel
    return vector.create(from.x + offset.x * scale, allowed.y, from.z + offset.z * scale)
end

return table.freeze({ clamp = clamp, ground = ground, stopBeforeWall = stopBeforeWall })
