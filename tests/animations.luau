--!strict
-- Floor 1 player and Stalker procedural animation rules. No Roblox instances.
-- Studio still has to show how the motion looks. These checks keep the server
-- tell poses, Weld.C0 ownership and combat timings untouched.
local CombatPose = require("../src/client/Effects/CombatPose") :: any
local PlayerMotion = require("../src/client/Animation/PlayerMotion") :: any
local PlayerState = require("../src/client/Animation/PlayerState") :: any
local StalkerLimbs = require("../src/client/Animation/StalkerLimbs") :: any
local StalkerMotion = require("../src/client/Animation/StalkerMotion") :: any
local StalkerSession = require("../src/client/Animation/StalkerSession") :: any
local Tuning = require("../src/client/Animation/Tuning") :: any
local StalkerPresentation = require("../src/server/Enemies/StalkerPresentation") :: any
local StalkerPose = require("../src/server/Enemies/StalkerPose") :: any

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
	count += 1
	local ok, err = pcall(body)
	if not ok then
		table.insert(failures, name .. "\n    " .. tostring(err))
	end
end
local function equal(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {expected}, got {actual}`, 2)
	end
end
local function near(actual: any, expected: number, label: string?)
	if type(actual) ~= "number" or math.abs(actual - expected) > 1e-3 then
		error(`{label or "value"}: expected about {expected}, got {actual}`, 2)
	end
end
local function truthy(actual: any, label: string?)
	if not actual then
		error(`{label or "value"}: expected a true value, got {actual}`, 2)
	end
end

local LIMBS = { "Torso", "Head", "Chest", "LeftArm", "RightArm", "LeftLeg", "RightLeg" }

local function fakeWeld(c0: any): any
	return { C0 = c0, C1 = { identity = true } }
end

local function fakePart(name: string, weld: any?): any
	local children = {}
	if weld then
		children.Weld = weld
	end
	return {
		Name = name,
		FindFirstChild = function(_, childName: string)
			return children[childName]
		end,
		FindFirstChildOfClass = function(_, className: string)
			if className == "Weld" then
				return weld
			end
			return nil
		end,
	}
end

local function fakeStalker(pose: string?, missing: { [string]: boolean }?): any
	local parts: { [string]: any } = {}
	local welds: { [string]: any } = {}
	for _, name in LIMBS do
		if not (missing and missing[name]) then
			local weld = fakeWeld({ owner = "server", limb = name })
			welds[name] = weld
			parts[name] = fakePart(name, weld)
		end
	end
	local attributes: { [string]: any } = {}
	if pose then
		attributes.Pose = pose
	end
	return {
		Name = "HollowStalker",
		Parent = true,
		welds = welds,
		parts = parts,
		GetAttribute = function(_, key: string)
			return attributes[key]
		end,
		SetAttribute = function(_, key: string, value: any)
			attributes[key] = value
		end,
		FindFirstChild = function(_, name: string)
			return parts[name]
		end,
		IsDescendantOf = function()
			return true
		end,
	}
end

local function identityCompose(offset: any): any
	return offset
end

test("presentation maps every StalkerPose id onto one Pose attribute", function()
	equal(StalkerPresentation.fromPoseId("Idle"), "idle")
	equal(StalkerPresentation.fromPoseId("StalkerSwipe"), "windup")
	equal(StalkerPresentation.fromPoseId("StalkerLunge"), "windup")
	equal(StalkerPresentation.fromPoseId("StalkerRecover"), "attack")
	equal(StalkerPresentation.fromPoseId("Stagger"), "hit")
	for poseId in StalkerPose do
		if type(StalkerPose[poseId]) == "table" then
			truthy(StalkerPresentation.fromPoseId(poseId), poseId)
		end
	end
end)

test("presentation events follow EnemyRuntime spawn, chase, halt, lunge and death", function()
	equal(StalkerPresentation.fromEvent("spawn"), "spawn")
	equal(StalkerPresentation.fromEvent("chase"), "chase")
	equal(StalkerPresentation.fromEvent("halt"), "idle")
	equal(StalkerPresentation.fromEvent("lunge"), "attack")
	equal(StalkerPresentation.fromEvent("death"), "death")
	equal(StalkerPresentation.fromEvent("remove"), "death")
end)

test("unknown presentation input stays idle so a missing attribute cannot invent a tell", function()
	equal(StalkerPresentation.fromPoseId("Nope"), "idle")
	equal(StalkerPresentation.fromEvent("Nope"), "idle")
	equal(StalkerPresentation.read(nil), "idle")
	equal(StalkerPresentation.read("windup"), "windup")
	equal(StalkerPresentation.read("chase"), "chase")
end)

test("Pose attribute transitions stay on the seven named limbs' presentation states", function()
	local order = {
		StalkerPresentation.fromEvent("spawn"),
		StalkerPresentation.fromPoseId("Idle"),
		StalkerPresentation.fromEvent("chase"),
		StalkerPresentation.fromPoseId("StalkerSwipe"),
		StalkerPresentation.fromEvent("lunge"),
		StalkerPresentation.fromPoseId("StalkerRecover"),
		StalkerPresentation.fromPoseId("Stagger"),
		StalkerPresentation.fromPoseId("Idle"),
		StalkerPresentation.fromEvent("death"),
	}
	equal(table.concat(order, " "), "spawn idle chase windup attack attack hit idle death")
end)

test("Stalker motion names only the seven greybox limbs", function()
	equal(table.concat(StalkerMotion.limbNames(), ","), table.concat(LIMBS, ","))
	for _, pose in { "spawn", "idle", "chase", "windup", "attack", "hit", "death" } do
		local offsets = StalkerMotion.sample(pose, 0.4, 1)
		for _, name in LIMBS do
			truthy(offsets[name], `{pose} {name}`)
		end
		for name in offsets do
			truthy(table.find(LIMBS, name), `{pose} extra {name}`)
		end
	end
end)

test("idle, chase, attack, hit, spawn and death all move at least one limb", function()
	for _, pose in { "spawn", "idle", "chase", "attack", "hit", "death" } do
		local offsets = StalkerMotion.sample(pose, 0.35, 1)
		local moved = false
		for _, name in LIMBS do
			if not StalkerMotion.isIdentity(offsets[name]) then
				moved = true
			end
		end
		equal(moved, true, pose)
	end
end)

test("wind-up fade-out leaves the server tell pose unchanged", function()
	equal(StalkerMotion.tellWeight("windup", 0), 1)
	near(StalkerMotion.tellWeight("windup", Tuning.Stalker.windupFade), 0, "fade finished")
	near(StalkerMotion.tellWeight("windup", Tuning.Stalker.windupFade + 1), 0, "fade stays finished")
	equal(StalkerMotion.tellWeight("idle", 10), 1)
	equal(StalkerMotion.tellWeight("attack", 10), 1)
	local faded = StalkerMotion.sample("windup", 0.8, Tuning.Stalker.windupFade)
	for _, name in LIMBS do
		equal(StalkerMotion.isIdentity(faded[name]), true, name)
	end
	local fading = StalkerMotion.sample("windup", 0.8, Tuning.Stalker.windupFade * 0.5)
	local idle = StalkerMotion.sample("idle", 0.8, 0)
	local reduced = false
	for _, name in LIMBS do
		if math.abs(fading[name].pitch) + 1e-6 < math.abs(idle[name].pitch) or StalkerMotion.isIdentity(fading[name]) then
			reduced = true
		end
	end
	equal(reduced, true, "procedural motion shrinks during the fade")
end)

test("limb writer updates Weld.C1 and never touches Weld.C0", function()
	local model = fakeStalker("idle")
	local limbs = StalkerLimbs.collect(model)
	equal(StalkerLimbs.count(limbs), 7)
	local before: { [string]: any } = {}
	for _, name in LIMBS do
		before[name] = model.welds[name].C0
	end
	local offsets = StalkerMotion.sample("chase", 0.5, 1)
	StalkerLimbs.apply(limbs, offsets, identityCompose)
	for _, name in LIMBS do
		equal(model.welds[name].C0, before[name], name .. " C0")
		equal(model.welds[name].C0.owner, "server", name .. " C0 owner")
		truthy(model.welds[name].C1 ~= before[name], name .. " C1 replaced")
		equal(StalkerMotion.isIdentity(model.welds[name].C1), false, name .. " C1 moved")
	end
end)

test("missing limbs are skipped without writing the remaining C0 values", function()
	local model = fakeStalker("idle", { Head = true, LeftArm = true, RightLeg = true })
	local limbs = StalkerLimbs.collect(model)
	equal(StalkerLimbs.count(limbs), 4)
	equal(limbs.Head, nil)
	equal(limbs.LeftArm, nil)
	equal(limbs.RightLeg, nil)
	local torsoC0 = model.welds.Torso.C0
	StalkerLimbs.apply(limbs, StalkerMotion.sample("idle", 0.2, 1), identityCompose)
	equal(model.welds.Torso.C0, torsoC0)
	equal(StalkerMotion.isIdentity(model.welds.Torso.C1), false)
	StalkerLimbs.apply({}, StalkerMotion.sample("idle", 0.2, 1), identityCompose)
	StalkerLimbs.reset({}, identityCompose)
end)

test("a limb without a weld is ignored", function()
	local model = fakeStalker("idle")
	model.parts.Chest = fakePart("Chest", nil)
	local limbs = StalkerLimbs.collect(model)
	equal(limbs.Chest, nil)
	equal(StalkerLimbs.count(limbs), 6)
	StalkerLimbs.apply(limbs, StalkerMotion.sample("hit", 0.1, 1), identityCompose)
end)

test("session cleanup resets C1 on despawn and death and then forgets the model", function()
	local session = StalkerSession.new()
	local living = fakeStalker("chase")
	local dying = fakeStalker("death")
	StalkerSession.step(session, { living, dying }, 1, 0.016, identityCompose)
	equal(StalkerSession.count(session), 2)
	equal(StalkerMotion.isIdentity(living.welds.LeftLeg.C1), false)
	local livingC0 = living.welds.Torso.C0
	StalkerSession.step(session, { dying }, 1.1, 0.016, identityCompose)
	equal(StalkerSession.count(session), 1)
	equal(living.welds.Torso.C0, livingC0, "despawn leaves C0")
	equal(StalkerMotion.isIdentity(living.welds.Torso.C1), true, "despawn restores C1")
	StalkerSession.forget(session, dying, identityCompose)
	equal(StalkerSession.count(session), 0)
	equal(StalkerMotion.isIdentity(dying.welds.Head.C1), true, "death cleanup restores C1")
end)

test("session fade uses the wind-up Pose and then writes identity C1", function()
	local session = StalkerSession.new()
	local model = fakeStalker("idle")
	StalkerSession.step(session, { model }, 0, 0.016, identityCompose)
	model:SetAttribute("Pose", "windup")
	StalkerSession.step(session, { model }, 0.02, 0.016, identityCompose)
	model:SetAttribute("Pose", "windup")
	StalkerSession.step(session, { model }, Tuning.Stalker.windupFade + 0.05, 0.016, identityCompose)
	for _, name in LIMBS do
		equal(StalkerMotion.isIdentity(model.welds[name].C1), true, name)
		equal(model.welds[name].C0.owner, "server", name)
	end
end)

test("player state prefers death, then spawn, then hit, then the combat action", function()
	equal(PlayerState.derive({
		alive = false, now = 4, spawnedAt = 0, diedAt = 4, hitAt = 3.9, action = "Basic1", moveSpeed = 16,
	}), "death")
	equal(PlayerState.derive({
		alive = true, now = 0.1, spawnedAt = 0, diedAt = nil, hitAt = nil, action = nil, moveSpeed = 0,
	}), "spawn")
	equal(PlayerState.derive({
		alive = true, now = 2, spawnedAt = 0, diedAt = nil, hitAt = 1.9, action = "Block", moveSpeed = 0,
	}), "hit")
	equal(PlayerState.derive({
		alive = true, now = 3, spawnedAt = 0, diedAt = nil, hitAt = nil, action = "Basic2", moveSpeed = 0,
	}), "attack")
	equal(PlayerState.derive({
		alive = true, now = 3, spawnedAt = 0, diedAt = nil, hitAt = nil, action = "Skill1", moveSpeed = 0,
	}), "attack")
	equal(PlayerState.derive({
		alive = true, now = 3, spawnedAt = 0, diedAt = nil, hitAt = nil, action = "Dodge", moveSpeed = 16,
	}), "dodge")
	equal(PlayerState.derive({
		alive = true, now = 3, spawnedAt = 0, diedAt = nil, hitAt = nil, action = "Block", moveSpeed = 4,
	}), "block")
	equal(PlayerState.derive({
		alive = true, now = 3, spawnedAt = 0, diedAt = nil, hitAt = nil, action = "Parry", moveSpeed = 0,
	}), "parry")
end)

test("player locomotion splits idle, walk and run after timed states expire", function()
	equal(PlayerState.derive({
		alive = true, now = Tuning.Player.spawnSeconds + 0.05, spawnedAt = 0, hitAt = nil, action = nil, moveSpeed = 0,
	}), "idle")
	equal(PlayerState.derive({
		alive = true, now = 5, spawnedAt = 0, hitAt = 5 - Tuning.Player.hitSeconds - 0.05, action = nil, moveSpeed = 6,
	}), "walk")
	equal(PlayerState.derive({
		alive = true, now = 5, spawnedAt = 0, hitAt = nil, action = nil, moveSpeed = Tuning.Player.runSpeed,
	}), "run")
end)

test("player idle, walk, run, dodge, hit, spawn and death all produce motion", function()
	for _, state in { "idle", "walk", "run", "dodge", "hit", "spawn", "death" } do
		local pose, weight = PlayerMotion.sample(state, 0.4, 0.5)
		equal(next(pose) ~= nil, true, state)
		truthy(weight > 0, state .. " weight")
	end
end)

test("player attack, block and parry keep the existing combat pose samples", function()
	for _, pair in { { "attack", "Basic1" }, { "block", "Block" }, { "parry", "Parry" }, { "dodge", "Dodge" } } do
		local combat = CombatPose.sample(pair[2], 0.5)
		local pose = PlayerMotion.sample(pair[1], 0.4, 0.5, pair[2])
		for joint, angles in combat do
			truthy(pose[joint], pair[1] .. " " .. joint)
			near(pose[joint].pitch, angles.pitch, pair[2] .. " pitch")
			near(pose[joint].yaw, angles.yaw, pair[2] .. " yaw")
		end
	end
	local first = CombatPose.sample("Basic1", 0.1)
	local later = CombatPose.sample("Basic1", 0.9)
	equal(first.RightShoulder.yaw < later.RightShoulder.yaw, true, "combat swing direction stays")
end)

test("tuning stays presentation-only and does not copy server combat numbers", function()
	truthy(Tuning.Stalker.windupFade > 0 and Tuning.Stalker.windupFade < 0.55, "fade finishes inside swipe wind-up")
	truthy(Tuning.Player.spawnSeconds > 0)
	truthy(Tuning.Player.hitSeconds > 0)
	truthy(Tuning.Player.runSpeed > Tuning.Player.walkSpeed)
	equal(Tuning.Player.dodgeSeconds, nil, "dodge duration stays in Combat Timing")
end)

if #failures > 0 then
	error(`{#failures} of {count} animation checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Animation checks passed ({count})`)
