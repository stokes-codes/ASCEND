--!strict
-- Greybox HollowStalker: a server-owned Humanoid with placeholder parts and floor markings for its tells.
local TweenService = game:GetService("TweenService")

local Tuning = require("../Tuning").HollowStalker

local ROOT_HEIGHT = 3
local FADE_SECONDS = 0.4
local CHARCOAL = Color3.fromRGB(45, 43, 48)
local GOLD = Color3.fromRGB(235, 200, 110)

export type StalkerBody = { model: Model, root: Part, humanoid: Humanoid, markings: { BasePart } }

local function addPart(model: Model, name: string, size: Vector3, offset: Vector3, color: Color3): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Color = color
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.CanCollide = false
    part.CFrame = CFrame.new(offset)
    part.Parent = model
    return part
end

local function create(enemyId: string, archetypeId: string, floorPosition: Vector3, collisionGroup: string, parent: Instance): StalkerBody
    local model = Instance.new("Model")
    model.Name = archetypeId
    model:SetAttribute("EnemyId", enemyId)
    model:SetAttribute("ArchetypeId", archetypeId)

    local root = addPart(model, "HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, CHARCOAL)
    root.Transparency = 1
    root.CanCollide = true
    addPart(model, "Torso", Vector3.new(2, 2.4, 1), Vector3.new(0, 0.2, 0), CHARCOAL)
    addPart(model, "Head", Vector3.new(1.1, 1.2, 1.1), Vector3.new(0, 2.1, -0.2), CHARCOAL)
    addPart(model, "LeftArm", Vector3.new(0.7, 3, 0.7), Vector3.new(-1.45, -0.2, 0), CHARCOAL)
    addPart(model, "RightArm", Vector3.new(0.7, 3, 0.7), Vector3.new(1.45, -0.2, 0), CHARCOAL)
    addPart(model, "Legs", Vector3.new(1.6, 2, 0.9), Vector3.new(0, -2, 0), CHARCOAL)
    addPart(model, "Chest", Vector3.new(0.7, 0.7, 0.2), Vector3.new(0, 0.5, -0.5), GOLD).Material = Enum.Material.Neon
    for _, part in model:GetChildren() do
        if part:IsA("BasePart") then
            part.CollisionGroup = collisionGroup
            if part ~= root then
                part.Massless = true
                local weld = Instance.new("WeldConstraint")
                weld.Part0 = root
                weld.Part1 = part
                weld.Parent = part
            end
        end
    end

    local humanoid = Instance.new("Humanoid")
    humanoid.RigType = Enum.HumanoidRigType.R15
    humanoid.HipHeight = ROOT_HEIGHT - root.Size.Y / 2
    humanoid.RequiresNeck = false
    humanoid.BreakJointsOnDeath = false
    humanoid.WalkSpeed = 0
    humanoid.AutoRotate = false
    humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
    for _, state in { "Climbing", "FallingDown", "Jumping", "Ragdoll", "Seated" } do
        humanoid:SetStateEnabled((Enum.HumanoidStateType :: any)[state], false)
    end
    humanoid.Parent = model

    model.PrimaryPart = root
    model:PivotTo(CFrame.new(floorPosition + Vector3.yAxis * ROOT_HEIGHT))
    model.Parent = parent
    root:SetNetworkOwner(nil)
    return { model = model, root = root, humanoid = humanoid, markings = {} }
end

local function clearMarkings(body: StalkerBody)
    for _, marking in body.markings do
        marking:Destroy()
    end
    table.clear(body.markings)
end

-- A flat strip starting under the Stalker and pointing `degrees` away from where it faces.
local function addStrip(body: StalkerBody, degrees: number, length: number, width: number)
    local strip = Instance.new("Part")
    strip.Name = "Tell"
    strip.Anchored = true
    strip.CanCollide = false
    strip.CanQuery = false
    strip.CanTouch = false
    strip.CastShadow = false
    strip.Material = Enum.Material.Neon
    strip.Color = GOLD
    strip.Transparency = 0.45
    strip.Size = Vector3.new(width, 0.1, length)
    strip.CFrame = body.root.CFrame
        * CFrame.Angles(0, math.rad(degrees), 0)
        * CFrame.new(0, 0.1 - ROOT_HEIGHT, -length / 2)
    strip.Parent = body.model.Parent
    table.insert(body.markings, strip)
end

-- The shapes match the real hit areas, so what the player sees is what hits.
local function showTell(body: StalkerBody, tellId: string)
    clearMarkings(body)
    if tellId == "StalkerSwipe" then
        local swipe = Tuning.Swipe
        for _, side in { -0.5, -0.25, 0, 0.25, 0.5 } do
            addStrip(body, side * swipe.arcDegrees, swipe.reach, 0.5)
        end
    elseif tellId == "StalkerLunge" then
        addStrip(body, 0, Tuning.Lunge.distance, Tuning.Lunge.hitRadius * 2)
    end
end

local function remove(body: StalkerBody, died: boolean)
    clearMarkings(body)
    if not died then
        body.model:Destroy()
        return
    end
    for _, part in body.model:GetChildren() do
        if part:IsA("BasePart") then
            part.Anchored = true
            part.CanCollide = false
            part.CanQuery = false
            TweenService:Create(part, TweenInfo.new(FADE_SECONDS), { Transparency = 1 }):Play()
        end
    end
    task.delay(FADE_SECONDS, function()
        body.model:Destroy()
    end)
end

return table.freeze({ create = create, showTell = showTell, clearMarkings = clearMarkings, remove = remove })
