--!strict
-- Passive, unwired client presenter for CIN-01 signature ascension VFX prototype.
-- Does NOT auto-play, bind remotes, touch shared lighting presets, or grant rewards/progress.
-- Safe CLI no-op when Instance / game / CFrame are unavailable.

local AscentSpecs = require("./AscentSpecs")

local FOLDER_NAME = "ASCEND_CIN01_AscentPrototype"
local TEMP_CC_NAME = "ASCEND_CIN01_TempCC"

export type Inspect = {
	playing: boolean,
	variantId: string?,
	elapsed: number,
	activeParts: number,
	activeLights: number,
	hasTempCC: boolean,
	lastPhase: string,
}

export type Controller = {
	play: (variantId: AscentSpecs.AscentVariantId, anchorCFrame: any?, patch: AscentSpecs.OptionsPatch?) -> boolean,
	step: (deltaTime: number) -> AscentSpecs.AscentBeatSample?,
	skip: () -> (),
	cancel: () -> (),
	cleanup: () -> (),
	destroy: () -> (),
	setOptions: (patch: AscentSpecs.OptionsPatch) -> AscentSpecs.Options,
	inspect: () -> Inspect,
}

local function tryService(name: string): any
	local ok, svc = pcall(function()
		return game:GetService(name)
	end)
	if ok then
		return svc
	end
	return nil
end

local function hasRobloxInstances(): boolean
	return type(Instance) == "table" or type(Instance) == "userdata"
end

local function toColor3(c: AscentSpecs.Rgb): Color3
	return Color3.fromRGB(c.r, c.g, c.b)
end

local function new(initialPatch: AscentSpecs.OptionsPatch?): Controller
	local options = AscentSpecs.mergeOptions(AscentSpecs.getDefaultOptions(), initialPatch)
	local playing = false
	local activeVariant: AscentSpecs.AscentVariantId? = nil
	local elapsed = 0.0
	local lastPhase = "Done"
	local anchorCf: any = nil

	local folder: any = nil
	local beamPart: any = nil
	local baseRing: any = nil
	local stairParts: { any } = {}
	local emitters: { any } = {}
	local pointLight: any = nil
	local tempCC: any = nil
	local activePartsCount = 0
	local activeLightsCount = 0

	local function destroyVisuals()
		for _, p in stairParts do
			pcall(function()
				p:Destroy()
			end)
		end
		table.clear(stairParts)
		table.clear(emitters)
		if beamPart ~= nil then
			pcall(function()
				beamPart:Destroy()
			end)
			beamPart = nil
		end
		if baseRing ~= nil then
			pcall(function()
				baseRing:Destroy()
			end)
			baseRing = nil
		end
		if pointLight ~= nil then
			pcall(function()
				pointLight:Destroy()
			end)
			pointLight = nil
		end
		if folder ~= nil then
			pcall(function()
				folder:Destroy()
			end)
			folder = nil
		end
		if tempCC ~= nil then
			pcall(function()
				tempCC:Destroy()
			end)
			tempCC = nil
		end
		activePartsCount = 0
		activeLightsCount = 0
	end

	local function cleanup()
		playing = false
		activeVariant = nil
		elapsed = 0.0
		lastPhase = "Done"
		anchorCf = nil
		destroyVisuals()
	end

	local function spawnVisuals(spec: AscentSpecs.AscentVariantSpec, cf: any)
		if not hasRobloxInstances() then
			return
		end
		local workspace = tryService("Workspace")
		local lighting = tryService("Lighting")
		if workspace == nil then
			return
		end

		local budget = AscentSpecs.getBudget(options)
		local root = Instance.new("Folder")
		root.Name = FOLDER_NAME
		root.Parent = workspace
		folder = root

		local beam = Instance.new("Part")
		beam.Name = "AscentBeam"
		beam.Anchored = true
		beam.CanCollide = false
		beam.CanQuery = false
		beam.CanTouch = false
		beam.CastShadow = false
		beam.Material = Enum.Material.Neon
		beam.Shape = Enum.PartType.Cylinder
		beam.Color = toColor3(spec.primaryColor)
		beam.Transparency = 0.92
		beam.Size = Vector3.new(spec.shaftHeight, spec.shaftRadius * 2, spec.shaftRadius * 2)
		beam.CFrame = cf * CFrame.new(0, spec.shaftHeight * 0.5, 0) * CFrame.Angles(0, 0, math.pi * 0.5)
		beam.Parent = root
		beamPart = beam
		activePartsCount += 1

		local ring = Instance.new("Part")
		ring.Name = "AscentBaseRing"
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		ring.Material = Enum.Material.SmoothPlastic
		ring.Shape = Enum.PartType.Cylinder
		ring.Color = toColor3(spec.secondaryColor)
		ring.Transparency = 0.55
		ring.Size = Vector3.new(0.18, spec.shaftRadius * 2.4, spec.shaftRadius * 2.4)
		ring.CFrame = cf * CFrame.new(0, 0.12, 0) * CFrame.Angles(0, 0, math.pi * 0.5)
		ring.Parent = root
		baseRing = ring
		activePartsCount += 1

		for i = 1, budget.stairSteps do
			local step = Instance.new("Part")
			step.Name = `AscentStep_{i}`
			step.Anchored = true
			step.CanCollide = false
			step.CanQuery = false
			step.CanTouch = false
			step.CastShadow = false
			step.Material = Enum.Material.SmoothPlastic
			step.Color = toColor3(spec.secondaryColor)
			step.Size = Vector3.new(3.6, 0.22, 1.15)
			step.Transparency = 0.9
			step.Parent = root
			table.insert(stairParts, step)
			activePartsCount += 1
		end

		if budget.maxEmitters > 0 then
			local em = Instance.new("ParticleEmitter")
			em.Texture = spec.texture
			em.Rate = 0
			em.Speed = NumberRange.new(2.0, 5.5)
			em.Lifetime = NumberRange.new(0.9, 1.6)
			em.Color = ColorSequence.new(toColor3(spec.primaryColor), toColor3(spec.secondaryColor))
			em.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.35),
				NumberSequenceKeypoint.new(1.0, 1.0),
			})
			em.Parent = ring
			table.insert(emitters, em)
		end

		if budget.maxUnshadowedLights > 0 then
			local pl = Instance.new("PointLight")
			pl.Name = "AscentTempLight"
			pl.Shadows = false
			pl.Brightness = 0
			pl.Range = 22
			pl.Color = toColor3(spec.primaryColor)
			pl.Parent = ring
			pointLight = pl
			activeLightsCount = 1
		end

		if lighting ~= nil and not options.reducedFlashing and not options.mobileSafe and options.quality ~= "Low" then
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = TEMP_CC_NAME
			cc.Brightness = 0
			cc.Parent = lighting
			tempCC = cc
		end
	end

	local function applySample(spec: AscentSpecs.AscentVariantSpec, sample: AscentSpecs.AscentBeatSample)
		if not hasRobloxInstances() then
			return
		end
		if beamPart ~= nil then
			local r = spec.shaftRadius * 2 * sample.beamScale
			beamPart.Size = Vector3.new(spec.shaftHeight, r, r)
			beamPart.Transparency = 1.0 - (0.48 * sample.beamAlpha)
		end
		if baseRing ~= nil then
			baseRing.Transparency = 1.0 - (0.65 * sample.beamAlpha)
		end
		if anchorCf ~= nil then
			local count = #stairParts
			for i, step in stairParts do
				local frac = (i - 1) / math.max(count, 1)
				local y = 0.8 + frac * (spec.shaftHeight * 0.52)
				local ang = sample.swirlRadians + frac * math.pi * 2.0
				local rad = spec.shaftRadius * 0.88
				step.CFrame = anchorCf * CFrame.new(math.cos(ang) * rad, y, math.sin(ang) * rad) * CFrame.Angles(0, -ang, 0)
				local visible = sample.stairProgress >= frac * 0.8
				step.Transparency = if visible then 1.0 - (0.62 * sample.beamAlpha) else 0.96
			end
		end
		for _, em in emitters do
			em.Rate = sample.particleRate
		end
		if pointLight ~= nil then
			pointLight.Brightness = sample.lightBrightness
		end
		if tempCC ~= nil then
			tempCC.Brightness = sample.exposureNudge
		end
	end

	local function play(variantId: AscentSpecs.AscentVariantId, cf: any?, patch: AscentSpecs.OptionsPatch?): boolean
		local spec = AscentSpecs.getVariant(variantId)
		if spec == nil then
			return false
		end
		cleanup()
		if patch ~= nil then
			options = AscentSpecs.mergeOptions(options, patch)
		end
		playing = true
		activeVariant = variantId
		elapsed = 0.0
		anchorCf = cf
		spawnVisuals(spec, if cf ~= nil then cf else CFrame.new())
		local initial = AscentSpecs.sampleBeat(variantId, 0.0, options)
		lastPhase = initial.phase
		applySample(spec, initial)
		return true
	end

	local function step(deltaTime: number): AscentSpecs.AscentBeatSample?
		if not playing or activeVariant == nil then
			return nil
		end
		local spec = AscentSpecs.getVariant(activeVariant)
		if spec == nil then
			cleanup()
			return nil
		end
		elapsed += math.max(0.0, deltaTime)
		local sample = AscentSpecs.sampleBeat(activeVariant, elapsed, options)
		lastPhase = sample.phase
		applySample(spec, sample)
		if sample.finished then
			cleanup()
		end
		return sample
	end

	local function skip()
		cleanup()
	end

	local function cancel()
		cleanup()
	end

	local function destroy()
		cleanup()
	end

	local function setOptions(patch: AscentSpecs.OptionsPatch): AscentSpecs.Options
		options = AscentSpecs.mergeOptions(options, patch)
		return AscentSpecs.mergeOptions(options, nil)
	end

	local function inspect(): Inspect
		return {
			playing = playing,
			variantId = activeVariant,
			elapsed = elapsed,
			activeParts = activePartsCount,
			activeLights = activeLightsCount,
			hasTempCC = tempCC ~= nil,
			lastPhase = lastPhase,
		}
	end

	return {
		play = play,
		step = step,
		skip = skip,
		cancel = cancel,
		cleanup = cleanup,
		destroy = destroy,
		setOptions = setOptions,
		inspect = inspect,
	}
end

return {
	new = new,
}
