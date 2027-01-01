--!strict
-- An admin's jump to another floor. Who is one is decided here, on the server: the attribute only shows the panel.
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Admins = require(script.Parent.Parent.Admins)

local ASK_SECONDS = 0.5

local function bind(remote: RemoteEvent, skipTo: (Player, number) -> ())
    assert(remote:IsA("RemoteEvent") and remote.Name == "SkipFloor", "Invalid SkipFloor remote")
    assert(type(skipTo) == "function", "Missing Tower floor handler")
    local place: Admins.Place = {
        isStudio = RunService:IsStudio(), creatorId = game.CreatorId, isGroup = game.CreatorType == Enum.CreatorType.Group,
        ownerOf = function(groupId: number): number
            return GroupService:GetGroupInfoAsync(groupId).Owner.Id
        end,
    }
    local admins: { [Player]: boolean } = {}
    local nextAllowed: { [Player]: number } = {}
    local function join(player: Player)
        if Admins.isAdmin(player, place) and player.Parent == Players then
            admins[player] = true
            player:SetAttribute("Admin", true)
        end
    end
    local joined = Players.PlayerAdded:Connect(join)
    local leaving = Players.PlayerRemoving:Connect(function(player: Player)
        admins[player], nextAllowed[player] = nil, nil
    end)
    for _, player in Players:GetPlayers() do
        task.spawn(join, player)
    end
    local connection = remote.OnServerEvent:Connect(function(player: Player, payload: any, ...: any)
        if not admins[player] or player.Parent ~= Players or select("#", ...) ~= 0 then return end
        local now = os.clock()
        if now < (nextAllowed[player] or 0) then return end
        nextAllowed[player] = now + ASK_SECONDS
        local floor = Admins.parse(payload)
        if floor then
            skipTo(player, floor)
        end
    end)
    return function()
        connection:Disconnect()
        joined:Disconnect()
        leaving:Disconnect()
        table.clear(admins)
        table.clear(nextAllowed)
    end
end

return table.freeze({ bind = bind })
