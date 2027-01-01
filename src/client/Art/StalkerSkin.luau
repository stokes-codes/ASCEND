--!strict
-- Puts the uploaded enemy models over the server's body parts, on this screen only. The server's parts keep their
-- size, place and timing. They are hidden, and each model piece copies the glow, size and fade of the part under it.
local Workspace = game:GetService("Workspace")

local ModelLayout = require(script.Parent.ModelLayout)
local ModelLibrary = require(script.Parent.ModelLibrary)
local ModelQueue = require(script.Parent.ModelQueue)

type Piece = {
    part: MeshPart, limb: BasePart, glows: boolean, isChest: boolean, size: Vector3,
    surface: SurfaceAppearance?, white: Color3, material: Enum.Material, glowing: boolean,
}
type Skin = { pieces: { Piece }, hidden: { BasePart }, chestHeight: number }

local skins: { [Model]: Skin } = {}
-- All pieces of an enemy load at once, and this many enemies next to each other.
local AT_ONCE = 2
local TOWER_TIMEOUT = 20
local queue = ModelQueue.new()
local busy = 0
local started = false

-- Yields. True when every piece is here.
local function loadPieces(enemy: ModelLayout.Enemy): boolean
    local left, whole = 0, true
    for piece in enemy.pieces do
        left += 1
        task.spawn(function()
            local ok, loaded = pcall(ModelLibrary.load, enemy.prefix .. piece, enemy.looks[piece] or enemy.look)
            whole = whole and ok and loaded
            left -= 1
        end)
    end
    while left > 0 do
        task.wait()
    end
    return whole
end

-- Yields until nobody waits any more.
local function work()
    local name = queue.take()
    while name do
        -- Nil for an enemy that has no model yet and stays as the server built it.
        local enemy: ModelLayout.Enemy? = ModelLayout.enemies[name]
        queue.done(name, enemy ~= nil and loadPieces(enemy))
        name = queue.take()
    end
    busy -= 1
end

local function hire()
    for _ = busy + 1, AT_ONCE do
        busy += 1
        task.spawn(work)
    end
end

-- `foes` is what the server says about a floor and the next ones: names in the order they come, with commas.
local function expect(foes: any)
    if type(foes) == "string" then
        queue.want(string.split(foes, ","))
        hire()
    end
end

-- Nil until every part the pieces hang on has arrived from the server.
local function dress(model: Model, enemy: ModelLayout.Enemy): Skin?
    for _, layout in enemy.pieces do
        if not model:FindFirstChild(layout.limb) then
            return nil
        end
    end
    local pieces: { Piece } = {}
    for name, layout in enemy.pieces do
        local limb = model:FindFirstChild(layout.limb) :: BasePart
        local part = ModelLibrary.copy(enemy.prefix .. name, enemy.looks[name] or enemy.look)
        local weld = Instance.new("Weld")
        weld.Part0 = limb
        weld.Part1 = part
        weld.C0 = CFrame.new(layout.offset[1], layout.offset[2], layout.offset[3])
        weld.Parent = part
        part.CFrame = limb.CFrame * weld.C0
        part.Parent = limb
        table.insert(pieces, {
            part = part, limb = limb, glows = layout.glows, isChest = name == "Chest", size = part.Size,
            surface = part:FindFirstChildOfClass("SurfaceAppearance"),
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
    local skin = { pieces = pieces, hidden = hidden, chestHeight = enemy.chestHeight }
    skins[model] = skin
    model.Destroying:Once(function()
        skins[model] = nil
    end)
    return skin
end

-- Called every frame, after the limbs were moved. `dim` is how far the chest has gone out, from 0 to 1.
local function follow(model: Model, dim: number)
    if not queue.isReady(model.Name) then
        if queue.need(model.Name) then
            hire()
        end
        return
    end
    local skin = skins[model] or dress(model, ModelLayout.enemies[model.Name])
    if not skin then
        return
    end
    for _, part in skin.hidden do
        part.LocalTransparencyModifier = 1
    end
    for _, piece in skin.pieces do
        local part, limb = piece.part, piece.limb
        part.Transparency = limb.Transparency
        if piece.isChest then
            part.Color = limb.Color
            part.Size = piece.size * (limb.Size.Y / skin.chestHeight)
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
        local tower = Workspace:WaitForChild("Tower", TOWER_TIMEOUT)
        expect(tower and tower:GetAttribute("Foes"))
    end)
end

return table.freeze({ start = start, follow = follow, expect = expect })
