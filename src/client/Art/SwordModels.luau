--!strict
-- Builds the swords from SwordShapes. Only for show, like the armor: nothing collides, weighs or exists on the server.
local SwordShapes = require(script.Parent.SwordShapes)

local NAME = "ASCENDSword"
-- With the arm down the blade leans forward, so it points at the enemy when the arm comes up to strike.
local GRIP = CFrame.new(0, -0.1, 0) * CFrame.Angles(math.rad(-125), 0, 0)

type Built = { part: BasePart, at: CFrame }

local function build(swordId: string, parent: Instance): { Built }
    local shape, built = SwordShapes.shapes[swordId], {}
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

-- Puts the sword in the right hand. Nil, or a sword nobody knows, leaves the hand empty.
local function hold(character: Model, swordId: string?)
    drop(character)
    local r15, r6 = character:FindFirstChild("RightHand"), character:FindFirstChild("Right Arm")
    local hand = r15 or r6
    if not swordId or not SwordShapes.shapes[swordId] or not hand or not hand:IsA("BasePart") then
        return
    end
    local grip = if r15 then GRIP else CFrame.new(0, -0.95, 0) * GRIP
    local model = Instance.new("Model")
    model.Name = NAME
    for _, item in build(swordId, model) do
        local at = grip * item.at
        item.part.CFrame = hand.CFrame * at
        local weld = Instance.new("Weld")
        weld.Part0, weld.Part1, weld.C0 = hand, item.part, at
        weld.Parent = item.part
        item.part.Anchored = false
    end
    model.Parent = character
end

-- For a picture: stands upright with its middle in the origin.
local function show(parent: Instance, swordId: string)
    local middle = CFrame.new(0, -(SwordShapes.shapes[swordId].length - 0.7) / 2, 0)
    for _, item in build(swordId, parent) do
        item.part.CFrame = middle * item.at
    end
end

return table.freeze({ hold = hold, drop = drop, show = show })
