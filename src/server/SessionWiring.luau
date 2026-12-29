--!strict
-- Staged C23 composition. Bootstrap remains responsible for the activation decision.
local Players = game:GetService("Players")
local root = game:GetService("ReplicatedStorage").ASCEND
local TowerWiring = require(script.Parent.TowerWiring)
local StarterPower = require(script.Parent.Powers.StarterPower)
local SessionRequestAdapter = require(script.Parent.Network.SessionRequestAdapter)
local SnapshotRequestAdapter = require(script.Parent.Network.SnapshotRequestAdapter)
local Services = require(script.Parent.ServiceTypes)

type Dependencies = {
    data: Services.DataService,
    progression: Services.ProgressionService,
    -- Only the durable B01 adapter may occupy the commit slot. Memory fixtures are Studio-only.
    commitEncounterRewards: ((Player, string, number, number) -> Services.Result)?,
    grantEncounterRewards: ((Player, string, number, number) -> Services.Result)?,
}

local function create(deps: Dependencies)
    assert(not root:FindFirstChild("Network"), "ASCEND.Network already exists")
    local network = Instance.new("Folder")
    network.Name = "Network"
    local function event(name: string): RemoteEvent
        local remote = Instance.new("RemoteEvent")
        remote.Name = name
        remote.Parent = network
        return remote
    end

    local power = StarterPower.new()
    local stack = TowerWiring.create({
        data = deps.data, progression = deps.progression, getPower = power.GetPower,
        commitEncounterRewards = deps.commitEncounterRewards,
        grantEncounterRewards = deps.grantEncounterRewards,
        CombatAction = event("CombatAction"), CombatTell = event("CombatTell"),
        StateChanged = event("StateChanged"), ActionRejected = event("ActionRejected"),
        RunChanged = event("RunChanged"), SkipReturn = event("SkipReturn"),
    })
    local requests = {
        ChoosePower = event("ChoosePower"), StartRun = event("StartRun"),
        RequestRejected = event("RequestRejected"), power = power,
        startRun = stack.tower.BeginRun, publish = stack.combat.publish,
    }
    local requestSnapshot = event("RequestSnapshot")

    local disconnect: (() -> ())? = nil
    local disconnectSnapshots: (() -> ())? = nil
    local joined: RBXScriptConnection? = nil
    local components = table.clone(stack.components)
    table.insert(components, {
        name = "SessionRequests",
        init = function()
            assert(not root:FindFirstChild("Network"), "ASCEND.Network already exists")
        end,
        start = function()
            assert(not disconnect and not root:FindFirstChild("Network"), "Session already bound")
            disconnect = SessionRequestAdapter.bind(requests)
            disconnectSnapshots = SnapshotRequestAdapter.bind(requestSnapshot, stack.combat.publish, stack.publishRun)
            -- Publish the folder only after all handlers are listening.
            network.Parent = root
            joined = Players.PlayerAdded:Connect(function(player)
                -- Let PlayerSpawn register combat state first.
                task.defer(stack.combat.publish, player)
            end)
            for _, player in Players:GetPlayers() do
                stack.combat.publish(player)
            end
        end,
    })

    return {
        components = components,
        -- B01 binds this server-only callback before joining any reward session.
        publishProfile = stack.combat.publish,
        disconnectNetwork = function()
            if joined then joined:Disconnect() end
            if disconnect then disconnect() end
            if disconnectSnapshots then disconnectSnapshots() end
            stack.disconnectNetwork()
        end,
    }
end

return table.freeze({create = create})
