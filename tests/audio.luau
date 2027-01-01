--!strict
-- Headless SFX-01 checks: cue table, routing, volume/mute, rapid triggers, teardown.
-- No Roblox Instances. Live playback still needs Studio.
local Cues = require("../src/client/Audio/Cues") :: any
local Licenses = require("../src/client/Audio/Licenses") :: any
local Layers = require("../src/client/Audio/Layers") :: any
local Pool = require("../src/client/Audio/Pool") :: any
local Router = require("../src/client/Audio/Router") :: any
local Skills = require("../src/shared/Skills") :: any

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
	count += 1
	local ok, err = pcall(body)
	if not ok then
		table.insert(failures, name .. "\n    " .. tostring(err))
	end
end
local function check(condition: boolean, message: string)
	if not condition then
		error(message, 2)
	end
end
local function equal(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {expected}, got {actual}`, 2)
	end
end
local function near(actual: any, expected: number, label: string?)
	if type(actual) ~= "number" or math.abs(actual - expected) > 1e-4 then
		error(`{label or "value"}: expected about {expected}, got {actual}`, 2)
	end
end

local function hasPlay(result: any, cueId: string): boolean
	for _, play in result.plays do
		if play.cueId == cueId or play.family == cueId then
			return true
		end
	end
	return false
end
local function dropReason(result: any, cueId: string): string?
	for _, drop in result.drops do
		if drop.cueId == cueId then
			return drop.reason
		end
	end
	return nil
end
local function releaseAll(state: any, result: any, now: number)
	for _, play in result.plays do
		Router.route(state, { kind = "VoiceEnded", cueId = play.cueId, generation = play.generation }, now)
	end
end

local function stateSnap(revision: number, health: number, mana: number, flags: any?): any
	local extra = flags or {}
	return {
		version = 1,
		revision = revision,
		health = health,
		mana = mana,
		isDodging = extra.isDodging == true,
		isParrying = extra.isParrying == true,
		isBlocking = extra.isBlocking == true,
		isStunned = false,
	}
end

local function runSnap(revision: number, phase: string, enemies: { any }, runId: string?): any
	return {
		version = 1,
		revision = revision,
		runId = runId or "run-1",
		floor = 1,
		phase = phase,
		enemies = enemies,
	}
end

test("the cue table contains every SFX-01 cue and labels placeholders", function()
	local seen: { [string]: boolean } = {}
	for _, id in Cues.ids() do
		check(not seen[id], "duplicate cue id " .. id)
		seen[id] = true
		local cue = Cues.get(id)
		check(cue ~= nil, "missing cue " .. id)
		equal(cue.id, id)
		check(cue.bus == "sfx" or cue.bus == "ui" or cue.bus == "ambience", id .. " has a bad bus")
		check(type(cue.placeholder) == "boolean", id .. " placeholder flag must be boolean")
		check(type(cue.assetId) == "string", id .. " assetId must be a string")
		check(cue.volume >= 0 and cue.volume <= 1, id .. " volume out of range")
		check(cue.maxVoices >= 1, id .. " needs at least one voice")
		check(type(cue.playbackSpeed) == "number" and cue.playbackSpeed == cue.playbackSpeed, id .. " playbackSpeed must be finite")
		check(cue.playbackSpeed >= Cues.SPEED_MIN and cue.playbackSpeed <= Cues.SPEED_MAX, id .. " playbackSpeed out of range")
		check(type(cue.pitchJitter) == "number" and cue.pitchJitter == cue.pitchJitter, id .. " pitchJitter must be finite")
		check(cue.pitchJitter >= 0 and cue.pitchJitter <= Cues.JITTER_MAX, id .. " pitchJitter out of range")
		if cue.assetId ~= "" then
			check(Cues.assetPlayable(cue.assetId), id .. " placeholder asset is not a Roblox sound URI")
		end
	end
	for _, id in Cues.required() do
		check(seen[id] == true, "required cue missing: " .. id)
	end
	equal(Cues.tellCue("StalkerSwipe"), "StalkerSwipeTell")
	equal(Cues.tellCue("StalkerLunge"), "StalkerLungeTell")
	equal(Cues.tellCue("StalkerRecover"), "StalkerRecoverTell")
	equal(Cues.tellCue("Unknown"), "EnemyTellMelee")
	equal(Cues.tellCue("UnknownBossMove", "MysteryBoss", true), "EnemyTellBoss")
end)

test("empty and invalid asset IDs are not playable", function()
	equal(Cues.assetPlayable(""), false)
	equal(Cues.assetPlayable(nil), false)
	equal(Cues.assetPlayable("not-a-sound"), false)
	equal(Cues.assetPlayable("rbxassetid://0"), false)
	equal(Cues.assetPlayable("rbxassetid://12345"), true)
	equal(Cues.assetPlayable("rbxasset://sounds/button.wav"), true)
end)

test("Sanctuary uses the interim hearth bed and Floor 1 uses the rumbling ambience loop", function()
	equal(Cues.get("SanctuaryAmbience").assetId, "rbxassetid://9112780462")
	equal(Cues.get("SanctuaryAmbience").placeholder, true)
	equal(Cues.get("SanctuaryAmbience").looped, true)
	equal(Cues.get("Floor1Ambience").assetId, "rbxassetid://9125351901")
	near(Cues.get("Floor1Ambience").volume, 0.18)
	equal(Cues.get("Floor1Ambience").looped, true)
	local state = Router.new()
	local result = Router.route(state, { kind = "Ui", action = "click" }, 1)
	check(hasPlay(result, "UiClick"), "click should play with its UI clip")
	equal(Cues.assetPlayable(Cues.get("SanctuaryAmbience").assetId), true)
	equal(Cues.assetPlayable(Cues.get("Floor1Ambience").assetId), true)
end)

test("combat, stingers and ambience reject the old engine placeholder clips", function()
	local banned = Cues.forbiddenCombat()
	for _, id in Cues.ids() do
		local cue = Cues.get(id)
		if cue.bus ~= "ui" then
			for _, clip in banned do
				check(string.find(cue.assetId, clip, 1, true) == nil, id .. " still uses " .. clip)
			end
			if cue.assetId ~= "" then
				check(string.sub(cue.assetId, 1, 13) == "rbxassetid://", id .. " must use a Creator Store asset id")
			end
		end
	end
	equal(Cues.get("HitImpact").assetId, "rbxassetid://9119746759")
	equal(Cues.get("BasicSwing1").assetId, "rbxassetid://9119749498")
	equal(Cues.get("ParryClang").assetId, "rbxassetid://9119072660")
	equal(Cues.get("DodgeWhoosh").assetId, "rbxassetid://9120701845")
	equal(Cues.get("UiHover").assetId, "rbxasset://sounds/clickfast.wav")
	equal(Cues.get("UiClick").assetId, "rbxassetid://9118608925")
	equal(Cues.get("UiClose").assetId, "rbxasset://sounds/switch.wav")
	equal(Cues.get("PortalEnter").placeholder, true)
	check(Cues.get("PortalEnter").assetId ~= "rbxassetid://9120701845", "portal is no longer a slowed dodge")
end)

test("playbackSpeed and pitchJitter stay bounded and deterministic", function()
	for _, id in Cues.ids() do
		local cue = Cues.get(id)
		local mid = Cues.playbackRate(cue, 0)
		local high = Cues.playbackRate(cue, 1)
		local low = Cues.playbackRate(cue, -1)
		near(mid, cue.playbackSpeed, id .. " base speed")
		check(high >= Cues.SPEED_MIN and high <= Cues.SPEED_MAX, id .. " high jitter out of range")
		check(low >= Cues.SPEED_MIN and low <= Cues.SPEED_MAX, id .. " low jitter out of range")
		near(high, math.clamp(cue.playbackSpeed + cue.pitchJitter, Cues.SPEED_MIN, Cues.SPEED_MAX), id .. " +jitter")
		near(low, math.clamp(cue.playbackSpeed - cue.pitchJitter, Cues.SPEED_MIN, Cues.SPEED_MAX), id .. " -jitter")
		near(Cues.playbackRate(cue, 0), mid, id .. " repeated base speed")
	end
	check(Cues.get("BasicSwing1").pitchJitter >= 0.04 and Cues.get("BasicSwing1").pitchJitter <= 0.06, "swing jitter")
	check(Cues.get("HitImpact").pitchJitter >= 0.04 and Cues.get("HitImpact").pitchJitter <= 0.06, "hit jitter")
	near(Cues.get("StalkerRecoverTell").playbackSpeed, 1)
	check(Cues.get("BasicSwing3").playbackSpeed <= 0.95, "finisher sits heavier")
	check(Cues.get("DefeatStinger").playbackSpeed <= 0.95, "defeat sits heavier")
	equal(Cues.get("UiClick").pitchJitter, 0)
end)

test("local combat actions route to swing, dodge, parry and block cues", function()
	local state = Router.new()
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", {
		{ enemyId = "s1", health = 60, maxHealth = 60, archetypeId = "HollowStalker", isBoss = false },
	}) }, 0)
	local swing = Router.route(state, { kind = "LocalAction", actionId = "Basic" }, 1)
	check(hasPlay(swing, "BasicSwing1"), "first basic is swing 1")
	releaseAll(state, swing, 1)
	local swing2 = Router.route(state, { kind = "LocalAction", actionId = "Basic" }, 1.3)
	check(hasPlay(swing2, "BasicSwing2"), "second basic is swing 2")
	releaseAll(state, swing2, 1.3)
	local dodge = Router.route(state, { kind = "LocalAction", actionId = "Dodge" }, 1.4)
	check(hasPlay(dodge, "DodgeWhoosh"), "dodge whoosh")
	local parry = Router.route(state, { kind = "LocalAction", actionId = "Parry" }, 1.5)
	check(hasPlay(parry, "ParryWindow"), "parry window")
	local block = Router.route(state, { kind = "LocalAction", actionId = "Block" }, 1.6)
	check(hasPlay(block, "BlockRaise"), "block raise")
	local skill = Router.route(state, { kind = "LocalAction", actionId = "Skill1" }, 1.7)
	check(hasPlay(skill, "FlameCinderSweep"), "cinder sweep")
	check(not hasPlay(skill, "Skill1Swing"), "Flame Skill1 no longer uses the legacy whoosh")
end)

test("local actions stay quiet outside a fight", function()
	local state = Router.new()
	local result = Router.route(state, { kind = "LocalAction", actionId = "Basic" }, 1)
	equal(#result.plays, 0)
	equal(dropReason(result, "Basic"), "not-fighting")
end)

test("run health loss routes hit, kill and Stalker death; misses stay quiet", function()
	local state = Router.new()
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", {
		{ enemyId = "s1", health = 60 },
		{ enemyId = "s2", health = 60 },
	}) }, 0)
	local miss = Router.route(state, { kind = "Run", snapshot = runSnap(2, "Combat", {
		{ enemyId = "s1", health = 60 },
		{ enemyId = "s2", health = 60 },
	}) }, 0.2)
	equal(#miss.plays, 0, "unchanged health is a miss")
	local hit = Router.route(state, { kind = "Run", snapshot = runSnap(3, "Combat", {
		{ enemyId = "s1", health = 48 },
		{ enemyId = "s2", health = 60 },
	}) }, 0.4)
	check(hasPlay(hit, "HitImpact"), "connected hit")
	check(not hasPlay(hit, "StalkerDeath"), "a living Stalker does not die")
	releaseAll(state, hit, 0.4)
	local kill = Router.route(state, { kind = "Run", snapshot = runSnap(4, "Combat", {
		{ enemyId = "s2", health = 60 },
	}) }, 0.6)
	check(hasPlay(kill, "HitImpact"), "kill still ticks a hit")
	check(hasPlay(kill, "StalkerDeath"), "unknown enemy keeps the fallback death")
end)

test("block and parry confirms use snapshot flags, not guessed damage", function()
	local state = Router.new()
	Router.route(state, { kind = "State", snapshot = stateSnap(1, 100, 40) }, 0)
	Router.route(state, { kind = "State", snapshot = stateSnap(2, 100, 40, { isBlocking = true }) }, 0.1)
	local blocked = Router.route(state, { kind = "State", snapshot = stateSnap(3, 94, 32, { isBlocking = true }) }, 0.2)
	check(hasPlay(blocked, "BlockClang"), "blocked hit clangs")
	check(not hasPlay(blocked, "PlayerHurt"), "block replaces the hurt cue")
	releaseAll(state, blocked, 0.2)

	local open = Router.route(state, { kind = "State", snapshot = stateSnap(4, 94, 32, { isParrying = true }) }, 1)
	check(hasPlay(open, "ParryWindow"), "parry window from snapshot")
	releaseAll(state, open, 1)
	local success = Router.route(state, { kind = "State", snapshot = stateSnap(5, 94, 40) }, 1.05)
	check(hasPlay(success, "ParryClang"), "successful parry clangs")
end)

test("player hurt plays when health drops outside a guard", function()
	local state = Router.new()
	Router.route(state, { kind = "State", snapshot = stateSnap(1, 100, 50) }, 0)
	local hurt = Router.route(state, { kind = "State", snapshot = stateSnap(2, 88, 50) }, 0.2)
	check(hasPlay(hurt, "PlayerHurt"), "hurt cue")
end)

test("CombatTell routes each Stalker tell once", function()
	local state = Router.new()
	local swipe = Router.route(state, {
		kind = "Tell",
		snapshot = { sourceId = "s1", tellId = "StalkerSwipe", duration = 0.55, startedAt = 10 },
	}, 10)
	check(hasPlay(swipe, "StalkerSwipeTell"), "swipe tell")
	releaseAll(state, swipe, 10)
	local dup = Router.route(state, {
		kind = "Tell",
		snapshot = { sourceId = "s1", tellId = "StalkerSwipe", duration = 0.55, startedAt = 10 },
	}, 10.01)
	equal(#dup.plays, 0)
	equal(dropReason(dup, "StalkerSwipe"), "duplicate-tell")
	local lunge = Router.route(state, {
		kind = "Tell",
		snapshot = { sourceId = "s1", tellId = "StalkerLunge", duration = 0.8, startedAt = 12 },
	}, 12)
	check(hasPlay(lunge, "StalkerLungeTell"), "lunge tell")
	local bad = Router.route(state, {
		kind = "Tell",
		snapshot = { sourceId = "s1", tellId = "StalkerSwipe", duration = -1, startedAt = 13 },
	}, 13)
	equal(#bad.plays, 0, "malformed tell is ignored")
end)

test("stepping into a gate plays its sound once, and mute silences it", function()
	local state = Router.new()
	check(hasPlay(Router.route(state, { kind = "Portal" }, 1), "PortalEnter"), "portal")
	check(not hasPlay(Router.route(state, { kind = "Portal" }, 1.2), "PortalEnter"), "no double")
	local quiet = Router.new()
	Router.setMuted(quiet, "sfx", true)
	check(not hasPlay(Router.route(quiet, { kind = "Portal" }, 1), "PortalEnter"), "muted")
end)

test("victory and defeat stingers fire once per run", function()
	local state = Router.new()
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", { { enemyId = "s1", health = 10 } }) }, 0)
	local win = Router.route(state, { kind = "Run", snapshot = runSnap(2, "Cleared", {}) }, 1)
	check(hasPlay(win, "VictoryStinger"), "victory")
	equal(win.ambient, "sanctuary")
	check(win.ambientChanged, "clear returns the bed toward Sanctuary")
	releaseAll(state, win, 1)
	local again = Router.route(state, { kind = "Run", snapshot = runSnap(3, "Cleared", {}) }, 1.2)
	check(not hasPlay(again, "VictoryStinger"), "replayed Cleared does not restinger")
	local nextFloor = runSnap(4, "Combat", { { enemyId = "s5", health = 10 } })
	nextFloor.floor = 2
	Router.route(state, { kind = "Run", snapshot = nextFloor }, 5)
	local nextClear = runSnap(5, "Cleared", {})
	nextClear.floor = 2
	check(hasPlay(Router.route(state, { kind = "Run", snapshot = nextClear }, 20), "VictoryStinger"), "every floor of a run has its own")

	local lost = Router.new()
	Router.route(lost, { kind = "Run", snapshot = runSnap(1, "Combat", { { enemyId = "s1", health = 10 } }) }, 0)
	local defeat = Router.route(lost, { kind = "Run", snapshot = runSnap(2, "Defeat", {}) }, 1)
	check(hasPlay(defeat, "DefeatStinger"), "defeat")
	releaseAll(lost, defeat, 1)
	local defeatAgain = Router.route(lost, { kind = "Run", snapshot = runSnap(3, "Defeat", {}) }, 2.5)
	check(not hasPlay(defeatAgain, "DefeatStinger"), "replayed Defeat does not restinger")
end)

test("Sanctuary and Floor 1 ambience follow run phase", function()
	local state = Router.new()
	equal(state.ambient, "sanctuary")
	local enter = Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", {
		{ enemyId = "s1", health = 60 },
	}) }, 0)
	equal(enter.ambient, "floor1")
	check(enter.ambientChanged, "entering Floor 1 switches the bed")
	local stay = Router.route(state, { kind = "Run", snapshot = runSnap(2, "Combat", {
		{ enemyId = "s1", health = 60 },
	}) }, 0.2)
	equal(stay.ambient, "floor1")
	check(not stay.ambientChanged, "same bed does not restart")
	equal(Router.ambientCue("sanctuary"), "SanctuaryAmbience")
	equal(Router.ambientCue("floor1"), "Floor1Ambience")
	equal(Router.ambientCue("none"), nil)
	local fromWeight, toWeight = Router.crossfade(0, 1.2)
	near(fromWeight, 1)
	near(toWeight, 0)
	fromWeight, toWeight = Router.crossfade(0.6, 1.2)
	near(fromWeight, 0.5)
	near(toWeight, 0.5)
	fromWeight, toWeight = Router.crossfade(2, 1.2)
	near(fromWeight, 0)
	near(toWeight, 1)
end)

test("UI hover, click and shrink-close route to UI cues", function()
	local state = Router.new()
	local hover = Router.route(state, { kind = "Ui", action = "hover" }, 1)
	check(hasPlay(hover, "UiHover"), "hover")
	releaseAll(state, hover, 1)
	local click = Router.route(state, { kind = "Ui", action = "click" }, 1.1)
	check(hasPlay(click, "UiClick"), "click")
	local close = Router.route(state, { kind = "Ui", action = "close" }, 1.2)
	check(hasPlay(close, "UiClose"), "shrink-close")
end)

test("rapid repeats of the same cue are dropped", function()
	local state = Router.new()
	local first = Router.route(state, { kind = "Ui", action = "hover" }, 1)
	check(hasPlay(first, "UiHover"), "first hover")
	local rapid = Router.route(state, { kind = "Ui", action = "hover" }, 1.01)
	equal(#rapid.plays, 0)
	equal(dropReason(rapid, "UiHover"), "rapid")
	releaseAll(state, first, 1.01)
	local later = Router.route(state, { kind = "Ui", action = "hover" }, 1.2)
	check(hasPlay(later, "UiHover"), "hover after the interval")
end)

test("voice caps stop one-shots from stacking", function()
	local pool = Pool.new()
	equal(Pool.acquire(pool, "HitImpact", 2), true)
	equal(Pool.acquire(pool, "HitImpact", 2), true)
	equal(Pool.acquire(pool, "HitImpact", 2), false)
	equal(Pool.liveCount(pool, "HitImpact"), 2)
	equal(Pool.release(pool, "HitImpact"), true)
	equal(Pool.acquire(pool, "HitImpact", 2), true)

	local state = Router.new()
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", {
		{ enemyId = "a", health = 30 },
		{ enemyId = "b", health = 30 },
		{ enemyId = "c", health = 30 },
		{ enemyId = "d", health = 30 },
	}) }, 0)
	-- Four simultaneous hits share HitImpact's maxVoices of 3.
	local hits = Router.route(state, { kind = "Run", snapshot = runSnap(2, "Combat", {
		{ enemyId = "a", health = 20 },
		{ enemyId = "b", health = 20 },
		{ enemyId = "c", health = 20 },
		{ enemyId = "d", health = 20 },
	}) }, 0.3)
	local hitPlays = 0
	for _, play in hits.plays do
		if play.family == "HitImpact" or play.cueId == "HitImpact" then
			hitPlays += 1
		end
	end
	equal(hitPlays, 3, "fourth overlapping hit is capped")
	check(dropReason(hits, "HitImpact") == "voice-cap" or dropReason(hits, "HitImpact") == "rapid", "overflow is dropped")
end)

test("volume and mute scale each bus and clamp bad input", function()
	local state = Router.new()
	near(Router.setVolume(state, "master", 0.5), 0.5)
	near(Router.setVolume(state, "sfx", 0.5), 0.5)
	near(Router.effectiveVolume(state, "UiClick"), 0.5 * 0.85 * Cues.get("UiClick").volume)
	near(Router.setVolume(state, "master", 4), 1)
	near(Router.setVolume(state, "ui", -2), 0)
	near(Router.setVolume(state, "sfx", 0 / 0), 0)
	Router.setVolume(state, "sfx", 1)
	Router.setVolume(state, "master", 1)
	Router.setVolume(state, "ui", 1)
	equal(Router.setMuted(state, "ui", true), true)
	near(Router.effectiveVolume(state, "UiClick"), 0)
	near(Router.effectiveVolume(state, "HitImpact") > 0 and 1 or 0, 1)
	equal(Router.toggleMute(state, "master"), true)
	near(Router.effectiveVolume(state, "HitImpact"), 0)
	equal(Router.toggleMute(state, "master"), false)
	local snap = Router.snapshotVolumes(state)
	equal(snap.mute.ui, true)
	equal(snap.mute.master, false)
end)

test("muted or empty cues do not consume a successful play", function()
	local state = Router.new()
	Router.setMuted(state, "sfx", true)
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", { { enemyId = "s1", health = 10 } }) }, 0)
	local muted = Router.route(state, { kind = "LocalAction", actionId = "Dodge" }, 1)
	equal(#muted.plays, 0)
	equal(dropReason(muted, "DodgeWhoosh"), "muted")
end)

test("stale snapshot revisions are ignored", function()
	local state = Router.new()
	Router.route(state, { kind = "State", snapshot = stateSnap(4, 100, 40) }, 0)
	local stale = Router.route(state, { kind = "State", snapshot = stateSnap(3, 10, 40) }, 0.2)
	equal(#stale.plays, 0, "older health must not hurt")
	Router.route(state, { kind = "Run", snapshot = runSnap(5, "Combat", { { enemyId = "s1", health = 60 } }) }, 0)
	local staleRun = Router.route(state, { kind = "Run", snapshot = runSnap(4, "Combat", { { enemyId = "s1", health = 1 } }) }, 0.3)
	equal(#staleRun.plays, 0)
end)

test("character respawn clears voices and keeps volume settings", function()
	local state = Router.new()
	Router.setVolume(state, "sfx", 0.4)
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", { { enemyId = "s1", health = 60 } }) }, 0)
	local swing = Router.route(state, { kind = "LocalAction", actionId = "Basic" }, 1)
	check(#swing.plays > 0, "swing acquired a voice")
	check(Pool.liveCount(state.pool) > 0, "voice is live")
	local respawn = Router.route(state, { kind = "CharacterRespawn" }, 1.1)
	check(respawn.cleanup, "respawn asks the controller to clean Sounds")
	equal(Pool.liveCount(state.pool), 0)
	near(state.volumes.sfx, 0.4)
	equal(state.closed, false)
	local after = Router.route(state, { kind = "Ui", action = "click" }, 1.2)
	check(hasPlay(after, "UiClick"), "UI still works after respawn")
end)

test("arena teardown returns Sanctuary ambience and releases voices", function()
	local state = Router.new()
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", { { enemyId = "s1", health = 60 } }) }, 0)
	equal(state.ambient, "floor1")
	Router.route(state, { kind = "LocalAction", actionId = "Dodge" }, 1)
	local torn = Router.route(state, { kind = "ArenaTeardown" }, 1.1)
	check(torn.cleanup, "arena teardown cleans up")
	equal(torn.ambient, "sanctuary")
	equal(Pool.liveCount(state.pool), 0)
	equal(state.fighting, false)
end)

test("player leave closes routing so later events cannot leak sounds", function()
	local state = Router.new()
	local left = Router.route(state, { kind = "PlayerLeave" }, 1)
	check(left.cleanup, "leave cleans up")
	equal(left.ambient, "none")
	equal(state.closed, true)
	local later = Router.route(state, { kind = "Ui", action = "click" }, 2)
	equal(#later.plays, 0)
	check(later.cleanup, "closed router stays in cleanup")
	local pool = Pool.new()
	Pool.acquire(pool, "UiClick", 2)
	Pool.acquire(pool, "HitImpact", 3)
	equal(Pool.teardown(pool), 2)
	equal(Pool.liveCount(pool), 0)
	equal(Pool.teardown(pool), 0, "second teardown is a no-op")
end)

test("load failure releases the reserved voice", function()
	local state = Router.new()
	local click = Router.route(state, { kind = "Ui", action = "click" }, 1)
	check(hasPlay(click, "UiClick"), "click reserved")
	equal(Pool.liveCount(state.pool, "UiClick"), 1)
	Router.route(state, { kind = "LoadFailed", cueId = "UiClick" }, 1.01)
	equal(Pool.liveCount(state.pool, "UiClick"), 0)
end)

test("combo resets after the presentation window", function()
	local state = Router.new()
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", { { enemyId = "s1", health = 60 } }) }, 0)
	local first = Router.route(state, { kind = "LocalAction", actionId = "Basic" }, 1)
	check(hasPlay(first, "BasicSwing1"), "opens on swing 1")
	releaseAll(state, first, 1)
	local reset = Router.route(state, { kind = "LocalAction", actionId = "Basic" }, 1.8)
	check(hasPlay(reset, "BasicSwing1"), "late basic restarts the combo")
end)

test("every skill maps to its own cue and Frost or Lightning never fall back to Skill1Swing", function()
	for _, powerId in Skills.powers do
		for _, actionId in Skills.order do
			local cueId = Cues.skillCue(powerId, actionId)
			check(type(cueId) == "string" and Cues.get(cueId) ~= nil, powerId .. " " .. actionId .. " has no cue")
			check(cueId ~= "Skill1Swing", powerId .. " " .. actionId .. " still maps to Skill1Swing")
			if powerId ~= "Flame" then
				check(string.sub(cueId, 1, 5) ~= "Flame", powerId .. " " .. actionId .. " used a Flame cue")
			end
		end
	end
	local state = Router.new()
	Router.route(state, { kind = "State", snapshot = {
		version = 1, revision = 1, health = 100, mana = 40, powerId = "Frost",
		isDodging = false, isParrying = false, isBlocking = false, isStunned = false,
	} }, 0)
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", {
		{ enemyId = "s1", health = 60, maxHealth = 60, archetypeId = "HollowStalker", isBoss = false },
	}) }, 0)
	local bolt = Router.route(state, { kind = "LocalAction", actionId = "Skill1" }, 1)
	check(hasPlay(bolt, "FrostBolt"), "Frost Skill1 is Frost Bolt")
	check(not hasPlay(bolt, "Skill1Swing"), "Frost does not play Skill1Swing")
	releaseAll(state, bolt, 1)
	local needle = Router.route(state, { kind = "LocalAction", actionId = "Skill2", powerId = "Lightning" }, 1.3)
	check(hasPlay(needle, "LightningStaticNeedle"), "Lightning Skill2 is Static Needle")
	check(not hasPlay(needle, "Skill1Swing"), "Lightning does not play Skill1Swing")
end)

test("every named enemy type has tell, attack, hurt and death cues, with a generic fallback", function()
	for _, archetypeId in Cues.knownEnemies() do
		check(Cues.get(Cues.attackCue(archetypeId)) ~= nil, archetypeId .. " attack")
		check(Cues.get(Cues.hurtCue(archetypeId)) ~= nil, archetypeId .. " hurt")
		check(Cues.get(Cues.deathCue(archetypeId)) ~= nil, archetypeId .. " death")
		check(Cues.deathCue(archetypeId) ~= "StalkerDeath" or archetypeId == "HollowStalker", archetypeId .. " should not share the unknown fallback")
	end
	equal(Cues.deathCue("CinderHound"), "StalkerDeath")
	equal(Cues.attackCue("CinderHound"), "HitImpact")
	equal(Cues.hurtCue("CinderHound"), nil)
	equal(Cues.tellCue("CantorBolt", "AshCantor", false), "CantorBoltTell")
	equal(Cues.tellCue("WardenSlam", "VaultWarden", false), "WardenSlamTell")
	equal(Cues.tellCue("ShardlingSwipe", "SentinelShardling", false), "ShardlingSwipeTell")
	equal(Cues.tellCue("SentinelCleave", "HollowSentinel", true), "SentinelCleaveTell")
	equal(Cues.tellCue("ForgeCrescent", "Cinderlock", true), "CinderlockTellMelee")
	equal(Cues.tellCue("MirrorBeam", "Glasscrown", true), "GlasscrownTellMirror")
	equal(Cues.tellCue("RiftGrid", "Riftmason", true), "RiftmasonTellRift")
	equal(Cues.tellCue("CrownJudgment", "Uncrowned", true), "UncrownedTellJudgment")
	equal(Cues.tellCue("HoundPounce", "CinderHound", false), "EnemyTellMelee")
	equal(Cues.tellCue("AcolyteCoals", "BrazierAcolyte", false), "EnemyTellArea")
end)

test("named enemies play their own hurt and death, and tells schedule the matching attack", function()
	local state = Router.new()
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", {
		{ enemyId = "c1", health = 80, maxHealth = 80, archetypeId = "AshCantor", isBoss = false },
	}) }, 0)
	local tell = Router.route(state, {
		kind = "Tell",
		snapshot = { sourceId = "c1", tellId = "CantorBolt", duration = 0.6, startedAt = 4 },
	}, 4)
	check(hasPlay(tell, "CantorBoltTell"), "cantor bolt tell")
	equal(#tell.pending, 1)
	equal(tell.pending[1].cueId, "AshCantorAttack")
	local hit = Router.route(state, { kind = "Run", snapshot = runSnap(2, "Combat", {
		{ enemyId = "c1", health = 50, maxHealth = 80, archetypeId = "AshCantor", isBoss = false },
	}) }, 4.2)
	check(hasPlay(hit, "HitImpact"), "generic hit still ticks")
	check(hasPlay(hit, "AshCantorHurt"), "cantor hurt")
	releaseAll(state, hit, 4.2)
	local kill = Router.route(state, { kind = "Run", snapshot = runSnap(3, "Combat", {}) }, 4.5)
	check(hasPlay(kill, "AshCantorDeath"), "cantor death")
	check(not hasPlay(kill, "StalkerDeath"), "named death replaces the fallback")
end)

test("HitImpact and UiClick pick a new variation and skip an immediate repeat", function()
	local first = Cues.pick("HitImpact", nil, 0)
	local second = Cues.pick("HitImpact", first, 0)
	check(first ~= second, "hit variation repeated immediately")
	local click = Cues.pick("UiClick", "UiClick", 0)
	check(click ~= "UiClick", "click variation repeated immediately")
	local state = Router.new()
	local a = Router.route(state, { kind = "Ui", action = "click", unit = 0 }, 1)
	local firstClick = a.plays[1].cueId
	releaseAll(state, a, 1)
	local b = Router.route(state, { kind = "Ui", action = "click", unit = 0 }, 1.2)
	check(b.plays[1].cueId ~= firstClick, "second click reused the same variation")
end)

test("every playable cue has a license entry", function()
	for _, id in Cues.ids() do
		local cue = Cues.get(id)
		if Cues.assetPlayable(cue.assetId) then
			local entry = Licenses.get(id)
			check(entry ~= nil, id .. " is playable without a license entry")
			equal(entry.assetId, cue.assetId, id .. " license asset")
		end
	end
end)

test("Round 2 metadata cues are present in the table", function()
	local needed = {
		"FlameCinderSweep", "FlameHearthstep", "FlamePyreRing", "FlameAshenVerdict",
		"FrostBolt", "FrostRimeField", "FrostIceguard", "FrostStillheart",
		"LightningVoltDash", "LightningStaticNeedle", "LightningChainFlash", "LightningStormstride",
		"HitImpact", "ParryClang", "EnemyTellMelee", "EnemyTellRanged", "EnemyTellArea", "EnemyTellBoss",
		"UiClick", "PortalEnter", "SanctuaryAmbience",
		"StalkerSwipeTell", "StalkerLungeTell", "StalkerRecoverTell",
		"HollowStalkerAttack", "HollowStalkerHurt", "HollowStalkerDeath",
		"CantorBoltTell", "CantorHymnTell", "CantorRetreatTell",
		"AshCantorAttack", "AshCantorHurt", "AshCantorDeath",
		"WardenSlamTell", "WardenSweepTell", "WardenGuardTell",
		"VaultWardenAttack", "VaultWardenHurt", "VaultWardenDeath",
		"ShardlingSwipeTell", "SentinelShardlingAttack", "SentinelShardlingHurt", "SentinelShardlingDeath",
		"SentinelCleaveTell", "SentinelPulseTell", "SentinelGlyphTell", "SentinelRushTell",
		"HollowSentinelAttack", "HollowSentinelHurt", "HollowSentinelDeath",
		"CinderlockTellMelee", "CinderlockTellBreaker", "CinderlockAttack", "CinderlockHurt", "CinderlockDeath",
		"GlasscrownTellBlade", "GlasscrownTellMirror", "GlasscrownAttack", "GlasscrownHurt", "GlasscrownDeath",
		"RiftmasonTellStone", "RiftmasonTellRift", "RiftmasonAttack", "RiftmasonHurt", "RiftmasonDeath",
		"UncrownedTellBlade", "UncrownedTellJudgment", "UncrownedAttack", "UncrownedHurt", "UncrownedDeath",
	}
	equal(#needed, 70, "Round 2 cue count")
	for _, id in needed do
		check(Cues.get(id) ~= nil, "missing Round 2 cue " .. id)
	end
end)

-- Layered sounds: several store sounds played together instead of one uploaded mix.
test("every mix names a cue, and every cue of Round 2 has a mix", function()
	for _, id in Layers.ids() do
		check(Cues.get(id) ~= nil, id .. " is a mix without a cue")
	end
	for _, id in Cues.ids() do
		local cue = Cues.get(id)
		if string.find(cue.note, "Interim", 1, true) ~= nil then
			check(Layers.get(id) ~= nil, id .. " still plays one plain stand-in")
		end
	end
end)

test("a mix is made of store sounds only, each inside its own length and at a sane level", function()
	for _, id in Layers.ids() do
		local mix = Layers.get(id)
		check(#mix >= 1 and #mix <= 4, id .. " has " .. #mix .. " layers")
		local looped = Cues.get(id).looped
		for index, layer in mix do
			local name = id .. " layer " .. index
			check(string.match(layer.assetId, "^rbxassetid://%d+$") ~= nil, name .. " is no store sound")
			check(layer.gain > 0 and layer.gain <= Layers.GAIN_MAX, name .. " gain " .. layer.gain)
			check(layer.speed >= 0.5 and layer.speed <= 1.5, name .. " speed " .. layer.speed)
			check(layer.delay >= 0 and layer.from >= 0, name .. " starts before the cue")
			if not looped then
				check(layer.length > 0 and layer.from + layer.length * layer.speed <= layer.seconds + 0.01, name .. " runs past the end of its sound")
				check(layer.fadeIn + layer.fadeOut <= layer.length + 0.001, name .. " fades longer than it plays")
			end
		end
	end
end)

test("what the player does is heard at once, and the burst lands on the hit", function()
	for _, id in { "FlameCinderSweep", "FrostBolt", "LightningVoltDash", "HitImpact", "ParryClang", "DodgeWhoosh", "UiClick" } do
		local first = math.huge
		for _, layer in Layers.get(id) do
			first = math.min(first, layer.delay)
		end
		check(first <= 0.03, id .. " is silent at first: " .. first)
	end
	-- Skills.luau: the fire of the ring breaks out after 0.42 s, the verdict falls after 1 s.
	local bursts: { [string]: number } = { FlamePyreRing = 0.42, FlameAshenVerdict = 1, FrostStillheart = 0.51 }
	for id, windup in bursts do
		local nearest = math.huge
		for _, layer in Layers.get(id) do
			nearest = math.min(nearest, math.abs(layer.delay + layer.toPeak - windup))
		end
		check(nearest < 0.06, id .. " bursts " .. nearest .. " s beside the hit")
	end
end)

test("a layer rises, holds, fades and is silent outside its time", function()
	local layer = { delay = 0.5, length = 1, fadeIn = 0.2, fadeOut = 0.4 }
	equal(Layers.level(layer, 0.49), 0)
	check(math.abs(Layers.level(layer, 0.6) - 0.5) < 0.001, "halfway up")
	equal(Layers.level(layer, 0.9), 1)
	check(math.abs(Layers.level(layer, 1.3) - 0.5) < 0.001, "halfway down")
	equal(Layers.level(layer, 1.5), 0)
	equal(Layers.level({ delay = 0, length = 1, fadeIn = 0, fadeOut = 0 }, 0), 1)
end)

test("the span of a mix covers its last layer", function()
	for _, id in Layers.ids() do
		local span = Layers.span(id)
		for _, layer in Layers.get(id) do
			check(span >= layer.delay + layer.length - 0.001, id .. " is cut short")
		end
		if not Cues.get(id).looped then
			check(span <= 5, id .. " lasts " .. span .. " s")
		end
	end
	equal(Layers.get("UiHover"), nil)
	equal(Layers.span("UiHover"), 0)
end)

test("the sounds to fetch early are listed once each, the player's own first", function()
	local seen = {}
	local clips = Layers.clips()
	for _, assetId in clips do
		check(not seen[assetId], assetId .. " twice")
		seen[assetId] = true
	end
	for _, id in Layers.ids() do
		for _, layer in Layers.get(id) do
			check(seen[layer.assetId], id .. " uses a sound nobody fetches")
		end
	end
	local early = false
	for index = 1, 12 do
		early = early or clips[index] == Layers.get("HitImpact")[1].assetId
	end
	check(early, "the hit is not among the first")
end)

if #failures > 0 then
	error(`{#failures} of {count} audio tests failed\n` .. table.concat(failures, "\n"))
end
print(`Audio: {count} tests passed`)
