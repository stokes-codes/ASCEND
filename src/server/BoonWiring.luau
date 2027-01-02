--!strict
-- Connects BoonService to the PickBoon RemoteEvent and player attributes.
-- SessionWiring owns the Network folder and publishes it only after start() binds listeners.

local Players = game:GetService("Players")
local Boons = require(game:GetService("ReplicatedStorage").ASCEND.Boons)
local BoonService = require(script.Parent.Boons.BoonService)

-- Per player and second, matching GearWiring.
local REQUESTS = 4

export type Dependencies = {
    network: Folder,
}

local function create(deps: Dependencies)
    assert(not deps.network:FindFirstChild("PickBoon"), "PickBoon already exists")
    local remote = Instance.new("RemoteEvent")
    remote.Name = "PickBoon"
    remote.Parent = deps.network

    local recent: { [Player]: { number } } = {}
    local connection: RBXScriptConnection? = nil
    local leaving: RBXScriptConnection? = nil

    local service = BoonService.new({
        catalog = Boons :: any,
        newSeed = function(): number
            return Random.new():NextInteger(1, 2 ^ 30)
        end,
        onChanged = function(player: Player, snapshot: BoonService.Snapshot)
            if player.Parent ~= Players then
                return
            end
            player:SetAttribute("BoonOffer", if snapshot.offer then Boons.encodeOffer(snapshot.offer) else nil)
            player:SetAttribute("BoonActive", if snapshot.active then Boons.encodeActive(snapshot.active) else nil)
        end,
    })

    local function allowed(player: Player): boolean
        local times = recent[player] or {}
        recent[player] = times
        local now = os.clock()
        while times[1] and times[1] <= now - 1 do
            table.remove(times, 1)
        end
        if #times >= REQUESTS then
            return false
        end
        table.insert(times, now)
        return true
    end

    local function onPick(player: Player, payload: any, ...: any)
        if player.Parent ~= Players or not allowed(player) then
            return
        end
        if select("#", ...) ~= 0 then
            return
        end
        service.Pick(player, payload)
    end

    return {
        service = service,
        component = {
            name = "Boons",
            init = function()
                assert(remote.Parent == deps.network and remote.Name == "PickBoon", "Invalid PickBoon remote")
            end,
            start = function()
                assert(not connection, "Boons already bound")
                connection = remote.OnServerEvent:Connect(onPick)
                leaving = Players.PlayerRemoving:Connect(function(player)
                    recent[player] = nil
                    service.Clear(player)
                end)
            end,
        },
        disconnectNetwork = function()
            if connection then
                connection:Disconnect()
                connection = nil
            end
            if leaving then
                leaving:Disconnect()
                leaving = nil
            end
            table.clear(recent)
        end,
    }
end

return table.freeze({ create = create })
