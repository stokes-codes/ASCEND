--!strict
-- Dark-fantasy cue table for Slice 0 client audio.
-- Combat, tell, stinger and Floor 1 IDs are public Roblox Creator Store sounds
-- from ProSoundEffects. UI clicks stay on built-in engine clips.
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
	-- rbxassetid:// for combat; rbxasset:// for UI; "" disables the cue.
	assetId: string,
	placeholder: boolean,
	-- 3D tell audio is optional; mute-safe visuals remain mandatory.
	spatial: boolean,
	-- Base Sound.PlaybackSpeed. Heavy swings and impacts sit slightly below 1.
	playbackSpeed: number,
	-- Max +/- PlaybackSpeed jitter. Runtime applies it; tests pass a fixed unit.
	pitchJitter: number,
	note: string,
}

local SPEED_MIN = 0.5
local SPEED_MAX = 1.5
local JITTER_MAX = 0.08

-- Public ProSoundEffects catalog IDs, verified as AssetType Sound.
local SFX = table.freeze({
	swing1 = "rbxassetid://9119749498", -- Sword Swishes 1
	swing2 = "rbxassetid://9119750035", -- Sword Swishes 2
	swing3 = "rbxassetid://9119750537", -- Sword Whip 101
	skill1 = "rbxassetid://9114428742", -- Fireball Burning Whoosh By 1
	hit = "rbxassetid://9119746759", -- Sword Hit 3
	kill = "rbxassetid://9119745892", -- Sword Duel 102
	hurt = "rbxassetid://9117969687", -- Punch Kit Beefy Hit 2
	blockRaise = "rbxassetid://9119742469", -- Sword Draw Clang Unsheathing Two Sabers 2
	blockClang = "rbxassetid://9119747485", -- Sword Long Metallic Ring Decay 3
	parryWindow = "rbxassetid://9119743543", -- Sword Draw Clang Unsheathing Two Sabers 15
	parryClang = "rbxassetid://9119747736", -- Sword Long Metallic Ring Decay 5
	sheathe = "rbxassetid://9119748903", -- Sword Slide Into Scabbard 1
	dodge = "rbxassetid://9120701845", -- Whoosh Bys Fast Passing Swooshes Tubular 2
	swipeTell = "rbxassetid://9119748718", -- Sword Scrape 402
	lungeTell = "rbxassetid://9113985604", -- Creature Roar Mix Of Animals Gate Creaks 1
	death = "rbxassetid://9114038441", -- Demon Scream By Pained Screeches Wheezing 4
	victory = "rbxassetid://9113802971", -- Church Bell 1
	defeat = "rbxassetid://9120705982", -- Whoosh Explosion 1
	floor1 = "rbxassetid://9125351901", -- Afterworld Ambience Weird Rumbling Ambience
	uiHover = "rbxasset://sounds/clickfast.wav",
	uiClick = "rbxasset://sounds/button.wav",
	uiClose = "rbxasset://sounds/switch.wav",
	-- Sanctuary stays silent until an original bed exists.
	sanctuary = "",
	-- Planned Floor 1 / cutscene slots stay empty until verified licensed IDs exist.
	planned = "",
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
	playbackSpeed: number,
	pitchJitter: number,
	placeholder: boolean,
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
		placeholder = placeholder,
		spatial = spatial,
		playbackSpeed = playbackSpeed,
		pitchJitter = pitchJitter,
		note = note,
	}
end

local LIST: { Cue } = {
	cue("BasicSwing1", "sfx", 0.62, false, 0.08, 2, SFX.swing1, false, 0.96, 0.05, false, "ProSoundEffects Sword Swishes 1"),
	cue("BasicSwing2", "sfx", 0.64, false, 0.08, 2, SFX.swing2, false, 0.94, 0.05, false, "ProSoundEffects Sword Swishes 2"),
	cue("BasicSwing3", "sfx", 0.76, false, 0.08, 2, SFX.swing3, false, 0.90, 0.04, false, "ProSoundEffects Sword Whip 101, heavier combo finisher"),
	cue("Skill1Swing", "sfx", 0.74, false, 0.20, 1, SFX.skill1, false, 0.92, 0.04, false, "ProSoundEffects Fireball Burning Whoosh By 1"),
	cue("HitImpact", "sfx", 0.70, false, 0.04, 3, SFX.hit, true, 0.93, 0.05, false, "ProSoundEffects Sword Hit 3; misses stay quiet"),
	cue("HitKill", "sfx", 0.80, false, 0.08, 2, SFX.kill, true, 0.88, 0.04, false, "ProSoundEffects Sword Duel 102, heavy killing-blow impact"),
	cue("PlayerHurt", "sfx", 0.68, false, 0.10, 1, SFX.hurt, false, 0.90, 0.04, false, "ProSoundEffects Punch Kit Beefy Hit 2"),
	cue("BlockRaise", "sfx", 0.46, false, 0.12, 1, SFX.blockRaise, false, 0.95, 0.03, false, "ProSoundEffects unsheathe clang, guard comes up"),
	cue("BlockClang", "sfx", 0.74, false, 0.08, 2, SFX.blockClang, false, 0.94, 0.04, false, "ProSoundEffects metallic ring, Block absorb"),
	cue("ParryWindow", "sfx", 0.48, false, 0.12, 1, SFX.parryWindow, false, 1.00, 0.03, false, "ProSoundEffects unsheathe, parry window opens"),
	cue("ParryClang", "sfx", 0.82, false, 0.10, 1, SFX.parryClang, false, 0.96, 0.03, false, "ProSoundEffects resonant steel parry ring"),
	cue("ParryFail", "sfx", 0.40, false, 0.12, 1, SFX.sheathe, false, 0.92, 0.02, false, "ProSoundEffects sword slide into scabbard"),
	cue("DodgeWhoosh", "sfx", 0.60, false, 0.16, 1, SFX.dodge, false, 1.00, 0.04, false, "ProSoundEffects fast passing whoosh"),
	cue("StalkerSwipeTell", "sfx", 0.68, false, 0.20, 3, SFX.swipeTell, true, 0.94, 0.03, false, "ProSoundEffects Sword Scrape 402, rising hollow scrape"),
	cue("StalkerLungeTell", "sfx", 0.70, false, 0.20, 3, SFX.lungeTell, true, 0.88, 0.03, false, "ProSoundEffects creature roar / gate creak"),
	cue("StalkerRecoverTell", "sfx", 0.38, false, 0.20, 2, SFX.sheathe, true, 0.85, 0.02, false, "ProSoundEffects scabbard slide, lowered for recover"),
	cue("StalkerDeath", "sfx", 0.72, false, 0.10, 3, SFX.death, true, 0.92, 0.03, false, "ProSoundEffects demon pained scream; no extra gore"),
	cue("VictoryStinger", "sfx", 0.78, false, 1.00, 1, SFX.victory, false, 0.96, 0.00, false, "ProSoundEffects Church Bell 1, gothic toll"),
	cue("DefeatStinger", "sfx", 0.80, false, 1.00, 1, SFX.defeat, false, 0.90, 0.00, false, "ProSoundEffects Whoosh Explosion 1"),
	cue("UiHover", "ui", 0.28, false, 0.06, 1, SFX.uiHover, false, 1.00, 0.00, true, "Built-in UI hover click"),
	cue("UiClick", "ui", 0.46, false, 0.05, 2, SFX.uiClick, false, 1.00, 0.00, true, "Built-in UI button click"),
	cue("UiClose", "ui", 0.40, false, 0.08, 1, SFX.uiClose, false, 1.00, 0.00, true, "Built-in UI shrink-close"),
	cue("SanctuaryAmbience", "ambience", 0.22, true, 0.00, 1, SFX.sanctuary, false, 1.00, 0.00, true, "Silent Sanctuary fallback until an original bed exists"),
	cue("Floor1Ambience", "ambience", 0.18, true, 0.00, 1, SFX.floor1, false, 1.00, 0.00, false, "ProSoundEffects Afterworld rumbling ambience, subtle loop"),
	-- Mute-safe planned hooks. Empty assetId skips playback without throwing.
	cue("FootstepStone", "sfx", 0.34, false, 0.12, 2, SFX.planned, true, 1.00, 0.04, true, "Planned stone footstep; silent until a licensed ID is assigned"),
	cue("FootstepAsh", "sfx", 0.32, false, 0.12, 2, SFX.planned, true, 0.98, 0.04, true, "Planned ash footstep; silent until a licensed ID is assigned"),
	cue("FootstepMetal", "sfx", 0.36, false, 0.12, 2, SFX.planned, true, 1.02, 0.03, true, "Planned metal footstep; silent until a licensed ID is assigned"),
	cue("FootstepWood", "sfx", 0.34, false, 0.12, 2, SFX.planned, true, 0.97, 0.04, true, "Planned wood footstep; silent until a licensed ID is assigned"),
	cue("ChestOpen", "sfx", 0.58, false, 0.20, 1, SFX.planned, true, 0.96, 0.02, true, "Planned chest open; silent until a licensed ID is assigned"),
	cue("RewardGrant", "sfx", 0.52, false, 0.20, 1, SFX.planned, false, 1.00, 0.00, true, "Planned reward confirm; silent until a licensed ID is assigned"),
	cue("CutsceneStinger", "sfx", 0.70, false, 0.40, 1, SFX.planned, false, 1.00, 0.00, true, "Planned cutscene stinger; silent until a licensed ID is assigned"),
	cue("KeeperChime", "sfx", 0.48, false, 0.30, 1, SFX.planned, false, 1.00, 0.00, true, "Planned Keeper chime; silent until a licensed ID is assigned"),
	cue("BossIntroHit", "sfx", 0.76, false, 0.40, 1, SFX.planned, false, 0.92, 0.00, true, "Planned boss intro hit; silent until a licensed ID is assigned"),
	cue("VoiceKeeper", "sfx", 0.80, false, 0.20, 1, SFX.planned, false, 1.00, 0.00, true, "Proposal-only Keeper voice slot; gated on STORY-01 copy lock, Joshua approval, and Creator Hub upload"),
	cue("VoiceBossCinderlock", "sfx", 0.82, false, 0.20, 1, SFX.planned, false, 1.00, 0.00, true, "Proposal-only Cinderlock intro voice slot; gated on STORY-01 copy lock, Joshua approval, and Creator Hub upload"),
	cue("VoiceBossGlasscrown", "sfx", 0.82, false, 0.20, 1, SFX.planned, false, 1.00, 0.00, true, "Proposal-only Glasscrown intro voice slot; gated on STORY-01 copy lock, Joshua approval, and Creator Hub upload"),
	cue("VoiceBossRiftmason", "sfx", 0.82, false, 0.20, 1, SFX.planned, false, 1.00, 0.00, true, "Proposal-only Riftmason intro voice slot; gated on STORY-01 copy lock, Joshua approval, and Creator Hub upload"),
	cue("VoiceBossUncrowned", "sfx", 0.82, false, 0.20, 1, SFX.planned, false, 1.00, 0.00, true, "Proposal-only Uncrowned intro voice slot; gated on STORY-01 copy lock, Joshua approval, and Creator Hub upload"),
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

-- Planned mute-safe hooks. Tests fail if any of these is missing or playable.
local PLANNED: { string } = table.freeze({
	"FootstepStone",
	"FootstepAsh",
	"FootstepMetal",
	"FootstepWood",
	"ChestOpen",
	"RewardGrant",
	"CutsceneStinger",
	"KeeperChime",
	"BossIntroHit",
	"VoiceKeeper",
	"VoiceBossCinderlock",
	"VoiceBossGlasscrown",
	"VoiceBossRiftmason",
	"VoiceBossUncrowned",
})

-- Discrete jitter units so consecutive plays of the same cue can avoid the
-- previous PlaybackSpeed. Tests may force a unit; runtime cycles this list.
local VARIATION_UNITS: { number } = table.freeze({ 0, 0.85, -0.85, 0.45, -0.45, 1, -1 })

-- Engine clips Joshua's playtest rejected for combat. UI may still use the clicks.
local FORBIDDEN_COMBAT: { string } = table.freeze({
	"impact_water.mp3",
	"action_jump.mp3",
	"action_get_up.mp3",
	"action_falling.mp3",
	"electronicpingshort.wav",
	"uuhhh.mp3",
})

local function get(id: string): Cue?
	return BY_ID[id]
end

local function ids(): { string }
	return IDS
end

local function required(): { string }
	return REQUIRED
end

local function planned(): { string }
	return PLANNED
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

-- unit is in [-1, 1]. Tests pass a fixed unit so playback stays deterministic.
local function playbackRate(cue: Cue, unit: number?): number
	local base = if type(cue.playbackSpeed) == "number" and cue.playbackSpeed == cue.playbackSpeed then cue.playbackSpeed else 1
	local jitter = if type(cue.pitchJitter) == "number" and cue.pitchJitter == cue.pitchJitter then cue.pitchJitter else 0
	jitter = math.clamp(jitter, 0, JITTER_MAX)
	local sample = 0
	if type(unit) == "number" and unit == unit then
		sample = math.clamp(unit, -1, 1)
	end
	return math.clamp(base + sample * jitter, SPEED_MIN, SPEED_MAX)
end

local function variationUnit(step: number, forced: number?): number
	if type(forced) == "number" and forced == forced then
		return math.clamp(forced, -1, 1)
	end
	local count = #VARIATION_UNITS
	local index = (math.max(0, math.floor(if type(step) == "number" and step == step then step else 0)) % count) + 1
	return VARIATION_UNITS[index]
end

-- Pick the next PlaybackSpeed. When lastRate is set and jitter is non-zero,
-- skip units that would replay the same speed back-to-back.
local function nextPlaybackRate(cue: Cue, lastRate: number?, step: number?, forcedUnit: number?): (number, number)
	local start = if type(step) == "number" and step == step then math.max(0, math.floor(step)) else 0
	if type(forcedUnit) == "number" and forcedUnit == forcedUnit then
		return playbackRate(cue, forcedUnit), start
	end
	local jitter = if type(cue.pitchJitter) == "number" then cue.pitchJitter else 0
	local chosenStep = start
	local rate = playbackRate(cue, variationUnit(chosenStep, nil))
	if type(lastRate) == "number" and lastRate == lastRate and jitter > 0 then
		for offset = 0, #VARIATION_UNITS - 1 do
			local candidateStep = start + offset
			local candidate = playbackRate(cue, variationUnit(candidateStep, nil))
			if math.abs(candidate - lastRate) >= 1e-4 then
				return candidate, candidateStep
			end
		end
	end
	return rate, chosenStep
end

local function forbiddenCombat(): { string }
	return FORBIDDEN_COMBAT
end

local function placeholders(): { [string]: string }
	return SFX :: any
end

return table.freeze({
	get = get,
	ids = ids,
	required = required,
	planned = planned,
	tellCue = tellCue,
	assetPlayable = assetPlayable,
	playbackRate = playbackRate,
	variationUnit = variationUnit,
	nextPlaybackRate = nextPlaybackRate,
	forbiddenCombat = forbiddenCombat,
	placeholders = placeholders,
	list = LIST,
	SPEED_MIN = SPEED_MIN,
	SPEED_MAX = SPEED_MAX,
	JITTER_MAX = JITTER_MAX,
})
