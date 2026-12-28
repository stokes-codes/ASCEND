--!strict
-- Floor-local coordinates. Each half of the pointed vault has a steep
-- haunch and a gentler upper slope. Gables use the same two triangles.
export type Piece = {
    name: string, x: number, y: number, z: number,
    width: number, height: number, depth: number, roll: number, yaw: number,
}

local function plan(room: string, width: number, depth: number): { Piece }
    local sanctuary = room == "Sanctuary" and width == 40 and depth == 40
    local pieces: { Piece } = {}
    if not sanctuary and not (room == "CinderLanding" and width == 80 and depth == 60) then
        return pieces
    end
    local function add(name: string, x: number, y: number, z: number,
        w: number, h: number, d: number, roll: number?, yaw: number?)
        table.insert(pieces, {
            name = name, x = x, y = y, z = z, width = w, height = h, depth = d,
            roll = roll or 0, yaw = yaw or 0,
        })
    end

    local edge = width / 2 + 1
    local endWall = depth / 2 + 1
    local eave = 19
    local bend = if sanctuary then 14 else 28
    local shoulder = if sanctuary then 25 else 29
    local peak = if sanctuary then 31 else 40
    local bays: { number } = if sanctuary then { -16, 0, 16 } else { -28, -16, 0, 16, 28 }

    for _, side in { -1, 1 } do
        add("Course", side * edge, 17.5, 0, 2, 3, depth)
        add("Cornice", side * edge, eave - 0.3, 0, 3.2, 0.9, depth + 4)
        local z = side * endWall
        add("Course", 0, 17.5, z, width + 4, 3, 2)
        add("Spandrel", 0, (eave + shoulder) / 2, z, bend * 2, shoulder - eave, 2)
        -- Recessed diamond motif above each gate, clear of the 17.82-stud gate mesh.
        local scale = if sanctuary then 3 else 5
        local height = (eave + peak) / 2
        add("Boss", 0, height, side * (endWall - 1), scale, scale, 0.45, math.pi / 4)
        add("Inlay", 0, height, side * (endWall - 1.25), scale * 0.72, scale * 0.72, 0.15, math.pi / 4)
        add("Boss", 0, height, side * (endWall - 1.34), scale * 0.57, scale * 0.57, 0.15, math.pi / 4)
        -- A Roblox wedge rises toward local +Z. Turn its tall end toward the ridge.
        for _, face in { -1, 1 } do
            local yaw = -face * math.pi / 2
            add("Gable", face * (edge + bend) / 2, (eave + shoulder) / 2, z,
                2, shoulder - eave, edge - bend, 0, yaw)
            add("Gable", face * bend / 2, (shoulder + peak) / 2, z,
                2, peak - shoulder, bend, 0, yaw)
        end

        local function slope(x1: number, y1: number, x2: number, y2: number)
            local run, rise = x2 - x1, y2 - y1
            local span = math.sqrt(run * run + rise * rise)
            local roll = side * math.atan2(rise, run)
            local x, y = side * (x1 + x2) / 2, (y1 + y2) / 2
            -- Extend the seams into the adjacent slab to keep the sky out.
            add("Slate", x, y, 0, span + 0.6, 1.2, depth + 4.6, roll)
            for _, at in bays do
                add("Rib", x, y - 0.85, at, span + 0.45, 1.35, 1.3, roll)
            end
        end
        slope(0, peak, bend, shoulder)
        slope(bend, shoulder, edge, eave)
        -- Longitudinal stringers above the brazier pair or the two low pillars.
        local line = if sanctuary then 8.5 else 13
        add("Stringer", side * line, peak - (peak - shoulder) * line / bend - 0.72,
            0, 0.75, 0.8, depth)
    end
    add("Ridge", 0, peak - 0.5, 0, 1.6, 2.2, depth + 5)
    for _, z in bays do
        add("Boss", 0, peak - 1.65, z, 2.1, 0.85, 2.1, 0, math.pi / 4)
        add("Inlay", 0, peak - 2.12, z, 1.15, 0.18, 1.15, 0, math.pi / 4)
    end
    return pieces
end

return table.freeze({ plan = plan })
