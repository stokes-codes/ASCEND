--!strict
-- Floor 1 player procedural motion. Combat swings stay on CombatPose so timing and
-- feel stay the same; this module adds idle, stride, hit, spawn, death and follow-through.
local CombatPose = require("../Effects/CombatPose")
local Tuning = require("./Tuning")

export type Joint = { pitch: number, yaw: number, roll: number }
export type Pose = { [string]: Joint }

local ACTION_POSE: { [string]: string } = {
	attack = "Basic1",
	block = "Block",
	parry = "Parry",
	dodge = "Dodge",
}

local function joint(pitch: number, yaw: number, roll: number?): Joint
	return { pitch = pitch, yaw = yaw, roll = roll or 0 }
end

local function copyCombat(name: string, progress: number): Pose
	local sampled = CombatPose.sample(name, progress)
	local pose: Pose = {}
	for jointName, angles in sampled do
		pose[jointName] = joint(angles.pitch, angles.yaw, 0)
	end
	return pose
end

local function idle(time: number): Pose
	local wave = math.sin(time * Tuning.Player.breathHz * math.pi * 2)
	return {
		Waist = joint(wave * Tuning.Player.breathPitch, 0),
		Neck = joint(wave * 1.4, 0),
		LeftShoulder = joint(4 + wave * 1.5, 6),
		RightShoulder = joint(4 + wave * 1.5, -6),
	}
end

local function stride(time: number, running: boolean): Pose
	local hz = if running then Tuning.Player.runStrideHz else Tuning.Player.strideHz
	local wave = math.sin(time * hz * math.pi * 2)
	local swing = Tuning.Player.strideSwing * (if running then 1.25 else 1)
	local pose = idle(time)
	pose.LeftHip = joint(wave * swing, 0)
	pose.RightHip = joint(-wave * swing, 0)
	pose.LeftKnee = joint(math.max(0, -wave) * 12, 0)
	pose.RightKnee = joint(math.max(0, wave) * 12, 0)
	pose.LeftShoulder = joint(-wave * Tuning.Player.armSwing, 8)
	pose.RightShoulder = joint(wave * Tuning.Player.armSwing, -8)
	pose.Waist = joint(if running then -6 else -2, wave * 4)
	return pose
end

local function dodge(_time: number, progress: number): Pose
	local pose = copyCombat("Dodge", progress)
	local follow = math.max(0, 1 - progress) * Tuning.Player.dodgeLean
	-- Keep CombatPose shoulders and waist unchanged so dodge feel stays the same.
	pose.LeftHip = joint(10 + follow, 0)
	pose.RightHip = joint(-6, 0)
	return pose
end

local function hit(time: number): Pose
	local kick = math.max(0, 1 - time / Tuning.Player.hitSeconds)
	return {
		Waist = joint(Tuning.Player.hitPitch * kick, 8 * kick),
		Neck = joint(6 * kick, -4 * kick),
		LeftShoulder = joint(-8 * kick, 10),
		RightShoulder = joint(-8 * kick, -10),
	}
end

local function spawn(time: number): Pose
	local left = 1 - math.clamp(time / Tuning.Player.spawnSeconds, 0, 1)
	return {
		Waist = joint(Tuning.Player.spawnDrop * left, 0),
		Neck = joint(4 * left, 0),
		LeftHip = joint(8 * left, 0),
		RightHip = joint(8 * left, 0),
	}
end

local function death(time: number): Pose
	local fall = math.clamp(time / Tuning.Player.deathSeconds, 0, 1)
	return {
		Waist = joint(Tuning.Player.deathPitch * fall, 6 * fall),
		Neck = joint(10 * fall, 0),
		LeftShoulder = joint(16 * fall, 12),
		RightShoulder = joint(16 * fall, -12),
		LeftHip = joint(12 * fall, 0),
		RightHip = joint(12 * fall, 0),
	}
end

local function sample(state: string, time: number, progress: number, actionName: string?): (Pose, number)
	if state == "attack" or state == "block" or state == "parry" then
		local poseName = actionName or ACTION_POSE[state]
		local combat, weight = CombatPose.sample(poseName, progress)
		local pose: Pose = {}
		for jointName, angles in combat do
			pose[jointName] = joint(angles.pitch, angles.yaw, 0)
		end
		-- Extra stance only on joints CombatPose does not drive.
		pose.LeftHip = joint(if state == "block" then 8 else 4, 0)
		pose.RightHip = joint(if state == "block" then 8 else -4, 0)
		return pose, weight
	end
	if state == "dodge" then
		return dodge(time, progress), 1
	end
	if state == "walk" then
		return stride(time, false), 1
	end
	if state == "run" then
		return stride(time, true), 1
	end
	if state == "hit" then
		return hit(time), 1
	end
	if state == "spawn" then
		return spawn(time), 1
	end
	if state == "death" then
		return death(time), 1
	end
	return idle(time), 1
end

return table.freeze({ sample = sample })
