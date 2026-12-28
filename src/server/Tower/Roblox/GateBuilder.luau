--!strict
-- The way up after a player's first win on a floor. A stand-in look until ART-02 has one.
local Theme = require("../../Art/Theme")

local WIDTH, HEIGHT = 8, 11
-- How close the middle of a player has to come.
local REACH = 4

local function colorOf(rgb: Theme.Rgb): Color3
    return Color3.fromRGB(rgb.r, rgb.g, rgb.b)
end

local function addPart(gate: Model, name: string, size: Vector3, at: CFrame, color: Theme.Rgb, material: Enum.Material): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored = true
    -- Nothing here may stop a player or the camera.
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Size = size
    part.CFrame = at
    part.Color = colorOf(color)
    part.Material = material
    part.Parent = gate
    return part
end

-- `ground` is the middle of the threshold. The gate faces the entrance of the room.
local function create(ground: Vector3, nextFloor: number, parent: Instance): Model
    local gate = Instance.new("Model")
    gate.Name = "Gate"
    local at = CFrame.new(ground)
    for _, side in { -1, 1 } do
        local x = side * (WIDTH / 2 + 0.6)
        addPart(gate, "Post", Vector3.new(1.2, HEIGHT, 1.2), at * CFrame.new(x, HEIGHT / 2, 0), Theme.palette.obsidian, Enum.Material.Rock)
        addPart(gate, "Trim", Vector3.new(0.25, HEIGHT, 0.25), at * CFrame.new(x - side * 0.7, HEIGHT / 2, 0.5), Theme.palette.sanctuaryGold, Enum.Material.Metal)
    end
    addPart(gate, "Lintel", Vector3.new(WIDTH + 3.6, 1.2, 1.4), at * CFrame.new(0, HEIGHT + 0.6, 0), Theme.palette.obsidian, Enum.Material.Rock)
    addPart(gate, "Crown", Vector3.new(WIDTH + 1.2, 0.25, 1.5), at * CFrame.new(0, HEIGHT - 0.1, 0), Theme.palette.sanctuaryGold, Enum.Material.Metal)

    local veil = addPart(gate, "Veil", Vector3.new(WIDTH, HEIGHT, 0.2), at * CFrame.new(0, HEIGHT / 2, 0), Theme.palette.sanctuaryPurple, Enum.Material.Neon)
    veil.Transparency = 0.35
    local light = Instance.new("PointLight")
    light.Color = colorOf(Theme.palette.sanctuaryPurple)
    light.Range = 26
    light.Brightness = 2
    light.Parent = veil
    local motes = Instance.new("ParticleEmitter")
    motes.Color = ColorSequence.new(colorOf(Theme.palette.tellPeak), colorOf(Theme.palette.sanctuaryPurple))
    motes.LightEmission = 1
    motes.Size = NumberSequence.new(0.25, 0)
    motes.Lifetime = NumberRange.new(1.5, 2.5)
    motes.Speed = NumberRange.new(1, 2.5)
    motes.Rate = 14
    motes.EmissionDirection = Enum.NormalId.Top
    motes.Shape = Enum.ParticleEmitterShape.Box
    motes.Parent = veil

    local sign = Instance.new("BillboardGui")
    sign.Size = UDim2.fromOffset(240, 34)
    -- In the doorway: above it, the floor name on the screen would cover it.
    sign.StudsOffsetWorldSpace = Vector3.new(0, 1, 0)
    sign.AlwaysOnTop = true
    -- Across the longest room, and not from the next arena.
    sign.MaxDistance = 100
    sign.LightInfluence = 0
    local words = Instance.new("TextLabel")
    words.Size = UDim2.fromScale(1, 1)
    words.BackgroundTransparency = 1
    words.Font = Enum.Font.Merriweather
    words.TextSize = 20
    words.TextColor3 = colorOf(Theme.palette.tellPeak)
    words.TextStrokeTransparency = 0.4
    words.Text = `Step through to Floor {nextFloor}`
    words.Parent = sign
    sign.Parent = veil
    gate.Parent = parent
    return gate
end

return table.freeze({ create = create, reach = REACH })
