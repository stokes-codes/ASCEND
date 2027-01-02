--!strict
-- Disposable Studio preview client: mounts dimensional BastionV2Portals + matched camera switcher.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Effects = script.Parent:WaitForChild("Effects")
local BastionV2Portals = require(Effects:WaitForChild("BastionV2Portals"))

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera
local mobileSafe = false
local reducedMotion = false

local function remountFx()
	local room = Workspace:WaitForChild("BastionV2", 10)
	if room then
		BastionV2Portals.mount(room, Vector3.zero, { mobileSafe = mobileSafe, reducedMotion = reducedMotion })
	end
end

remountFx()

local gui = Instance.new("ScreenGui")
gui.Name = "BastionV2PreviewHUD"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(186, 250)
panel.Position = UDim2.new(1, -200, 0, 14)
panel.BackgroundColor3 = Color3.fromRGB(20, 22, 30)
panel.BackgroundTransparency = 0.14
panel.BorderSizePixel = 0
panel.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = panel
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(109, 74, 224)
stroke.Thickness = 1.5
stroke.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 5)
layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
layout.Parent = panel

local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 8)
pad.Parent = panel

local function addBtn(label: string, onClick: () -> ())
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(166, 28)
	b.BackgroundColor3 = Color3.fromRGB(36, 40, 54)
	b.TextColor3 = Color3.fromRGB(238, 240, 248)
	b.Font = Enum.Font.GothamSemibold
	b.TextSize = 12
	b.Text = label
	b.Parent = panel
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 6)
	bc.Parent = b
	b.Activated:Connect(onClick)
end

local function view(pos: Vector3, target: Vector3)
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(pos, target)
	end
end

addBtn("Walk Mode", function()
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
end)
addBtn("1. Spawn Vista", function()
	view(Vector3.new(0, 7.6, 43.5), Vector3.new(0, 18, -48))
end)
addBtn("2. Gates & Bays", function()
	view(Vector3.new(0, 14, 2), Vector3.new(0, 11.5, -28))
end)
addBtn("3. Forge & Yard", function()
	view(Vector3.new(0, 22, 50), Vector3.new(0, 5.5, 13))
end)
addBtn("4. Overhead Plan", function()
	view(Vector3.new(0, 98, 78), Vector3.new(0, 6, -8))
end)

local toggleEvent = ReplicatedStorage:WaitForChild("BastionV2PreviewOption", 5) :: RemoteEvent?
addBtn("Toggle Mobile Safe", function()
	mobileSafe = not mobileSafe
	if toggleEvent then
		toggleEvent:FireServer("mobileSafe", mobileSafe)
	end
	task.wait(0.2)
	remountFx()
end)
addBtn("Toggle Reduced Motion", function()
	reducedMotion = not reducedMotion
	if toggleEvent then
		toggleEvent:FireServer("reducedMotion", reducedMotion)
	end
	task.wait(0.2)
	remountFx()
end)
