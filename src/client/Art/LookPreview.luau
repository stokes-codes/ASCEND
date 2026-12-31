--!strict
-- A small picture of a look for its card in the shop: the real model on a dark figure, or a blade on its own. Auras and
-- trails have no model, so a few lights show their colors. Nothing here moves, so a picture is drawn only once.
local ArmorSlots = require(script.Parent.ArmorSlots)
local GearModels = require(script.Parent.GearModels)
local KitLibrary = require(script.Parent.KitLibrary)
local SwordModels = require(script.Parent.SwordModels)

export type Look = { slot: string, main: { number }, core: { number }, model: string? }
type View = { eye: Vector3, target: Vector3, roll: number? }

-- The figure looks along -Z. A cape is seen from behind, a trail from the side.
local VIEWS: { [string]: View } = {
    Cape = { eye = Vector3.new(4.2, 2.4, 9), target = Vector3.new(0, -0.5, 0) },
    Halo = { eye = Vector3.new(-1.8, 2.9, -7.6), target = Vector3.new(0, 1.9, 0) },
    Armor = { eye = Vector3.new(-3.4, 1.6, -9.6), target = Vector3.new(0, -0.6, 0) },
    Aura = { eye = Vector3.new(-3.4, 1.6, -10.4), target = Vector3.new(0, -0.7, 0) },
    Trail = { eye = Vector3.new(-10.5, 1.6, 0.8), target = Vector3.new(0, -0.7, 1.9) },
}
local TURN = CFrame.Angles(0, math.pi, 0)
local MOTES, STREAKS = 26, 26

local LENGTH = 5.2

local function rgb(color: { number }): Color3
    return Color3.fromRGB(color[1], color[2], color[3])
end

local function light(parent: Instance, size: Vector3, at: CFrame, color: Color3, transparency: number)
    local part = Instance.new("Part")
    part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
    part.Size, part.CFrame, part.Color, part.Transparency, part.Material = size, at, color, transparency, Enum.Material.Neon
    part.Parent = parent
end

-- Places a model as Effects/Cosmetics does on a player. False when it did not load.
local function wear(figure: Model, asset: string, at: CFrame, scale: Vector3): boolean
    if not KitLibrary.load(asset) then
        return false
    end
    for _, part in KitLibrary.place(asset, CFrame.identity, figure, scale) do
        part.CFrame = at * TURN * part.CFrame
    end
    return true
end

local DRAW: { [string]: (world: Instance, look: Look) -> boolean } = {
    Cape = function(world, look)
        local figure = GearModels.mannequin(world)
        local torso = figure:FindFirstChild("UpperTorso") :: BasePart
        local slot = ArmorSlots.of("Back_", true) :: ArmorSlots.Slot
        local scale = Vector3.new(ArmorSlots.scale(slot, torso.Size.X, torso.Size.Y, torso.Size.Z))
        return look.model ~= nil and wear(figure, look.model, torso.CFrame * CFrame.new(0, slot.at[2] * scale.Y, 0), scale)
    end,
    Halo = function(world, look)
        local figure = GearModels.mannequin(world)
        local head = figure:FindFirstChild("Head") :: BasePart
        return look.model ~= nil and wear(figure, look.model, head.CFrame * CFrame.new(0, head.Size.Y / 2, 0.4), Vector3.one)
    end,
    Armor = function(world, look)
        if not look.model or not KitLibrary.load(look.model) then
            return false
        end
        GearModels.dressFigure(GearModels.mannequin(world), look.model)
        return true
    end,
    Sword = function(world, look)
        if not look.model or not KitLibrary.load(look.model) then
            return false
        end
        SwordModels.show(world, look.model)
        return true
    end,
    Aura = function(world, look)
        GearModels.mannequin(world)
        local main, core = rgb(look.main), rgb(look.core)
        for index = 1, MOTES do
            -- Around the figure, smaller and fainter the higher it is.
            local height = (index * 0.7549) % 1
            local turn = (index * 0.5698) % 1 * 2 * math.pi
            local size = 0.3 - 0.2 * height
            light(world, Vector3.one * size, CFrame.new(math.cos(turn) * 2.5, -3.4 + 6 * height, math.sin(turn) * 1.9)
                * CFrame.Angles(turn, turn, 0), core:Lerp(main, height), 0.05 + 0.5 * height)
        end
        return true
    end,
    Trail = function(world, look)
        GearModels.mannequin(world)
        local main, core = rgb(look.main), rgb(look.core)
        for index = 1, STREAKS do
            local far = (index - 1) / STREAKS
            light(world, Vector3.new(0.1, 1.5 * (1 - far) ^ 0.7, LENGTH / STREAKS), CFrame.new(0, 0.25 * math.sin(far * 5), 0.6 + LENGTH * far),
                core:Lerp(main, far), 0.1 + 0.8 * far)
        end
        return true
    end,
}

-- Yields while the model loads. False leaves the card as it was.
local function show(look: Look, parent: GuiObject): boolean
    local draw = DRAW[look.slot]
    local picture = Instance.new("ViewportFrame")
    picture.Name = "Model"
    picture.BackgroundTransparency, picture.BorderSizePixel, picture.Size = 1, 0, UDim2.fromScale(1, 1)
    picture.Ambient, picture.LightColor = Color3.fromRGB(150, 140, 176), Color3.fromRGB(255, 246, 236)
    -- From behind the camera, whichever side that is.
    local view: View = VIEWS[look.slot] or { eye = Vector3.new(-4, 0.4, -4), target = Vector3.zero, roll = 40 }
    if look.slot == "Sword" and look.model then
        local far = math.max(SwordModels.length(look.model), 2) * 1.75
        view = { eye = Vector3.new(-0.94, 0.1, -0.34) * far, target = Vector3.zero, roll = 40 }
    end
    picture.LightDirection = (view.target - view.eye).Unit + Vector3.new(0.35, -0.6, 0)
    local world = Instance.new("WorldModel")
    world.Parent = picture
    local camera = Instance.new("Camera")
    camera.FieldOfView = 34
    camera.CFrame = CFrame.lookAt(view.eye, view.target) * CFrame.Angles(0, 0, math.rad(view.roll or 0))
    camera.Parent = picture
    picture.CurrentCamera = camera
    if not draw or not draw(world, look) then
        picture:Destroy()
        return false
    end
    picture.Parent = parent
    return true
end

return table.freeze({ show = show })
