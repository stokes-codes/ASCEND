--!strict
-- Pooled client-side Roblox VFX runtime.
-- Pre-allocates Parts, ParticleEmitters, PointLights, Trails, and BillboardGuis to avoid
-- runtime Instance.new spikes during combos, with automatic TTL sweeping and teardown.
-- Presentation only: never touches damage, hitboxes, cooldowns, or server state.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Budget = require(script.Parent.Budget)
local Pool = require(script.Parent.Pool)
local Presets = require(script.Parent.Presets)
local Settings = require(script.Parent.Settings)

local FOLDER_NAME = "ASCENDCombatEffects"
local HIDDEN_CFRAME = CFrame.new(0, -500, 0)
local PART_POOL_SIZE = 16
local EMITTER_POOL_SIZE = 12
local LIGHT_POOL_SIZE = 4
local TRAIL_POOL_SIZE = 4
local RING_POOL_SIZE = 8
local TEXT_POOL_SIZE = 10

export type BurstOptions = {
	count: number,
	speed: number,
	color: ColorSequence,
	texture: string?,
	sizeStart: number?,
	sizeEnd: number?,
	lifetimeMin: number?,
	lifetimeMax: number?,
	spread: Vector2?,
	acceleration: Vector3?,
	drag: number?,
	lightEmission: number?,
	priority: Budget.Priority?,
}

type EmitterSlot = {
	holder: Part,
	emitter: ParticleEmitter,
}

type LightSlot = {
	holder: Part,
	light: PointLight,
}

type TrailSlot = {
	carrier: Part,
	inner: Attachment,
	outer: Attachment,
	trail: Trail,
}

type RingSlot = {
	holder: Part,
	billboard: BillboardGui,
	stroke: UIStroke,
}

type TextSlot = {
	holder: Part,
	billboard: BillboardGui,
	label: TextLabel,
}

type ActiveAnim = {
	startedAt: number,
	duration: number,
	step: (alpha: number) -> (),
	done: (() -> ())?,
}

local config: Settings.Config = Settings.create(nil)
local tracker: Budget.Tracker = Budget.newTracker()
local folder: Folder? = nil
local partPool: Pool.Pool<Part>? = nil
local emitterPool: Pool.Pool<EmitterSlot>? = nil
local lightPool: Pool.Pool<LightSlot>? = nil
local trailPool: Pool.Pool<TrailSlot>? = nil
local ringPool: Pool.Pool<RingSlot>? = nil
local textPool: Pool.Pool<TextSlot>? = nil
local activeAnims: { ActiveAnim } = {}
local renderConn: RBXScriptConnection? = nil
local shakeToken = 0

local function toColor3(rgb: Presets.Rgb): Color3
	return Color3.fromRGB(rgb.r, rgb.g, rgb.b)
end

local function effectiveCaps(): Settings.EffectiveCaps
	return Settings.resolve(config, GuiService.ReducedMotionEnabled)
end

local function distanceToCamera(position: Vector3): number
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return 0
	end
	return (camera.CFrame.Position - position).Magnitude
end

local function getFolder(): Folder
	local current = folder
	if current ~= nil and current.Parent ~= nil then
		return current
	end
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing ~= nil and existing:IsA("Folder") then
		folder = existing
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER_NAME
	created.Parent = Workspace
	folder = created
	return created
end

local function makeBasePart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Shape = Enum.PartType.Block
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = HIDDEN_CFRAME
	part.Transparency = 1
	part.Parent = getFolder()
	return part
end

local function resetPart(part: Part)
	if part.Parent == nil then
		return
	end
	part.Transparency = 1
	part.CFrame = HIDDEN_CFRAME
	part.Shape = Enum.PartType.Block
	part.Material = Enum.Material.Neon
	part.Size = Vector3.new(0.2, 0.2, 0.2)
end

local function destroyInstance(instance: Instance)
	if instance.Parent ~= nil then
		instance:Destroy()
	end
end

local function ensureLoop()
	if renderConn ~= nil then
		return
	end
	renderConn = RunService.PreRender:Connect(function()
		local now = os.clock()
		local index = 1
		while index <= #activeAnims do
			local anim = activeAnims[index]
			local alpha = if anim.duration <= 0 then 1 else math.clamp((now - anim.startedAt) / anim.duration, 0, 1)
			anim.step(alpha)
			if alpha >= 1 then
				table.remove(activeAnims, index)
				if anim.done ~= nil then
					anim.done()
				end
			else
				index += 1
			end
		end
		if partPool ~= nil then
			Pool.sweep(partPool, now)
		end
		if emitterPool ~= nil then
			local swept = Pool.sweep(emitterPool, now)
			for _ = 1, swept do
				Budget.release(tracker, "emitter")
			end
		end
		if lightPool ~= nil then
			local swept = Pool.sweep(lightPool, now)
			for _ = 1, swept do
				Budget.release(tracker, "light")
			end
		end
		if trailPool ~= nil then
			local swept = Pool.sweep(trailPool, now)
			for _ = 1, swept do
				Budget.release(tracker, "trail")
			end
		end
		if ringPool ~= nil then
			Pool.sweep(ringPool, now)
		end
		if textPool ~= nil then
			Pool.sweep(textPool, now)
		end
	end)
end

local function ensurePools()
	getFolder()
	ensureLoop()

	if partPool == nil or partPool.closed then
		partPool = Pool.new(PART_POOL_SIZE, function(i: number): Part
			return makeBasePart("VfxPart_" .. tostring(i))
		end, resetPart, destroyInstance)
	end

	if emitterPool == nil or emitterPool.closed then
		emitterPool = Pool.new(EMITTER_POOL_SIZE, function(i: number): EmitterSlot
			local holder = makeBasePart("VfxEmitter_" .. tostring(i))
			local emitter = Instance.new("ParticleEmitter")
			emitter.Texture = Presets.TEXTURES.sparks
			emitter.Rate = 0
			emitter.Enabled = false
			emitter.Parent = holder
			return { holder = holder, emitter = emitter }
		end, function(slot: EmitterSlot)
			slot.emitter.Rate = 0
			slot.emitter.Enabled = false
			slot.emitter:Clear()
			slot.holder.CFrame = HIDDEN_CFRAME
		end, function(slot: EmitterSlot)
			destroyInstance(slot.holder)
		end)
	end

	if lightPool == nil or lightPool.closed then
		lightPool = Pool.new(LIGHT_POOL_SIZE, function(i: number): LightSlot
			local holder = makeBasePart("VfxLight_" .. tostring(i))
			local light = Instance.new("PointLight")
			light.Shadows = false
			light.Brightness = 0
			light.Range = 8
			light.Enabled = false
			light.Parent = holder
			return { holder = holder, light = light }
		end, function(slot: LightSlot)
			slot.light.Enabled = false
			slot.light.Brightness = 0
			slot.holder.CFrame = HIDDEN_CFRAME
		end, function(slot: LightSlot)
			destroyInstance(slot.holder)
		end)
	end

	if trailPool == nil or trailPool.closed then
		trailPool = Pool.new(TRAIL_POOL_SIZE, function(i: number): TrailSlot
			local carrier = makeBasePart("VfxTrail_" .. tostring(i))
			local inner = Instance.new("Attachment")
			inner.Name = "Inner"
			inner.Parent = carrier
			local outer = Instance.new("Attachment")
			outer.Name = "Outer"
			outer.Parent = carrier
			local trail = Instance.new("Trail")
			trail.Attachment0 = inner
			trail.Attachment1 = outer
			trail.LightEmission = 1
			trail.LightInfluence = 0
			trail.MinLength = 0
			trail.Enabled = false
			trail.Parent = carrier
			return { carrier = carrier, inner = inner, outer = outer, trail = trail }
		end, function(slot: TrailSlot)
			slot.trail.Enabled = false
			slot.trail:Clear()
			slot.carrier.CFrame = HIDDEN_CFRAME
		end, function(slot: TrailSlot)
			destroyInstance(slot.carrier)
		end)
	end

	if ringPool == nil or ringPool.closed then
		ringPool = Pool.new(RING_POOL_SIZE, function(i: number): RingSlot
			local holder = makeBasePart("VfxRing_" .. tostring(i))
			local billboard = Instance.new("BillboardGui")
			billboard.LightInfluence = 0
			billboard.AlwaysOnTop = true
			billboard.Enabled = false
			billboard.Adornee = holder
			local circle = Instance.new("Frame")
			circle.AnchorPoint = Vector2.new(0.5, 0.5)
			circle.Position = UDim2.fromScale(0.5, 0.5)
			circle.Size = UDim2.new(1, -10, 1, -10)
			circle.BackgroundTransparency = 1
			circle.Parent = billboard
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = circle
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 4
			stroke.Transparency = 1
			stroke.Parent = circle
			billboard.Parent = holder
			return { holder = holder, billboard = billboard, stroke = stroke }
		end, function(slot: RingSlot)
			slot.billboard.Enabled = false
			slot.stroke.Transparency = 1
			slot.holder.CFrame = HIDDEN_CFRAME
		end, function(slot: RingSlot)
			destroyInstance(slot.holder)
		end)
	end

	if textPool == nil or textPool.closed then
		textPool = Pool.new(TEXT_POOL_SIZE, function(i: number): TextSlot
			local holder = makeBasePart("VfxText_" .. tostring(i))
			local billboard = Instance.new("BillboardGui")
			billboard.Size = UDim2.fromOffset(200, 60)
			billboard.LightInfluence = 0
			billboard.AlwaysOnTop = true
			billboard.Enabled = false
			billboard.Adornee = holder
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.GothamBlack
			label.Text = ""
			label.TextStrokeColor3 = Color3.fromRGB(28, 12, 8)
			label.TextStrokeTransparency = 1
			label.TextTransparency = 1
			label.Parent = billboard
			billboard.Parent = holder
			return { holder = holder, billboard = billboard, label = label }
		end, function(slot: TextSlot)
			slot.billboard.Enabled = false
			slot.label.Text = ""
			slot.label.TextTransparency = 1
			slot.label.TextStrokeTransparency = 1
			slot.holder.CFrame = HIDDEN_CFRAME
		end, function(slot: TextSlot)
			destroyInstance(slot.holder)
		end)
	end
end

local function addAnim(duration: number, stepFn: (alpha: number) -> (), doneFn: (() -> ())?)
	ensureLoop()
	table.insert(activeAnims, {
		startedAt = os.clock(),
		duration = math.max(duration, 1e-4),
		step = stepFn,
		done = doneFn,
	})
end

local function prewarm()
	ensurePools()
end

local function acquirePart(ttl: number?): (Part?, Pool.Handle?)
	ensurePools()
	if partPool == nil then
		return nil, nil
	end
	return Pool.acquire(partPool, os.clock(), ttl)
end

local function releasePart(handle: Pool.Handle?)
	if partPool ~= nil and handle ~= nil then
		Pool.release(partPool, handle)
	end
end

local function burst(position: Vector3, options: BurstOptions)
	ensurePools()
	local caps = effectiveCaps()
	local priority: Budget.Priority = options.priority or "Combat"
	local lod = Budget.evaluateLod(distanceToCamera(position), caps, priority)
	local count = Budget.scaleParticles(options.count, caps, lod, priority)
	if count <= 0 or emitterPool == nil then
		return
	end
	if not Budget.tryAcquire(tracker, "emitter", caps.maxEmitters) then
		return
	end
	local lifeMin = math.max(0.02, options.lifetimeMin or 0.2)
	local lifeMax = math.max(lifeMin, options.lifetimeMax or 0.45)
	local ttl = lifeMax + 0.12
	local slot, handle = Pool.acquire(emitterPool, os.clock(), ttl)
	if slot == nil or handle == nil then
		Budget.release(tracker, "emitter")
		return
	end
	local emitter = slot.emitter
	slot.holder.CFrame = CFrame.new(position)
	emitter.Texture = options.texture or Presets.TEXTURES.sparks
	emitter.Color = options.color
	emitter.LightEmission = if caps.reducedFlashing
		then math.min(options.lightEmission or 0.85, 0.45)
		else (options.lightEmission or 0.9)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, options.sizeStart or 0.7),
		NumberSequenceKeypoint.new(1, options.sizeEnd or 0),
	})
	emitter.Lifetime = NumberRange.new(lifeMin, lifeMax)
	emitter.Speed = NumberRange.new(options.speed * 0.45, options.speed)
	emitter.SpreadAngle = options.spread or Vector2.new(180, 180)
	emitter.Acceleration = options.acceleration or Vector3.new(0, -22, 0)
	emitter.Drag = options.drag or 3
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Rate = 0
	emitter.Enabled = true
	emitter:Emit(count)
end

local function flashLight(position: Vector3, color: Color3, range: number, brightness: number, duration: number, priority: Budget.Priority?)
	ensurePools()
	local caps = effectiveCaps()
	local safeBrightness = Budget.safeLightBrightness(brightness, caps)
	if safeBrightness <= 0 or lightPool == nil then
		return
	end
	local lod = Budget.evaluateLod(distanceToCamera(position), caps, priority or "Combat")
	if lod == "culled" or lod == "minimal" then
		return
	end
	if not Budget.tryAcquire(tracker, "light", caps.maxLights) then
		return
	end
	local slot, handle = Pool.acquire(lightPool, os.clock(), duration + 0.05)
	if slot == nil or handle == nil then
		Budget.release(tracker, "light")
		return
	end
	slot.holder.CFrame = CFrame.new(position)
	slot.light.Color = color
	slot.light.Range = range
	slot.light.Brightness = safeBrightness
	slot.light.Enabled = true

	local poolRef = lightPool
	addAnim(duration, function(alpha: number)
		if poolRef ~= nil and Pool.isAlive(poolRef, handle) then
			slot.light.Brightness = safeBrightness * (1 - alpha)
		end
	end, function()
		if poolRef ~= nil and Pool.release(poolRef, handle) then
			Budget.release(tracker, "light")
		end
	end)
end

local function trailArc(
	root: BasePart,
	aim: Vector3,
	reach: number,
	degrees: number,
	windup: number,
	active: number,
	fromLeft: boolean,
	coreColor: Color3,
	edgeColor: Color3,
	tiltDegrees: number?
)
	ensurePools()
	local caps = effectiveCaps()
	local lod = Budget.evaluateLod(distanceToCamera(root.Position), caps, "Combat")
	if lod == "culled" or trailPool == nil then
		return
	end
	if not Budget.tryAcquire(tracker, "trail", caps.maxTrails) then
		return
	end
	local sweepDuration = math.max(0.06, windup * 0.5 + active)
	local trailLife = if caps.reducedMotion then 0.1 else 0.17
	local totalTtl = windup * 0.5 + sweepDuration + trailLife + 0.1
	local slot, handle = Pool.acquire(trailPool, os.clock(), totalTtl)
	if slot == nil or handle == nil then
		Budget.release(tracker, "trail")
		return
	end
	local poolRef = trailPool
	local side = if fromLeft then 1 else -1
	local half = math.rad(degrees / 2)
	local tilt = math.rad(tiltDegrees or (side * 7))

	local function placeCarrier(alpha: number)
		if root.Parent == nil then
			return
		end
		local eased = 1 - (1 - alpha) * (1 - alpha)
		local turn = side * half * (1 - 2 * eased)
		slot.carrier.CFrame = CFrame.lookAt(root.Position, root.Position + aim)
			* CFrame.Angles(0, turn, 0)
			* CFrame.Angles(tilt, 0, 0)
	end

	task.delay(windup * 0.5, function()
		if poolRef == nil or not Pool.isAlive(poolRef, handle) or root.Parent == nil then
			if poolRef ~= nil and Pool.release(poolRef, handle) then
				Budget.release(tracker, "trail")
			end
			return
		end
		slot.inner.Position = Vector3.new(0, 0, -reach * 0.3)
		slot.outer.Position = Vector3.new(0, 0, -reach)
		slot.trail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, coreColor),
			ColorSequenceKeypoint.new(0.45, edgeColor),
			ColorSequenceKeypoint.new(1, edgeColor),
		})
		slot.trail.LightEmission = if caps.reducedFlashing then 0.45 else 1
		local startTrans = Budget.safeTransparency(0.08, caps, true)
		slot.trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, startTrans),
			NumberSequenceKeypoint.new(0.55, math.min(startTrans + 0.35, 0.92)),
			NumberSequenceKeypoint.new(1, 1),
		})
		slot.trail.Lifetime = trailLife
		slot.trail:Clear()
		placeCarrier(0)
		slot.trail.Enabled = true

		addAnim(sweepDuration, function(alpha: number)
			if Pool.isAlive(poolRef, handle) then
				placeCarrier(alpha)
			end
		end, function()
			if Pool.isAlive(poolRef, handle) then
				slot.trail.Enabled = false
			end
			task.delay(trailLife, function()
				if Pool.release(poolRef, handle) then
					Budget.release(tracker, "trail")
				end
			end)
		end)
	end)
end

local function groundDisc(
	position: Vector3,
	radius: number,
	color: Color3,
	startTransparency: number,
	duration: number,
	endRadius: number?,
	material: Enum.Material?,
	priority: Budget.Priority?
)
	ensurePools()
	local caps = effectiveCaps()
	local prio: Budget.Priority = priority or "Combat"
	local lod = Budget.evaluateLod(distanceToCamera(position), caps, prio)
	if lod == "culled" or partPool == nil then
		return
	end
	local part, handle = Pool.acquire(partPool, os.clock(), duration + 0.05)
	if part == nil or handle == nil then
		return
	end
	local targetRadius = endRadius or radius
	local safeStart = Budget.safeTransparency(startTransparency, caps, material == Enum.Material.Neon)
	part.Shape = Enum.PartType.Cylinder
	part.Material = material or Enum.Material.Neon
	part.Color = color
	part.Transparency = safeStart
	part.Size = Vector3.new(0.06, radius * 2, radius * 2)
	-- Cylinder axis is X, so rotate 90 deg around Z to lay flat on the floor.
	part.CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90))

	local poolRef = partPool
	addAnim(duration, function(alpha: number)
		if poolRef ~= nil and Pool.isAlive(poolRef, handle) then
			local eased = 1 - (1 - alpha) * (1 - alpha)
			local currentR = radius + (targetRadius - radius) * eased
			part.Size = Vector3.new(0.06, currentR * 2, currentR * 2)
			part.Transparency = safeStart + (1 - safeStart) * alpha
		end
	end, function()
		if poolRef ~= nil then
			Pool.release(poolRef, handle)
		end
	end)
end

local function ring(
	position: Vector3,
	color: Color3,
	fromSize: number,
	toSize: number,
	duration: number,
	thickness: number?,
	priority: Budget.Priority?
)
	ensurePools()
	local caps = effectiveCaps()
	local prio: Budget.Priority = priority or "Defense"
	local lod = Budget.evaluateLod(distanceToCamera(position), caps, prio)
	if lod == "culled" or ringPool == nil then
		return
	end
	local slot, handle = Pool.acquire(ringPool, os.clock(), duration + 0.05)
	if slot == nil or handle == nil then
		return
	end
	local startTrans = Budget.safeTransparency(0.05, caps, true)
	local startThickness = thickness or 5
	slot.holder.CFrame = CFrame.new(position)
	slot.stroke.Color = color
	slot.stroke.Thickness = startThickness
	slot.stroke.Transparency = startTrans
	slot.billboard.Size = UDim2.fromScale(fromSize, fromSize)
	slot.billboard.Enabled = true

	local poolRef = ringPool
	addAnim(duration, function(alpha: number)
		if poolRef ~= nil and Pool.isAlive(poolRef, handle) then
			local eased = 1 - (1 - alpha) * (1 - alpha)
			local size = fromSize + (toSize - fromSize) * eased
			slot.billboard.Size = UDim2.fromScale(size, size)
			slot.stroke.Transparency = startTrans + (1 - startTrans) * alpha
			slot.stroke.Thickness = math.max(1, startThickness * (1 - alpha * 0.75))
		end
	end, function()
		if poolRef ~= nil then
			Pool.release(poolRef, handle)
		end
	end)
end

local function floatText(position: Vector3, text: string, color: Color3, size: number)
	ensurePools()
	local caps = effectiveCaps()
	local lod = Budget.evaluateLod(distanceToCamera(position), caps, "Combat")
	if lod == "culled" or textPool == nil then
		return
	end
	local slot, handle = Pool.acquire(textPool, os.clock(), 0.78)
	if slot == nil or handle == nil then
		return
	end
	local sideways = (math.random() - 0.5) * 1.8
	slot.holder.CFrame = CFrame.new(position)
	slot.label.Text = text
	slot.label.TextColor3 = color
	slot.label.TextSize = math.floor(size * 1.35)
	slot.label.TextTransparency = 0
	slot.label.TextStrokeTransparency = 0.1
	slot.billboard.StudsOffset = Vector3.new(sideways, 0, 0)
	slot.billboard.Enabled = true

	local poolRef = textPool
	addAnim(0.72, function(alpha: number)
		if poolRef ~= nil and Pool.isAlive(poolRef, handle) then
			local popAlpha = math.min(alpha / 0.18, 1)
			slot.label.TextSize = math.floor(size * (1.35 - 0.35 * popAlpha))
			local rise = if caps.reducedMotion then 1.2 * alpha else 2.5 * (1 - (1 - alpha) * (1 - alpha))
			slot.billboard.StudsOffset = Vector3.new(sideways * (1 + alpha * 0.5), rise, 0)
			if alpha > 0.5 then
				local fade = (alpha - 0.5) / 0.5
				slot.label.TextTransparency = fade
				slot.label.TextStrokeTransparency = 0.1 + 0.9 * fade
			end
		end
	end, function()
		if poolRef ~= nil then
			Pool.release(poolRef, handle)
		end
	end)
end

local function shake(humanoid: Humanoid?, baseStrength: number)
	if humanoid == nil then
		return
	end
	local strength = Budget.scaleShake(baseStrength, effectiveCaps())
	if strength <= 0 then
		humanoid.CameraOffset = Vector3.zero
		return
	end
	shakeToken += 1
	local myToken = shakeToken
	addAnim(0.16, function(alpha: number)
		if shakeToken ~= myToken or humanoid.Parent == nil then
			return
		end
		local left = strength * (1 - alpha)
		humanoid.CameraOffset = Vector3.new((math.random() - 0.5) * left, (math.random() - 0.5) * left, 0)
	end, function()
		if shakeToken == myToken and humanoid.Parent ~= nil then
			humanoid.CameraOffset = Vector3.zero
		end
	end)
end

local function cleanup()
	table.clear(activeAnims)
	shakeToken += 1
	if partPool ~= nil then
		Pool.releaseAll(partPool)
	end
	if emitterPool ~= nil then
		Pool.releaseAll(emitterPool)
	end
	if lightPool ~= nil then
		Pool.releaseAll(lightPool)
	end
	if trailPool ~= nil then
		Pool.releaseAll(trailPool)
	end
	if ringPool ~= nil then
		Pool.releaseAll(ringPool)
	end
	if textPool ~= nil then
		Pool.releaseAll(textPool)
	end
	Budget.resetTracker(tracker)
end

local function setSettings(patch: Settings.Patch): Settings.Config
	Settings.apply(config, patch)
	return Settings.snapshot(config)
end

local function setQuality(preset: Settings.QualityPreset): Settings.Config
	return setSettings({ quality = preset })
end

local function setReducedMotion(enabled: boolean): Settings.Config
	return setSettings({ reducedMotion = enabled })
end

local function setReducedFlashing(enabled: boolean): Settings.Config
	return setSettings({ reducedFlashing = enabled })
end

local function setEffectIntensity(value: number): Settings.Config
	return setSettings({ effectIntensity = value })
end

local function getSettings(): Settings.Config
	return Settings.snapshot(config)
end

export type PoolSummary = {
	parts: Pool.Stats?,
	emitters: Pool.Stats?,
	lights: Pool.Stats?,
	trails: Pool.Stats?,
	rings: Pool.Stats?,
	texts: Pool.Stats?,
}

local function getPoolStats(): PoolSummary
	return {
		parts = if partPool ~= nil then Pool.stats(partPool) else nil,
		emitters = if emitterPool ~= nil then Pool.stats(emitterPool) else nil,
		lights = if lightPool ~= nil then Pool.stats(lightPool) else nil,
		trails = if trailPool ~= nil then Pool.stats(trailPool) else nil,
		rings = if ringPool ~= nil then Pool.stats(ringPool) else nil,
		texts = if textPool ~= nil then Pool.stats(textPool) else nil,
	}
end

return table.freeze({
	toColor3 = toColor3,
	getFolder = getFolder,
	effectiveCaps = effectiveCaps,
	distanceToCamera = distanceToCamera,
	prewarm = prewarm,
	acquirePart = acquirePart,
	releasePart = releasePart,
	addAnim = addAnim,
	burst = burst,
	flashLight = flashLight,
	trailArc = trailArc,
	groundDisc = groundDisc,
	ring = ring,
	floatText = floatText,
	shake = shake,
	cleanup = cleanup,
	setSettings = setSettings,
	setQuality = setQuality,
	setReducedMotion = setReducedMotion,
	setReducedFlashing = setReducedFlashing,
	setEffectIntensity = setEffectIntensity,
	getSettings = getSettings,
	getPoolStats = getPoolStats,
})
