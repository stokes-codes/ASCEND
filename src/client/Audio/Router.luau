--!strict
-- Pure sound routing, volume/mute math, ambient selection and teardown.
-- AudioController feeds events in and plays the cues this module returns.
-- No Roblox Instances. Combat authority stays on the server.

local Cues = require("./Cues")
local HitFeed = require("../Combat/HitFeed")
local Pool = require("./Pool")

local PARRY_USED = 0.15
local PARRY_MANA = 5
local COMBO_RESET = 0.70
local CROSSFADE_SECONDS = 1.2

export type Bus = "master" | "sfx" | "ui" | "ambience"
export type AmbientId = "none" | "sanctuary" | "floor1"
export type Volumes = { master: number, sfx: number, ui: number, ambience: number }
export type Mute = { master: boolean, sfx: boolean, ui: boolean, ambience: boolean }

export type Play = {
	cueId: string,
	family: string,
	bus: Cues.Bus,
	volume: number,
	looped: boolean,
	assetId: string,
	spatial: boolean,
	playbackSpeed: number,
	pitchJitter: number,
	generation: number,
}

export type Pending = {
	cueId: string,
	delay: number,
}

export type Drop = {
	cueId: string,
	reason: string,
}

export type Result = {
	plays: { Play },
	drops: { Drop },
	pending: { Pending },
	ambient: AmbientId,
	ambientChanged: boolean,
	cleanup: boolean,
	generation: number,
}

export type State = {
	volumes: Volumes,
	mute: Mute,
	lastPlayedAt: { [string]: number },
	pool: Pool.Pool,
	ambient: AmbientId,
	fighting: boolean,
	runId: string?,
	phase: string?,
	floor: number?,
	enemies: { [string]: number },
	most: { [string]: number },
	enemyKind: { [string]: { archetypeId: string, isBoss: boolean } },
	health: number?,
	mana: number,
	powerId: string?,
	lastVariant: { [string]: string },
	pickUnit: number?,
	parryingSince: number?,
	wasDodging: boolean,
	wasParrying: boolean,
	wasBlocking: boolean,
	seenTells: { [string]: boolean },
	comboStep: number,
	lastBasicAt: number,
	lastDodgeAt: number,
	lastParryAt: number,
	victoryRunId: string?,
	defeatRunId: string?,
	stateRevision: number?,
	runRevision: number?,
	generation: number,
	tornDown: boolean,
	closed: boolean,
}

local function clamp01(value: any): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(value, 0, 1)
end

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function new(): State
	return {
		volumes = { master = 1, sfx = 1, ui = 0.85, ambience = 0.7 },
		mute = { master = false, sfx = false, ui = false, ambience = false },
		lastPlayedAt = {},
		pool = Pool.new(),
		ambient = "sanctuary",
		fighting = false,
		runId = nil,
		phase = nil,
		floor = nil,
		enemies = {},
		most = {},
		enemyKind = {},
		health = nil,
		mana = 0,
		powerId = nil,
		lastVariant = {},
		pickUnit = nil,
		parryingSince = nil,
		wasDodging = false,
		wasParrying = false,
		wasBlocking = false,
		seenTells = {},
		comboStep = 1,
		lastBasicAt = -math.huge,
		lastDodgeAt = -math.huge,
		lastParryAt = -math.huge,
		victoryRunId = nil,
		defeatRunId = nil,
		stateRevision = nil,
		runRevision = nil,
		generation = 1,
		tornDown = false,
		closed = false,
	}
end

local function busVolume(state: State, bus: Cues.Bus): number
	local muted = if bus == "sfx" then state.mute.sfx elseif bus == "ui" then state.mute.ui else state.mute.ambience
	if state.mute.master or muted then
		return 0
	end
	local level = if bus == "sfx" then state.volumes.sfx elseif bus == "ui" then state.volumes.ui else state.volumes.ambience
	return clamp01(state.volumes.master) * clamp01(level)
end

local function effectiveVolume(state: State, cueId: string): number
	local cue = Cues.get(cueId)
	if cue == nil then
		return 0
	end
	return busVolume(state, cue.bus) * clamp01(cue.volume)
end

local function setVolume(state: State, bus: Bus, value: number): number
	local nextValue = clamp01(value)
	if bus == "master" then
		state.volumes.master = nextValue
	elseif bus == "sfx" then
		state.volumes.sfx = nextValue
	elseif bus == "ui" then
		state.volumes.ui = nextValue
	elseif bus == "ambience" then
		state.volumes.ambience = nextValue
	end
	return nextValue
end

local function setMuted(state: State, bus: Bus, muted: boolean): boolean
	local flag = muted == true
	if bus == "master" then
		state.mute.master = flag
	elseif bus == "sfx" then
		state.mute.sfx = flag
	elseif bus == "ui" then
		state.mute.ui = flag
	elseif bus == "ambience" then
		state.mute.ambience = flag
	end
	return flag
end

local function toggleMute(state: State, bus: Bus): boolean
	if bus == "master" then
		state.mute.master = not state.mute.master
		return state.mute.master
	elseif bus == "sfx" then
		state.mute.sfx = not state.mute.sfx
		return state.mute.sfx
	elseif bus == "ui" then
		state.mute.ui = not state.mute.ui
		return state.mute.ui
	elseif bus == "ambience" then
		state.mute.ambience = not state.mute.ambience
		return state.mute.ambience
	end
	return false
end

local function snapshotVolumes(state: State): { volumes: Volumes, mute: Mute }
	return {
		volumes = {
			master = state.volumes.master,
			sfx = state.volumes.sfx,
			ui = state.volumes.ui,
			ambience = state.volumes.ambience,
		},
		mute = {
			master = state.mute.master,
			sfx = state.mute.sfx,
			ui = state.mute.ui,
			ambience = state.mute.ambience,
		},
	}
end

local function ambientFor(phase: string?, floor: number?, fighting: boolean): AmbientId
	if fighting or phase == "Combat" or phase == "Boss" then
		if floor == nil or floor <= 1 then
			return "floor1"
		end
		return "floor1"
	end
	return "sanctuary"
end

local function emptyResult(state: State): Result
	return {
		plays = {},
		drops = {},
		pending = {},
		ambient = state.ambient,
		ambientChanged = false,
		cleanup = false,
		generation = state.generation,
	}
end

local function drop(result: Result, cueId: string, reason: string)
	table.insert(result.drops, { cueId = cueId, reason = reason })
end

local function tryPlay(state: State, result: Result, cueId: string, now: number, unit: number?)
	if state.closed or state.tornDown then
		drop(result, cueId, "torn-down")
		return
	end
	local family = Cues.familyOf(cueId)
	local familyCue = Cues.get(family) or Cues.get(cueId)
	if familyCue == nil then
		drop(result, cueId, "unknown-cue")
		return
	end
	local picked = Cues.pick(family, state.lastVariant[family], if unit ~= nil then unit else state.pickUnit)
	local cue = Cues.get(picked) or familyCue
	if not Cues.assetPlayable(cue.assetId) then
		drop(result, family, if cue.assetId == "" then "empty-asset" else "invalid-asset")
		return
	end
	local volume = effectiveVolume(state, cue.id)
	if volume <= 0 then
		drop(result, family, "muted")
		return
	end
	local last = state.lastPlayedAt[family]
	-- Same-frame multi-hits share a timestamp and may stack up to maxVoices.
	-- A later event inside minInterval is a rapid repeat and is dropped.
	if last ~= nil and now ~= last and now - last < familyCue.minInterval then
		drop(result, family, "rapid")
		return
	end
	if not Pool.acquire(state.pool, family, familyCue.maxVoices) then
		drop(result, family, "voice-cap")
		return
	end
	state.lastPlayedAt[family] = now
	state.lastVariant[family] = cue.id
	table.insert(result.plays, {
		cueId = cue.id,
		family = family,
		bus = cue.bus,
		volume = volume,
		looped = cue.looped,
		assetId = cue.assetId,
		spatial = cue.spatial,
		playbackSpeed = cue.playbackSpeed,
		pitchJitter = cue.pitchJitter,
		generation = state.generation,
	})
end

local function applyAmbient(state: State, result: Result)
	local nextAmbient: AmbientId = ambientFor(state.phase, state.floor, state.fighting)
	if nextAmbient ~= state.ambient then
		state.ambient = nextAmbient
		result.ambient = nextAmbient
		result.ambientChanged = true
	else
		result.ambient = state.ambient
	end
end

local function currentRevision(previous: number?, snapshot: any): boolean
	if type(snapshot) ~= "table" or snapshot.version ~= 1 then
		return false
	end
	local revision = snapshot.revision
	if not isFinite(revision) or revision < 0 then
		return false
	end
	if previous ~= nil and revision < previous then
		return false
	end
	return true
end

local function onLocalAction(state: State, result: Result, event: any, now: number)
	if not state.fighting then
		drop(result, tostring(event.actionId), "not-fighting")
		return
	end
	if event.powerId == "Flame" or event.powerId == "Frost" or event.powerId == "Lightning" then
		state.powerId = event.powerId
	end
	local actionId = event.actionId
	if actionId == "Basic" then
		if now - state.lastBasicAt > COMBO_RESET then
			state.comboStep = 1
		end
		local step = state.comboStep
		if type(event.comboStep) == "number" and event.comboStep >= 1 and event.comboStep <= 3 then
			step = math.floor(event.comboStep)
		end
		tryPlay(state, result, "BasicSwing" .. tostring(step), now)
		state.lastBasicAt = now
		state.comboStep = if step >= 3 then 1 else step + 1
	elseif actionId == "Skill1" or actionId == "Skill2" or actionId == "Skill3" or actionId == "Ultimate" then
		local cueId = Cues.skillCue(state.powerId, actionId)
		if cueId ~= nil then
			tryPlay(state, result, cueId, now)
		else
			drop(result, actionId, "unknown-skill")
		end
	elseif actionId == "Dodge" then
		tryPlay(state, result, "DodgeWhoosh", now)
		state.lastDodgeAt = now
	elseif actionId == "Parry" then
		tryPlay(state, result, "ParryWindow", now)
		state.lastParryAt = now
	elseif actionId == "Block" then
		tryPlay(state, result, "BlockRaise", now)
	end
end

local function onState(state: State, result: Result, snapshot: any, now: number)
	if not currentRevision(state.stateRevision, snapshot) then
		return
	end
	if type(snapshot.health) ~= "number" or type(snapshot.mana) ~= "number" then
		return
	end
	state.stateRevision = snapshot.revision
	if snapshot.powerId == "Flame" or snapshot.powerId == "Frost" or snapshot.powerId == "Lightning" then
		state.powerId = snapshot.powerId
	elseif snapshot.powerId == nil then
		-- Keep the last known power; Limitless can clear it later.
	end
	local damage = math.max(0, (state.health or snapshot.health) - snapshot.health)
	local since = state.parryingSince
	local parried = since ~= nil
		and snapshot.isParrying ~= true
		and damage == 0
		and (now - since < PARRY_USED or snapshot.mana - state.mana >= PARRY_MANA)
	local parryExpired = since ~= nil and snapshot.isParrying ~= true and not parried
	state.parryingSince = if snapshot.isParrying == true then since or now else nil
	state.health = snapshot.health
	state.mana = snapshot.mana

	if snapshot.isDodging == true and not state.wasDodging then
		-- Local input usually already played the whoosh. Rapid suppression drops the echo.
		tryPlay(state, result, "DodgeWhoosh", now)
	end
	if snapshot.isParrying == true and not state.wasParrying then
		tryPlay(state, result, "ParryWindow", now)
	end
	if snapshot.isBlocking == true and not state.wasBlocking then
		tryPlay(state, result, "BlockRaise", now)
	end
	state.wasDodging = snapshot.isDodging == true
	state.wasParrying = snapshot.isParrying == true
	state.wasBlocking = snapshot.isBlocking == true

	if parried then
		tryPlay(state, result, "ParryClang", now)
	elseif parryExpired and damage == 0 then
		tryPlay(state, result, "ParryFail", now)
	end
	if damage > 0 then
		if snapshot.isBlocking == true or state.wasBlocking then
			tryPlay(state, result, "BlockClang", now)
		else
			tryPlay(state, result, "PlayerHurt", now)
		end
	end
end

local function onRun(state: State, result: Result, snapshot: any, now: number, isGone: ((enemyId: string) -> boolean)?)
	if not currentRevision(state.runRevision, snapshot) then
		return
	end
	if type(snapshot.enemies) ~= "table" or type(snapshot.runId) ~= "string" then
		return
	end
	state.runRevision = snapshot.revision
	local newRun = snapshot.runId ~= state.runId
	if newRun then
		state.runId = snapshot.runId
		table.clear(state.enemies)
		table.clear(state.enemyKind)
		table.clear(state.seenTells)
		state.victoryRunId = nil
		state.defeatRunId = nil
		state.comboStep = 1
	end

	local known = state.enemies
	local health: { [string]: number }, most: { [string]: number? } = {}, {}
	local kinds: { [string]: { archetypeId: string, isBoss: boolean } } = {}
	for _, enemy in snapshot.enemies do
		if type(enemy) == "table" and type(enemy.enemyId) == "string" and type(enemy.health) == "number" then
			health[enemy.enemyId] = enemy.health
			most[enemy.enemyId] = if type(enemy.maxHealth) == "number" then enemy.maxHealth else nil
			kinds[enemy.enemyId] = {
				archetypeId = if type(enemy.archetypeId) == "string" then enemy.archetypeId else "",
				isBoss = enemy.isBoss == true,
			}
		end
	end
	if snapshot.phase ~= "Defeat" then
		for enemyId, had in known do
			local after = health[enemyId] or 0
			local before = HitFeed.carried(had, after, state.most[enemyId], most[enemyId])
			if after < before and not (after <= 0 and isGone and isGone(enemyId)) then
				local kind = kinds[enemyId] or state.enemyKind[enemyId]
				local archetypeId = if kind then kind.archetypeId else nil
				tryPlay(state, result, "HitImpact", now)
				local hurtId = Cues.hurtCue(archetypeId)
				if hurtId ~= nil and after > 0 then
					tryPlay(state, result, hurtId, now)
				end
				if after <= 0 then
					tryPlay(state, result, "HitKill", now)
					tryPlay(state, result, Cues.deathCue(archetypeId), now)
				end
			end
		end
	end
	state.enemies = health
	state.most = most :: any
	for enemyId, kind in kinds do
		state.enemyKind[enemyId] = kind
	end
	state.phase = snapshot.phase
	state.floor = if type(snapshot.floor) == "number" then snapshot.floor else state.floor
	state.fighting = snapshot.phase == "Combat" or snapshot.phase == "Boss"

	-- Every floor of a run is its own win.
	local won = `{snapshot.runId}:{snapshot.floor}`
	if snapshot.phase == "Cleared" and state.victoryRunId ~= won then
		state.victoryRunId = won
		tryPlay(state, result, "VictoryStinger", now)
	elseif snapshot.phase == "Defeat" and state.defeatRunId ~= snapshot.runId then
		state.defeatRunId = snapshot.runId
		tryPlay(state, result, "DefeatStinger", now)
	elseif state.fighting then
		-- Up again: the next fall of this run is a new one.
		state.defeatRunId = nil
	elseif snapshot.phase == "Conquest" and state.victoryRunId ~= won then
		state.victoryRunId = won
		tryPlay(state, result, "VictoryStinger", now)
	end

	if not state.fighting then
		state.wasDodging = false
		state.wasParrying = false
		state.wasBlocking = false
	end
	applyAmbient(state, result)
end

local function onTell(state: State, result: Result, snapshot: any, now: number)
	if type(snapshot) ~= "table" or type(snapshot.sourceId) ~= "string" or type(snapshot.tellId) ~= "string" then
		return
	end
	if not isFinite(snapshot.duration) or snapshot.duration < 0 or not isFinite(snapshot.startedAt) then
		return
	end
	local key = snapshot.sourceId .. "|" .. snapshot.tellId .. "|" .. tostring(snapshot.startedAt)
	if state.seenTells[key] then
		drop(result, snapshot.tellId, "duplicate-tell")
		return
	end
	state.seenTells[key] = true
	local kind = state.enemyKind[snapshot.sourceId]
	local archetypeId = if kind then kind.archetypeId else nil
	local isBoss = if kind then kind.isBoss else false
	local cueId = Cues.tellCue(snapshot.tellId, archetypeId, isBoss)
	if cueId ~= nil then
		tryPlay(state, result, cueId, now)
	end
	if Cues.playsAttack(snapshot.tellId) then
		table.insert(result.pending, {
			cueId = Cues.attackCue(archetypeId),
			delay = snapshot.duration,
		})
	end
end

local function onUi(state: State, result: Result, event: any, now: number)
	if event.action == "hover" then
		tryPlay(state, result, "UiHover", now)
	elseif event.action == "click" then
		tryPlay(state, result, "UiClick", now)
	elseif event.action == "close" then
		tryPlay(state, result, "UiClose", now)
	end
end

local function resetCombat(state: State)
	state.fighting = false
	state.wasDodging = false
	state.wasParrying = false
	state.wasBlocking = false
	state.parryingSince = nil
	state.health = nil
	table.clear(state.enemies)
	table.clear(state.enemyKind)
	table.clear(state.seenTells)
	table.clear(state.lastVariant)
	state.comboStep = 1
	Pool.teardown(state.pool)
	state.generation += 1
end

local function teardown(state: State, reason: string): Result
	local result = emptyResult(state)
	resetCombat(state)
	result.cleanup = true
	result.generation = state.generation
	if reason == "PlayerLeave" then
		state.closed = true
		state.tornDown = true
		state.ambient = "none"
		result.ambient = "none"
		result.ambientChanged = true
	elseif reason == "ArenaTeardown" then
		state.tornDown = false
		state.phase = nil
		state.runId = nil
		state.ambient = "sanctuary"
		result.ambient = "sanctuary"
		result.ambientChanged = true
	elseif reason == "CharacterRespawn" then
		state.tornDown = false
		-- Keep the current bed; only one-shots and pooled voices are cleared.
		result.ambient = state.ambient
	else
		state.tornDown = true
		state.ambient = "none"
		result.ambient = "none"
		result.ambientChanged = true
	end
	return result
end

local function route(state: State, event: any, now: number): Result
	local result = emptyResult(state)
	if type(event) ~= "table" or type(event.kind) ~= "string" then
		return result
	end
	if not isFinite(now) then
		now = 0
	end
	state.pickUnit = if type(event.unit) == "number" then event.unit else nil
	if event.kind == "PlayerLeave" or event.kind == "ArenaTeardown" or event.kind == "CharacterRespawn" then
		return teardown(state, event.kind)
	end
	if state.closed then
		result.cleanup = true
		return result
	end
	if event.kind == "LocalAction" then
		onLocalAction(state, result, event, now)
	elseif event.kind == "State" then
		onState(state, result, event.snapshot, now)
	elseif event.kind == "Run" then
		onRun(state, result, event.snapshot, now, event.isGone)
	elseif event.kind == "Tell" then
		onTell(state, result, event.snapshot, now)
	elseif event.kind == "Portal" then
		tryPlay(state, result, "PortalEnter", now)
	elseif event.kind == "Ui" then
		onUi(state, result, event, now)
	elseif event.kind == "Attack" and type(event.cueId) == "string" then
		tryPlay(state, result, event.cueId, now, event.unit)
	elseif event.kind == "VoiceEnded" and type(event.cueId) == "string" then
		if event.generation == nil or event.generation == state.generation then
			Pool.release(state.pool, event.family or Cues.familyOf(event.cueId))
		end
	elseif event.kind == "LoadFailed" and type(event.cueId) == "string" then
		Pool.release(state.pool, event.family or Cues.familyOf(event.cueId))
		drop(result, event.cueId, "load-failed")
	end
	result.generation = state.generation
	result.ambient = state.ambient
	return result
end

-- Linear crossfade weights for the outgoing and incoming ambient beds.
local function crossfade(elapsed: number, duration: number?): (number, number)
	local seconds = if type(duration) == "number" and duration > 0 then duration else CROSSFADE_SECONDS
	if type(elapsed) ~= "number" or elapsed ~= elapsed or elapsed <= 0 then
		return 1, 0
	end
	local alpha = math.clamp(elapsed / seconds, 0, 1)
	return 1 - alpha, alpha
end

local function ambientCue(ambient: AmbientId): string?
	if ambient == "sanctuary" then
		return "SanctuaryAmbience"
	elseif ambient == "floor1" then
		return "Floor1Ambience"
	end
	return nil
end

return table.freeze({
	new = new,
	route = route,
	teardown = teardown,
	setVolume = setVolume,
	setMuted = setMuted,
	toggleMute = toggleMute,
	effectiveVolume = effectiveVolume,
	busVolume = busVolume,
	snapshotVolumes = snapshotVolumes,
	ambientFor = ambientFor,
	ambientCue = ambientCue,
	crossfade = crossfade,
	CROSSFADE_SECONDS = CROSSFADE_SECONDS,
})
