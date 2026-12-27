--!strict
-- Client-only Floor 1 motion. Started from CombatController so Bootstrap and Slice0UI stay unchanged.
-- Player joints use Motor6D.Transform. Stalker limbs use Weld.C1 and never write Weld.C0.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local PlayerMotion = require(script.Parent.Parent.Animation.PlayerMotion)
local PlayerState = require(script.Parent.Parent.Animation.PlayerState)
local StalkerSession = require(script.Parent.Parent.Animation.StalkerSession)

export type Animator = {
	start: () -> (),
	step: (dt: number, view: View) -> (),
	hit: () -> (),
}

export type View = {
	action: string?,
	actionProgress: number?,
	fighting: boolean,
}

local LOCOMOTION_JOINTS: { [string]: boolean } = {
	Waist = true,
	Neck = true,
	LeftShoulder = true,
	RightShoulder = true,
	LeftHip = true,
	RightHip = true,
	LeftKnee = true,
	RightKnee = true,
}

local function compose(offset: any): CFrame
	return CFrame.new(offset.x, offset.y, offset.z)
		* CFrame.Angles(math.rad(offset.pitch), math.rad(offset.yaw), math.rad(offset.roll))
end

local function new(): Animator
	local session = StalkerSession.new()
	local spawnedAt: number? = nil
	local diedAt: number? = nil
	local hitAt: number? = nil
	local lastCharacter: Model? = nil
	local started = false

	local function livingModels(): { Model }
		local models: { Model } = {}
		local folder = Workspace:FindFirstChild("Enemies")
		if not folder then
			return models
		end
		for _, child in folder:GetChildren() do
			if child:IsA("Model") then
				table.insert(models, child)
			end
		end
		return models
	end

	local COMBAT_JOINTS: { [string]: boolean } = {
		Waist = true,
		LeftShoulder = true,
		RightShoulder = true,
	}

	local function applyPlayer(character: Model, state: string, time: number, progress: number, action: string?, hipsOnly: boolean)
		local pose = PlayerMotion.sample(state, time, progress, action)
		for _, joint in character:GetDescendants() do
			if joint:IsA("Motor6D") and LOCOMOTION_JOINTS[joint.Name] and not (hipsOnly and COMBAT_JOINTS[joint.Name]) then
				local target = pose[joint.Name]
				if target then
					local rotation = CFrame.Angles(0, math.rad(target.yaw), math.rad(target.roll))
						* CFrame.Angles(math.rad(target.pitch), 0, 0)
					joint.Transform = joint.Transform:Lerp(rotation, 0.65)
				end
			end
		end
	end

	local function start()
		started = true
	end

	local function hit()
		hitAt = os.clock()
	end

	local function step(dt: number, view: View)
		if not started then
			return
		end
		local now = os.clock()
		StalkerSession.step(session, livingModels(), now, dt, compose)

		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character ~= lastCharacter then
			lastCharacter = character
			spawnedAt = if character then now else nil
			diedAt = nil
		end
		if not character or not humanoid then
			return
		end
		if humanoid.Health <= 0 then
			diedAt = diedAt or now
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		local speed = 0
		if root and root:IsA("BasePart") then
			local velocity = root.AssemblyLinearVelocity
			speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
		end
		local state = PlayerState.derive({
			alive = humanoid.Health > 0,
			now = now,
			spawnedAt = spawnedAt,
			diedAt = diedAt,
			hitAt = hitAt,
			action = view.action,
			moveSpeed = speed,
		})
		local elapsed = if state == "spawn"
			then now - (spawnedAt or now)
			elseif state == "hit" then now - (hitAt or now)
			elseif state == "death" then now - (diedAt or now)
			else now
		-- CombatController still draws attack, block, parry and dodge shoulders with CombatPose.
		-- Extra hip motion is added only on joints CombatPose does not name.
		if state == "attack" or state == "block" or state == "parry" or state == "dodge" then
			applyPlayer(character, state, elapsed, view.actionProgress or 0, view.action, true)
			return
		end
		applyPlayer(character, state, elapsed, view.actionProgress or 0, view.action, false)
	end

	return {
		start = start,
		step = step,
		hit = hit,
	}
end

return table.freeze({ new = new })
