--!strict
-- Procedural offsets for the seven greybox Stalker limbs. Angles are degrees.
-- A fully faded wind-up returns identity so the server tell pose stays unchanged.
local Tuning = require("./Tuning")

export type Offset = {
	x: number,
	y: number,
	z: number,
	pitch: number,
	yaw: number,
	roll: number,
}

local LIMBS = table.freeze({ "Torso", "Head", "Chest", "LeftArm", "RightArm", "LeftLeg", "RightLeg" })

local function identity(): Offset
	return { x = 0, y = 0, z = 0, pitch = 0, yaw = 0, roll = 0 }
end

local function isIdentity(offset: Offset): boolean
	return math.abs(offset.x) < 1e-4
		and math.abs(offset.y) < 1e-4
		and math.abs(offset.z) < 1e-4
		and math.abs(offset.pitch) < 1e-4
		and math.abs(offset.yaw) < 1e-4
		and math.abs(offset.roll) < 1e-4
end

local function limbNames(): { string }
	return LIMBS
end

local function tellWeight(pose: string, elapsed: number): number
	if pose ~= "windup" then
		return 1
	end
	local fade = Tuning.Stalker.windupFade
	if fade <= 0 then
		return 0
	end
	return 1 - math.clamp(elapsed / fade, 0, 1)
end

local function scaled(offset: Offset, weight: number): Offset
	return {
		x = offset.x * weight,
		y = offset.y * weight,
		z = offset.z * weight,
		pitch = offset.pitch * weight,
		yaw = offset.yaw * weight,
		roll = offset.roll * weight,
	}
end

local function blank(): { [string]: Offset }
	local offsets: { [string]: Offset } = {}
	for _, name in LIMBS do
		offsets[name] = identity()
	end
	return offsets
end

local function breathe(time: number): { [string]: Offset }
	local wave = math.sin(time * Tuning.Stalker.breathHz * math.pi * 2)
	local offsets = blank()
	offsets.Torso = { x = 0, y = wave * 0.04, z = 0, pitch = wave * Tuning.Stalker.breathPitch, yaw = 0, roll = 0 }
	offsets.Head = { x = 0, y = 0, z = 0, pitch = wave * 1.6, yaw = math.sin(time * 0.7) * Tuning.Stalker.menaceYaw, roll = 0 }
	offsets.Chest = { x = 0, y = wave * 0.03, z = 0, pitch = wave * 1.2, yaw = 0, roll = 0 }
	offsets.LeftArm = { x = 0, y = 0, z = 0, pitch = wave * 2.2, yaw = 0, roll = -2 }
	offsets.RightArm = { x = 0, y = 0, z = 0, pitch = wave * 2.2, yaw = 0, roll = 2 }
	return offsets
end

local function stride(time: number): { [string]: Offset }
	local wave = math.sin(time * Tuning.Stalker.strideHz * math.pi * 2)
	local offsets = breathe(time)
	offsets.LeftLeg = { x = 0, y = 0, z = 0, pitch = wave * Tuning.Stalker.strideSwing, yaw = 0, roll = 0 }
	offsets.RightLeg = { x = 0, y = 0, z = 0, pitch = -wave * Tuning.Stalker.strideSwing, yaw = 0, roll = 0 }
	offsets.LeftArm = { x = 0, y = 0, z = 0, pitch = -wave * Tuning.Stalker.armSwing, yaw = 0, roll = -4 }
	offsets.RightArm = { x = 0, y = 0, z = 0, pitch = wave * Tuning.Stalker.armSwing, yaw = 0, roll = 4 }
	offsets.Torso.yaw = wave * 4
	return offsets
end

local function attack(time: number): { [string]: Offset }
	local swing = math.sin(math.clamp(time, 0, 1) * math.pi)
	local offsets = blank()
	offsets.Torso = { x = 0, y = 0, z = 0, pitch = -8 * swing, yaw = 10 * swing, roll = 0 }
	offsets.Head = { x = 0, y = 0, z = 0, pitch = -4 * swing, yaw = 6 * swing, roll = 0 }
	offsets.LeftArm = { x = 0, y = 0, z = 0, pitch = Tuning.Stalker.attackSwing * swing, yaw = 0, roll = -8 }
	offsets.RightArm = { x = 0, y = 0, z = 0, pitch = Tuning.Stalker.attackSwing * swing, yaw = 0, roll = 8 }
	offsets.LeftLeg = { x = 0, y = 0, z = 0, pitch = 6 * swing, yaw = 0, roll = 0 }
	offsets.RightLeg = { x = 0, y = 0, z = 0, pitch = -4 * swing, yaw = 0, roll = 0 }
	return offsets
end

local function hit(time: number): { [string]: Offset }
	local kick = math.max(0, 1 - time / 0.45)
	local offsets = blank()
	offsets.Torso = { x = 0, y = 0, z = 0, pitch = Tuning.Stalker.hitPitch * kick, yaw = 0, roll = 6 * kick }
	offsets.Head = { x = 0, y = 0, z = 0, pitch = 8 * kick, yaw = -5 * kick, roll = 0 }
	offsets.LeftArm = { x = 0, y = 0, z = 0, pitch = -10 * kick, yaw = 0, roll = -8 * kick }
	offsets.RightArm = { x = 0, y = 0, z = 0, pitch = -10 * kick, yaw = 0, roll = 8 * kick }
	return offsets
end

local function spawn(time: number): { [string]: Offset }
	local rise = math.clamp(time / 0.45, 0, 1)
	local left = 1 - rise
	local offsets = breathe(time)
	offsets.Torso.y = -Tuning.Stalker.spawnDrop * left
	offsets.Torso.pitch = 12 * left
	offsets.Head.pitch = 8 * left
	return offsets
end

local function death(time: number): { [string]: Offset }
	local fall = math.clamp(time / 0.4, 0, 1)
	local offsets = blank()
	offsets.Torso = { x = 0, y = -0.4 * fall, z = 0, pitch = Tuning.Stalker.deathPitch * fall, yaw = 8 * fall, roll = 10 * fall }
	offsets.Head = { x = 0, y = 0, z = 0, pitch = 16 * fall, yaw = 0, roll = 0 }
	offsets.LeftArm = { x = 0, y = 0, z = 0, pitch = 20 * fall, yaw = 0, roll = -12 * fall }
	offsets.RightArm = { x = 0, y = 0, z = 0, pitch = 20 * fall, yaw = 0, roll = 12 * fall }
	offsets.LeftLeg = { x = 0, y = 0, z = 0, pitch = 10 * fall, yaw = 0, roll = -8 * fall }
	offsets.RightLeg = { x = 0, y = 0, z = 0, pitch = 10 * fall, yaw = 0, roll = 8 * fall }
	return offsets
end

local function sample(pose: string, time: number, fadeElapsed: number): { [string]: Offset }
	local offsets: { [string]: Offset }
	if pose == "chase" then
		offsets = stride(time)
	elseif pose == "attack" then
		offsets = attack(time)
	elseif pose == "hit" then
		offsets = hit(time)
	elseif pose == "spawn" then
		offsets = spawn(time)
	elseif pose == "death" then
		offsets = death(time)
	elseif pose == "windup" then
		offsets = breathe(time)
	else
		offsets = breathe(time)
	end
	local weight = tellWeight(pose, fadeElapsed)
	if weight >= 1 then
		return offsets
	end
	local faded = blank()
	for _, name in LIMBS do
		faded[name] = scaled(offsets[name], weight)
	end
	return faded
end

return table.freeze({
	limbNames = limbNames,
	identity = identity,
	isIdentity = isIdentity,
	tellWeight = tellWeight,
	sample = sample,
})
