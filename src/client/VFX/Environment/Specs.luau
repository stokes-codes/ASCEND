--!strict
-- Pure specifications, mobile budgets, pulse curves, and accessibility rules for Phase 4
-- environmental and progression VFX (Sanctuary, Keeper lantern, tower entrances, floor transitions,
-- portals, level-up, reward collection, chest prototype, power unlocks, boss entrance, arena atmosphere).
-- Engine-independent so headless Luau tests can verify every budget and readability constraint.
-- Passive and unwired: never modifies ART-02 geometry, U01 cutscenes/UI, or server progression.

export type QualityPreset = "Low" | "Medium" | "High"
export type PowerKind = "Flame" | "Lightning" | "Frost"
export type EnvironmentZone = "Sanctuary" | "Arena"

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

export type ZoneBudget = {
	maxSteadyEmitters: number,
	maxTransientEmitters: number,
	maxExtraUnshadowedLights: number,
	maxActiveRings: number,
}

export type CueSpec = {
	id: string,
	zone: EnvironmentZone,
	duration: number,
	baseParticles: number,
	baseRadius: number,
	endRadius: number,
	usesTemporaryLight: boolean,
	prototypeOnly: boolean,
	primaryColor: Rgb,
	secondaryColor: Rgb,
	texture: string,
}

export type LanternSample = {
	scale: number,
	transparency: number,
	moteRate: number,
}

export type PortalSample = {
	shimmerTransparency: number,
	ringScale: number,
	moteRate: number,
}

local function rgb(r: number, g: number, b: number): Rgb
	local color: Rgb = { r = r, g = g, b = b }
	table.freeze(color)
	return color
end

-- Built-in Roblox engine particle textures only (zero external Creator Hub uploads).
local TEXTURES = {
	sparks = "rbxasset://textures/particles/fire_sparks_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
}
table.freeze(TEXTURES)

-- Palette aligned with ART-02 Theme.luau and D02/D03 dark charcoal / purple / gold aesthetic.
-- Explicitly dimmer/warmer/more violet than hostile pale-gold CombatTell (#EBC86E).
local PALETTE = {
	sanctuaryGold = rgb(196, 150, 62),
	sanctuaryPurple = rgb(150, 110, 220),
	violetDeep = rgb(62, 42, 102),
	lanternAmber = rgb(238, 174, 88),
	lanternCore = rgb(255, 228, 178),
	obsidianMist = rgb(44, 40, 56),
	arenaAsh = rgb(86, 78, 96),
	arenaEmber = rgb(216, 104, 48),
	levelPearl = rgb(238, 232, 248),
	levelGold = rgb(224, 186, 108),
	rewardGold = rgb(236, 194, 96),
	chestGold = rgb(246, 206, 114),
	flameCore = rgb(255, 212, 152),
	flamePrimary = rgb(255, 108, 38),
	lightningCore = rgb(244, 238, 255),
	lightningPrimary = rgb(176, 148, 255),
	frostCore = rgb(244, 252, 255),
	frostPrimary = rgb(184, 228, 246),
	bossVoid = rgb(98, 62, 142),
	bossAsh = rgb(52, 46, 62),
}
table.freeze(PALETTE)

-- ART-02 WorldBuilder already places 1 shadowed + 2 unshadowed lights and 6 room emitters in Sanctuary,
-- and 1 shadowed + 4 unshadowed lights and 4 room emitters in Floor 1 Arena.
-- Steady-state client attachments therefore add 0 extra PointLights to protect mobile light budgets.
local SANCTUARY_BUDGET: ZoneBudget = {
	maxSteadyEmitters = 2,
	maxTransientEmitters = 3,
	maxExtraUnshadowedLights = 0,
	maxActiveRings = 4,
}
table.freeze(SANCTUARY_BUDGET)

local ARENA_BUDGET: ZoneBudget = {
	maxSteadyEmitters = 2,
	maxTransientEmitters = 4,
	maxExtraUnshadowedLights = 0,
	maxActiveRings = 4,
}
table.freeze(ARENA_BUDGET)

-- Exact landmark coordinates mirrored from src/server/Art/Layout.luau for clean alignment without runtime coupling.
local LANDMARKS = {
	keeperLanternOffset = { x = -7.6, y = 4.1, z = -7.4 },
	towerGateOffset = { x = 0, y = 5.5, z = -19 },
	towerGateOpeningWidth = 6.5,
	towerGateOpeningHeight = 10.5,
	sanctuarySpawnOffset = { x = 0, y = 0.4, z = 10 },
	arenaCeilingHeight = 13.5,
}
table.freeze(LANDMARKS)

local CUE_FLOOR_TRANSITION: CueSpec = {
	id = "FloorTransition",
	zone = "Arena",
	duration = 1.15,
	baseParticles = 18,
	baseRadius = 2.4,
	endRadius = 6.8,
	usesTemporaryLight = false,
	prototypeOnly = false,
	primaryColor = PALETTE.sanctuaryPurple,
	secondaryColor = PALETTE.sanctuaryGold,
	texture = TEXTURES.sparks,
}
table.freeze(CUE_FLOOR_TRANSITION)

local CUE_SANCTUARY_PORTAL: CueSpec = {
	id = "SanctuaryPortal",
	zone = "Sanctuary",
	duration = 1.0,
	baseParticles = 16,
	baseRadius = 3.2,
	endRadius = 1.2,
	usesTemporaryLight = false,
	prototypeOnly = false,
	primaryColor = PALETTE.sanctuaryPurple,
	secondaryColor = PALETTE.levelPearl,
	texture = TEXTURES.sparks,
}
table.freeze(CUE_SANCTUARY_PORTAL)

local CUE_LEVEL_UP: CueSpec = {
	id = "LevelUp",
	zone = "Sanctuary",
	duration = 1.35,
	baseParticles = 24,
	baseRadius = 1.6,
	endRadius = 6.2,
	usesTemporaryLight = true,
	prototypeOnly = false,
	primaryColor = PALETTE.levelGold,
	secondaryColor = PALETTE.levelPearl,
	texture = TEXTURES.sparks,
}
table.freeze(CUE_LEVEL_UP)

local CUE_REWARD_COLLECT: CueSpec = {
	id = "RewardCollect",
	zone = "Sanctuary",
	duration = 0.65,
	baseParticles = 12,
	baseRadius = 2.0,
	endRadius = 0.5,
	usesTemporaryLight = false,
	prototypeOnly = false,
	primaryColor = PALETTE.rewardGold,
	secondaryColor = PALETTE.levelPearl,
	texture = TEXTURES.sparks,
}
table.freeze(CUE_REWARD_COLLECT)

local CUE_CHEST_PROTOTYPE: CueSpec = {
	id = "ChestOpenPrototype",
	zone = "Arena",
	duration = 1.4,
	baseParticles = 22,
	baseRadius = 1.2,
	endRadius = 5.4,
	usesTemporaryLight = true,
	prototypeOnly = true,
	primaryColor = PALETTE.chestGold,
	secondaryColor = PALETTE.levelPearl,
	texture = TEXTURES.sparks,
}
table.freeze(CUE_CHEST_PROTOTYPE)

local CUE_BOSS_ENTRANCE: CueSpec = {
	id = "BossEntranceAtmosphere",
	zone = "Arena",
	duration = 1.8,
	baseParticles = 20,
	baseRadius = 4.0,
	endRadius = 14.0,
	usesTemporaryLight = false,
	prototypeOnly = false,
	primaryColor = PALETTE.bossVoid,
	secondaryColor = PALETTE.bossAsh,
	texture = TEXTURES.smoke,
}
table.freeze(CUE_BOSS_ENTRANCE)

local CUES: { [string]: CueSpec } = {
	FloorTransition = CUE_FLOOR_TRANSITION,
	SanctuaryPortal = CUE_SANCTUARY_PORTAL,
	LevelUp = CUE_LEVEL_UP,
	RewardCollect = CUE_REWARD_COLLECT,
	ChestOpenPrototype = CUE_CHEST_PROTOTYPE,
	BossEntranceAtmosphere = CUE_BOSS_ENTRANCE,
}
table.freeze(CUES)

local DEFAULTS: Options = {
	quality = "Medium",
	effectIntensity = 1.0,
	reducedMotion = false,
	reducedFlashing = false,
	mobileSafe = false,
}
table.freeze(DEFAULTS)

local function clampFinite(value: number, low: number, high: number, fallback: number): number
	if value ~= value or value == math.huge or value == -math.huge then
		return fallback
	end
	return math.clamp(value, low, high)
end

local function isQuality(value: any): boolean
	return value == "Low" or value == "Medium" or value == "High"
end

local function createOptions(patch: OptionsPatch?): Options
	local opts: Options = {
		quality = DEFAULTS.quality,
		effectIntensity = DEFAULTS.effectIntensity,
		reducedMotion = DEFAULTS.reducedMotion,
		reducedFlashing = DEFAULTS.reducedFlashing,
		mobileSafe = DEFAULTS.mobileSafe,
	}
	if patch ~= nil then
		local q = patch.quality
		if q ~= nil and isQuality(q) then
			opts.quality = q
		end
		local intensity = patch.effectIntensity
		if type(intensity) == "number" then
			opts.effectIntensity = clampFinite(intensity, 0.2, 1.0, DEFAULTS.effectIntensity)
		end
		local rm = patch.reducedMotion
		if type(rm) == "boolean" then
			opts.reducedMotion = rm
		end
		local rf = patch.reducedFlashing
		if type(rf) == "boolean" then
			opts.reducedFlashing = rf
		end
		local ms = patch.mobileSafe
		if type(ms) == "boolean" then
			opts.mobileSafe = ms
		end
	end
	return opts
end

local function applyOptions(opts: Options, patch: OptionsPatch): Options
	local q = patch.quality
	if q ~= nil and isQuality(q) then
		opts.quality = q
	end
	local intensity = patch.effectIntensity
	if type(intensity) == "number" then
		opts.effectIntensity = clampFinite(intensity, 0.2, 1.0, opts.effectIntensity)
	end
	local rm = patch.reducedMotion
	if type(rm) == "boolean" then
		opts.reducedMotion = rm
	end
	local rf = patch.reducedFlashing
	if type(rf) == "boolean" then
		opts.reducedFlashing = rf
	end
	local ms = patch.mobileSafe
	if type(ms) == "boolean" then
		opts.mobileSafe = ms
	end
	return opts
end

local function cloneOptions(opts: Options): Options
	return {
		quality = opts.quality,
		effectIntensity = opts.effectIntensity,
		reducedMotion = opts.reducedMotion,
		reducedFlashing = opts.reducedFlashing,
		mobileSafe = opts.mobileSafe,
	}
end

local function qualityFactor(opts: Options, systemReducedMotion: boolean?): number
	local reduced = opts.reducedMotion or systemReducedMotion == true
	if reduced then
		return 0.3
	end
	local q = opts.quality
	if opts.mobileSafe and q == "High" then
		q = "Medium"
	end
	if q == "Low" then
		return 0.4
	elseif q == "High" then
		return 1.0
	end
	return 0.72
end

local function scaleCount(baseCount: number, opts: Options, systemReducedMotion: boolean?): number
	if baseCount <= 0 then
		return 0
	end
	local factor = qualityFactor(opts, systemReducedMotion) * clampFinite(opts.effectIntensity, 0.2, 1.0, 1.0)
	return math.clamp(math.floor(baseCount * factor + 0.5), 1, 28)
end

local function scaleRate(baseRate: number, opts: Options, systemReducedMotion: boolean?): number
	if baseRate <= 0 then
		return 0
	end
	local reduced = opts.reducedMotion or systemReducedMotion == true
	if reduced then
		return math.max(0.5, baseRate * 0.25)
	end
	local factor = qualityFactor(opts, false) * clampFinite(opts.effectIntensity, 0.2, 1.0, 1.0)
	return math.max(0.5, baseRate * factor)
end

local function allowTemporaryLight(spec: CueSpec, opts: Options, systemReducedMotion: boolean?): boolean
	if not spec.usesTemporaryLight then
		return false
	end
	if opts.reducedFlashing or opts.mobileSafe or opts.quality == "Low" then
		return false
	end
	if opts.reducedMotion or systemReducedMotion == true then
		return false
	end
	return true
end

local function safeGlowTransparency(baseTransparency: number, opts: Options): number
	local clamped = math.clamp(baseTransparency, 0, 1)
	if not opts.reducedFlashing then
		return clamped
	end
	-- Keep glows visible without bright flash spikes.
	return math.clamp(math.max(clamped, 0.58), 0, 1)
end

-- Gentle, non-strobing breath curve for the Sanctuary Keeper lantern.
local function sampleKeeperLantern(elapsed: number, opts: Options, systemReducedMotion: boolean?): LanternSample
	local reduced = opts.reducedMotion or systemReducedMotion == true
	if reduced or opts.reducedFlashing then
		return {
			scale = 1.0,
			transparency = safeGlowTransparency(0.28, opts),
			moteRate = scaleRate(2.0, opts, systemReducedMotion),
		}
	end
	local wave = 0.5 + 0.5 * math.sin(elapsed * 1.9)
	return {
		scale = 0.94 + 0.12 * wave,
		transparency = 0.24 - 0.1 * wave,
		moteRate = scaleRate(3.0, opts, false),
	}
end

-- Calm threshold shimmer for the Sanctuary -> Tower Gate entrance.
local function sampleTowerEntrance(elapsed: number, opts: Options, systemReducedMotion: boolean?): PortalSample
	local reduced = opts.reducedMotion or systemReducedMotion == true
	if reduced or opts.reducedFlashing then
		return {
			shimmerTransparency = safeGlowTransparency(0.76, opts),
			ringScale = 1.0,
			moteRate = scaleRate(2.0, opts, systemReducedMotion),
		}
	end
	local wave = 0.5 + 0.5 * math.sin(elapsed * 1.4)
	return {
		shimmerTransparency = 0.72 + 0.12 * (1 - wave),
		ringScale = 0.97 + 0.06 * wave,
		moteRate = scaleRate(4.0, opts, false),
	}
end

local function powerUnlockColors(power: PowerKind): (Rgb, Rgb)
	if power == "Lightning" then
		return PALETTE.lightningPrimary, PALETTE.lightningCore
	elseif power == "Frost" then
		return PALETTE.frostPrimary, PALETTE.frostCore
	end
	return PALETTE.flamePrimary, PALETTE.flameCore
end

local function getZoneBudget(zone: EnvironmentZone): ZoneBudget
	if zone == "Sanctuary" then
		return SANCTUARY_BUDGET
	end
	return ARENA_BUDGET
end

local function getCue(id: string): CueSpec?
	local spec: CueSpec? = CUES[id]
	return spec
end

local function isBuiltinTexture(uri: string): boolean
	return string.sub(uri, 1, 11) == "rbxasset://"
end

local Specs = {
	TEXTURES = TEXTURES,
	PALETTE = PALETTE,
	SANCTUARY_BUDGET = SANCTUARY_BUDGET,
	ARENA_BUDGET = ARENA_BUDGET,
	LANDMARKS = LANDMARKS,
	CUES = CUES,
	DEFAULTS = DEFAULTS,
	createOptions = createOptions,
	applyOptions = applyOptions,
	cloneOptions = cloneOptions,
	qualityFactor = qualityFactor,
	scaleCount = scaleCount,
	scaleRate = scaleRate,
	allowTemporaryLight = allowTemporaryLight,
	safeGlowTransparency = safeGlowTransparency,
	sampleKeeperLantern = sampleKeeperLantern,
	sampleTowerEntrance = sampleTowerEntrance,
	powerUnlockColors = powerUnlockColors,
	getZoneBudget = getZoneBudget,
	getCue = getCue,
	isBuiltinTexture = isBuiltinTexture,
}
table.freeze(Specs)
return Specs
