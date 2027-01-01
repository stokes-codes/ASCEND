--!strict
-- The Forsaken Tower of the loading screen, as a list of plain parts: nothing in it has to be downloaded. No Roblox instances.
local Tower = {}

export type Vec = { number }
export type Piece = {
    -- Block or Corner. "Corner" is a CornerWedgePart; four of them make a pointed roof.
    shape: string,
    -- Stone, Trim, Roof, Window or Gate.
    role: string,
    size: Vec, at: Vec,
    -- Degrees about the upright axis, then about the axis towards the viewer.
    yaw: number, roll: number,
    -- When a window lights, as a share of the climb.
    lights: number?,
}

Tower.HEIGHT = 154
-- Half the width and the height of each storey, from the ground up.
local STOREYS = table.freeze({ { 12, 22 }, { 10.4, 19 }, { 9, 18 }, { 7.6, 17 }, { 6.3, 15 }, { 5, 13 }, { 3.9, 10 } })
local SPIRE = 40
local LEDGE = 1.4

local function turned(x: number, z: number, yaw: number): (number, number)
    local angle = math.rad(yaw)
    return x * math.cos(angle) + z * math.sin(angle), z * math.cos(angle) - x * math.sin(angle)
end

function Tower.pieces(): { Piece }
    local pieces: { Piece } = {}
    local count = 0

    -- `x` and `z` are where it stands before it turns by `yaw` about the middle of the tower.
    local function block(role: string, size: Vec, x: number, y: number, z: number, yaw: number, roll: number, lights: number?)
        local atX, atZ = turned(x, z, yaw)
        table.insert(pieces, { shape = "Block", role = role, size = size, at = { atX, y, atZ }, yaw = yaw, roll = roll, lights = lights })
    end
    local function roof(cx: number, bottom: number, cz: number, half: number, height: number, turn: number)
        for quarter = 0, 3 do
            local yaw = turn + quarter * 90
            local x, z = turned(-half / 2, half / 2, yaw)
            table.insert(pieces, {
                shape = "Corner", role = "Roof", size = { half, height, half },
                at = { cx + x, bottom + height / 2, cz + z }, yaw = yaw, roll = 0,
            })
        end
    end
    local function window(x: number, y: number, z: number, yaw: number, width: number, height: number)
        count += 1
        -- Neighbours do not light in the same instant.
        local lights = 0.03 + 0.9 * y / Tower.HEIGHT + (count * 7 % 5 - 2) * 0.006
        block("Window", { width, height, 0.5 }, x, y, z, yaw, 0, lights)
        block("Window", { width * 0.71, width * 0.71, 0.5 }, x, y + height / 2, z, yaw, 45, lights)
    end

    local bottom = 0
    for index, storey in STOREYS do
        local half, height = storey[1], storey[2]
        local middle, top = bottom + height / 2, bottom + height
        block("Stone", { half * 2, height, half * 2 }, 0, middle, 0, 0, 0)
        block("Stone", { half * 1.86, height, half * 1.86 }, 0, middle, 0, 45, 0)
        block("Trim", { half * 2.2, LEDGE, half * 2.2 }, 0, top, 0, 0, 0)
        block("Trim", { half * 2.06, LEDGE, half * 2.06 }, 0, top, 0, 45, 0)
        for side = 0, 3 do
            local yaw = side * 90
            -- A rib between the windows, and a buttress with a point at every corner.
            local across = if index <= 2 then 3 elseif index <= 5 then 2 else 1
            local gap = half * 1.5 / across
            for place = 1, across do
                local x = (place - (across + 1) / 2) * gap
                if not (index == 1 and side == 0 and place == 2) then
                    window(x, middle + height * 0.06, half, yaw, half * 0.2, height * 0.4)
                end
                if place < across then
                    block("Trim", { 0.9, height, 1.6 }, x + gap / 2, middle, half, yaw, 0)
                end
            end
            if index <= 5 then
                local out, tall = half * 1.2, height * 0.82
                block("Stone", { half * 0.3, tall, half * 0.42 }, 0, bottom + tall / 2, out * 1.24, yaw + 45, 0)
                local cx, cz = turned(0, out * 1.24, yaw + 45)
                roof(cx, bottom + tall, cz, half * 0.2, height * 0.42, yaw + 45)
            end
        end
        bottom = top
    end

    -- The spire, with four small ones around its foot.
    roof(0, bottom, 0, 4.4, SPIRE, 0)
    roof(0, bottom, 0, 4.1, SPIRE * 0.7, 45)
    for side = 0, 3 do
        local cx, cz = turned(0, 5, side * 90 + 45)
        roof(cx, bottom - 2, cz, 1.1, 13, side * 90)
    end

    -- Two turrets that hang on the sides, one higher than the other.
    for _, turret in { { -13.5, 46, 4, 26 }, { 11.5, 66, 3.4, 22 } } do
        local x, low, half, height = turret[1], turret[2], turret[3], turret[4]
        block("Stone", { half * 2, height, half * 2 }, x, low + height / 2, 2, 0, 0)
        block("Trim", { half * 2.4, LEDGE, half * 2.4 }, x, low, 2, 0, 0)
        block("Trim", { half * 2.4, LEDGE, half * 2.4 }, x, low + height, 2, 0, 0)
        block("Stone", { half * 1.3, 8, half * 1.3 }, x * 0.86, low - 4, 2, 0, 0)
        roof(x, low + height, 2, half * 1.1, height * 0.95, 0)
        window(x, low + height * 0.55, 2 + half, 0, half * 0.45, height * 0.36)
    end

    -- The gate, its steps and the causeway that leads to it.
    block("Gate", { 5.4, 11, 0.6 }, 0, 5.5, 12.4, 0, 0)
    block("Gate", { 3.82, 3.82, 0.6 }, 0, 11, 12.4, 0, 45)
    for _, side in { -1, 1 } do
        block("Trim", { 1.6, 15, 3 }, side * 3.9, 7.5, 13, 0, 0)
    end
    for step = 0, 4 do
        block("Trim", { 13 + step * 2.4, 0.8, 3 }, 0, -0.6 - step * 0.8, 14.5 + step * 2.6, 0, 0)
    end
    block("Stone", { 15, 3, 70 }, 0, -5.4, 58, 0, 0)
    for post = 0, 5 do
        for _, side in { -1, 1 } do
            block("Stone", { 1.8, 6, 1.8 }, side * 8, -2, 28 + post * 10, 0, 0)
            roof(side * 8, 1, 28 + post * 10, 0.9, 2.6, 0)
        end
    end
    -- The rock it stands on.
    for index, rock in { { 0, 15, 34 }, { 24, 12, 24 }, { 51, 9, 30 }, { 77, 13, 22 } } do
        block("Stone", { rock[3], rock[2], rock[3] }, 0, -6 - rock[2] / 2 + index, 0, rock[1], 0)
    end
    return pieces
end

return table.freeze(Tower)
