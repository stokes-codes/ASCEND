--!strict
-- The way up after a player's first win on a floor. Gemini's gate (ART-08) from plain blocks, with its effects.
local Theme = require("../../Art/Theme")
local GateLayout = require("../GateLayout")

-- How close the middle of a player has to come.
local REACH = 4
-- Textures every Roblox client has.
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local function colorOf(rgb: Theme.Rgb): Color3
    return Color3.fromRGB(rgb.r, rgb.g, rgb.b)
end

local PURPLE = colorOf(Theme.palette.sanctuaryPurple)
-- The threshold light of ART-08, #C3A2F0.
local PALE = Color3.fromRGB(195, 162, 240)

type Look = { color: Color3, material: Enum.Material }
local looks: { [string]: Look } = {
    GatePlinth = { color = Color3.fromRGB(107, 101, 112), material = Enum.Material.Slate },
    GateArch = { color = colorOf(Theme.palette.arenaFloor), material = Enum.Material.Slate },
    GateIronFrame = { color = Color3.fromRGB(46, 43, 51), material = Enum.Material.Metal },
    GateSconces = { color = Color3.fromRGB(46, 43, 51), material = Enum.Material.Metal },
    GateSealGlow = { color = PALE, material = Enum.Material.Neon },
}

local function setUp(part: BasePart, gate: Model, name: string, size: Vector3, at: CFrame, look: Look)
    part.Name = name
    part.Anchored = true
    -- Nothing here may stop a player or the camera.
    part.CanCollide = false
    part.CanQuery = false
    part.CanTouch = false
    part.CastShadow = false
    part.Size = size
    part.CFrame = at
    part.Color = look.color
    part.Material = look.material
    part.Parent = gate
end

local function addPart(gate: Model, name: string, size: Vector3, at: CFrame, look: Look): Part
    local part = Instance.new("Part")
    part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
    setUp(part, gate, name, size, at, look)
    return part
end

local function addEmitter(host: BasePart, name: string, texture: string, color: ColorSequence): ParticleEmitter
    local emitter = Instance.new("ParticleEmitter")
    emitter.Name = name
    emitter.Texture = texture
    emitter.Color = color
    emitter.LightEmission = 1
    emitter.LightInfluence = 0
    emitter.Parent = host
    return emitter
end

local function addVeil(gate: Model, at: CFrame): Part
    local shape = GateLayout.veil
    -- Deeper than the lamp, so the sparks stand out against it.
    local look = { color = colorOf(Theme.palette.violetAccent), material = Enum.Material.Neon }
    local veil = addPart(gate, "Veil", Vector3.new(shape.width, shape.shoulder, 0.1), at * CFrame.new(0, shape.shoulder / 2, 0), look)
    veil.Transparency = 0.35
    local rise = shape.peak - shape.shoulder
    for _, side in { -1, 1 } do
        local point = Instance.new("WedgePart")
        -- The high end of a wedge is its back, turned to the middle of the arch.
        setUp(point, gate, "VeilPoint", Vector3.new(0.1, rise, shape.width / 2),
            at * CFrame.new(side * shape.width / 4, shape.shoulder + rise / 2, 0) * CFrame.Angles(0, -side * math.pi / 2, 0), look)
        point.Transparency = 0.35
    end
    return veil
end

-- Light that is alive: dust in the doorway, sparks drawn into it, mist over the threshold and two torches.
local function addEffects(gate: Model, veil: Part, at: CFrame)
    local options = Theme.getOptions()
    for _, spot in GateLayout.flames do
        local cup = addPart(gate, "Torch", Vector3.new(0.45, 0.1, 0.45), at * CFrame.new(spot[1], spot[2], spot[3]), looks.GateSealGlow)
        cup.Transparency = 1
        local flame = addEmitter(cup, "Flame", SMOKE, ColorSequence.new(PALE, PURPLE))
        flame.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.25, 1.1), NumberSequenceKeypoint.new(1, 0.05),
        })
        flame.Transparency = NumberSequence.new(0.25, 0.9)
        flame.Brightness = 3
        flame.Lifetime = NumberRange.new(0.4, 0.7)
        flame.Speed = NumberRange.new(2.2, 3.4)
        flame.SpreadAngle = Vector2.new(8, 8)
        flame.Rotation = NumberRange.new(0, 360)
        flame.RotSpeed = NumberRange.new(-90, 90)
        flame.Rate = 26
    end
    if options.reducedEffects or options.mobileSafe then
        return
    end

    local dust = addEmitter(veil, "Dust", SPARK, ColorSequence.new(colorOf(Theme.palette.tellPeak), PALE))
    dust.Size = NumberSequence.new(0.42, 0)
    dust.Brightness = 2
    dust.Lifetime = NumberRange.new(1.5, 2.8)
    dust.Speed = NumberRange.new(0.8, 2.2)
    dust.EmissionDirection = Enum.NormalId.Top
    dust.SpreadAngle = Vector2.new(20, 20)
    dust.Shape = Enum.ParticleEmitterShape.Box
    dust.Rate = 34

    -- A ball around the doorway: its sparks fly to the middle.
    local ball = addPart(gate, "PullArea", Vector3.new(11, 11, 11), at * CFrame.new(0, 5.5, 0), looks.GateSealGlow)
    ball.Transparency = 1
    local pull = addEmitter(ball, "Pull", SPARK, ColorSequence.new(PALE, Color3.new(1, 1, 1)))
    pull.Shape = Enum.ParticleEmitterShape.Sphere
    pull.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
    pull.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
    pull.Size = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, 0.6), NumberSequenceKeypoint.new(1, 0.15),
    })
    pull.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.1), NumberSequenceKeypoint.new(1, 0.4),
    })
    pull.Lifetime = NumberRange.new(1, 1.4)
    pull.Speed = NumberRange.new(3.2, 4)
    pull.Brightness = 2
    pull.Rate = 55

    local floor = addPart(gate, "MistArea", Vector3.new(9, 0.2, 4), at * CFrame.new(0, 0.5, 1), looks.GateSealGlow)
    floor.Transparency = 1
    local mist = addEmitter(floor, "Mist", SMOKE, ColorSequence.new(PALE, PURPLE))
    mist.LightEmission = 0.5
    mist.EmissionDirection = Enum.NormalId.Back
    mist.Size = NumberSequence.new(1.6, 3.6)
    mist.Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1),
    })
    mist.Lifetime = NumberRange.new(2.5, 4)
    mist.Speed = NumberRange.new(0.5, 1.2)
    mist.SpreadAngle = Vector2.new(35, 5)
    mist.Rotation = NumberRange.new(0, 360)
    mist.RotSpeed = NumberRange.new(-12, 12)
    mist.Rate = 9
end

-- `ground` is the middle of the threshold. The gate faces the entrance of the room.
local function create(ground: Vector3, nextFloor: number, parent: Instance): Model
    local gate = Instance.new("Model")
    gate.Name = "Gate"
    local at = CFrame.new(ground)
    for name, blocks in GateLayout.stone do
        for _, block in blocks do
            addPart(gate, name, Vector3.new(block[4], block[5], block[6]),
                at * CFrame.new(block[1], block[2], block[3]) * CFrame.Angles(0, 0, block[7]), looks[name])
        end
    end

    local veil = addVeil(gate, at)
    local light = Instance.new("PointLight")
    light.Color = PURPLE
    light.Range = 26
    light.Brightness = 2
    light.Parent = veil
    addEffects(gate, veil, at)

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
