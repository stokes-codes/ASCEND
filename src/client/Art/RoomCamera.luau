--!strict
-- Keeps the camera inside a room. Walls stop it by themselves, but Floors 2 to 5 are open above the arches and nothing
-- stops it below their floor. Only numbers here; FloorController moves the camera.

export type Box = { low: vector, high: vector }
type Solid = { name: string, position: vector, size: vector }

-- Provisional. The farthest a player can zoom out anywhere. Roblox allows 400.
local FARTHEST = 40
-- Floor 1 has a roof above its 16 stud walls, which stops the camera too. This keeps it as low as on the other floors.
local CEILINGS: { [number]: number } = { [1] = 26 }
-- Below the tops of the walls and the arches on them, off the floor, and off the outer faces of the walls.
local UNDER_TOP, OVER_FLOOR, OFF_SIDES = 1.5, 0.5, 2

-- Walls stand on the floor. Nil while no wall is there.
local function box(solids: { Solid }, number: number): Box?
    local low: vector, high: vector = vector.one * math.huge, vector.one * -math.huge
    for _, solid in solids do
        if string.find(solid.name, "Wall") then
            low = vector.min(low, solid.position - solid.size / 2)
            high = vector.max(high, solid.position + solid.size / 2)
        end
    end
    if low.x > high.x then
        return nil
    end
    local ceiling = CEILINGS[number]
    local top = if ceiling then low.y + ceiling else high.y - UNDER_TOP
    return {
        low = vector.create(low.x + OFF_SIDES, low.y + OVER_FLOOR, low.z + OFF_SIDES),
        high = vector.create(high.x - OFF_SIDES, top, high.z - OFF_SIDES),
    }
end

-- How far along a line from `from` to `to` one axis allows, from 0 to 1.
local function share(from: number, to: number, low: number, high: number): number
    if to > high then
        return (high - from) / (to - from)
    elseif to < low then
        return (low - from) / (to - from)
    end
    return 1
end

-- Pulls `eye` along the line of sight towards `head`. Someone outside the box, after a fall, is followed as before.
local function keepInside(limits: Box, head: vector, eye: vector): vector
    local low, high = limits.low, limits.high
    if vector.clamp(head, low, high) ~= head then
        return eye
    end
    local part = math.min(
        share(head.x, eye.x, low.x, high.x), share(head.y, eye.y, low.y, high.y), share(head.z, eye.z, low.z, high.z)
    )
    return if part < 1 then head + (eye - head) * part else eye
end

return table.freeze({ FARTHEST = FARTHEST, box = box, keepInside = keepInside })
