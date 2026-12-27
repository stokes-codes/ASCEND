--!strict
-- Visual-only HollowStalker dressing. Core limb sizes and pose welds stay on StalkerBody.
-- Toggle Theme.options.stalkerSilhouette between "chunky" and "lean".
-- Tiny aura glow is one Highlight plus a small rear shell; it must never cover tell cues.

local TweenService = game:GetService("TweenService")
local Theme = require("./Theme")

local fadeTweens: { [Model]: { Tween } } = {}
local idleTweens: { [Model]: Tween } = {}
local MATERIALIZE_SECONDS = 0.35

local function cleanup(model: Model)
	local tweens = fadeTweens[model]
	if tweens then
		for _, tween in tweens do
			tween:Cancel()
		end
		fadeTweens[model] = nil
	end
	local idle = idleTweens[model]
	if idle then
		idle:Cancel()
		idleTweens[model] = nil
	end
end

local function colorOf(rgb: Theme.Rgb): Color3
	return Color3.fromRGB(rgb.r, rgb.g, rgb.b)
end

local function limb(model: Model, name: string): BasePart
	local part = model:FindFirstChild(name)
	assert(part and part:IsA("BasePart"), "StalkerLook needs limb " .. name)
	return part
end

-- Offsets stay in root space so the rest pose matches the old look. The weld parent is
-- the animated limb, so PR #57 Weld.C1 motion carries the decor with that limb.
local function addPlate(
	model: Model,
	root: BasePart,
	parent: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	collisionGroup: string,
	color: Color3?,
	material: Enum.Material?
)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color or colorOf(Theme.palette.stalkerBody)
	part.Material = material or Enum.Material.Basalt
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = true
	part.CollisionGroup = collisionGroup
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = root.CFrame * offset
	part.Parent = model
	-- G01 death collapse can move tagged decor with this limb. ART-02 does not edit StalkerAnimator.
	part:SetAttribute("LookLimb", parent.Name)
	local weld = Instance.new("Weld")
	weld.Name = "LookWeld"
	weld.Part0 = parent
	weld.Part1 = part
	weld.C0 = parent.CFrame:Inverse() * part.CFrame
	weld.Parent = part
	return part
end

local function addWisp(host: BasePart)
	local options = Theme.getOptions()
	if options.reducedEffects or options.mobileSafe then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "StalkerAuraWisp"
	emitter.Rate = Theme.aura.wispRate
	emitter.Lifetime = NumberRange.new(Theme.aura.wispLifetime)
	emitter.Speed = NumberRange.new(0.15, 0.45)
	emitter.SpreadAngle = Vector2.new(18, 18)
	emitter.Size = NumberSequence.new(0.12, 0.02)
	emitter.Transparency = NumberSequence.new(0.55, 1)
	emitter.Color = ColorSequence.new(colorOf(Theme.palette.auraAsh))
	emitter.LightEmission = 0.25
	emitter.LockedToPart = true
	emitter.Parent = host
end

local function applyAura(model: Model, root: BasePart, torso: BasePart, collisionGroup: string)
	local options = Theme.getOptions()
	local reduced = options.reducedEffects or options.mobileSafe
	local highlight = Instance.new("Highlight")
	highlight.Name = "StalkerAura"
	highlight.FillColor = colorOf(Theme.palette.auraAsh)
	highlight.OutlineColor = colorOf(Theme.palette.violetAccent)
	highlight.FillTransparency = if reduced then Theme.aura.reducedFillTransparency else Theme.aura.fillTransparency
	highlight.OutlineTransparency = if reduced then Theme.aura.reducedOutlineTransparency else Theme.aura.outlineTransparency
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model

	-- Rear shell sits behind the torso so chest and arm tell glows stay readable.
	local shell = addPlate(
		model,
		root,
		torso,
		"StalkerAuraShell",
		Vector3.new(1.35, 1.55, 0.28),
		CFrame.new(0, 0.2, 0.62),
		collisionGroup,
		colorOf(Theme.palette.auraAsh),
		Enum.Material.Neon
	)
	shell.Transparency = if reduced then 0.92 else Theme.aura.shellTransparency
	shell.CastShadow = false
	addWisp(shell)

	if Theme.aura.usePointLight and not reduced then
		local light = Instance.new("PointLight")
		light.Name = "StalkerAuraLight"
		light.Color = colorOf(Theme.palette.auraAsh)
		light.Range = Theme.aura.lightRange
		light.Brightness = Theme.aura.lightBrightness
		light.Shadows = false
		light.Parent = shell
	end
end

local function apply(model: Model, root: BasePart, collisionGroup: string)
	local options = Theme.getOptions()
	local chunky = options.stalkerSilhouette == "chunky"
	local metal = colorOf(Theme.palette.slateDeep)
	local obsidian = colorOf(Theme.palette.obsidian)
	local shoulder = if chunky then Vector3.new(1.25, 0.78, 1.15) else Vector3.new(0.72, 0.42, 0.68)
	local crest = if chunky then Vector3.new(0.95, 0.85, 0.7) else Vector3.new(0.38, 1.05, 0.42)
	local horn = if chunky then Vector3.new(0.28, 0.85, 0.28) else Vector3.new(0.18, 1.05, 0.18)

	local torso = limb(model, "Torso")
	local head = limb(model, "Head")
	local leftArm = limb(model, "LeftArm")
	local rightArm = limb(model, "RightArm")
	local leftLeg = limb(model, "LeftLeg")
	local rightLeg = limb(model, "RightLeg")
	local chest = limb(model, "Chest")

	addPlate(model, root, torso, "LookPauldronL", shoulder, CFrame.new(-1.2, 1.2, 0.05) * CFrame.Angles(0, 0, math.rad(18)), collisionGroup, metal, Enum.Material.Metal)
	addPlate(model, root, torso, "LookPauldronR", shoulder, CFrame.new(1.2, 1.2, 0.05) * CFrame.Angles(0, 0, math.rad(-18)), collisionGroup, metal, Enum.Material.Metal)
	addPlate(model, root, head, "LookCrest", crest, CFrame.new(0, 2.62, -0.12), collisionGroup, obsidian, Enum.Material.Basalt)
	addPlate(model, root, torso, "LookSpine", Vector3.new(0.28, if chunky then 1.8 else 2.1, 0.28), CFrame.new(0, 0.35, 0.52), collisionGroup, obsidian, Enum.Material.Slate)
	addPlate(model, root, torso, "LookRibL", Vector3.new(0.18, 1.15, 0.55), CFrame.new(-0.72, 0.2, 0.15), collisionGroup, metal, Enum.Material.CorrodedMetal)
	addPlate(model, root, torso, "LookRibR", Vector3.new(0.18, 1.15, 0.55), CFrame.new(0.72, 0.2, 0.15), collisionGroup, metal, Enum.Material.CorrodedMetal)
	addPlate(model, root, head, "LookMask", Vector3.new(if chunky then 1.25 else 1.05, 0.55, 0.7), CFrame.new(0, 2.15, -0.55), collisionGroup, obsidian, Enum.Material.Basalt)
	addPlate(model, root, head, "LookHornL", horn, CFrame.new(-0.38, 2.85, -0.2) * CFrame.Angles(math.rad(-18), 0, math.rad(-12)), collisionGroup, metal, Enum.Material.Metal)
	addPlate(model, root, head, "LookHornR", horn, CFrame.new(0.38, 2.85, -0.2) * CFrame.Angles(math.rad(-18), 0, math.rad(12)), collisionGroup, metal, Enum.Material.Metal)
	addPlate(model, root, leftArm, "LookClawL", Vector3.new(0.22, 0.7, 0.22), CFrame.new(-1.45, -1.85, -0.15), collisionGroup, obsidian, Enum.Material.Basalt)
	addPlate(model, root, rightArm, "LookClawR", Vector3.new(0.22, 0.7, 0.22), CFrame.new(1.45, -1.85, -0.15), collisionGroup, obsidian, Enum.Material.Basalt)
	addPlate(model, root, chest, "LookChestRim", Vector3.new(0.82, 0.82, 0.08), CFrame.new(0, 0.5, -0.38), collisionGroup, colorOf(Theme.palette.obsidian), Enum.Material.Basalt)

	local eyeColor = colorOf(Theme.palette.stalkerEye)
	local eyeL = addPlate(model, root, head, "LookEyeL", Vector3.new(0.16, 0.12, 0.12), CFrame.new(-0.22, 2.18, -0.72), collisionGroup, eyeColor, Enum.Material.Neon)
	local eyeR = addPlate(model, root, head, "LookEyeR", Vector3.new(0.16, 0.12, 0.12), CFrame.new(0.22, 2.18, -0.72), collisionGroup, eyeColor, Enum.Material.Neon)
	eyeL.CastShadow = false
	eyeR.CastShadow = false

	if chunky then
		addPlate(model, root, torso, "LookHip", Vector3.new(1.9, 0.48, 1.1), CFrame.new(0, -0.85, 0), collisionGroup, metal, Enum.Material.Metal)
		addPlate(model, root, leftLeg, "LookKneeL", Vector3.new(0.7, 0.35, 0.7), CFrame.new(-0.43, -1.55, 0), collisionGroup, obsidian, Enum.Material.Basalt)
		addPlate(model, root, rightLeg, "LookKneeR", Vector3.new(0.7, 0.35, 0.7), CFrame.new(0.43, -1.55, 0), collisionGroup, obsidian, Enum.Material.Basalt)
	else
		addPlate(model, root, torso, "LookRib", Vector3.new(1.15, 1.55, 0.22), CFrame.new(0, 0.15, 0.48), collisionGroup, obsidian, Enum.Material.Slate)
	end

	applyAura(model, root, torso, collisionGroup)
	model.Destroying:Connect(function()
		cleanup(model)
	end)
end

local function startIdle(model: Model)
	local shell = model:FindFirstChild("StalkerAuraShell")
	if not shell or not shell:IsA("BasePart") then
		return
	end
	local options = Theme.getOptions()
	if options.reducedEffects or options.mobileSafe then
		return
	end
	local existing = idleTweens[model]
	if existing then
		existing:Cancel()
	end
	shell.Transparency = Theme.aura.shellTransparency
	local tween = TweenService:Create(
		shell,
		TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Transparency = Theme.aura.shellTransparency - 0.06 }
	)
	idleTweens[model] = tween
	tween:Play()
end

local function materialize(model: Model)
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
			local target = child.Transparency
			child.Transparency = 1
			child:SetAttribute("AscendFadeTarget", target)
		end
	end
end

local function finishMaterialize(model: Model)
	local tweens = fadeTweens[model]
	if tweens then
		for _, tween in tweens do
			tween:Cancel()
		end
		fadeTweens[model] = nil
	end
	local idle = idleTweens[model]
	if idle then
		idle:Cancel()
		idleTweens[model] = nil
	end
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
			local target = child:GetAttribute("AscendFadeTarget")
			if type(target) == "number" then
				child.Transparency = target
			end
		end
	end
end

local function playMaterialize(model: Model)
	materialize(model)
	local tweens: { Tween } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" then
			local target = child:GetAttribute("AscendFadeTarget")
			local tween = TweenService:Create(
				child,
				TweenInfo.new(MATERIALIZE_SECONDS),
				{ Transparency = if type(target) == "number" then target else 0 }
			)
			tween:Play()
			table.insert(tweens, tween)
		end
	end
	fadeTweens[model] = tweens
	task.delay(MATERIALIZE_SECONDS, function()
		if fadeTweens[model] then
			if model.Parent then
				finishMaterialize(model)
				startIdle(model)
			else
				cleanup(model)
			end
		end
	end)
end

local function trackedCount(): number
	local count = 0
	for _ in fadeTweens do
		count += 1
	end
	for _ in idleTweens do
		count += 1
	end
	return count
end

return table.freeze({
	apply = apply,
	startIdle = startIdle,
	materialize = materialize,
	finishMaterialize = finishMaterialize,
	playMaterialize = playMaterialize,
	cleanup = cleanup,
	trackedCount = trackedCount,
	materializeSeconds = MATERIALIZE_SECONDS,
})
