--!strict
-- Pure, unwired client VFX specifications for Floors 2-5 intended enemies:
-- AshCantor, VaultWarden, and HollowSentinel (matching #100 FutureTuning.luau tell IDs verbatim).
-- Visual presentation metadata ONLY: never alters authoritative damage, hitboxes, cooldowns, or timings.
-- Engine-independent so headless Luau tests can verify readability, accessibility, and budgets.

export type QualityPreset = "Low" | "Medium" | "High"
export type ArchetypeId = "AshCantor" | "VaultWarden" | "HollowSentinel"
export type TellShape = "Projectile" | "Circle" | "Arc" | "Line" | "Shield" | "Retreat" | "Kneel" | "Recover"
export type SignalKind = "Tell" | "PoseOnly"
export type TellId =
	"CantorBolt"
	| "CantorHymn"
	| "CantorRetreat"
	| "WardenSlam"
	| "WardenSweep"
	| "WardenGuard"
	| "SentinelCleave"
	| "SentinelPulse"
	| "SentinelGlyph"
	| "SentinelRush"
	| "SentinelRecover"
	| "SentinelKneel"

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

export type TellVfxSpec = {
	tellId: TellId,
	archetypeId: ArchetypeId,
	signalKind: SignalKind,
	shape: TellShape,
	-- Visual-only reference from #100 FutureTuning.luau (provisional, server remains authoritative)
	refWindup: number,
	refRadiusOrReach: number,
	refArcDegrees: number?,
	refHold: number?,
	-- Required server-to-client metadata notes from Astra #8165441735
	usesCenter: boolean,
	canParryHint: boolean,
	-- Visual differentiation: parryable = solid #EBC86E rim; unparryable = double-ring dashed border
	tellRimStyle: "SolidGold" | "DoubleDashedGold" | "ColdGuardSteel",
	primaryColor: Rgb,
	outlineColor: Rgb,
	restingTintColor: Rgb,
	tintMeshSlots: { string },
	baseParticles: number,
	usesTemporaryLight: boolean,
	requiresActorCleanup: boolean,
}

export type TellBudget = {
	maxActiveEmittersPerActor: number,
	maxExtraShadowedLights: number,
	maxExtraUnshadowedLights: number,
	maxBoltVisualsPerActor: number,
	maxRingVisualsPerActor: number,
}

local function rgb(r: number, g: number, b: number): Rgb
	return { r = r, g = g, b = b }
end

-- Readability standard: hostile tells use pale-gold #EBC86E with dark contrast outline #1A1408.
-- Resting emissives stay >= 120 Euclidean RGB distance from tellGold (#F5C542).
local TELL_GOLD = rgb(235, 200, 110)      -- #EBC86E
local TELL_OUTLINE = rgb(26, 20, 8)       -- #1A1408
local CANTOR_REST = rgb(150, 110, 220)    -- #966EDC (dist 200.8 vs #F5C542)
local WARDEN_REST = rgb(167, 180, 194)    -- #A7B4C2 (dist 150.9 vs #F5C542)
local SENTINEL_REST = rgb(167, 180, 194)  -- #A7B4C2 (dist 150.9 vs #F5C542)

local DEFAULT_OPTIONS: Options = {
	quality = "Medium",
	effectIntensity = 1.0,
	reducedMotion = false,
	reducedFlashing = false,
	mobileSafe = false,
}

local BUDGET: TellBudget = {
	maxActiveEmittersPerActor = 2,
	maxExtraShadowedLights = 0,
	maxExtraUnshadowedLights = 0,
	maxBoltVisualsPerActor = 2,
	maxRingVisualsPerActor = 2,
}

local SPECS: { [TellId]: TellVfxSpec } = {
	CantorBolt = {
		tellId = "CantorBolt",
		archetypeId = "AshCantor",
		signalKind = "Tell",
		shape = "Projectile",
		refWindup = 0.70,
		refRadiusOrReach = 28.0,
		refArcDegrees = nil,
		refHold = nil,
		usesCenter = false,
		canParryHint = false,
		tellRimStyle = "DoubleDashedGold",
		primaryColor = TELL_GOLD,
		outlineColor = TELL_OUTLINE,
		restingTintColor = CANTOR_REST,
		tintMeshSlots = { "LeftForearm", "RightForearm" },
		baseParticles = 10,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	CantorHymn = {
		tellId = "CantorHymn",
		archetypeId = "AshCantor",
		signalKind = "Tell",
		shape = "Circle",
		refWindup = 1.00,
		refRadiusOrReach = 8.0,
		refArcDegrees = nil,
		refHold = 0.35,
		usesCenter = true,
		canParryHint = false,
		tellRimStyle = "DoubleDashedGold",
		primaryColor = TELL_GOLD,
		outlineColor = TELL_OUTLINE,
		restingTintColor = CANTOR_REST,
		tintMeshSlots = { "LeftForearm", "RightForearm" },
		baseParticles = 14,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	CantorRetreat = {
		tellId = "CantorRetreat",
		archetypeId = "AshCantor",
		signalKind = "Tell",
		shape = "Retreat",
		refWindup = 0.40,
		refRadiusOrReach = 10.0,
		refArcDegrees = nil,
		refHold = nil,
		usesCenter = false,
		canParryHint = false,
		tellRimStyle = "ColdGuardSteel",
		primaryColor = CANTOR_REST,
		outlineColor = TELL_OUTLINE,
		restingTintColor = CANTOR_REST,
		tintMeshSlots = { "LeftForearm", "RightForearm" },
		baseParticles = 6,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	WardenSlam = {
		tellId = "WardenSlam",
		archetypeId = "VaultWarden",
		signalKind = "Tell",
		shape = "Circle",
		refWindup = 0.95,
		refRadiusOrReach = 10.0,
		refArcDegrees = nil,
		refHold = nil,
		usesCenter = false,
		canParryHint = false,
		tellRimStyle = "DoubleDashedGold",
		primaryColor = TELL_GOLD,
		outlineColor = TELL_OUTLINE,
		restingTintColor = WARDEN_REST,
		tintMeshSlots = { "WeaponGlow" },
		baseParticles = 16,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	WardenSweep = {
		tellId = "WardenSweep",
		archetypeId = "VaultWarden",
		signalKind = "Tell",
		shape = "Arc",
		refWindup = 0.75,
		refRadiusOrReach = 9.0,
		refArcDegrees = 140,
		refHold = nil,
		usesCenter = false,
		canParryHint = true,
		tellRimStyle = "SolidGold",
		primaryColor = TELL_GOLD,
		outlineColor = TELL_OUTLINE,
		restingTintColor = WARDEN_REST,
		tintMeshSlots = { "WeaponGlow" },
		baseParticles = 12,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	WardenGuard = {
		tellId = "WardenGuard",
		archetypeId = "VaultWarden",
		signalKind = "Tell",
		shape = "Shield",
		refWindup = 0.50,
		refRadiusOrReach = 4.0,
		refArcDegrees = 120,
		refHold = 1.20,
		usesCenter = false,
		canParryHint = false,
		tellRimStyle = "ColdGuardSteel",
		primaryColor = WARDEN_REST,
		outlineColor = TELL_OUTLINE,
		restingTintColor = WARDEN_REST,
		tintMeshSlots = { "ShieldGlow" },
		baseParticles = 6,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	SentinelCleave = {
		tellId = "SentinelCleave",
		archetypeId = "HollowSentinel",
		signalKind = "Tell",
		shape = "Arc",
		refWindup = 0.80,
		refRadiusOrReach = 12.0,
		refArcDegrees = 120,
		refHold = nil,
		usesCenter = false,
		canParryHint = true,
		tellRimStyle = "SolidGold",
		primaryColor = TELL_GOLD,
		outlineColor = TELL_OUTLINE,
		restingTintColor = SENTINEL_REST,
		tintMeshSlots = { "WeaponGlow" },
		baseParticles = 14,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	SentinelPulse = {
		tellId = "SentinelPulse",
		archetypeId = "HollowSentinel",
		signalKind = "Tell",
		shape = "Circle",
		refWindup = 1.10,
		refRadiusOrReach = 14.0,
		refArcDegrees = nil,
		refHold = nil,
		usesCenter = false,
		canParryHint = false,
		tellRimStyle = "DoubleDashedGold",
		primaryColor = TELL_GOLD,
		outlineColor = TELL_OUTLINE,
		restingTintColor = SENTINEL_REST,
		tintMeshSlots = { "WeaponGlow", "Chest" },
		baseParticles = 18,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	SentinelGlyph = {
		tellId = "SentinelGlyph",
		archetypeId = "HollowSentinel",
		signalKind = "Tell",
		shape = "Circle",
		refWindup = 1.20,
		refRadiusOrReach = 10.0,
		refArcDegrees = nil,
		refHold = 0.50,
		usesCenter = true,
		canParryHint = false,
		tellRimStyle = "DoubleDashedGold",
		primaryColor = TELL_GOLD,
		outlineColor = TELL_OUTLINE,
		restingTintColor = SENTINEL_REST,
		tintMeshSlots = { "WeaponGlow", "Chest" },
		baseParticles = 16,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	SentinelRush = {
		tellId = "SentinelRush",
		archetypeId = "HollowSentinel",
		signalKind = "Tell",
		shape = "Line",
		refWindup = 0.70,
		refRadiusOrReach = 18.0,
		refArcDegrees = nil,
		refHold = nil,
		usesCenter = false,
		canParryHint = false,
		tellRimStyle = "DoubleDashedGold",
		primaryColor = TELL_GOLD,
		outlineColor = TELL_OUTLINE,
		restingTintColor = SENTINEL_REST,
		tintMeshSlots = { "WeaponGlow" },
		baseParticles = 14,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	-- Passive punish-window spec: HollowSentinel:158-159 emits SentinelRecover as both pose and tell.
	-- Zero gold warning flash and zero particles so recovery never reads like an incoming attack.
	SentinelRecover = {
		tellId = "SentinelRecover",
		archetypeId = "HollowSentinel",
		signalKind = "Tell",
		shape = "Recover",
		refWindup = 0.90, -- P1; P2/P3 = 0.65, Rush = 1.10 (server authoritative)
		refRadiusOrReach = 0.0,
		refArcDegrees = nil,
		refHold = nil,
		usesCenter = false,
		canParryHint = false,
		tellRimStyle = "ColdGuardSteel",
		primaryColor = SENTINEL_REST,
		outlineColor = TELL_OUTLINE,
		restingTintColor = SENTINEL_REST,
		tintMeshSlots = { "WeaponGlow" },
		baseParticles = 0,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
	-- Pose-only beat: HollowSentinel:90 emits SentinelKneel via body.pose() only, not senses.tell().
	SentinelKneel = {
		tellId = "SentinelKneel",
		archetypeId = "HollowSentinel",
		signalKind = "PoseOnly",
		shape = "Kneel",
		refWindup = 1.50,
		refRadiusOrReach = 6.0,
		refArcDegrees = nil,
		refHold = nil,
		usesCenter = false,
		canParryHint = false,
		tellRimStyle = "ColdGuardSteel",
		primaryColor = SENTINEL_REST,
		outlineColor = TELL_OUTLINE,
		restingTintColor = SENTINEL_REST,
		tintMeshSlots = { "Chest" },
		baseParticles = 10,
		usesTemporaryLight = false,
		requiresActorCleanup = true,
	},
}

local TELL_ORDER: { TellId } = {
	"CantorBolt",
	"CantorHymn",
	"CantorRetreat",
	"WardenSlam",
	"WardenSweep",
	"WardenGuard",
	"SentinelCleave",
	"SentinelPulse",
	"SentinelGlyph",
	"SentinelRush",
	"SentinelRecover",
	"SentinelKneel",
}

local function clamp(x: number, lo: number, hi: number): number
	if x < lo then
		return lo
	elseif x > hi then
		return hi
	end
	return x
end

local function getDefaultOptions(): Options
	return {
		quality = DEFAULT_OPTIONS.quality,
		effectIntensity = DEFAULT_OPTIONS.effectIntensity,
		reducedMotion = DEFAULT_OPTIONS.reducedMotion,
		reducedFlashing = DEFAULT_OPTIONS.reducedFlashing,
		mobileSafe = DEFAULT_OPTIONS.mobileSafe,
	}
end

local function getBudget(opts: Options?): TellBudget
	local o = if opts ~= nil then opts else DEFAULT_OPTIONS
	local emitters = if o.quality == "Low" or o.mobileSafe then 1 else BUDGET.maxActiveEmittersPerActor
	return {
		maxActiveEmittersPerActor = emitters,
		maxExtraShadowedLights = 0,
		maxExtraUnshadowedLights = 0,
		maxBoltVisualsPerActor = BUDGET.maxBoltVisualsPerActor,
		maxRingVisualsPerActor = BUDGET.maxRingVisualsPerActor,
	}
end

local function getSpec(tellId: TellId): TellVfxSpec?
	return SPECS[tellId]
end

local function listTellIds(): { TellId }
	local out: { TellId } = {}
	for _, id in TELL_ORDER do
		table.insert(out, id)
	end
	return out
end

-- Always keep hostile warning floor shapes 100% readable at every graphics setting.
local function scaleParticleCount(tellId: TellId, opts: Options?): number
	local spec = SPECS[tellId]
	if spec == nil then
		return 0
	end
	local o = if opts ~= nil then opts else DEFAULT_OPTIONS
	local qScale = if o.quality == "Low" then 0.35 elseif o.quality == "High" then 1.0 else 0.70
	if o.mobileSafe then
		qScale *= 0.65
	end
	if o.reducedMotion then
		qScale *= 0.50
	end
	return math.floor(spec.baseParticles * qScale * clamp(o.effectIntensity, 0.0, 1.5) + 0.5)
end

local function tellAlpha(opts: Options?): number
	local o = if opts ~= nil then opts else DEFAULT_OPTIONS
	return if o.reducedFlashing then 0.42 else 0.28
end

return {
	getDefaultOptions = getDefaultOptions,
	getBudget = getBudget,
	getSpec = getSpec,
	listTellIds = listTellIds,
	scaleParticleCount = scaleParticleCount,
	tellAlpha = tellAlpha,
}
