--!strict
-- HollowStalker body: server-owned Humanoid, readable tells, and ART-02 visual dressing.
-- TellShape geometry, pose welds, fade time and combat collision stay on the greybox contract.
local TweenService = game:GetService("TweenService")

local StalkerLook = require("../../Art/StalkerLook")
local Theme = require("../../Art/Theme")
local VfxPool = require("../../Art/VfxPool")
local StalkerPose = require("../StalkerPose")
local TellShape = require("../TellShape")

local ROOT_HEIGHT = 3
local FADE_SECONDS = Theme.deathFadeSeconds
local CHARCOAL = Color3.fromRGB(Theme.palette.stalkerBody.r, Theme.palette.stalkerBody.g, Theme.palette.stalkerBody.b)
local GOLD = Color3.fromRGB(Theme.palette.tellGold.r, Theme.palette.tellGold.g, Theme.palette.tellGold.b)
local OUTLINE = Color3.fromRGB(Theme.palette.tellOutline.r, Theme.palette.tellOutline.g, Theme.palette.tellOutline.b)
local CHEST_SIZE = Vector3.new(0.7, 0.7, 0.2)
local pools: { [Instance]: VfxPool.Pool } = {}
-- Both relative to the root.
local HIP_HEIGHT = -1
local SHOULDER = Vector3.new(1.45, 1.1, 0)
local ARM_LENGTH = 3
local LEG_LENGTH = 2
local LEG_OFFSET = 0.43

type Limb = { part: Part, weld: Weld }
export type StalkerBody = {
    model: Model,
    root: Part,
    humanoid: Humanoid,
    limbs: { [string]: Limb },
    markings: { BasePart },
}

local function addPart(model: Model, name: string, size: Vector3, offset: Vector3, color: Color3): Part
    local part = Instance.new("Part")
    part.Name = name
    part.Size = size
    part.Color = color
    part.TopSurface = Enum.SurfaceType.Smooth
    part.BottomSurface = Enum.SurfaceType.Smooth
    part.CanCollide = false
    part.Material = Enum.Material.Basalt
    part.CFrame = CFrame.new(offset)
    part.Parent = model
    return part
end

local function poolFor(parent: Instance): VfxPool.Pool
	local existing = pools[parent]
	if existing then
		return existing
	end
	local created = VfxPool.create(parent, Theme.budgets.arena.vfxPool)
	pools[parent] = created
	parent.Destroying:Connect(function()
		pools[parent] = nil
	end)
	return created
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
    addPart(model, "LeftArm", Vector3.new(0.7, 3, 0.7), Vector3.new(-1.45, -0.4, 0), CHARCOAL)
    addPart(model, "RightArm", Vector3.new(0.7, 3, 0.7), Vector3.new(1.45, -0.4, 0), CHARCOAL)
    addPart(model, "LeftLeg", Vector3.new(0.75, LEG_LENGTH, 0.9), Vector3.new(-LEG_OFFSET, -2, 0), CHARCOAL)
    addPart(model, "RightLeg", Vector3.new(0.75, LEG_LENGTH, 0.9), Vector3.new(LEG_OFFSET, -2, 0), CHARCOAL)
    local chest = addPart(model, "Chest", CHEST_SIZE, Vector3.new(0, 0.5, -0.5), GOLD)
    chest.Material = Enum.Material.Neon
    local limbs: { [string]: Limb } = {}
    for _, part in model:GetChildren() do
        if part:IsA("Part") then
            part.CollisionGroup = collisionGroup
            if part ~= root then
                part.Massless = true
                local weld = Instance.new("Weld")
                weld.Part0 = root
                weld.Part1 = part
                weld.C0 = part.CFrame
                weld.Parent = part
                limbs[part.Name] = { part = part, weld = weld }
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
    StalkerLook.apply(model, root, collisionGroup)
    StalkerLook.materialize(model)
    for _, child in model:GetChildren() do
        if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
            local target = child:GetAttribute("AscendFadeTarget")
            TweenService:Create(child, TweenInfo.new(0.35), { Transparency = if type(target) == "number" then target else 0 }):Play()
        end
    end
    StalkerLook.startIdle(model)
    poolFor(parent).playSpawnAsh(floorPosition)
    root:SetNetworkOwner(nil)
    return { model = model, root = root, humanoid = humanoid, limbs = limbs, markings = {} }
end

-- Where each part sits relative to the root.
local function getOffsets(pose: StalkerPose.Pose): { [string]: CFrame }
    local hip = CFrame.new(0, HIP_HEIGHT, 0)
    local upper = hip * CFrame.new(0, -pose.drop, 0) * CFrame.Angles(math.rad(pose.lean), 0, 0) * hip:Inverse()
    local function arm(side: number): CFrame
        return upper
            * CFrame.new(SHOULDER.X * side, SHOULDER.Y, 0)
            * CFrame.Angles(math.rad(pose.armRaise), 0, math.rad(pose.armSpread) * side)
            * CFrame.new(0, -ARM_LENGTH / 2, 0)
    end
    -- A spread leg reaches less far down, so its top sinks until the foot is back on the floor.
    local spread = math.rad(pose.legSpread)
    local legTop = HIP_HEIGHT - LEG_LENGTH * (1 - math.cos(spread))
    local function leg(side: number): CFrame
        return CFrame.new(LEG_OFFSET * side, legTop, 0)
            * CFrame.Angles(0, 0, spread * side)
            * CFrame.new(0, -LEG_LENGTH / 2, 0)
    end
    return {
        Torso = upper * CFrame.new(0, 0.2, 0),
        Head = upper * CFrame.new(0, 2.1, -0.2),
        Chest = upper * CFrame.new(0, 0.5, -0.5),
        LeftArm = arm(-1),
        RightArm = arm(1),
        LeftLeg = leg(-1),
        RightLeg = leg(1),
    }
end

local function pose(body: StalkerBody, poseId: StalkerPose.PoseId)
    local target = StalkerPose[poseId]
    local blend = TweenInfo.new(target.blend, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    for name, offset in getOffsets(target) do
        TweenService:Create(body.limbs[name].weld, blend, { C0 = offset }):Play()
    end
    for _, name in { "LeftArm", "RightArm" } do
        local arm = body.limbs[name].part
        arm.Color = if target.armsGlow then GOLD else CHARCOAL
        arm.Material = if target.armsGlow then Enum.Material.Neon else Enum.Material.Basalt
    end
    TweenService:Create(body.limbs.Chest.part, blend, {
        Color = CHARCOAL:Lerp(GOLD, target.chestGlow),
        Size = CHEST_SIZE * target.chestScale,
    }):Play()
end

local function clearMarkings(body: StalkerBody)
    for _, marking in body.markings do
        marking:Destroy()
    end
    table.clear(body.markings)
end

local function addStrip(body: StalkerBody, shape: TellShape.Strip)
    local cf = body.root.CFrame
        * CFrame.Angles(0, math.rad(shape.degrees), 0)
        * CFrame.new(0, 0.1 - ROOT_HEIGHT, -(shape.from + shape.to) / 2)
    -- Dark outline sits under the gold strip. TellShape width, reach and arc stay unchanged.
    local outline = Instance.new("Part")
    outline.Name = "TellOutline"
    outline.Anchored = true
    outline.CanCollide = false
    outline.CanQuery = false
    outline.CanTouch = false
    outline.CastShadow = false
    outline.Material = Enum.Material.SmoothPlastic
    outline.Color = OUTLINE
    outline.Transparency = 0.2
    outline.Size = Vector3.new(shape.width + 0.18, 0.08, shape.to - shape.from + 0.18)
    outline.CFrame = cf * CFrame.new(0, -0.02, 0)
    outline.Parent = body.model.Parent
    table.insert(body.markings, outline)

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
    strip.Size = Vector3.new(shape.width, 0.1, shape.to - shape.from)
    strip.CFrame = cf
    strip.Parent = body.model.Parent
    table.insert(body.markings, strip)
end

local function showTell(body: StalkerBody, tellId: string)
    -- Finish spawn fade before a tell so pose and arm glow stay readable.
    StalkerLook.finishMaterialize(body.model)
    clearMarkings(body)
    for _, shape in TellShape.strips(tellId) do
        addStrip(body, shape)
    end
end

local function remove(body: StalkerBody, died: boolean)
    clearMarkings(body)
    if not died then
        body.model:Destroy()
        return
    end
    local ash = Color3.fromRGB(Theme.palette.slateMid.r, Theme.palette.slateMid.g, Theme.palette.slateMid.b)
    for _, part in body.model:GetChildren() do
        if part:IsA("BasePart") then
            part.Anchored = true
            part.CanCollide = false
            part.CanQuery = false
            TweenService:Create(part, TweenInfo.new(FADE_SECONDS), { Transparency = 1, Color = ash }):Play()
        end
    end
    local aura = body.model:FindFirstChild("StalkerAura")
    if aura and aura:IsA("Highlight") then
        aura.Enabled = false
    end
    local parent = body.model.Parent
    if parent then
        poolFor(parent).playDeathAsh(body.root.Position)
    end
    task.delay(FADE_SECONDS, function()
        body.model:Destroy()
    end)
end

return table.freeze({ create = create, pose = pose, showTell = showTell, clearMarkings = clearMarkings, remove = remove })
