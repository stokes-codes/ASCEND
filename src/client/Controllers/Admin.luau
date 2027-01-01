--!strict
-- The way to skip floors, for admins only. The server marks who is one and checks it again with every request.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local FloorPanel = require(script.Parent.Parent.UI.FloorPanel)
local Settings = require(script.Parent.Parent.UI.Settings)

-- Unless the player gave this key to an attack.
local KEY = "J"

export type Handle = {
    -- `floor` is the one the player climbs now, nil outside the campaign and while a card or a scene is there.
    refresh: (floor: number?) -> (),
}

local function start(playerGui: Instance): Handle
    local player = Players.LocalPlayer
    local panel: FloorPanel.Handle? = nil
    local current: number? = nil
    local function open()
        local shown, floor = panel, current
        if shown and floor then
            if shown.isOpen() then
                shown.close()
            else
                shown.open(floor + 1)
            end
        end
    end
    UserInputService.InputBegan:Connect(function(input: InputObject, isTaken: boolean)
        if not isTaken and input.KeyCode.Name == KEY and Settings.actionOf(KEY) == nil then
            open()
        end
    end)
    return {
        refresh = function(floor: number?)
            current = if player:GetAttribute("Admin") == true then floor else nil
            if current and not panel then
                panel = FloorPanel.new(playerGui, open, function(target: number)
                    local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
                    local network = ascend and ascend:FindFirstChild("Network")
                    local remote = network and network:FindFirstChild("SkipFloor")
                    if remote and remote:IsA("RemoteEvent") then
                        remote:FireServer({ floor = target })
                    end
                end)
            end
            if panel then
                panel.offer(current ~= nil)
            end
        end,
    }
end

return table.freeze({ start = start })
