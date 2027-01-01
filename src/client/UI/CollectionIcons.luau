--!strict
-- Single-color, 13-unit silhouettes. Each band is x, y, width, height, optional tilt.
type Bands = { { number } }
local shapes: { [string]: Bands } = {
    ashen_guard = {{1,2,11,3},{0,3,3,3},{10,3,3,3},{3,5,7,5},{4,10,5,2},{5,12,3,1}},
    sanctuary_iron = {{3,1,2,3},{8,1,2,3},{2,3,9,4},{0,2,3,3},{10,2,3,3},{3,7,7,5},{2,11,9,1}},
    sentinel_plate = {{0,0,2,5,-18},{11,0,2,5,18},{1,2,11,5},{3,7,7,3},{4,10,5,2},{6,12,1,1}},
    cinder_edge = {{6,0,2,9},{5,2,1,6},{4,8,6,1},{6,9,1,3},{5,12,3,1}},
    keepers_oath = {{6,0,1,9},{5,2,3,6},{3,8,7,1},{3,7,1,1},{9,7,1,1},{6,9,1,3},{5,12,3,1}},
    hollowfang = {{7,0,2,3,25},{5,2,3,6,12},{4,4,2,1},{4,6,2,1},{3,8,6,1,12},{5,9,1,4}},
    vaultsplitter = {{3,0,7,3},{4,3,5,3},{5,6,3,3},{3,9,7,1},{6,10,1,3}},
    crownless = {{6,0,1,2},{5,1,1,7},{7,1,1,7},{2,6,1,3},{4,7,1,2},{8,7,1,2},{10,6,1,3},{2,9,9,1},{6,10,1,3}},
}
-- Gemini's weapons are named after what they are, so each kind has one shape.
local kinds: { [string]: Bands } = {
    mace = {{5,0,3,5},{4,1,5,3},{6,5,1,7},{5,12,3,1}},
    flail = {{5,0,3,3},{4,1,5,1},{6,3,1,2},{5,5,3,1},{6,6,1,6}},
    hammer = {{2,0,9,4},{1,1,11,2},{6,4,1,9}},
    waraxe = {{7,0,4,6},{10,1,2,4},{4,2,2,2},{6,0,1,13}},
    pick = {{3,1,7,1},{1,2,3,1},{9,2,3,1},{6,0,1,13}},
    spear = {{6,0,1,2},{5,2,3,2},{6,4,1,9}},
    glaive = {{7,0,2,5,12},{6,1,1,12},{4,5,2,1}},
    rapier = {{6,0,1,9},{4,8,5,1},{4,9,1,1},{8,9,1,1},{6,9,1,4}},
    estoc = {{6,0,1,8},{3,8,7,1},{6,9,1,4}},
}
local function kindOf(id: string): Bands?
    for name, bands in kinds do
        if string.find(id, name, 1, true) then
            return bands
        end
    end
    return nil
end
local function draw(parent: Frame, id: string, armor: boolean)
    local bands = shapes[id] or kindOf(id) or shapes[if armor then "ashen_guard" else "keepers_oath"]
    parent.Rotation = if armor then 0 else 32
    for _, band in bands do
        local part = Instance.new("Frame")
        part.BorderSizePixel = 0
        part.Position = UDim2.fromScale(band[1]/13, band[2]/13)
        part.Size = UDim2.fromScale(band[3]/13, band[4]/13)
        part.Rotation = band[5] or 0
        part.BackgroundColor3 = parent.BackgroundColor3
        part.Parent = parent
    end
end
return table.freeze({ draw = draw })
