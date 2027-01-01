--!strict
-- Keeps the camera inside a room. Walls stop it by themselves, but Floors 2 to 5 are open above the arches and nothing
-- stops it below their floor. Only numbers here; FloorController moves the camera.

-- `dress` is how much earlier the camera stops at the walls, for the pieces that stand in front of them.
export type Box = { low: vector, high: vector, dress: number }
-- `turn` in degrees around the up axis. It counts from Floor 6 on, where the side walls are turned ones. The camera of
-- the floors before was approved as it is.
type Solid = { name: string, position: vector, size: vector, turn: number? }

-- Provisional. The farthest a player can zoom out anywhere. Roblox allows 400.
local FARTHEST = 40
-- Floor 1 has a roof above its 16 stud walls, which stops the camera too. This keeps it as low as on the other floors.
local CEILINGS: { [number]: number } = { [1] = 26 }
-- Below the tops of the walls and the arches on them, off the floor, and off the outer faces of the walls.
local UNDER_TOP, OVER_FLOOR, OFF_SIDES = 1.5, 0.5, 2
-- From this floor on RoomDresser puts pieces in front of the walls. Their pillars reach this far into the room.
local DRESSED_FROM, DRESS = 6, 1.6

-- Half of the room a block takes up, however it is turned.
local function halfOf(solid: Solid, number: number): vector
    local turn = if number >= DRESSED_FROM then math.rad(solid.turn or 0) else 0
    local along, across = math.abs(math.cos(turn)), math.abs(math.sin(turn))
    local size = solid.size
    return vector.create(size.x * along + size.z * across, size.y, size.x * across + size.z * along) / 2
end

-- Walls stand on the floor. Nil while no wall is there.
local function box(solids: { Solid }, number: number): Box?
    local low: vector, high: vector = vector.one * math.huge, vector.one * -math.huge
    for _, solid in solids do
        if string.find(solid.name, "Wall") then
            local half = halfOf(solid, number)
            low = vector.min(low, solid.position - half)
            high = vector.max(high, solid.position + half)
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
        dress = if number >= DRESSED_FROM then DRESS else 0,
    }
end

-- Rooms outside of the tower whose walls are hidden behind Gemini's model, and how high they are.
local HEIGHTS: { [string]: number } = { Lobby = 20 }
-- `foot` is the middle of the floor, on top of it. Keeps clear of the trim on the walls and the beams under the ceiling.
local function inside(foot: vector, size: vector, height: number): Box
    local half = vector.create(size.x / 2 - UNDER_TOP, 0, size.z / 2 - UNDER_TOP)
    return { low = foot - half + vector.create(0, OVER_FLOOR, 0), high = foot + half + vector.create(0, height - UNDER_TOP, 0), dress = 0 }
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
    if limits.dress > 0 then
        -- Someone with their back to the wall is nearer to it than that. Then the camera stops beside them.
        local off = vector.create(limits.dress, 0, limits.dress)
        low = vector.min(low + off, head)
        high = vector.max(high - off, head)
    end
    local part = math.min(
        share(head.x, eye.x, low.x, high.x), share(head.y, eye.y, low.y, high.y), share(head.z, eye.z, low.z, high.z)
    )
    return if part < 1 then head + (eye - head) * part else eye
end

-- How much of the player's own body is gone with the camera this far from their head. Roblox does the same, but it does not
-- know that a wall pushed the camera closer.
local GONE, WHOLE = 1.6, 3
local function fade(distance: number): number
    return math.clamp((WHOLE - distance) / (WHOLE - GONE), 0, 1)
end

return table.freeze({ fade = fade, FARTHEST = FARTHEST, HEIGHTS = HEIGHTS, box = box, inside = inside, keepInside = keepInside })
