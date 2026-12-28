--!strict
-- Passive, unwired client-side environmental and progression VFX renderer (Phase 4 / P2).
-- Covers: Tower entrances, floor transitions, Sanctuary portals, Keeper lantern, level-up,
-- reward collection, chest opening prototype, power unlocks, boss entrance atmosphere, and arena atmosphere.
-- Does NOT auto-run on boot, does NOT touch ART-02 geometry, U01 CutsceneOverlay/VictoryScreen, or server rules.

local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Specs = require(script.Parent.Specs)

local FOLDER_NAME = "ASCENDEnvironmentVfx"

export type AttachmentHandle = {
	id: string,
	disconnect: () -> (),
}

export type Controller = {
	attachKeeperLantern: (position: Vector3) -> AttachmentHandle,
	attachTowerEntrance: (gateCenter: CFrame, width: number?, height: number?) -> AttachmentHandle,
	attachArenaAtmosphere: (arenaOrigin: Vector3, width: number?, depth: number?) -> AttachmentHandle,
	playFloorTransition: (position: Vector3) -> (),
	playSanctuaryPortal: (position: Vector3) -> (),
	playLevelUp: (position: Vector3) -> (),
	playRewardCollect: (position: Vector3) -> (),
	playChestOpenPrototype: (position: Vector3) -> (),
	playPowerUnlock: (position: Vector3, power: Specs.PowerKind) -> (),
	playBossEntranceAtmosphere: (center: Vector3) -> (),
	setOptions: (patch: Specs.OptionsPatch) -> Specs.Options,
	getOptions: () -> Specs.Options,
	cleanup: () -> (),
	destroy: () -> (),
}

type SteadyEntry = {
	id: string,
	kind: "Lantern" | "Entrance" | "Atmosphere",
	startedAt: number,
	instances: { Instance },
	corePart: Part?,
	baseSize: Vector3?,
	emitter: ParticleEmitter?,
}

type TransientAnim = {
	startedAt: number,
	duration: number,
	step: (alpha: number) -> (),
	cleanup: () -> (),
}

local function toColor3(rgb: Specs.Rgb): Color3
	return Color3.fromRGB(rgb.r, rgb.g, rgb.b)
end

local function makePart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, transparency: number, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Size = size
	part.CFrame = cf
	part.Transparency = transparency
	part.Parent = parent
	return part
end

local function destroyAll(list: { Instance })
	for _, item in list do
		if item.Parent then
			item:Destroy()
		end
	end
	table.clear(list)
end

local function new(initial: Specs.OptionsPatch?): Controller
	local opts = Specs.createOptions(initial)
	local folder: Folder? = nil
	local steady: { [string]: SteadyEntry } = {}
	local transients: { TransientAnim } = {}
	local nextId = 0
	local destroyed = false
	local renderConn: RBXScriptConnection? = nil

	local function getFolder(): Folder
		local current = folder
		if current and current.Parent then
			return current
		end
		local created = Instance.new("Folder")
		created.Name = FOLDER_NAME
		created.Parent = Workspace
		folder = created
		return created
	end

	local function removeSteady(id: string)
		local entry: SteadyEntry? = steady[id]
		if entry ~= nil then
			steady[id] = nil
			destroyAll(entry.instances)
		end
	end

	local function ensureLoop()
		if renderConn ~= nil or destroyed then
			return
		end
		renderConn = RunService.PreRender:Connect(function()
			if destroyed then
				return
			end
			local now = os.clock()
			local sysReduced = GuiService.ReducedMotionEnabled

			for _, entry in steady do
				local elapsed = now - entry.startedAt
				local core = entry.corePart
				local emitter = entry.emitter
				local baseSize = entry.baseSize
				if entry.kind == "Lantern" then
					local sample = Specs.sampleKeeperLantern(elapsed, opts, sysReduced)
					if core and core.Parent and baseSize ~= nil then
						core.Size = baseSize * sample.scale
						core.Transparency = sample.transparency
					end
					if emitter and emitter.Parent then
						emitter.Rate = sample.moteRate
					end
				elseif entry.kind == "Entrance" then
					local sample = Specs.sampleTowerEntrance(elapsed, opts, sysReduced)
					if core and core.Parent and baseSize ~= nil then
						core.Transparency = sample.shimmerTransparency
						core.Size = Vector3.new(baseSize.X * sample.ringScale, baseSize.Y, baseSize.Z)
					end
					if emitter and emitter.Parent then
						emitter.Rate = sample.moteRate
					end
				elseif entry.kind == "Atmosphere" then
					if emitter and emitter.Parent then
						emitter.Rate = Specs.scaleRate(5.0, opts, sysReduced)
					end
				end
			end

			local index = 1
			while index <= #transients do
				local anim = transients[index]
				local alpha = if anim.duration <= 0 then 1 else math.clamp((now - anim.startedAt) / anim.duration, 0, 1)
				anim.step(alpha)
				if alpha >= 1 then
					table.remove(transients, index)
					anim.cleanup()
				else
					index += 1
				end
			end
		end)
	end

	local function addTransient(duration: number, stepFn: (alpha: number) -> (), cleanupFn: () -> ())
		if destroyed then
			cleanupFn()
			return
		end
		ensureLoop()
		table.insert(transients, {
			startedAt = os.clock(),
			duration = math.max(duration, 1e-4),
			step = stepFn,
			cleanup = cleanupFn,
		})
	end

	local function emitBurst(
		position: Vector3,
		count: number,
		primary: Specs.Rgb,
		secondary: Specs.Rgb,
		texture: string,
		speed: number,
		riseAccel: number,
		sizeStart: number,
		sizeEnd: number,
		lifeMin: number,
		lifeMax: number
	)
		if destroyed then
			return
		end
		local scaled = Specs.scaleCount(count, opts, GuiService.ReducedMotionEnabled)
		if scaled <= 0 then
			return
		end
		local host = makePart("EnvBurst", Vector3.new(0.2, 0.2, 0.2), CFrame.new(position), toColor3(primary), Enum.Material.SmoothPlastic, 1, getFolder())
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = texture
		emitter.Color = ColorSequence.new(toColor3(primary), toColor3(secondary))
		emitter.LightEmission = if opts.reducedFlashing then 0.35 else 0.75
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, sizeStart),
			NumberSequenceKeypoint.new(1, sizeEnd),
		})
		emitter.Lifetime = NumberRange.new(lifeMin, math.max(lifeMin, lifeMax))
		emitter.Speed = NumberRange.new(speed * 0.45, speed)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Acceleration = Vector3.new(0, riseAccel, 0)
		emitter.Drag = 2.2
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.Rate = 0
		emitter.Parent = host
		emitter:Emit(scaled)

		local ttl = math.max(lifeMin, lifeMax) + 0.15
		addTransient(ttl, function(_alpha: number) end, function()
			if host.Parent then
				host:Destroy()
			end
		end)
	end

	local function playFloorRing(position: Vector3, startRadius: number, endRadius: number, color: Specs.Rgb, duration: number, startTrans: number)
		if destroyed then
			return
		end
		local safeStart = Specs.safeGlowTransparency(startTrans, opts)
		local ring = makePart(
			"EnvRing",
			Vector3.new(0.06, startRadius * 2, startRadius * 2),
			CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)),
			toColor3(color),
			Enum.Material.Neon,
			safeStart,
			getFolder()
		)
		ring.Shape = Enum.PartType.Cylinder
		addTransient(duration, function(alpha: number)
			if not ring.Parent then
				return
			end
			local eased = 1 - (1 - alpha) * (1 - alpha)
			local r = startRadius + (endRadius - startRadius) * eased
			ring.Size = Vector3.new(0.06, r * 2, r * 2)
			ring.Transparency = safeStart + (1 - safeStart) * alpha
		end, function()
			if ring.Parent then
				ring:Destroy()
			end
		end)
	end

	local function playOptionalLight(position: Vector3, color: Specs.Rgb, range: number, brightness: number, duration: number)
		if destroyed then
			return
		end
		local host = makePart("EnvLight", Vector3.new(0.2, 0.2, 0.2), CFrame.new(position), toColor3(color), Enum.Material.SmoothPlastic, 1, getFolder())
		local light = Instance.new("PointLight")
		light.Shadows = false
		light.Color = toColor3(color)
		light.Range = range
		light.Brightness = brightness
		light.Parent = host
		addTransient(duration, function(alpha: number)
			if light.Parent then
				light.Brightness = brightness * (1 - alpha)
			end
		end, function()
			if host.Parent then
				host:Destroy()
			end
		end)
	end

	local function attachKeeperLantern(position: Vector3): AttachmentHandle
		nextId += 1
		local id = "KeeperLantern_" .. tostring(nextId)
		if destroyed then
			return { id = id, disconnect = function() end }
		end
		ensureLoop()
		local parent = getFolder()
		local baseSize = Vector3.new(0.55, 0.72, 0.55)
		local core = makePart(id .. "_Core", baseSize, CFrame.new(position), toColor3(Specs.PALETTE.lanternAmber), Enum.Material.Neon, 0.22, parent)
		core.Shape = Enum.PartType.Ball
		local halo = makePart(id .. "_Halo", Vector3.new(0.92, 1.08, 0.92), CFrame.new(position), toColor3(Specs.PALETTE.sanctuaryPurple), Enum.Material.ForceField, 0.72, parent)
		halo.Shape = Enum.PartType.Ball

		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = Specs.TEXTURES.sparks
		emitter.Color = ColorSequence.new(toColor3(Specs.PALETTE.lanternCore), toColor3(Specs.PALETTE.sanctuaryPurple))
		emitter.LightEmission = if opts.reducedFlashing then 0.35 else 0.75
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
		emitter.Lifetime = NumberRange.new(0.9, 1.5)
		emitter.Speed = NumberRange.new(0.8, 1.8)
		emitter.Acceleration = Vector3.new(0, 1.5, 0)
		emitter.SpreadAngle = Vector2.new(35, 35)
		emitter.Rate = Specs.scaleRate(3.0, opts, GuiService.ReducedMotionEnabled)
		emitter.Parent = core

		steady[id] = {
			id = id,
			kind = "Lantern",
			startedAt = os.clock(),
			instances = { core, halo },
			corePart = core,
			baseSize = baseSize,
			emitter = emitter,
		}
		return {
			id = id,
			disconnect = function()
				removeSteady(id)
			end,
		}
	end

	local function attachTowerEntrance(gateCenter: CFrame, width: number?, height: number?): AttachmentHandle
		nextId += 1
		local id = "TowerEntrance_" .. tostring(nextId)
		if destroyed then
			return { id = id, disconnect = function() end }
		end
		ensureLoop()
		local parent = getFolder()
		local w = width or Specs.LANDMARKS.towerGateOpeningWidth
		local h = height or Specs.LANDMARKS.towerGateOpeningHeight
		local baseSize = Vector3.new(w, h, 0.22)
		local veil = makePart(id .. "_Veil", baseSize, gateCenter, toColor3(Specs.PALETTE.violetDeep), Enum.Material.ForceField, 0.74, parent)

		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = Specs.TEXTURES.smoke
		emitter.Color = ColorSequence.new(toColor3(Specs.PALETTE.sanctuaryPurple), toColor3(Specs.PALETTE.sanctuaryGold))
		emitter.LightEmission = if opts.reducedFlashing then 0.2 else 0.45
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.35, 0.72),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 2.6) })
		emitter.Lifetime = NumberRange.new(1.2, 2.2)
		emitter.Speed = NumberRange.new(0.6, 1.6)
		emitter.Acceleration = Vector3.new(0, 1.2, 0)
		emitter.Rate = Specs.scaleRate(4.0, opts, GuiService.ReducedMotionEnabled)
		emitter.Parent = veil

		steady[id] = {
			id = id,
			kind = "Entrance",
			startedAt = os.clock(),
			instances = { veil },
			corePart = veil,
			baseSize = baseSize,
			emitter = emitter,
		}
		return {
			id = id,
			disconnect = function()
				removeSteady(id)
			end,
		}
	end

	local function attachArenaAtmosphere(arenaOrigin: Vector3, width: number?, depth: number?): AttachmentHandle
		nextId += 1
		local id = "ArenaAtmosphere_" .. tostring(nextId)
		if destroyed then
			return { id = id, disconnect = function() end }
		end
		ensureLoop()
		local parent = getFolder()
		local w = width or 72
		local d = depth or 52
		-- Keep drift high overhead so floor sightlines and CombatTell shapes stay crystal clear.
		local host = makePart(
			id .. "_Drift",
			Vector3.new(w, 0.4, d),
			CFrame.new(arenaOrigin + Vector3.new(0, Specs.LANDMARKS.arenaCeilingHeight, 0)),
			toColor3(Specs.PALETTE.arenaAsh),
			Enum.Material.SmoothPlastic,
			1,
			parent
		)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = Specs.TEXTURES.sparks
		emitter.Color = ColorSequence.new(toColor3(Specs.PALETTE.arenaAsh), toColor3(Specs.PALETTE.arenaEmber))
		emitter.LightEmission = if opts.reducedFlashing then 0.15 else 0.35
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.06) })
		emitter.Lifetime = NumberRange.new(2.8, 4.5)
		emitter.Speed = NumberRange.new(0.5, 1.4)
		emitter.Acceleration = Vector3.new(0.4, -1.6, 0.2)
		emitter.Rate = Specs.scaleRate(5.0, opts, GuiService.ReducedMotionEnabled)
		emitter.Parent = host

		steady[id] = {
			id = id,
			kind = "Atmosphere",
			startedAt = os.clock(),
			instances = { host },
			corePart = nil,
			baseSize = nil,
			emitter = emitter,
		}
		return {
			id = id,
			disconnect = function()
				removeSteady(id)
			end,
		}
	end

	local function playCue(cueId: string, position: Vector3)
		local spec = Specs.getCue(cueId)
		if spec == nil then
			return
		end
		playFloorRing(position + Vector3.new(0, 0.08, 0), spec.baseRadius, spec.endRadius, spec.primaryColor, spec.duration * 0.8, 0.38)
		emitBurst(
			position + Vector3.new(0, 1.0, 0),
			spec.baseParticles,
			spec.primaryColor,
			spec.secondaryColor,
			spec.texture,
			11,
			8,
			0.55,
			0.05,
			spec.duration * 0.45,
			spec.duration * 0.85
		)
		if Specs.allowTemporaryLight(spec, opts, GuiService.ReducedMotionEnabled) then
			playOptionalLight(position + Vector3.new(0, 2.0, 0), spec.primaryColor, 16, 1.6, spec.duration * 0.65)
		end
	end

	local function playPowerUnlock(position: Vector3, power: Specs.PowerKind)
		local primary, core = Specs.powerUnlockColors(power)
		playFloorRing(position + Vector3.new(0, 0.08, 0), 1.4, 5.8, primary, 0.95, 0.32)
		playFloorRing(position + Vector3.new(0, 0.12, 0), 0.7, 3.2, core, 0.55, 0.26)
		emitBurst(position + Vector3.new(0, 1.2, 0), 22, core, primary, Specs.TEXTURES.sparks, 15, 9, 0.6, 0, 0.35, 0.85)
		if not opts.reducedFlashing and not opts.mobileSafe and opts.quality ~= "Low" and not opts.reducedMotion and not GuiService.ReducedMotionEnabled then
			playOptionalLight(position + Vector3.new(0, 2.2, 0), primary, 18, 1.9, 0.65)
		end
	end

	local function cleanup()
		local ids: { string } = {}
		for id in steady do
			table.insert(ids, id)
		end
		for _, id in ids do
			removeSteady(id)
		end
		for _, anim in transients do
			anim.cleanup()
		end
		table.clear(transients)
	end

	local function destroy()
		if destroyed then
			return
		end
		destroyed = true
		cleanup()
		local conn = renderConn
		renderConn = nil
		if conn ~= nil then
			conn:Disconnect()
		end
		local current = folder
		folder = nil
		if current and current.Parent then
			current:Destroy()
		end
	end

	local controller: Controller = {
		attachKeeperLantern = attachKeeperLantern,
		attachTowerEntrance = attachTowerEntrance,
		attachArenaAtmosphere = attachArenaAtmosphere,
		playFloorTransition = function(position: Vector3)
			playCue("FloorTransition", position)
		end,
		playSanctuaryPortal = function(position: Vector3)
			playCue("SanctuaryPortal", position)
		end,
		playLevelUp = function(position: Vector3)
			playCue("LevelUp", position)
		end,
		playRewardCollect = function(position: Vector3)
			playCue("RewardCollect", position)
		end,
		playChestOpenPrototype = function(position: Vector3)
			playCue("ChestOpenPrototype", position)
		end,
		playPowerUnlock = playPowerUnlock,
		playBossEntranceAtmosphere = function(center: Vector3)
			playCue("BossEntranceAtmosphere", center)
		end,
		setOptions = function(patch: Specs.OptionsPatch): Specs.Options
			Specs.applyOptions(opts, patch)
			return Specs.cloneOptions(opts)
		end,
		getOptions = function(): Specs.Options
			return Specs.cloneOptions(opts)
		end,
		cleanup = cleanup,
		destroy = destroy,
	}
	return controller
end

local Renderer = {
	new = new,
}
table.freeze(Renderer)
return Renderer
