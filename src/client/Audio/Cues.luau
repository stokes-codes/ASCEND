--!strict
-- Dark-fantasy cue table for Slice 0 client audio.
-- Every assetId is a CONFIGURABLE PLACEHOLDER. Replace the empty or rbxasset://
-- values with original licensed rbxassetid:// uploads before Studio sign-off.
-- Empty or unloadable IDs skip playback; they never throw.
-- This module has no Roblox Instance dependency so headless Luau can require it.

export type Bus = "sfx" | "ui" | "ambience"
export type Cue = {
	id: string,
	bus: Bus,
	-- Relative loudness before master / bus volume. Clamped to [0, 1] at play time.
	volume: number,
	looped: boolean,
	-- Seconds before the same cue may fire again. Rapid repeats are dropped.
	minInterval: number,
	-- Maximum overlapping one-shots. Extra requests reuse or drop instead of stacking.
	maxVoices: number,
	-- CONFIGURABLE PLACEHOLDER. "" disables the cue until an asset is assigned.
	assetId: string,
	placeholder: boolean,
	-- 3D tell audio is optional; mute-safe visuals remain mandatory.
	spatial: boolean,
	note: string,
}

-- Built-in engine clips used only as stand-in placeholders. They are not original
-- ASCEND audio. Leave a field empty to keep that cue silent until a real asset lands.
local PLACEHOLDER = table.freeze({
	swing = "rbxasset://sounds/action_jump.mp3",
	swingHeavy = "rbxasset://sounds/action_get_up.mp3",
	hit = "rbxasset://sounds/impact_water.mp3",
	clang = "rbxasset://sounds/electronicpingshort.wav",
	whoosh = "rbxasset://sounds/action_falling.mp3",
	tell = "rbxasset://sounds/switch.wav",
	death = "rbxasset://sounds/uuhhh.mp3",
	victory = "rbxasset://sounds/electronicpingshort.wav",
	defeat = "rbxasset://sounds/bass.wav",
	uiHover = "rbxasset://sounds/clickfast.wav",
	uiClick = "rbxasset://sounds/button.wav",
	uiClose = "rbxasset://sounds/switch.wav",
	-- Ambient loops stay empty until original beds exist. Empty is a safe silent fallback.
	sanctuary = "",
	floor1 = "",
})

local function cue(
	id: string,
	bus: Bus,
	volume: number,
	looped: boolean,
	minInterval: number,
	maxVoices: number,
	assetId: string,
	spatial: boolean,
	note: string
): Cue
	return {
		id = id,
		bus = bus,
		volume = volume,
		looped = looped,
		minInterval = minInterval,
		maxVoices = maxVoices,
		assetId = assetId,
		placeholder = true,
		spatial = spatial,
		note = note,
	}
end

local LIST: { Cue } = {
	cue("BasicSwing1", "sfx", 0.55, false, 0.08, 2, PLACEHOLDER.swing, false, "Short ember swipe, combo hit 1"),
	cue("BasicSwing2", "sfx", 0.58, false, 0.08, 2, PLACEHOLDER.swing, false, "Short ember swipe, combo hit 2"),
	cue("BasicSwing3", "sfx", 0.72, false, 0.08, 2, PLACEHOLDER.swingHeavy, false, "Wider Flame burst, heavier combo finisher"),
	cue("Skill1Swing", "sfx", 0.70, false, 0.20, 1, PLACEHOLDER.swingHeavy, false, "Cinder Sweep cone pulse"),
	cue("HitImpact", "sfx", 0.62, false, 0.04, 3, PLACEHOLDER.hit, true, "Connected hit on a Stalker; misses stay quiet"),
	cue("HitKill", "sfx", 0.74, false, 0.08, 2, PLACEHOLDER.hit, true, "Killing blow layered with Stalker death"),
	cue("PlayerHurt", "sfx", 0.60, false, 0.10, 1, PLACEHOLDER.hit, false, "Player took health damage"),
	cue("BlockRaise", "sfx", 0.40, false, 0.12, 1, PLACEHOLDER.clang, false, "Guard comes up"),
	cue("BlockClang", "sfx", 0.68, false, 0.08, 2, PLACEHOLDER.clang, false, "Frontal hit absorbed by Block"),
	cue("ParryWindow", "sfx", 0.42, false, 0.12, 1, PLACEHOLDER.clang, false, "Parry window opens"),
	cue("ParryClang", "sfx", 0.78, false, 0.10, 1, PLACEHOLDER.clang, false, "Successful parry confirm"),
	cue("ParryFail", "sfx", 0.38, false, 0.12, 1, PLACEHOLDER.uiClose, false, "Parry window expired unused"),
	cue("DodgeWhoosh", "sfx", 0.58, false, 0.16, 1, PLACEHOLDER.whoosh, false, "Dodge dash whoosh"),
	cue("StalkerSwipeTell", "sfx", 0.64, false, 0.20, 3, PLACEHOLDER.tell, true, "Rising hollow scrape before StalkerSwipe"),
	cue("StalkerLungeTell", "sfx", 0.66, false, 0.20, 3, PLACEHOLDER.tell, true, "Low inhale before StalkerLunge"),
	cue("StalkerRecoverTell", "sfx", 0.36, false, 0.20, 2, PLACEHOLDER.uiClose, true, "Spent exhale on StalkerRecover"),
	cue("StalkerDeath", "sfx", 0.70, false, 0.10, 3, PLACEHOLDER.death, true, "Fade-and-ash death; no extra gore"),
	cue("VictoryStinger", "sfx", 0.80, false, 1.00, 1, PLACEHOLDER.victory, false, "Floor clear stinger"),
	cue("DefeatStinger", "sfx", 0.78, false, 1.00, 1, PLACEHOLDER.defeat, false, "Defeat stinger"),
	cue("UiHover", "ui", 0.28, false, 0.06, 1, PLACEHOLDER.uiHover, false, "Sanctuary / HUD hover"),
	cue("UiClick", "ui", 0.46, false, 0.05, 2, PLACEHOLDER.uiClick, false, "Button click"),
	cue("UiClose", "ui", 0.40, false, 0.08, 1, PLACEHOLDER.uiClose, false, "Panel shrink-close"),
	cue("SanctuaryAmbience", "ambience", 0.22, true, 0.00, 1, PLACEHOLDER.sanctuary, false, "Subtle Sanctuary bed; empty until original loop exists"),
	cue("Floor1Ambience", "ambience", 0.26, true, 0.00, 1, PLACEHOLDER.floor1, false, "Floor 1 stone-and-ash bed; empty until original loop exists"),
}

local BY_ID: { [string]: Cue } = {}
local IDS: { string } = {}
for _, entry in LIST do
	BY_ID[entry.id] = entry
	table.insert(IDS, entry.id)
end
table.freeze(LIST)
table.freeze(BY_ID)
table.freeze(IDS)

-- Cues the SFX-01 assignment requires. Tests fail if any of these is missing.
local REQUIRED: { string } = table.freeze({
	"BasicSwing1",
	"BasicSwing2",
	"BasicSwing3",
	"HitImpact",
	"BlockClang",
	"ParryClang",
	"DodgeWhoosh",
	"StalkerSwipeTell",
	"StalkerLungeTell",
	"StalkerDeath",
	"VictoryStinger",
	"DefeatStinger",
	"UiHover",
	"UiClick",
	"UiClose",
	"SanctuaryAmbience",
	"Floor1Ambience",
})

local TELL_CUES: { [string]: string } = {
	StalkerSwipe = "StalkerSwipeTell",
	StalkerLunge = "StalkerLungeTell",
	StalkerRecover = "StalkerRecoverTell",
}
table.freeze(TELL_CUES)

local function get(id: string): Cue?
	return BY_ID[id]
end

local function ids(): { string }
	return IDS
end

local function required(): { string }
	return REQUIRED
end

local function tellCue(tellId: string): string?
	return TELL_CUES[tellId]
end

-- True when the ID is a non-empty Roblox sound URI the client may try to load.
local function assetPlayable(assetId: any): boolean
	if type(assetId) ~= "string" or assetId == "" then
		return false
	end
	if string.match(assetId, "^rbxassetid://%d+$") ~= nil then
		return assetId ~= "rbxassetid://0"
	end
	if string.sub(assetId, 1, 11) == "rbxasset://" and #assetId > 11 then
		return true
	end
	return false
end

local function placeholders(): { [string]: string }
	return PLACEHOLDER :: any
end

return table.freeze({
	get = get,
	ids = ids,
	required = required,
	tellCue = tellCue,
	assetPlayable = assetPlayable,
	placeholders = placeholders,
	list = LIST,
})
