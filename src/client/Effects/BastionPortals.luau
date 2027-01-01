--!strict
-- The light in the two gates of the Bastion, on this screen only: two swirls that turn against each other, sparks that are
-- drawn in, and the name of the world on the plate over the gate. Purple is the campaign and red is Limitless (Joshua).
-- The frames around them are models (KitRooms). Everything turns by itself, without a script in every frame.
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Parent.UI.Slice0UITheme)

-- `plate` is the middle of the sign and `top` that of the opening, from the floor under the middle of the gate. `front` is
-- in shared/Bastion.
type Look = { swirl: number, deep: number, color: Color3, pale: Color3, dark: Color3, top: number, plate: Vector3 }
local LOOKS: { [string]: Look } = {
    Tower = {
        swirl = 137559528135485, deep = 73471628310444,
        color = Color3.fromRGB(148, 86, 230), pale = Color3.fromRGB(214, 184, 255), dark = Color3.fromRGB(22, 12, 38),
        top = 17.5, plate = Vector3.new(0, 19.8, 6.76),
    },
    Limitless = {
        swirl = 115042002159347, deep = 124065077942943,
        color = Color3.fromRGB(214, 42, 36), pale = Color3.fromRGB(255, 176, 140), dark = Color3.fromRGB(34, 8, 10),
        top = 14, plate = Vector3.new(0, 15.8, 9.76),
    },
}
-- The artist's numbers (assets/blender/lobby_c/portal_fx.json), for a computer and for a phone.
local HIGH = { rate = 8, mist = 3, brightness = 1.6, range = 20 }
local LOW = { rate = 3, mist = 0, brightness = 0.8, range = 14 }
-- As wide as the gate itself, whose walls hide the corners.
local WIDE, FOOT = 10, 0.1
-- Seconds for a turn. The one in the back goes the other way.
local TURN, TURN_DEEP, PULSE = 16, 26, 2.4
local GLINT, SMOKE = "rbxasset://textures/particles/sparkles_main.dds", "rbxasset://textures/particles/smoke_main.dds"
local PIXELS = 24

local function addPart(name: string, size: Vector3, at: CFrame, parent: Instance): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
    part.Size, part.CFrame = size, at
    part.Transparency = 1
    part.Parent = parent
    return part
end

-- A picture that turns inside the opening. It is larger than the opening, so its own edge is never seen.
local function addSwirl(part: Part, picture: number, clear: number, seconds: number, scale: number)
    local gui = Instance.new("SurfaceGui")
    gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Back, 0, 1.6
    gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, PIXELS
    gui.ClipsDescendants, gui.MaxDistance = true, 220
    gui.Parent = part
    local image = Instance.new("ImageLabel")
    image.Name = "Swirl"
    image.BackgroundTransparency, image.ImageTransparency = 1, clear
    image.Image = `rbxassetid://{picture}`
    image.AnchorPoint, image.Position = Vector2.one / 2, UDim2.fromScale(0.5, 0.5)
    local side = math.max(part.Size.X, part.Size.Y) * scale * PIXELS
    image.Size = UDim2.fromOffset(side, side)
    image.Parent = gui
    if not Theme.reducedMotionEnabled() then
        TweenService:Create(image, TweenInfo.new(math.abs(seconds), Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1), { Rotation = 360 * math.sign(seconds) }):Play()
    end
end

local function addSign(text: string, at: CFrame, look: Look, parent: Instance)
    local plate = addPart("Sign", Vector3.new(8.2, 1.9, 0.05), at * CFrame.new(look.plate), parent)
    local gui = Instance.new("SurfaceGui")
    gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Back, 0, 1.3
    gui.SizingMode, gui.PixelsPerStud = Enum.SurfaceGuiSizingMode.PixelsPerStud, 50
    gui.MaxDistance = 220
    gui.Parent = plate
    local label = Instance.new("TextLabel")
    label.Text = text
    Theme.styleLabel(label, 58, "ivory", true)
    label.TextScaled = true
    label.TextColor3 = look.pale
    label.TextXAlignment, label.TextYAlignment = Enum.TextXAlignment.Center, Enum.TextYAlignment.Center
    label.Size = UDim2.fromScale(1, 1)
    label.Parent = gui
end

-- `at` is the floor in the middle of the gate, looking north, and `front` how far before it the light stands.
local function make(world: string, text: string, at: CFrame, front: number, parent: Instance)
    local look = LOOKS[world]
    local power = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then LOW else HIGH
    local reduced = Theme.reducedMotionEnabled()
    local high = look.top - FOOT
    local function sheet(name: string, before: number): Part
        return addPart(name, Vector3.new(WIDE, high, 0.05), at * CFrame.new(0, FOOT + high / 2, before), parent)
    end
    local back = sheet("PortalBack", front - 1.2)
    back.Transparency, back.Color, back.Material = 0, look.dark, Enum.Material.SmoothPlastic
    addSwirl(sheet("PortalDeep", front - 0.7), look.deep, 0.15, -TURN_DEEP, 1.7)
    local veil = sheet("Portal" .. world, front - 0.05)
    addSwirl(veil, look.swirl, 0.1, TURN, 1.35)
    addSign(text, at, look, parent)

    local light = Instance.new("PointLight")
    light.Color, light.Range, light.Brightness = look.color, power.range, power.brightness
    light.Parent = addPart("PortalLight", Vector3.one, at * CFrame.new(0, 5, front + 2), parent)
    if not reduced then
        TweenService:Create(light, TweenInfo.new(PULSE, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Brightness = power.brightness * 1.5 }):Play()
        -- Sparks from the terrace into the light.
        local mouth = addPart("PortalMouth", Vector3.new(WIDE - 1, high - 2, 0.2), at * CFrame.new(0, FOOT + high / 2, front + 5), parent)
        local pull = Instance.new("ParticleEmitter")
        pull.Texture, pull.Color = GLINT, ColorSequence.new(look.pale, look.color)
        pull.LightEmission, pull.LightInfluence, pull.Brightness, pull.Rate = 0.8, 0, 2, power.rate
        pull.Shape, pull.EmissionDirection = Enum.ParticleEmitterShape.Box, Enum.NormalId.Front
        pull.Speed, pull.Lifetime = NumberRange.new(3, 4.5), NumberRange.new(1.1, 1.4)
        pull.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0.08) })
        pull.Parent = mouth
        if power.mist > 0 then
            local mist = Instance.new("ParticleEmitter")
            mist.Texture, mist.Color = SMOKE, ColorSequence.new(look.color)
            mist.LightEmission, mist.LightInfluence, mist.Rate = 0.5, 0, power.mist
            mist.EmissionDirection, mist.Speed, mist.Lifetime = Enum.NormalId.Back, NumberRange.new(0.5, 1.2), NumberRange.new(2.5, 4)
            mist.Size = NumberSequence.new(1.6, 3.6)
            mist.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.8), NumberSequenceKeypoint.new(1, 1) })
            mist.Rotation, mist.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-12, 12)
            mist.Parent = addPart("PortalGround", Vector3.new(WIDE - 1, 0.2, 2), at * CFrame.new(0, 0.5, front + 1), parent)
        end
    end
end

return table.freeze({ make = make, looks = LOOKS })
