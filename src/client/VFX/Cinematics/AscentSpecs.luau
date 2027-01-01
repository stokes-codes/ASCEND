--!strict
-- Pure specifications, regional variants, accessibility scaling, and budget caps for CIN-01
-- ascension transition VFX. Engine-independent so headless Luau tests can verify every rule.
-- Passive & unwired: never triggers progression, never grants rewards, never alters LightingPresets.

export type QualityPreset = "Low" | "Medium" | "High"

export type AscentVariantId =
	"F5_Prototype"
	| "F25_CinderlockToAbyss"
	| "F50_GlasscrownToRift"
	| "F75_RiftmasonToKingdom"
	| "F100_UncrownedBeyond"

export type Rgb = { r: number, g: number, b: number }

export type Options = {
	quality: QualityPreset,
	effectIntensity: number,
	reducedMotion: boolean,
	reducedFlashing: boolean,
	mobileSafe: boolean,
}

export type OptionsPatch = {
	quality: QualityPreset?,
	effectIntensity: number?,
	reducedMotion: boolean?,
	reducedFlashing: boolean?,
	mobileSafe: boolean?,
}

export type AscentBudget = {
	maxTransientParts: number,
	maxEmitters: number,
	maxShadowedLights: number,
	maxUnshadowedLights: number,
	stairSteps: number,
}

export type AscentVariantSpec = {
	id: AscentVariantId,
	displayLabel: string,
	duration: number,
	isPermanentCheckpoint: boolean,
	containsFalseSummitReveal: boolean,
	requiresDurableCommit: boolean,
	primaryColor: Rgb,
	secondaryColor: Rgb,
	shaftRadius: number,
	shaftHeight: number,
	baseParticleRate: number,
	maxExposureNudge: number,
	maxLightBrightness: number,
	texture: string,
}

export type AscentBeatSample = {
	progress: number,
	phase: "Release" | "Ascend" | "Shift" | "Arrive" | "Done",
	beamAlpha: number,
	beamScale: number,
	stairProgress: number,
	swirlRadians: number,
	particleRate: number,
	exposureNudge: number,
	lightBrightness: number,
	finished: boolean,
}

local function rgb(r: number, g: number, b: number): Rgb
	return { r = r, g = g, b = b }
end

local BUILTIN_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local BUILTIN_SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local DEFAULT_OPTIONS: Options = {
	quality = "Medium",
	effectIntensity = 1.0,
	reducedMotion = false,
	reducedFlashing = false,
	mobileSafe = false,
}

local BUDGET: AscentBudget = {
	maxTransientParts = 14,
	maxEmitters = 3,
	maxShadowedLights = 0,
	maxUnshadowedLights = 1,
	stairSteps = 6,
}

-- All colors verified >= 120 Euclidean RGB distance from tellGold (#F5C542 = 245, 197, 66).
-- F5_Prototype is explicitly temporary (isPermanentCheckpoint = false).
-- False-summit reveal is locked strictly to F100_UncrownedBeyond.
local VARIANTS: { [AscentVariantId]: AscentVariantSpec } = {
	F5_Prototype = {
		id = "F5_Prototype",
		displayLabel = "Floor 5 Temporary Ascent Preview",
		duration = 3.5,
		isPermanentCheckpoint = false,
		containsFalseSummitReveal = false,
		requiresDurableCommit = true,
		primaryColor = rgb(167, 180, 194), -- #A7B4C2 cool ash steel
		secondaryColor = rgb(143, 98, 200), -- #8F62C8 lantern violet
		shaftRadius = 4.5,
		shaftHeight = 26.0,
		baseParticleRate = 14,
		maxExposureNudge = 0.08,
		maxLightBrightness = 1.1,
		texture = BUILTIN_SMOKE,
	},
	F25_CinderlockToAbyss = {
		id = "F25_CinderlockToAbyss",
		displayLabel = "Forgotten Depths to Crimson Abyss",
		duration = 4.2,
		isPermanentCheckpoint = true,
		containsFalseSummitReveal = false,
		requiresDurableCommit = true,
		primaryColor = rgb(184, 73, 28), -- #B8491C cooled kiln ember
		secondaryColor = rgb(110, 48, 72), -- #6E3048 crimson abyss plum
		shaftRadius = 5.5,
		shaftHeight = 32.0,
		baseParticleRate = 18,
		maxExposureNudge = 0.12,
		maxLightBrightness = 1.4,
		texture = BUILTIN_SPARK,
	},
	F50_GlasscrownToRift = {
		id = "F50_GlasscrownToRift",
		displayLabel = "Crimson Abyss to Shattered Realm",
		duration = 4.2,
		isPermanentCheckpoint = true,
		containsFalseSummitReveal = false,
		requiresDurableCommit = true,
		primaryColor = rgb(201, 184, 216), -- #C9B8D8 mirror lilac
		secondaryColor = rgb(123, 91, 196), -- #7B5BC4 rift violet
		shaftRadius = 5.5,
		shaftHeight = 34.0,
		baseParticleRate = 18,
		maxExposureNudge = 0.12,
		maxLightBrightness = 1.4,
		texture = BUILTIN_SPARK,
	},
	F75_RiftmasonToKingdom = {
		id = "F75_RiftmasonToKingdom",
		displayLabel = "Shattered Realm to Fallen Kingdom",
		duration = 4.2,
		isPermanentCheckpoint = true,
		containsFalseSummitReveal = false,
		requiresDurableCommit = true,
		primaryColor = rgb(123, 91, 196), -- #7B5BC4 stitched seam violet
		secondaryColor = rgb(167, 180, 194), -- #A7B4C2 tarnished royal steel
		shaftRadius = 6.0,
		shaftHeight = 36.0,
		baseParticleRate = 18,
		maxExposureNudge = 0.10,
		maxLightBrightness = 1.3,
		texture = BUILTIN_SMOKE,
	},
	F100_UncrownedBeyond = {
		id = "F100_UncrownedBeyond",
		displayLabel = "Floor 100 Summit Opening",
		duration = 4.5,
		isPermanentCheckpoint = true,
		containsFalseSummitReveal = true,
		requiresDurableCommit = true,
		primaryColor = rgb(167, 180, 194), -- #A7B4C2 cold stone steel
		secondaryColor = rgb(195, 162, 240), -- #C3A2F0 high vault violet
		shaftRadius = 6.5,
		shaftHeight = 42.0,
		baseParticleRate = 22,
		maxExposureNudge = 0.14,
		maxLightBrightness = 1.6,
		texture = BUILTIN_SPARK,
	},
}

local VARIANT_ORDER: { AscentVariantId } = {
	"F5_Prototype",
	"F25_CinderlockToAbyss",
	"F50_GlasscrownToRift",
	"F75_RiftmasonToKingdom",
	"F100_UncrownedBeyond",
}

local function clamp(x: number, lo: number, hi: number): number
	if x < lo then
		return lo
	elseif x > hi then
		return hi
	end
	return x
end

local function mergeOptions(base: Options, patch: OptionsPatch?): Options
	local out: Options = {
		quality = base.quality,
		effectIntensity = base.effectIntensity,
		reducedMotion = base.reducedMotion,
		reducedFlashing = base.reducedFlashing,
		mobileSafe = base.mobileSafe,
	}
	if patch ~= nil then
		if patch.quality ~= nil then
			out.quality = patch.quality
		end
		if patch.effectIntensity ~= nil then
			out.effectIntensity = clamp(patch.effectIntensity, 0.0, 1.5)
		end
		if patch.reducedMotion ~= nil then
			out.reducedMotion = patch.reducedMotion
		end
		if patch.reducedFlashing ~= nil then
			out.reducedFlashing = patch.reducedFlashing
		end
		if patch.mobileSafe ~= nil then
			out.mobileSafe = patch.mobileSafe
		end
	end
	return out
end

local function getDefaultOptions(): Options
	return mergeOptions(DEFAULT_OPTIONS, nil)
end

local function getBudget(opts: Options?): AscentBudget
	local o = if opts ~= nil then opts else DEFAULT_OPTIONS
	local lights = if (o.mobileSafe or o.reducedFlashing or o.quality == "Low") then 0 else BUDGET.maxUnshadowedLights
	local emitters = if o.quality == "Low" then 1 elseif o.mobileSafe then 2 else BUDGET.maxEmitters
	return {
		maxTransientParts = BUDGET.maxTransientParts,
		maxEmitters = emitters,
		maxShadowedLights = 0,
		maxUnshadowedLights = lights,
		stairSteps = BUDGET.stairSteps,
	}
end

local function getVariant(id: AscentVariantId): AscentVariantSpec?
	return VARIANTS[id]
end

local function listVariantIds(): { AscentVariantId }
	local out: { AscentVariantId } = {}
	for _, id in VARIANT_ORDER do
		table.insert(out, id)
	end
	return out
end

local function qualityScale(q: QualityPreset, mobileSafe: boolean): number
	local base = if q == "Low" then 0.45 elseif q == "High" then 1.0 else 0.75
	if mobileSafe then
		base *= 0.7
	end
	return base
end

local function sampleBeat(id: AscentVariantId, elapsed: number, opts: Options?): AscentBeatSample
	local spec = VARIANTS[id]
	local o = if opts ~= nil then opts else DEFAULT_OPTIONS
	if spec == nil then
		return {
			progress = 1.0,
			phase = "Done",
			beamAlpha = 0.0,
			beamScale = 0.0,
			stairProgress = 1.0,
			swirlRadians = 0.0,
			particleRate = 0.0,
			exposureNudge = 0.0,
			lightBrightness = 0.0,
			finished = true,
		}
	end

	local p = clamp(elapsed / spec.duration, 0.0, 1.0)
	local finished = elapsed >= spec.duration
	local phase: "Release" | "Ascend" | "Shift" | "Arrive" | "Done"
	if finished then
		phase = "Done"
	elseif p < 0.20 then
		phase = "Release"
	elseif p < 0.55 then
		phase = "Ascend"
	elseif p < 0.82 then
		phase = "Shift"
	else
		phase = "Arrive"
	end

	local envelope = math.sin(p * math.pi)
	local qScale = qualityScale(o.quality, o.mobileSafe) * o.effectIntensity
	local swirl = if o.reducedMotion then 0.0 else p * math.pi * 2.0
	local beamScale = if o.reducedMotion then 1.0 else 0.65 + 0.35 * envelope
	local allowFlash = (not o.reducedFlashing) and (not o.mobileSafe) and o.quality ~= "Low"
	local exposure = if allowFlash then spec.maxExposureNudge * envelope * o.effectIntensity else 0.0
	local light = if allowFlash then spec.maxLightBrightness * envelope * o.effectIntensity else 0.0

	return {
		progress = p,
		phase = phase,
		beamAlpha = if finished then 0.0 else envelope * clamp(o.effectIntensity, 0.0, 1.0),
		beamScale = beamScale,
		stairProgress = clamp((p - 0.10) / 0.72, 0.0, 1.0),
		swirlRadians = swirl,
		particleRate = if finished then 0.0 else spec.baseParticleRate * qScale * envelope,
		exposureNudge = exposure,
		lightBrightness = light,
		finished = finished,
	}
end

return {
	getDefaultOptions = getDefaultOptions,
	mergeOptions = mergeOptions,
	getBudget = getBudget,
	getVariant = getVariant,
	listVariantIds = listVariantIds,
	sampleBeat = sampleBeat,
}
