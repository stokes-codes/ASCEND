--!strict
-- The answer after Floor 100. Tower takes it only from the owner of a run that is waiting for one, and only once.
local Players = game:GetService("Players")

local function bind(remote: RemoteEvent, chooseEnding: (Player, string, string) -> ())
    assert(remote:IsA("RemoteEvent") and remote.Name == "ChooseEnding", "Invalid ChooseEnding remote")
    assert(type(chooseEnding) == "function", "Missing Tower ending handler")
    local nextAllowed: {[Player]: number} = {}
    local leaving = Players.PlayerRemoving:Connect(function(player)
        nextAllowed[player] = nil
    end)
    local connection = remote.OnServerEvent:Connect(function(player: Player, payload: any, ...)
        if player.Parent ~= Players or select("#", ...) ~= 0 or type(payload) ~= "table" then return end
        local id, choice = rawget(payload, "runId"), rawget(payload, "choice")
        if type(id) ~= "string" or #id ~= 36 or (choice ~= "Home" and choice ~= "Stay") then return end
        for key in pairs(payload) do
            if key ~= "runId" and key ~= "choice" then return end
        end
        local now = os.clock()
        if now < (nextAllowed[player] or 0) then return end
        nextAllowed[player] = now + 0.1
        chooseEnding(player, id, choice)
    end)
    return function()
        connection:Disconnect()
        leaving:Disconnect()
        table.clear(nextAllowed)
    end
end

return table.freeze({ bind = bind })
