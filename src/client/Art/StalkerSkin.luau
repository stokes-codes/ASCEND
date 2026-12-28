--!strict
-- Puts the Hollow Stalker model over the server's body parts, on this screen only. The server's parts keep their
-- size, place and timing. They are hidden, and each model piece copies the glow, size and fade of the part under it.
local ModelLayout = require(script.Parent.ModelLayout)
local ModelLibrary = require(script.Parent.ModelLibrary)

type Piece = {
    part: MeshPart, limb: BasePart, glows: boolean, isChest: boolean, size: Vector3, limbSize: Vector3,
    surface: SurfaceAppearance?, white: Color3, material: Enum.Material, glowing: boolean,
}
type Skin = { pieces: { Piece }, hidden: { BasePart } }

-- StalkerBody's chest at rest. A tell makes it larger.
local CHEST_SIZE = Vector3.new(0.7, 0.7, 0.2)

local skins: { [Model]: Skin } = {}
local ready = false
local started = false

local function look(name: string): string
    return if name == "Eyes" or name == "Chest" then name else "Stalker"
end

local function dress(model: Model): Skin
    local pieces: { Piece } = {}
    for name, layout in ModelLayout.stalker do
        local limb = model:FindFirstChild(layout.limb) :: BasePart
        local part = ModelLibrary.copy("Stalker_" .. name)
        local weld = Instance.new("Weld")
        weld.Part0 = limb
        weld.Part1 = part
        weld.C0 = CFrame.new(layout.offset[1], layout.offset[2], layout.offset[3])
        weld.Parent = part
        part.CFrame = limb.CFrame * weld.C0
        part.Parent = limb
        table.insert(pieces, {
            part = part, limb = limb, glows = layout.glows, isChest = name == "Chest", size = part.Size,
            limbSize = CHEST_SIZE, surface = part:FindFirstChildOfClass("SurfaceAppearance"),
            white = part.Color, material = part.Material, glowing = false,
        })
    end
    -- Every part the server made, also those that arrive later. Outlines and particles are not parts and stay.
    local hidden: { BasePart } = {}
    local function hide(child: Instance)
        if child:IsA("BasePart") then
            table.insert(hidden, child)
        end
    end
    model.ChildAdded:Connect(hide)
    for _, child in model:GetChildren() do
        hide(child)
    end
    local skin = { pieces = pieces, hidden = hidden }
    skins[model] = skin
    model.Destroying:Once(function()
        skins[model] = nil
    end)
    return skin
end

-- Called every frame, after the limbs were moved. `dim` is how far the chest has gone out, from 0 to 1.
local function follow(model: Model, dim: number)
    if not ready then
        return
    end
    local skin = skins[model] or dress(model)
    for _, part in skin.hidden do
        part.LocalTransparencyModifier = 1
    end
    for _, piece in skin.pieces do
        local part, limb = piece.part, piece.limb
        part.Transparency = limb.Transparency
        if piece.isChest then
            part.Color = limb.Color
            part.Size = piece.size * (limb.Size.Y / piece.limbSize.Y)
            part.LocalTransparencyModifier = dim
        elseif piece.glows then
            local glowing = limb.Material == Enum.Material.Neon
            if glowing ~= piece.glowing then
                piece.glowing = glowing
                part.Material = if glowing then Enum.Material.Neon else piece.material
                part.Color = if glowing then limb.Color else piece.white
                -- Textures would cover the glow.
                if piece.surface then
                    piece.surface.Parent = if glowing then nil else part
                end
            end
        end
    end
end

local function start()
    if started then
        return
    end
    started = true
    task.spawn(function()
        for name in ModelLayout.stalker do
            if not ModelLibrary.load("Stalker_" .. name, look(name)) then
                return
            end
        end
        ready = true
    end)
end

return table.freeze({ start = start, follow = follow })
