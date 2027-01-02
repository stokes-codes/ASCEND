--!strict
-- After Floor 100 the run waits in "Conquest". Asks the question, sends the answer, and plays the closing scene once the
-- server has taken it. The server says so with the player's "Ending" and "Endings".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EndingStage = require(script.Parent.Parent.Effects.EndingStage)
local Farewell = require(script.Parent.Parent.Effects.Farewell)
local EndingPrompt = require(script.Parent.Parent.UI.EndingPrompt)

local REMOTE_TIMEOUT = 10

local function new(playEnding: (choice: string) -> ())
    local prompt: EndingPrompt.Handle? = nil
    local asked: string? = nil

    local function onRun(update: any)
        if type(update) ~= "table" or not prompt then
            return
        elseif update.phase ~= "Conquest" or type(update.runId) ~= "string" then
            asked = nil
            prompt.hide()
        elseif asked ~= update.runId then
            local runId: string = update.runId
            asked = runId
            -- While the last farewell plays and the player decides.
            task.spawn(EndingStage.load)
            local function ask()
                -- Somebody can leave while the last farewell still plays.
                if prompt and asked == runId then
                    prompt.show(function(choice: string)
                        local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
                        local network = ascend and ascend:FindFirstChild("Network")
                        local remote = network and network:FindFirstChild("ChooseEnding")
                        if remote and remote:IsA("RemoteEvent") then
                            remote:FireServer({ runId = runId, choice = choice })
                        end
                    end)
                end
            end
            if type(update.encounterId) == "string" then
                Farewell.shared.after(update.encounterId, ask)
            else
                ask()
            end
        end
    end

    return {
        init = function() end,
        start = function()
            local player = Players.LocalPlayer
            prompt = EndingPrompt.new(player:WaitForChild("PlayerGui"))
            player:GetAttributeChangedSignal("Endings"):Connect(function()
                local choice = player:GetAttribute("Ending")
                asked = nil
                if prompt then
                    prompt.hide()
                end
                if choice == "Home" or choice == "Stay" then
                    playEnding(choice)
                end
            end)
            task.spawn(function()
                while true do
                    local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
                    local network = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
                    local event = network and network:WaitForChild("RunChanged", REMOTE_TIMEOUT)
                    if event and event:IsA("RemoteEvent") then
                        event.OnClientEvent:Connect(onRun)
                        return
                    end
                    task.wait(5)
                end
            end)
        end,
    }
end

return table.freeze({ new = new })
