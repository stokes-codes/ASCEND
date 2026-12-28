--!strict
-- Pure CombatTell validation, deduplication, and non-color-only visual progress planner.
-- Strictly reads authoritative server startedAt + duration; never invents or alters combat timing.
-- Geometry matches src/server/Enemies/TellShape.luau (including StalkerLunge width = 6, from = -3, to = 17).
-- Enemy attack warnings stay readable at Low quality, Reduced Motion, and Reduced Flashing.

local Settings = require("./Settings")

export type TellKind = "fan" | "lane" | "recover"

export type TellSpec = {
	tellId: string,
	kind: TellKind,
	damaging: boolean,
	from: number,
	to: number,
	reach: number,
	arcDegrees: number,
	width: number,
	outlinePadding: number,
	readableInReducedMotion: boolean,
}

export type ActiveTell = {
	sourceId: string,
	tellId: string,
	spec: TellSpec,
	startedAt: number,
	duration: number,
}

export type FrameSample = {
	progress: number,
	remaining: number,
	expired: boolean,
	fillScale: number,
	fillTransparency: number,
	outlineTransparency: number,
	peakBlend: number,
}

export type Tracker = {
	active: { [string]: ActiveTell },
	lastSignature: { [string]: string },
}

-- Floor 1 HollowStalker specs matching src/server/Enemies/TellShape.luau without modifying server rules.
-- StalkerLunge server hitRadius = 3, distance = 14 -> width = 6, from = -3, to = 17.
local STALKER_SWIPE: TellSpec = {
	tellId = "StalkerSwipe",
	kind = "fan",
	damaging = true,
	from = 0,
	to = 7,
	reach = 7,
	arcDegrees = 90,
	width = 0,
	outlinePadding = 0.22,
	readableInReducedMotion = true,
}
table.freeze(STALKER_SWIPE)

local STALKER_LUNGE: TellSpec = {
	tellId = "StalkerLunge",
	kind = "lane",
	damaging = true,
	from = -3,
	to = 17,
	reach = 14,
	arcDegrees = 0,
	width = 6,
	outlinePadding = 0.22,
	readableInReducedMotion = true,
}
table.freeze(STALKER_LUNGE)

local STALKER_RECOVER: TellSpec = {
	tellId = "StalkerRecover",
	kind = "recover",
	damaging = false,
	from = 0,
	to = 0,
	reach = 0,
	arcDegrees = 0,
	width = 0,
	outlinePadding = 0,
	readableInReducedMotion = true,
}
table.freeze(STALKER_RECOVER)

local SPECS: { [string]: TellSpec } = {
	StalkerSwipe = STALKER_SWIPE,
	StalkerLunge = STALKER_LUNGE,
	StalkerRecover = STALKER_RECOVER,
}
table.freeze(SPECS)

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function getSpec(tellId: string): TellSpec?
	local spec: TellSpec? = SPECS[tellId]
	return spec
end

local function newTracker(): Tracker
	return {
		active = {},
		lastSignature = {},
	}
end

local function ingest(tracker: Tracker, payload: any): (ActiveTell?, string?)
	if type(payload) ~= "table" then
		return nil, "invalid-payload"
	end
	local sourceId = payload.sourceId
	local tellId = payload.tellId
	local duration = payload.duration
	local startedAt = payload.startedAt
	if type(sourceId) ~= "string" or sourceId == "" then
		return nil, "invalid-source"
	end
	if type(tellId) ~= "string" then
		return nil, "invalid-tell"
	end
	if type(duration) ~= "number" or not isFinite(duration) or duration <= 0 then
		return nil, "invalid-duration"
	end
	if type(startedAt) ~= "number" or not isFinite(startedAt) then
		return nil, "invalid-startedAt"
	end
	local spec: TellSpec? = SPECS[tellId]
	if spec == nil then
		return nil, "unknown-tell"
	end
	local sig = string.format("%s@%.4f@%.4f", tellId, startedAt, duration)
	if tracker.lastSignature[sourceId] == sig then
		return nil, "duplicate-tell"
	end
	tracker.lastSignature[sourceId] = sig
	local entry: ActiveTell = {
		sourceId = sourceId,
		tellId = tellId,
		spec = spec,
		startedAt = startedAt,
		duration = duration,
	}
	tracker.active[sourceId] = entry
	return entry, nil
end

local function clearSource(tracker: Tracker, sourceId: string)
	tracker.active[sourceId] = nil
end

local function clearAll(tracker: Tracker)
	table.clear(tracker.active)
	table.clear(tracker.lastSignature)
end

-- Computes deterministic non-color-only progress (growing fill + crisp outline) from server time.
local function sample(entry: ActiveTell, serverNow: number, caps: Settings.EffectiveCaps): FrameSample
	local elapsed = serverNow - entry.startedAt
	local progress = math.clamp(elapsed / entry.duration, 0, 1)
	local remaining = math.max(0, entry.duration - math.max(0, elapsed))
	local expired = elapsed >= entry.duration

	-- Non-damaging recover tell never draws a threat shape.
	if not entry.spec.damaging then
		return {
			progress = progress,
			remaining = remaining,
			expired = expired,
			fillScale = 0,
			fillTransparency = 1,
			outlineTransparency = 1,
			peakBlend = 0,
		}
	end

	-- Fill grows monotonically from 0.12 to 1.0 across the exact server wind-up window.
	local fillScale = 0.12 + 0.88 * progress
	-- Outline stays dark and crisp at every quality and accessibility setting.
	local outlineTransparency = 0.18
	-- Fill tightens opacity as impact approaches; reducedFlashing avoids sudden late strobe.
	local baseFillTransparency = 0.62 - 0.34 * progress
	local peakBlend = if progress > 0.78 then (progress - 0.78) / 0.22 else 0
	if caps.reducedFlashing then
		baseFillTransparency = 0.56 - 0.18 * progress
		peakBlend *= 0.35
	end

	return {
		progress = progress,
		remaining = remaining,
		expired = expired,
		fillScale = fillScale,
		fillTransparency = math.clamp(baseFillTransparency, 0.22, 0.78),
		outlineTransparency = outlineTransparency,
		peakBlend = math.clamp(peakBlend, 0, 1),
	}
end

local TellPlan = {
	SPECS = SPECS,
	getSpec = getSpec,
	newTracker = newTracker,
	ingest = ingest,
	clearSource = clearSource,
	clearAll = clearAll,
	sample = sample,
}
table.freeze(TellPlan)
return TellPlan
