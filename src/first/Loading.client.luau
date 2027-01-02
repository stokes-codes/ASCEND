--!strict
-- Runs before the rest of the game is downloaded. Puts up the loading screen in place of Roblox's own, and takes it away
-- once the player stands in a lit room.
for _, name in { "LoadingLook", "LoadingTower", "LoadingScreen" } do
    script.Parent:WaitForChild(name)
end
local Look = require(script.Parent.LoadingLook)
local Screen = require(script.Parent.LoadingScreen)

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local player = game:GetService("Players").LocalPlayer
local state: Look.State = { now = 0, assetsReady = false, skipped = false }
local screen = Screen.new(player:WaitForChild("PlayerGui"), game:GetService("GuiService").ReducedMotionEnabled, function()
    if Look.canSkip(state) then
        state.skipped = true
    end
end)
local WHOLE = Look.lift(0)
player:SetAttribute("LoadingCurtain", true)
screen.step(state, WHOLE)
game:GetService("ReplicatedFirst"):RemoveDefaultLoadingScreen()

local preloadStarted, preloadDone = false, false
local began = os.clock()
while not Look.isOver(state) do
    RunService.RenderStepped:Wait()
    state.now = os.clock() - began
    state.loadedAt = state.loadedAt or (if game:IsLoaded() then state.now else nil)
    local character = player.Character
    state.bodyAt = state.bodyAt or (if character and character:FindFirstChild("HumanoidRootPart") then state.now else nil)
    if state.loadedAt ~= nil and state.bodyAt ~= nil and not preloadStarted then
        preloadStarted = true
        task.spawn(function()
            pcall(ContentProvider.PreloadAsync, ContentProvider, { Workspace, ReplicatedStorage })
            local body = player.Character
            if body then
                pcall(ContentProvider.PreloadAsync, ContentProvider, { body })
            end
            preloadDone = true
        end)
    end
    state.assetsReady = preloadDone
        and state.loadedAt ~= nil
        and state.bodyAt ~= nil
        and ContentProvider.RequestQueueSize == 0
        and player:GetAttribute("ClientReady") == true
    screen.step(state, WHOLE)
end
local liftDuration = Look.liftDuration(state.skipped)
local lifts = os.clock()
while os.clock() < lifts + liftDuration do
    RunService.RenderStepped:Wait()
    state.now = os.clock() - began
    screen.step(state, Look.lift(os.clock() - lifts, liftDuration))
end
screen.close()
player:SetAttribute("LoadingCurtain", nil)
