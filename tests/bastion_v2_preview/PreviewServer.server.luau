--!strict
-- Disposable Studio preview server for Cliffside Bastion V2.2.
-- Never published and never wired into production Bootstrap.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ServerArt = script.Parent:WaitForChild("ServerArt")
local BastionV2Builder = require(ServerArt:WaitForChild("BastionV2Builder"))
local BastionV2Layout = require(ServerArt:WaitForChild("BastionV2Layout"))

local toggleEvent = ReplicatedStorage:FindFirstChild("BastionV2PreviewOption") :: RemoteEvent?
if not toggleEvent then
	local ev = Instance.new("RemoteEvent")
	ev.Name = "BastionV2PreviewOption"
	ev.Parent = ReplicatedStorage
	toggleEvent = ev
end

local mobileSafe = false
local reducedMotion = false

local function rebuild()
	local old = Workspace:FindFirstChild("BastionV2")
	if old then
		old:Destroy()
	end
	BastionV2Builder.applyLighting(Lighting, { mobileSafe = mobileSafe, reducedMotion = reducedMotion })
	BastionV2Builder.build(Vector3.zero, Workspace, { mobileSafe = mobileSafe, reducedMotion = reducedMotion })

	local model = Workspace:FindFirstChild("BastionV2")
	local lights, collidableTower = 0, 0
	if model then
		for _, inst in model:GetDescendants() do
			if inst:IsA("PointLight") then
				lights += 1
			elseif inst:IsA("BasePart") and (inst.Name == "ForsakenTower" or inst.Name == "TowerButtress") and inst.CanCollide then
				collidableTower += 1
			end
		end
	end
	local status = if lights <= BastionV2Layout.budgets.maxLights and collidableTower == 0 then "PASS" else "FAIL"
	print(`[BastionV2 QA] {status} lights={lights}/{BastionV2Layout.budgets.maxLights} collidableTower={collidableTower} mobileSafe={mobileSafe} reducedMotion={reducedMotion}`)
end

rebuild()

if toggleEvent then
	toggleEvent.OnServerEvent:Connect(function(_player, key: any, value: any)
		if key == "mobileSafe" and type(value) == "boolean" then
			mobileSafe = value
			rebuild()
		elseif key == "reducedMotion" and type(value) == "boolean" then
			reducedMotion = value
			rebuild()
		end
	end)
end
