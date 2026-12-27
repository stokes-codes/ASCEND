--!strict
-- C13: sends a player's current state again when the client lost an update.
-- The payload is never read, so nothing a client sends can reach the answer.
local Players = game:GetService("Players")

-- C13: one answer per player in this many seconds.
local WAIT = 2

-- publishState and publishRun return false when there is nothing to send.
local function bind(
    remote: RemoteEvent,
    publishState: (player: Player) -> boolean,
    publishRun: (player: Player) -> boolean,
    clock: (() -> number)?
): () -> ()
    assert(remote and remote:IsA("RemoteEvent") and remote.Name == "RequestSnapshot", "Invalid RequestSnapshot remote")
    assert(type(publishState) == "function" and type(publishRun) == "function", "Missing snapshot publisher")
    local now = clock or os.clock
    local nextAllowed: { [Player]: number } = {}

    local connection = remote.OnServerEvent:Connect(function(player: Player)
        local time = now()
        if player.Parent ~= Players or time < (nextAllowed[player] or time) then
            return
        end
        nextAllowed[player] = time + WAIT
        local ok, problem = pcall(function()
            -- State first: the client compares a victory with the state it already has.
            if publishState(player) then
                publishRun(player)
            end
        end)
        if not ok then
            warn("[ASCEND] RequestSnapshot failed", problem)
        end
    end)
    local leaving = Players.PlayerRemoving:Connect(function(player)
        nextAllowed[player] = nil
    end)
    return function()
        connection:Disconnect()
        leaving:Disconnect()
        table.clear(nextAllowed)
    end
end

return table.freeze({ bind = bind })
