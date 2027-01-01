--!strict
-- Which pillar or crate stands between the camera and the player, and how it fades. Only numbers here.
-- The camera keeps its way of moving. What is in front of the player turns see-through instead.

-- `at` is the middle, `half` half its size, `turn` in degrees around the up axis.
export type Block = { at: vector, half: vector, turn: number }

-- Provisional. How see-through it gets, and how long that takes.
local FADED, SECONDS = 0.75, 0.15
-- The uploaded pieces are a little wider than the blocks, and so is the player.
local MARGIN = 0.4

-- The part of the way, from 0 to 1, on which one axis is inside. Empty when the first number is the larger one.
local function inside(start: number, move: number, reach: number): (number, number)
    if math.abs(move) < 1e-6 then
        if math.abs(start) > reach then
            return 1, 0
        end
        return 0, 1
    end
    local a, b = (-reach - start) / move, (reach - start) / move
    return math.min(a, b), math.max(a, b)
end

local function isBetween(block: Block, head: vector, eye: vector): boolean
    local turn = math.rad(block.turn)
    local cos, sin = math.cos(turn), math.sin(turn)
    local function own(v: vector): vector
        return vector.create(v.x * cos - v.z * sin, v.y, v.x * sin + v.z * cos)
    end
    local from, way = own(head - block.at), own(eye - head)
    local enterX, leaveX = inside(from.x, way.x, block.half.x + MARGIN)
    local enterY, leaveY = inside(from.y, way.y, block.half.y)
    local enterZ, leaveZ = inside(from.z, way.z, block.half.z + MARGIN)
    return math.max(0, enterX, enterY, enterZ) <= math.min(1, leaveX, leaveY, leaveZ)
end

local function fade(shown: number, inTheWay: boolean, seconds: number): number
    local step = FADED * seconds / SECONDS
    return math.clamp(shown + (if inTheWay then step else -step), 0, FADED)
end

return table.freeze({ FADED = FADED, isBetween = isBetween, fade = fade })
