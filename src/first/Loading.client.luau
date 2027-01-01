--!strict
-- Runs before the rest of the game is downloaded. Puts up the loading screen in place of Roblox's own, and takes it away
-- once the player stands in a lit room.
for _, name in { "LoadingLook", "LoadingTower", "LoadingScreen" } do
    script.Parent:WaitForChild(name)
end
local Look = require(script.Parent.LoadingLook)
local Screen = require(script.Parent.LoadingScreen)

local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local screen = Screen.new(player:WaitForChild("PlayerGui"), game:GetService("GuiService").ReducedMotionEnabled)
local state: Look.State = { now = 0 }
local WHOLE = Look.lift(0)
screen.step(state, WHOLE)
game:GetService("ReplicatedFirst"):RemoveDefaultLoadingScreen()

local began = os.clock()
while not Look.isOver(state) do
    RunService.RenderStepped:Wait()
    state.now = os.clock() - began
    state.loadedAt = state.loadedAt or (if game:IsLoaded() then state.now else nil)
    local character = player.Character
    state.bodyAt = state.bodyAt or (if character and character:FindFirstChild("HumanoidRootPart") then state.now else nil)
    screen.step(state, WHOLE)
end
local lifts = os.clock()
while os.clock() < lifts + Look.LIFT_SECONDS do
    RunService.RenderStepped:Wait()
    state.now = os.clock() - began
    screen.step(state, Look.lift(os.clock() - lifts))
end
screen.close()
