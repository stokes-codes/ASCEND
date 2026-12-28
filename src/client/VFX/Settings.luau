--!strict
-- Pure client VFX quality presets, performance budgets, and accessibility settings.
-- Engine-independent so headless Luau tests can validate every preset and clamping rule.
-- All arena caps stay strictly inside the D02 / D03 mobile-conscious budgets.

export type QualityPreset = "Low" | "Medium" | "High"

export type PresetSpec = {
	particleScale: number,
	maxEmitters: number,
	maxTrails: number,
	maxLights: number,
	maxAfterimages: number,
	maxPoolParts: number,
	enableGroundScorch: boolean,
	enableImpactHighlight: boolean,
	enableTemporaryLights: boolean,
	cameraShakeScale: number,
	flashAlphaCap: number,
	maxDrawDistance: number,
	lodNear: number,
	lodFar: number,
}

export type Config = {
	quality: QualityPreset,
	effectIntensity: number,
	reducedMotion: boolean,
	reducedFlashing: boolean,
	cameraShakeScale: number,
	mobileSafe: boolean,
}

export type Patch = {
	quality: QualityPreset?,
	effectIntensity: number?,
	reducedMotion: boolean?,
	reducedFlashing: boolean?,
	cameraShakeScale: number?,
	mobileSafe: boolean?,
}

export type EffectiveCaps = {
	quality: QualityPreset,
	effectIntensity: number,
	reducedMotion: boolean,
	reducedFlashing: boolean,
	mobileSafe: boolean,
	particleScale: number,
	maxEmitters: number,
	maxTrails: number,
	maxLights: number,
	maxAfterimages: number,
	maxPoolParts: number,
	enableGroundScorch: boolean,
	enableImpactHighlight: boolean,
	enableTemporaryLights: boolean,
	cameraShakeScale: number,
	flashAlphaCap: number,
	maxDrawDistance: number,
	lodNear: number,
	lodFar: number,
}

-- D02 / D03 hard arena ceilings. High preset never exceeds these.
local ARENA_CEILING = table.freeze({
	maxEmitters = 12,
	maxTrails = 4,
	maxLights = 4,
	maxPoolParts = 16,
})

local MIN_INTENSITY = 0.2
local MAX_INTENSITY = 1.0
local REDUCED_MOTION_PARTICLE_FACTOR = 0.45
local REDUCED_FLASH_ALPHA_CAP = 0.42

local PRESETS: { [QualityPreset]: PresetSpec } = table.freeze({
	Low = table.freeze({
		particleScale = 0.35,
		maxEmitters = 4,
		maxTrails = 2,
		maxLights = 0,
		maxAfterimages = 1,
		maxPoolParts = 8,
		enableGroundScorch = false,
		enableImpactHighlight = true,
		enableTemporaryLights = false,
		cameraShakeScale = 0.4,
		flashAlphaCap = 0.55,
		maxDrawDistance = 75,
		lodNear = 28,
		lodFar = 55,
	}),
	Medium = table.freeze({
		particleScale = 0.7,
		maxEmitters = 8,
		maxTrails = 3,
		maxLights = 2,
		maxAfterimages = 2,
		maxPoolParts = 12,
		enableGroundScorch = true,
		enableImpactHighlight = true,
		enableTemporaryLights = true,
		cameraShakeScale = 0.75,
		flashAlphaCap = 0.78,
		maxDrawDistance = 110,
		lodNear = 40,
		lodFar = 80,
	}),
	High = table.freeze({
		particleScale = 1.0,
		maxEmitters = 12,
		maxTrails = 4,
		maxLights = 4,
		maxAfterimages = 3,
		maxPoolParts = 16,
		enableGroundScorch = true,
		enableImpactHighlight = true,
		enableTemporaryLights = true,
		cameraShakeScale = 1.0,
		flashAlphaCap = 0.92,
		maxDrawDistance = 150,
		lodNear = 55,
		lodFar = 105,
	}),
})

local DEFAULTS: Config = table.freeze({
	quality = "Medium" :: QualityPreset,
	effectIntensity = 1.0,
	reducedMotion = false,
	reducedFlashing = false,
	cameraShakeScale = 1.0,
	mobileSafe = false,
})

local function clampFinite(value: number, low: number, high: number, fallback: number): number
	if value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	return math.clamp(value, low, high)
end

local function isQualityPreset(value: any): boolean
	return value == "Low" or value == "Medium" or value == "High"
end

local function create(initial: Patch?): Config
	local config: Config = {
		quality = DEFAULTS.quality,
		effectIntensity = DEFAULTS.effectIntensity,
		reducedMotion = DEFAULTS.reducedMotion,
		reducedFlashing = DEFAULTS.reducedFlashing,
		cameraShakeScale = DEFAULTS.cameraShakeScale,
		mobileSafe = DEFAULTS.mobileSafe,
	}
	if initial ~= nil then
		if initial.quality ~= nil and isQualityPreset(initial.quality) then
			config.quality = initial.quality
		end
		if type(initial.effectIntensity) == "number" then
			config.effectIntensity = clampFinite(initial.effectIntensity, MIN_INTENSITY, MAX_INTENSITY, DEFAULTS.effectIntensity)
		end
		if type(initial.reducedMotion) == "boolean" then
			config.reducedMotion = initial.reducedMotion
		end
		if type(initial.reducedFlashing) == "boolean" then
			config.reducedFlashing = initial.reducedFlashing
		end
		if type(initial.cameraShakeScale) == "number" then
			config.cameraShakeScale = clampFinite(initial.cameraShakeScale, 0, 1, DEFAULTS.cameraShakeScale)
		end
		if type(initial.mobileSafe) == "boolean" then
			config.mobileSafe = initial.mobileSafe
		end
	end
	return config
end

local function apply(config: Config, patch: Patch): Config
	if patch.quality ~= nil and isQualityPreset(patch.quality) then
		config.quality = patch.quality
	end
	if patch.effectIntensity ~= nil and type(patch.effectIntensity) == "number" then
		config.effectIntensity = clampFinite(patch.effectIntensity, MIN_INTENSITY, MAX_INTENSITY, config.effectIntensity)
	end
	if patch.reducedMotion ~= nil and type(patch.reducedMotion) == "boolean" then
		config.reducedMotion = patch.reducedMotion
	end
	if patch.reducedFlashing ~= nil and type(patch.reducedFlashing) == "boolean" then
		config.reducedFlashing = patch.reducedFlashing
	end
	if patch.cameraShakeScale ~= nil and type(patch.cameraShakeScale) == "number" then
		config.cameraShakeScale = clampFinite(patch.cameraShakeScale, 0, 1, config.cameraShakeScale)
	end
	if patch.mobileSafe ~= nil and type(patch.mobileSafe) == "boolean" then
		config.mobileSafe = patch.mobileSafe
	end
	return config
end

local function reset(config: Config): Config
	config.quality = DEFAULTS.quality
	config.effectIntensity = DEFAULTS.effectIntensity
	config.reducedMotion = DEFAULTS.reducedMotion
	config.reducedFlashing = DEFAULTS.reducedFlashing
	config.cameraShakeScale = DEFAULTS.cameraShakeScale
	config.mobileSafe = DEFAULTS.mobileSafe
	return config
end

local function snapshot(config: Config): Config
	return table.freeze({
		quality = config.quality,
		effectIntensity = config.effectIntensity,
		reducedMotion = config.reducedMotion,
		reducedFlashing = config.reducedFlashing,
		cameraShakeScale = config.cameraShakeScale,
		mobileSafe = config.mobileSafe,
	})
end

local function getPreset(quality: QualityPreset): PresetSpec
	return PRESETS[quality] or PRESETS.Medium
end

local function resolve(config: Config, systemReducedMotion: boolean?): EffectiveCaps
	local effectiveQuality: QualityPreset = config.quality
	if config.mobileSafe and effectiveQuality == "High" then
		effectiveQuality = "Medium"
	end
	local reducedMotion = config.reducedMotion or systemReducedMotion == true
	-- D02 / D03 rule: reduced-effects/reduced-motion falls back toward the low budget column.
	local spec = if reducedMotion then PRESETS.Low else getPreset(effectiveQuality)
	local intensity = clampFinite(config.effectIntensity, MIN_INTENSITY, MAX_INTENSITY, DEFAULTS.effectIntensity)
	local particleScale = spec.particleScale * intensity
	if reducedMotion then
		particleScale = math.min(particleScale, PRESETS.Low.particleScale * REDUCED_MOTION_PARTICLE_FACTOR * (intensity / MAX_INTENSITY) + 0.15)
	end

	local maxLights = spec.maxLights
	local enableLights = spec.enableTemporaryLights
	if config.mobileSafe then
		maxLights = math.min(maxLights, 1)
	end
	if config.reducedFlashing then
		maxLights = 0
		enableLights = false
	end

	local shakeScale = if reducedMotion
		then 0
		else clampFinite(config.cameraShakeScale, 0, 1, 1) * spec.cameraShakeScale

	local flashAlphaCap = spec.flashAlphaCap
	if config.reducedFlashing then
		flashAlphaCap = math.min(flashAlphaCap, REDUCED_FLASH_ALPHA_CAP)
	end

	return table.freeze({
		quality = effectiveQuality,
		effectIntensity = intensity,
		reducedMotion = reducedMotion,
		reducedFlashing = config.reducedFlashing,
		mobileSafe = config.mobileSafe,
		particleScale = math.clamp(particleScale, 0.1, 1.0),
		maxEmitters = math.min(spec.maxEmitters, ARENA_CEILING.maxEmitters),
		maxTrails = math.min(spec.maxTrails, ARENA_CEILING.maxTrails),
		maxLights = math.min(maxLights, ARENA_CEILING.maxLights),
		maxAfterimages = if reducedMotion then 1 else spec.maxAfterimages,
		maxPoolParts = math.min(spec.maxPoolParts, ARENA_CEILING.maxPoolParts),
		enableGroundScorch = spec.enableGroundScorch and not reducedMotion,
		enableImpactHighlight = spec.enableImpactHighlight,
		enableTemporaryLights = enableLights and maxLights > 0,
		cameraShakeScale = shakeScale,
		flashAlphaCap = flashAlphaCap,
		maxDrawDistance = spec.maxDrawDistance,
		lodNear = spec.lodNear,
		lodFar = spec.lodFar,
	})
end

return table.freeze({
	ARENA_CEILING = ARENA_CEILING,
	DEFAULTS = DEFAULTS,
	PRESETS = PRESETS,
	MIN_INTENSITY = MIN_INTENSITY,
	MAX_INTENSITY = MAX_INTENSITY,
	isQualityPreset = isQualityPreset,
	create = create,
	apply = apply,
	reset = reset,
	snapshot = snapshot,
	getPreset = getPreset,
	resolve = resolve,
})
