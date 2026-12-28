--!strict
-- Headless SFX-01 checks: cue table, routing, volume/mute, rapid triggers, teardown.
-- No Roblox Instances. Live playback still needs Studio.
local Cues = require("../src/client/Audio/Cues") :: any
local Pool = require("../src/client/Audio/Pool") :: any
local Router = require("../src/client/Audio/Router") :: any
local Presets = require("../src/client/Audio/Presets") :: any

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
		if play.cueId == cueId then
			return true
		end
	end
	return false
end
local function playSpeed(result: any, cueId: string): number?
	for _, play in result.plays do
		if play.cueId == cueId then
			return play.playbackSpeed
		end
	end
	return nil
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
	equal(Cues.tellCue("Unknown"), nil)
	for _, id in Cues.planned() do
		check(seen[id] == true, "planned cue missing: " .. id)
		local cue = Cues.get(id)
		equal(cue.assetId, "", id .. " stays empty until a licensed ID is assigned")
		equal(cue.placeholder, true, id .. " is a placeholder hook")
		equal(Cues.assetPlayable(cue.assetId), false)
	end
end)

test("empty and invalid asset IDs are not playable", function()
	equal(Cues.assetPlayable(""), false)
	equal(Cues.assetPlayable(nil), false)
	equal(Cues.assetPlayable("not-a-sound"), false)
	equal(Cues.assetPlayable("rbxassetid://0"), false)
	equal(Cues.assetPlayable("rbxassetid://12345"), true)
	equal(Cues.assetPlayable("rbxasset://sounds/button.wav"), true)
end)

test("Sanctuary stays silent and Floor 1 uses the rumbling ambience loop", function()
	equal(Cues.get("SanctuaryAmbience").assetId, "")
	equal(Cues.get("Floor1Ambience").assetId, "rbxassetid://9125351901")
	near(Cues.get("Floor1Ambience").volume, 0.18)
	equal(Cues.get("Floor1Ambience").looped, true)
	local state = Router.new()
	local result = Router.route(state, { kind = "Ui", action = "click" }, 1)
	check(hasPlay(result, "UiClick"), "click should play with its UI clip")
	equal(Cues.assetPlayable(Cues.get("SanctuaryAmbience").assetId), false)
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
	equal(Cues.get("ParryClang").assetId, "rbxassetid://9119747736")
	equal(Cues.get("DodgeWhoosh").assetId, "rbxassetid://9120701845")
	equal(Cues.get("UiHover").assetId, "rbxasset://sounds/clickfast.wav")
	equal(Cues.get("UiClick").assetId, "rbxasset://sounds/button.wav")
	equal(Cues.get("UiClose").assetId, "rbxasset://sounds/switch.wav")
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
	near(Cues.get("StalkerRecoverTell").playbackSpeed, 0.85)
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
	check(hasPlay(skill, "Skill1Swing"), "cinder sweep")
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
	check(hasPlay(kill, "StalkerDeath"), "removed Stalker plays death")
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
		if play.cueId == "HitImpact" then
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

test("cleanup teardown is idempotent and leave stays closed", function()
	local pool = Pool.new()
	equal(Pool.acquire(pool, "HitImpact", 3), true)
	equal(Pool.acquire(pool, "UiClick", 2), true)
	equal(Pool.teardown(pool), 2)
	equal(Pool.liveCount(pool), 0)
	equal(Pool.teardown(pool), 0, "second pool teardown drops nothing")
	equal(pool.generation, 3)

	local state = Router.new()
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", { { enemyId = "s1", health = 60 } }) }, 0)
	Router.route(state, { kind = "LocalAction", actionId = "Basic" }, 1)
	local torn = Router.teardown(state, "ArenaTeardown")
	check(torn.cleanup, "direct teardown cleans up")
	equal(Pool.liveCount(state.pool), 0)
	local again = Router.teardown(state, "ArenaTeardown")
	check(again.cleanup, "repeat teardown stays safe")
	equal(Pool.liveCount(state.pool), 0)

	local left = Router.route(state, { kind = "PlayerLeave" }, 2)
	equal(state.closed, true)
	equal(left.ambient, "none")
	local leaked = Router.route(state, { kind = "PlayCue", cueId = "HitImpact" }, 2.1)
	equal(#leaked.plays, 0)
	check(leaked.cleanup, "closed router does not play planned or combat cues")
end)

test("voice pooling caps overlap and reuses a released slot", function()
	local pool = Pool.new()
	equal(Pool.acquire(pool, "HitImpact", 3), true)
	equal(Pool.acquire(pool, "HitImpact", 3), true)
	equal(Pool.acquire(pool, "HitImpact", 3), true)
	equal(Pool.acquire(pool, "HitImpact", 3), false, "cap blocks a fourth live voice")
	equal(Pool.liveCount(pool, "HitImpact"), 3)
	equal(Pool.release(pool, "HitImpact"), true)
	equal(Pool.liveCount(pool, "HitImpact"), 2)
	equal(Pool.acquire(pool, "HitImpact", 3), true, "released slot is reusable")
	equal(Pool.liveCount(pool, "HitImpact"), 3)
	equal(Pool.release(pool, "Missing"), false)

	local state = Router.new()
	Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", {
		{ enemyId = "a", health = 30 },
		{ enemyId = "b", health = 30 },
		{ enemyId = "c", health = 30 },
		{ enemyId = "d", health = 30 },
	}) }, 0)
	local hits = Router.route(state, { kind = "Run", snapshot = runSnap(2, "Combat", {
		{ enemyId = "a", health = 20 },
		{ enemyId = "b", health = 20 },
		{ enemyId = "c", health = 20 },
		{ enemyId = "d", health = 20 },
	}) }, 0.3)
	local hitPlays = 0
	for _, play in hits.plays do
		if play.cueId == "HitImpact" then
			hitPlays += 1
		end
	end
	equal(hitPlays, 3, "HitImpact maxVoices is 3")
	releaseAll(state, hits, 0.3)
	equal(Pool.liveCount(state.pool, "HitImpact"), 0)
	local reuse = Router.route(state, { kind = "Run", snapshot = runSnap(3, "Combat", {
		{ enemyId = "a", health = 10 },
		{ enemyId = "b", health = 20 },
		{ enemyId = "c", health = 20 },
		{ enemyId = "d", health = 20 },
	}) }, 0.5)
	check(hasPlay(reuse, "HitImpact"), "a later hit reuses the freed voice slot")
end)

test("missing empty and invalid assets skip without throwing", function()
	equal(Cues.assetPlayable(""), false)
	equal(Cues.assetPlayable("rbxassetid://0"), false)
	equal(Cues.assetPlayable("rbxassetid://"), false)
	equal(Cues.assetPlayable("http://example.invalid/sound.mp3"), false)
	equal(Cues.get("NoSuchCue"), nil)

	local state = Router.new()
	local missing = Router.route(state, { kind = "PlayCue", cueId = "NoSuchCue" }, 1)
	equal(#missing.plays, 0)
	equal(dropReason(missing, "NoSuchCue"), "unknown-cue")

	for _, id in Cues.planned() do
		local skipped = Router.route(state, { kind = "PlayCue", cueId = id }, 2)
		equal(#skipped.plays, 0, id .. " must no-op while the asset is empty")
		equal(dropReason(skipped, id), "empty-asset")
		equal(Pool.liveCount(state.pool, id), 0, id .. " must not reserve a voice")
	end

	local sanctuary = Router.route(state, { kind = "PlayCue", cueId = "SanctuaryAmbience" }, 3)
	equal(#sanctuary.plays, 0)
	equal(dropReason(sanctuary, "SanctuaryAmbience"), "empty-asset")
end)

test("volume mix presets apply the existing bus model", function()
	equal(Presets.defaultId(), "Default")
	local names = Router.presetIds()
	local seen: { [string]: boolean } = {}
	for _, name in names do
		seen[name] = true
		check(Presets.get(name) ~= nil, "preset " .. name)
	end
	check(seen.Default and seen.CombatFocus and seen.LowAmbience and seen.CutsceneDuck, "named presets exist")

	local state = Router.new()
	equal(Router.currentPreset(state), "Default")
	near(state.volumes.ui, 0.85)
	near(state.volumes.ambience, 0.7)
	equal(Router.applyPreset(state, "CombatFocus"), true)
	equal(Router.currentPreset(state), "CombatFocus")
	near(state.volumes.sfx, 1)
	near(state.volumes.ambience, 0.35)
	near(Router.effectiveVolume(state, "HitImpact"), Cues.get("HitImpact").volume)
	near(Router.effectiveVolume(state, "Floor1Ambience"), 0.35 * Cues.get("Floor1Ambience").volume)

	equal(Router.applyPreset(state, "LowAmbience"), true)
	near(state.volumes.ambience, 0.25)
	equal(Router.applyPreset(state, "CutsceneDuck"), true)
	near(state.volumes.sfx, 0.35)
	near(state.volumes.ui, 0.9)
	near(Router.effectiveVolume(state, "UiClick"), 0.9 * Cues.get("UiClick").volume)

	equal(Router.applyPreset(state, "Nope"), false)
	equal(Router.currentPreset(state), "CutsceneDuck")
	Router.setVolume(state, "sfx", 0.5)
	equal(Router.currentPreset(state), "Custom")
	equal(Router.applyPreset(state, "Default"), true)
	near(state.volumes.master, 1)
	near(state.volumes.sfx, 1)
	near(state.volumes.ui, 0.85)
	near(state.volumes.ambience, 0.7)
end)

test("reduced repetition avoids identical back-to-back speeds and stays deterministic", function()
	local cue = Cues.get("HitImpact")
	local first, step = Cues.nextPlaybackRate(cue, nil, 0, nil)
	local second = Cues.nextPlaybackRate(cue, first, step + 1, nil)
	check(math.abs(second - first) >= 1e-4, "consecutive HitImpact speeds differ")
	local again, againStep = Cues.nextPlaybackRate(cue, nil, 0, nil)
	near(again, first, "same start step is deterministic")
	equal(againStep, step)

	local forced = Cues.nextPlaybackRate(cue, first, 4, 0)
	near(forced, Cues.playbackRate(cue, 0), "forced unit freezes the rate")

	local function swingSpeeds(): { number }
		local state = Router.new()
		Router.route(state, { kind = "Run", snapshot = runSnap(1, "Combat", { { enemyId = "s1", health = 60 } }) }, 0)
		local speeds: { number } = {}
		local firstSwing = Router.route(state, { kind = "LocalAction", actionId = "Basic" }, 1)
		table.insert(speeds, playSpeed(firstSwing, "BasicSwing1") :: number)
		releaseAll(state, firstSwing, 1)
		local later = Router.route(state, { kind = "LocalAction", actionId = "Basic" }, 1.8)
		table.insert(speeds, playSpeed(later, "BasicSwing1") :: number)
		return speeds
	end
	local a = swingSpeeds()
	local b = swingSpeeds()
	near(a[1], b[1], "first swing speed repeats across fresh routers")
	near(a[2], b[2], "second swing speed repeats across fresh routers")
	check(math.abs(a[1] - a[2]) >= 1e-4, "rapid consecutive BasicSwing1 plays change speed")

	local frozen = Router.new()
	Router.setVariationUnit(frozen, 0)
	Router.route(frozen, { kind = "Run", snapshot = runSnap(1, "Combat", { { enemyId = "s1", health = 60 } }) }, 0)
	local frozenFirst = Router.route(frozen, { kind = "LocalAction", actionId = "Basic" }, 1)
	releaseAll(frozen, frozenFirst, 1)
	local frozenLater = Router.route(frozen, { kind = "LocalAction", actionId = "Basic" }, 1.8)
	near(playSpeed(frozenFirst, "BasicSwing1"), Cues.playbackRate(Cues.get("BasicSwing1"), 0))
	near(playSpeed(frozenLater, "BasicSwing1"), Cues.playbackRate(Cues.get("BasicSwing1"), 0))
end)

test("forbidden water and engine combat clips stay rejected", function()
	local banned = Cues.forbiddenCombat()
	for _, id in Cues.ids() do
		local cue = Cues.get(id)
		if cue.bus ~= "ui" then
			for _, clip in banned do
				check(string.find(cue.assetId, clip, 1, true) == nil, id .. " still uses " .. clip)
			end
		end
	end
	check(string.find(Cues.get("HitImpact").assetId, "impact_water.mp3", 1, true) == nil, "HitImpact is not water")
	check(string.find(Cues.get("HitKill").assetId, "impact_water.mp3", 1, true) == nil, "HitKill is not water")
	check(string.find(Cues.get("PlayerHurt").assetId, "impact_water.mp3", 1, true) == nil, "PlayerHurt is not water")
end)

if #failures > 0 then
	error(`{#failures} of {count} audio tests failed\n` .. table.concat(failures, "\n"))
end
print(`Audio: {count} tests passed`)
