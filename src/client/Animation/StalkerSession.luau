--!strict
-- Tracks live Stalker models, applies client C1 motion and restores C1 on despawn or death cleanup.
local PoseRead = require("./PoseRead")
local StalkerLimbs = require("./StalkerLimbs")
local StalkerMotion = require("./StalkerMotion")

type Track = {
	limbs: { [string]: StalkerLimbs.Limb },
	pose: string,
	startedAt: number,
}

export type Session = {
	tracked: { [any]: Track },
}

local function new(): Session
	return { tracked = {} }
end

local function count(session: Session): number
	local total = 0
	for _ in session.tracked do
		total += 1
	end
	return total
end

local function readPose(model: any): string
	if model and type(model.GetAttribute) == "function" then
		local getAttribute = model.GetAttribute :: (any, string) -> any
		return PoseRead.read(getAttribute(model, "Pose"))
	end
	return "idle"
end

local function forget(session: Session, model: any, compose: StalkerLimbs.Compose)
	local track = session.tracked[model]
	if not track then
		return
	end
	StalkerLimbs.reset(track.limbs, compose)
	session.tracked[model] = nil
end

local function step(session: Session, models: { any }, now: number, _dt: number, compose: StalkerLimbs.Compose)
	local seen: { [any]: boolean } = {}
	for _, model in models do
		if model then
			seen[model] = true
			local pose = readPose(model)
			local track = session.tracked[model]
			if not track then
				track = { limbs = StalkerLimbs.collect(model), pose = pose, startedAt = now }
				session.tracked[model] = track
			elseif track.pose ~= pose then
				track.pose = pose
				track.startedAt = now
				track.limbs = StalkerLimbs.collect(model)
			else
				track.limbs = StalkerLimbs.collect(model)
			end
			local elapsed = math.max(0, now - track.startedAt)
			local fadeElapsed = if pose == "windup" then elapsed else 0
			local sampleTime = if pose == "idle" or pose == "chase" or pose == "windup" then now else elapsed
			local offsets = StalkerMotion.sample(pose, sampleTime, fadeElapsed)
			StalkerLimbs.apply(track.limbs, offsets, compose)
		end
	end
	local gone: { any } = {}
	for model in session.tracked do
		if not seen[model] then
			table.insert(gone, model)
		end
	end
	for _, model in gone do
		forget(session, model, compose)
	end
end

return table.freeze({
	new = new,
	count = count,
	step = step,
	forget = forget,
})
