--!strict
-- The body of every enemy, built from its BodyPlan: server-owned Humanoid, readable tells, and visual dressing.
-- TellShape geometry, pose welds, fade time and combat collision stay on the greybox contract.
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local StalkerLook = require("../../Art/StalkerLook")
local Theme = require("../../Art/Theme")
local VfxPool = require("../../Art/VfxPool")
local BodyPlans = require("../BodyPlans")
local StalkerPose = require("../StalkerPose")
local TellParts = require("./TellParts")
local TellShape = require("../TellShape")

local FADE_SECONDS = Theme.deathFadeSeconds
local OUTLINE = Color3.fromRGB(Theme.palette.tellOutline.r, Theme.palette.tellOutline.g, Theme.palette.tellOutline.b)
local pools: { [Instance]: VfxPool.Pool } = {}

type Limb = { part: Part, weld: Weld }
export type StalkerBody = {
    model: Model,
    root: Part,
    humanoid: Humanoid,
    plan: BodyPlans.Plan,
    limbs: { [string]: Limb },
    -- Pieces that a tell can light, with their look at rest.
    lights: { [string]: { part: Part, color: Color3, material: Enum.Material } },
    seal: Highlight?,
    markings: { BasePart },
}

local function vector(p: { number }): Vector3
    return Vector3.new(p[1], p[2], p[3])
end

local function rgb(p: { number }): Color3
    return Color3.fromRGB(p[1], p[2], p[3])
end

local function material(name: string): Enum.Material
    return (Enum.Material :: any)[name]
end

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

-- Hangs on the limb, so the player's screen can move both together. LookLimb is for its fall.
local function addDecor(model: Model, limb: Part, root: Part, piece: BodyPlans.Decor, collisionGroup: string): Part
    local part = addPart(model, piece.name, vector(piece.size), Vector3.zero, rgb(piece.color))
    local turn = piece.turn or { 0, 0, 0 }
    part.Material = material(piece.material)
    part.CollisionGroup = collisionGroup
    part.CanQuery = false
    part.CanTouch = false
    part.Massless = true
    part.CFrame = root.CFrame * CFrame.new(vector(piece.at)) * CFrame.Angles(math.rad(turn[1]), math.rad(turn[2]), math.rad(turn[3]))
    part:SetAttribute("LookLimb", limb.Name)
    local weld = Instance.new("Weld")
    weld.Name = "LookWeld"
    weld.Part0 = limb
    weld.Part1 = part
    weld.C0 = limb.CFrame:Inverse() * part.CFrame
    weld.Parent = part
    return part
end

local function create(enemyId: string, archetypeId: string, floorPosition: Vector3, collisionGroup: string, parent: Instance): StalkerBody
    local plan = BodyPlans[archetypeId]
    local color = rgb(plan.color)
    local model = Instance.new("Model")
    model.Name = archetypeId
    model:SetAttribute("EnemyId", enemyId)
    model:SetAttribute("ArchetypeId", archetypeId)

    -- For the player's screen, which moves the limbs around the same hip and draws the attacks.
    model:SetAttribute("HipHeight", plan.hip)
    model:SetAttribute("BodyHeight", plan.height)
    model:SetAttribute("TellColor", rgb(plan.tellColor))
    model:SetAttribute("TellCore", rgb(plan.tellCore))

    local root = addPart(model, "HumanoidRootPart", vector(plan.root), Vector3.zero, color)
    root.Transparency = 1
    root.CanCollide = true
    local count = 0
    for name, limb in plan.limbs do
        count += 1
        local part = addPart(model, name, vector(limb.size), vector(limb.at), if name == "Chest" then rgb(plan.chestColor) else color)
        part.Material = if name == "Chest" then Enum.Material.Neon else material(plan.material)
        part:SetAttribute("Rest", vector(limb.at))
    end
    -- The player's screen moves the body once all of them have arrived.
    model:SetAttribute("Limbs", count)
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
    humanoid.HipHeight = plan.height - root.Size.Y / 2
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
    model:PivotTo(CFrame.new(floorPosition + Vector3.yAxis * plan.height))
    model.Parent = parent
    local lights = {}
    if archetypeId == "HollowStalker" then
        StalkerLook.apply(model, root, collisionGroup)
    else
        for _, piece in plan.decor do
            local part = addDecor(model, limbs[piece.limb].part, root, piece, collisionGroup)
            lights[piece.name] = { part = part, color = part.Color, material = part.Material }
        end
    end
    StalkerLook.playMaterialize(model)
    poolFor(parent).playSpawnAsh(floorPosition)
    root:SetNetworkOwner(nil)
    return {
        model = model, root = root, humanoid = humanoid, plan = plan, limbs = limbs, lights = lights, seal = nil, markings = {},
    }
end

-- Where each part sits relative to the root.
local function getOffsets(plan: BodyPlans.Plan, pose: StalkerPose.Pose): { [string]: CFrame }
    local hip = CFrame.new(0, plan.hip, 0)
    local upper = hip * CFrame.new(0, -pose.drop, 0) * CFrame.Angles(math.rad(pose.lean), 0, 0) * hip:Inverse()
    local function arm(side: number, own: StalkerPose.Arm?): CFrame
        local raise = if own then own.raise else pose.armRaise
        local spread = if own then own.spread else pose.armSpread
        return upper
            * CFrame.new(plan.shoulder[1] * side, plan.shoulder[2], 0)
            * CFrame.Angles(math.rad(raise), 0, math.rad(spread) * side)
            * CFrame.new(0, -plan.armLength / 2, 0)
    end
    -- A spread leg reaches less far down, so its top sinks until the foot is back on the floor.
    local spread = math.rad(pose.legSpread)
    local legTop = plan.hip - plan.legLength * (1 - math.cos(spread))
    local function leg(side: number): CFrame
        return CFrame.new(plan.legOffset * side, legTop, 0)
            * CFrame.Angles(0, 0, spread * side)
            * CFrame.new(0, -plan.legLength / 2, 0)
    end
    local offsets = {}
    for name, limb in plan.limbs do
        offsets[name] = if name == "LeftArm" then arm(-1, pose.left)
            elseif name == "RightArm" then arm(1, pose.right)
            elseif name == "LeftLeg" then leg(-1)
            elseif name == "RightLeg" then leg(1)
            elseif string.sub(name, -3) == "Leg" then CFrame.new(vector(limb.at))
            else upper * CFrame.new(vector(limb.at))
    end
    return offsets
end

local function setSeal(body: StalkerBody, sealed: boolean)
    if sealed and not body.seal then
        local seal = Instance.new("Highlight")
        seal.Name = "Sealed"
        seal.FillColor = rgb(body.plan.chestColor)
        seal.FillTransparency = 0.72
        seal.OutlineColor = rgb(body.plan.chestColor)
        seal.OutlineTransparency = 0.1
        seal.DepthMode = Enum.HighlightDepthMode.Occluded
        seal.Parent = body.model
        body.seal = seal
    elseif body.seal and not sealed then
        body.seal:Destroy()
        body.seal = nil
    end
end

-- How the rings, bolts and bursts of this enemy look. `style` is the attack, if it is known.
local function look(body: StalkerBody, style: string?): TellParts.Look
    return { main = rgb(body.plan.tellColor), core = rgb(body.plan.tellCore), style = style or body.model.Name }
end

local function pose(body: StalkerBody, poseId: StalkerPose.PoseId)
    local plan, target = body.plan, StalkerPose[poseId]
    local blend = TweenInfo.new(target.blend, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    for name, offset in getOffsets(plan, target) do
        TweenService:Create(body.limbs[name].weld, blend, { C0 = offset }):Play()
    end
    local color, lit = rgb(plan.color), rgb(plan.tellColor)
    for _, name in { "LeftArm", "RightArm" } do
        local limb = body.limbs[name]
        if limb then
            limb.part.Color = if target.armsGlow then lit else color
            limb.part.Material = if target.armsGlow then Enum.Material.Neon else material(plan.material)
        end
    end
    for name, light in body.lights do
        local isOn = target.glow ~= nil and table.find(target.glow, name) ~= nil
        light.part.Color = if isOn then lit else light.color
        light.part.Material = if isOn then Enum.Material.Neon else light.material
    end
    setSeal(body, target.sealed == true)
    TweenService:Create(body.limbs.Chest.part, blend, {
        Color = color:Lerp(rgb(plan.chestColor), target.chestGlow),
        Size = vector(plan.limbs.Chest.size) * target.chestScale,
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
        * CFrame.new(0, 0.1 - body.plan.height, -(shape.from + shape.to) / 2)
    -- Dark outline sits under the strip. TellShape width, reach and arc stay unchanged.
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
    strip.Color = rgb(body.plan.tellColor)
    strip.Transparency = 0.45
    strip.Size = Vector3.new(shape.width, 0.1, shape.to - shape.from)
    strip.CFrame = cf
    strip.Parent = body.model.Parent
    table.insert(body.markings, strip)
end

-- `duration` is the time until the attack lands.
local function showTell(body: StalkerBody, tellId: string, duration: number)
	-- Cancel spawn fade tweens before a tell so pose and arm glow stay readable.
	StalkerLook.finishMaterialize(body.model)
	StalkerLook.startIdle(body.model)
	clearMarkings(body)
    local ground = body.root.Position - Vector3.yAxis * body.plan.height
    local area, model = TellShape.area(tellId), body.model
    model:SetAttribute("Tell", tellId)
    model:SetAttribute("TellSeconds", duration)
    model:SetAttribute("TellFrame", body.root.CFrame.Rotation + ground)
    model:SetAttribute("TellFrom", if area then area.from else 0)
    model:SetAttribute("TellReach", if area then area.reach else 0)
    model:SetAttribute("TellDegrees", if area then area.degrees else 0)
    model:SetAttribute("TellWidth", if area then area.width else 0)
    model:SetAttribute("TellTurn", if area then area.turn else nil)
    model:SetAttribute("TellGrows", if area then area.grows else nil)
    -- Last: a new time is what starts the drawing.
    model:SetAttribute("TellAt", Workspace:GetServerTimeNow())
    for _, shape in TellShape.strips(tellId) do
        addStrip(body, shape)
    end
    local radius = TellShape.circle(tellId)
    local parent = body.model.Parent
    if radius and parent then
        for _, part in TellParts.ring(ground, radius, duration, parent, look(body, tellId)) do
            table.insert(body.markings, part)
        end
    end
end

local function remove(body: StalkerBody, died: boolean)
    clearMarkings(body)
    setSeal(body, false)
    if not died then
        StalkerLook.cleanup(body.model)
        body.model:Destroy()
        return
    end
	local ash = Color3.fromRGB(Theme.palette.slateMid.r, Theme.palette.slateMid.g, Theme.palette.slateMid.b)
	StalkerLook.finishMaterialize(body.model)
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

return table.freeze({ create = create, look = look, pose = pose, showTell = showTell, clearMarkings = clearMarkings, remove = remove })
