--!strict
-- Connects PrologueService to the SkipPrologue RemoteEvent and player attributes.
-- SessionWiring owns the Network folder and publishes it only after start() binds listeners.

local Players = game:GetService("Players")
local PrologueService = require(script.Parent.Prologue.PrologueService)

-- Per player and second, matching GearWiring / BoonWiring.
local REQUESTS = 4

export type Dependencies = {
    network: Folder,
    hasPower: (player: Player) -> boolean,
    onGraduate: (player: Player) -> (),
    tutorialFloors: number?,
}

local function create(deps: Dependencies)
    assert(not deps.network:FindFirstChild("SkipPrologue"), "SkipPrologue already exists")
    local remote = Instance.new("RemoteEvent")
    remote.Name = "SkipPrologue"
    remote.Parent = deps.network

    local tutorialFloors = deps.tutorialFloors or PrologueService.DEFAULT_TUTORIAL_FLOORS
    local recent: { [Player]: { number } } = {}
    local connection: RBXScriptConnection? = nil
    local leaving: RBXScriptConnection? = nil

    local service = PrologueService.new({
        tutorialFloors = tutorialFloors,
        onChanged = function(player: Player, stage: PrologueService.Stage, completed: boolean)
            if player.Parent ~= Players then
                return
            end
            if stage == "Done" then
                player:SetAttribute("PrologueStage", nil)
                player:SetAttribute("PrologueFloors", nil)
            else
                player:SetAttribute("PrologueStage", stage)
                player:SetAttribute("PrologueFloors", tutorialFloors)
            end
            player:SetAttribute("PrologueDone", if completed then true else nil)
        end,
        onGraduate = function(player: Player)
            if player.Parent == Players then
                deps.onGraduate(player)
            end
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

    local function onSkip(player: Player, payload: any, ...: any)
        if player.Parent ~= Players or not allowed(player) then
            return
        end
        if select("#", ...) ~= 0 then
            return
        end
        service.Skip(player, deps.hasPower(player), payload)
    end

    return {
        service = service,
        tutorialFloors = tutorialFloors,
        component = {
            name = "Prologue",
            init = function()
                assert(remote.Parent == deps.network and remote.Name == "SkipPrologue", "Invalid SkipPrologue remote")
            end,
            start = function()
                assert(not connection, "Prologue already bound")
                connection = remote.OnServerEvent:Connect(onSkip)
                leaving = Players.PlayerRemoving:Connect(function(player)
                    recent[player] = nil
                    service.CleanupPlayer(player)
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
