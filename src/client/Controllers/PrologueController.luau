--!strict
-- Shows the Pre-Lobby Prologue banner and optional Skip Tutorial button strictly AFTER the player
-- has rolled their power (PrologueStage == "Tutorial"). Sends SkipPrologue with a short debounce.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PrologueBanner = require(script.Parent.Parent.UI.PrologueBanner)

export type Handle = {
    refresh: (floor: number) -> (),
}

local DEBOUNCE_SECONDS = 1.5

local function start(playerGui: Instance): Handle
    local player = Players.LocalPlayer
    local lastSkipAt = 0
    local lastFloor = 0
    local transitioning = false

    local function fireSkipRemote()
        local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
        local network = ascend and ascend:FindFirstChild("Network")
        local remote = network and network:FindFirstChild("SkipPrologue")
        if remote and remote:IsA("RemoteEvent") then
            remote:FireServer({})
        end
    end

    local banner: PrologueBanner.Handle
    local function refresh(floor: number)
        lastFloor = floor
        local stage = player:GetAttribute("PrologueStage")
        local camera = Workspace.CurrentCamera
        local inCutscene = camera ~= nil and camera.CameraType == Enum.CameraType.Scriptable
        if transitioning or stage ~= "Tutorial" or inCutscene then
            banner.hide()
            return
        end
        local total = tonumber(player:GetAttribute("PrologueFloors")) or 2
        local text = if floor >= 1
            then `PROLOGUE  ·  FLOOR {floor} OF {total}`
            else "PROLOGUE  ·  WALK THROUGH THE GATE TO START TRAINING"
        banner.show(text, true)
    end

    local function sendSkip()
        local now = os.clock()
        if transitioning or now - lastSkipAt < DEBOUNCE_SECONDS then
            return
        end
        transitioning = true
        lastSkipAt = now
        banner.hide()
        banner.playTransition(fireSkipRemote, function()
            transitioning = false
            refresh(lastFloor)
        end)
    end

    banner = PrologueBanner.new(playerGui, sendSkip)

    player:GetAttributeChangedSignal("PrologueStage"):Connect(function()
        refresh(lastFloor)
    end)

    return {
        refresh = refresh,
    }
end

return table.freeze({ start = start })
