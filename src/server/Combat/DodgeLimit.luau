--!strict
-- The owning client moves its own character, so a dodge starts without waiting for the server. This caps how much
-- ground it may cover: the approved distance, normal walking around it and a little room for network delay.
local Tuning = require("./Tuning")

local SLACK = 4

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

return table.freeze({ clamp = clamp })
