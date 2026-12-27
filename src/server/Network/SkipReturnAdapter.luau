--!strict
-- Tower validates ownership, phase and once-only return against its live run.
local Players = game:GetService("Players")

local function bind(remote: RemoteEvent, skipReturn: (Player, string) -> ())
    assert(remote:IsA("RemoteEvent") and remote.Name == "SkipReturn", "Invalid SkipReturn remote")
    assert(type(skipReturn) == "function", "Missing Tower skip handler")
    local nextAllowed: {[Player]: number} = {}
    local leaving = Players.PlayerRemoving:Connect(function(player)
        nextAllowed[player] = nil
    end)
    local connection = remote.OnServerEvent:Connect(function(player: Player, payload: any, ...)
        if player.Parent ~= Players or select("#", ...) ~= 0 or type(payload) ~= "table" then return end
        local id = rawget(payload, "runId")
        if type(id) ~= "string" or #id ~= 36 then return end
        for key in pairs(payload) do
            if key ~= "runId" then return end
        end
        local now = os.clock()
        if now < (nextAllowed[player] or 0) then return end
        nextAllowed[player] = now + 0.1
        skipReturn(player, id)
    end)
    return function()
        connection:Disconnect()
        leaving:Disconnect()
        table.clear(nextAllowed)
    end
end

return table.freeze({ bind = bind })
