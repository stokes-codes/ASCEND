--!strict
-- One presentation attribute for the client animator. Server poses, tells and hits stay unchanged.
export type Pose = "spawn" | "idle" | "chase" | "windup" | "attack" | "hit" | "death"

local FROM_POSE_ID: { [string]: Pose } = {
	Idle = "idle",
	StalkerSwipe = "windup",
	StalkerLunge = "windup",
	StalkerRecover = "attack",
	Stagger = "hit",
}

local FROM_EVENT: { [string]: Pose } = {
	spawn = "spawn",
	chase = "chase",
	halt = "idle",
	lunge = "attack",
	death = "death",
	remove = "death",
}

local KNOWN: { [string]: boolean } = {
	spawn = true,
	idle = true,
	chase = true,
	windup = true,
	attack = true,
	hit = true,
	death = true,
}

local function fromPoseId(poseId: string): Pose
	return FROM_POSE_ID[poseId] or "idle"
end

local function fromEvent(event: string): Pose
	return FROM_EVENT[event] or "idle"
end

local function read(value: any): Pose
	if type(value) == "string" and KNOWN[value] then
		return value :: Pose
	end
	return "idle"
end

return table.freeze({
	fromPoseId = fromPoseId,
	fromEvent = fromEvent,
	read = read,
})
