--!strict
-- Puts a weapon in the hand: one of Gemini's models, or for the first five swords the boxes from SwordShapes. Only for show,
-- like the armor: nothing collides, weighs or exists on the server.
local KitIndex = require(script.Parent.KitIndex)
local KitLibrary = require(script.Parent.KitLibrary)
local SwordShapes = require(script.Parent.SwordShapes)

local NAME = "ASCENDSword"
-- With the arm down the blade leans forward, so it points at the enemy when the arm comes up to strike.
local GRIP = CFrame.new(0, -0.1, 0) * CFrame.Angles(math.rad(-125), 0, 0)
-- The artist drew the flat of the blade towards Z. In the hand the edge looks forward.
local EDGE = CFrame.Angles(0, math.rad(90), 0)

type Built = { part: BasePart, at: CFrame }

-- On the character, like the armor in GearModels: the weapon it carries, and the look from the shop that covers it.
local CARRIED, SKIN = "ShownSword", "ShownSwordLook"

local function shownOn(character: Model): string?
    return (character:GetAttribute(SKIN) or character:GetAttribute(CARRIED)) :: any
end

local function build(swordId: string, parent: Instance): { Built }
    local built: { Built } = {}
    if KitIndex.find(swordId) then
        for _, part in KitLibrary.place(swordId, EDGE, parent) do
            table.insert(built, { part = part :: BasePart, at = part.CFrame })
        end
        return built
    end
    local shape = SwordShapes.shapes[swordId]
    for _, box in shape.boxes do
        local paint = shape.paints[box[7]]
        local part = Instance.new("Part")
        part.Name = "Sword"
        part.Size = Vector3.new(box[4], box[5], box[6])
        part.Color = Color3.fromRGB(paint.r, paint.g, paint.b)
        part.Material = (Enum.Material :: any)[paint.material]
        part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
        part.Massless, part.CastShadow = true, false
        part.Anchored = true
        part.Parent = parent
        table.insert(built, { part = part :: BasePart, at = CFrame.new(box[1], box[2], box[3]) * CFrame.Angles(math.rad(box[8] or 0), 0, 0) })
    end
    return built
end

local function drop(character: Instance)
    local old = character:FindFirstChild(NAME)
    if old then
        old:Destroy()
    end
end

local function draw(character: Model)
    drop(character)
    local shown = shownOn(character)
    local r15, r6 = character:FindFirstChild("RightHand"), character:FindFirstChild("Right Arm")
    local hand = r15 or r6
    if not shown or not hand or not hand:IsA("BasePart") then
        return
    elseif KitIndex.find(shown) and not KitLibrary.isReady(shown) then
        task.spawn(function()
            if KitLibrary.load(shown) and shownOn(character) == shown and character.Parent then
                draw(character)
            end
        end)
        return
    end
    local grip = if r15 then GRIP else CFrame.new(0, -0.95, 0) * GRIP
    local model = Instance.new("Model")
    model.Name = NAME
    for _, item in build(shown, model) do
        local at = grip * item.at
        item.part.CFrame = hand.CFrame * at
        local weld = Instance.new("Weld")
        weld.Part0, weld.Part1, weld.C0 = hand, item.part, at
        weld.Parent = item.part
        item.part.Anchored = false
    end
    model.Parent = character
end

-- Puts the weapon in the right hand. Nil, or one nobody knows, leaves the hand empty.
local function hold(character: Model, swordId: string?)
    character:SetAttribute(CARRIED, if swordId and (SwordShapes.shapes[swordId] or KitIndex.find(swordId)) then swordId else nil)
    draw(character)
end

-- A look from the shop covers every weapon, also the empty hand. Nil shows the real one again.
local function skin(character: Model, asset: string?)
    if character:GetAttribute(SKIN) ~= asset then
        character:SetAttribute(SKIN, asset)
        draw(character)
    end
end

-- From the hand to the tip.
local function length(swordId: string): number
    local found = KitIndex.find(swordId)
    if not found then
        return SwordShapes.shapes[swordId].length
    end
    local top = 0
    for _, piece in found.pieces do
        top = math.max(top, piece.at[2] + piece.size[2] / 2)
    end
    return top
end

-- For a picture: stands upright with its middle in the origin. Yields while a model is loading.
local function show(parent: Instance, swordId: string)
    if KitIndex.find(swordId) and not KitLibrary.load(swordId) then
        return
    end
    local middle = CFrame.new(0, -(length(swordId) - 0.7) / 2, 0)
    for _, item in build(swordId, parent) do
        item.part.CFrame = middle * item.at
    end
end

return table.freeze({ hold = hold, skin = skin, drop = drop, show = show, length = length })
