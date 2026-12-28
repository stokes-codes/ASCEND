--!strict
-- Pure distance-based LOD, accessibility scaling, and live VFX budget tracking.
-- Enforces one critical accessibility invariant: enemy attack warnings ("Tell") are NEVER culled.

local Settings = require("./Settings")

export type Priority = "Tell" | "Defense" | "Combat" | "Ambient"
export type LodLevel = "full" | "reduced" | "minimal" | "readable" | "culled"
export type ResourceKind = "emitter" | "trail" | "light" | "decal" | "highlight"

export type Tracker = {
	active: { [string]: number },
	dropped: { [string]: number },
}

local MAX_SINGLE_BURST = 40

local function newTracker(): Tracker
	local active: { [string]: number } = {
		emitter = 0,
		trail = 0,
		light = 0,
		decal = 0,
		highlight = 0,
	}
	local dropped: { [string]: number } = {
		emitter = 0,
		trail = 0,
		light = 0,
		decal = 0,
		highlight = 0,
	}
	return {
		active = active,
		dropped = dropped,
	}
end

local function tryAcquire(tracker: Tracker, kind: ResourceKind, cap: number): boolean
	local limit = math.max(0, math.floor(cap))
	local current = tracker.active[kind] or 0
	if current >= limit then
		tracker.dropped[kind] = (tracker.dropped[kind] or 0) + 1
		return false
	end
	tracker.active[kind] = current + 1
	return true
end

local function release(tracker: Tracker, kind: ResourceKind)
	local current = tracker.active[kind] or 0
	if current > 0 then
		tracker.active[kind] = current - 1
	end
end

local function count(tracker: Tracker, kind: ResourceKind): number
	return tracker.active[kind] or 0
end

local function dropped(tracker: Tracker, kind: ResourceKind): number
	return tracker.dropped[kind] or 0
end

local function resetTracker(tracker: Tracker)
	tracker.active.emitter = 0
	tracker.active.trail = 0
	tracker.active.light = 0
	tracker.active.decal = 0
	tracker.active.highlight = 0
end

local function evaluateLod(distance: number, caps: Settings.EffectiveCaps, priority: Priority): LodLevel
	local safeDistance = if distance ~= distance or distance < 0 then 0 else distance
	-- Non-negotiable accessibility invariant: enemy attack warnings stay readable at every setting and distance.
	if priority == "Tell" then
		if safeDistance <= caps.lodFar then
			return "full"
		end
		return "readable"
	end

	-- Defensive reads (Parry / Block / Dodge) remain visible slightly further than decorative effects.
	local maxDist = if priority == "Defense" then caps.maxDrawDistance * 1.15 else caps.maxDrawDistance
	if safeDistance > maxDist then
		return "culled"
	end
	if safeDistance <= caps.lodNear then
		return "full"
	end
	if safeDistance <= caps.lodFar then
		return "reduced"
	end
	if priority == "Ambient" then
		return "culled"
	end
	return "minimal"
end

local function lodFactor(lod: LodLevel): number
	if lod == "full" then
		return 1.0
	elseif lod == "reduced" then
		return 0.55
	elseif lod == "minimal" then
		return 0.25
	elseif lod == "readable" then
		return 0.5
	end
	return 0
end

local function scaleParticles(baseCount: number, caps: Settings.EffectiveCaps, lod: LodLevel, priority: Priority): number
	if baseCount <= 0 or lod == "culled" then
		return 0
	end
	local factor = lodFactor(lod)
	if factor <= 0 then
		return 0
	end
	local scaled = math.floor(baseCount * caps.particleScale * factor + 0.5)
	if priority == "Tell" or priority == "Defense" then
		scaled = math.max(scaled, 1)
	elseif scaled <= 0 and caps.particleScale >= 0.2 then
		scaled = 1
	end
	return math.clamp(scaled, 0, MAX_SINGLE_BURST)
end

local function scaleShake(baseStrength: number, caps: Settings.EffectiveCaps): number
	if baseStrength <= 0 or caps.reducedMotion or caps.cameraShakeScale <= 0 then
		return 0
	end
	return math.max(0, baseStrength * caps.cameraShakeScale)
end

-- Converts a target opacity (1 - transparency) into a safe transparency respecting flashAlphaCap.
local function safeTransparency(baseTransparency: number, caps: Settings.EffectiveCaps, isFlash: boolean?): number
	local clamped = math.clamp(baseTransparency, 0, 1)
	if isFlash ~= true then
		return clamped
	end
	local opacity = 1 - clamped
	local cappedOpacity = math.min(opacity, caps.flashAlphaCap)
	return math.clamp(1 - cappedOpacity, 0, 1)
end

local function safeLightBrightness(baseBrightness: number, caps: Settings.EffectiveCaps): number
	if baseBrightness <= 0 or not caps.enableTemporaryLights then
		return 0
	end
	local scaled = baseBrightness * caps.effectIntensity
	if caps.reducedFlashing then
		return 0
	end
	return math.clamp(scaled, 0, 4)
end

local Budget = {
	MAX_SINGLE_BURST = MAX_SINGLE_BURST,
	newTracker = newTracker,
	tryAcquire = tryAcquire,
	release = release,
	count = count,
	dropped = dropped,
	resetTracker = resetTracker,
	evaluateLod = evaluateLod,
	lodFactor = lodFactor,
	scaleParticles = scaleParticles,
	scaleShake = scaleShake,
	safeTransparency = safeTransparency,
	safeLightBrightness = safeLightBrightness,
}
table.freeze(Budget)
return Budget
