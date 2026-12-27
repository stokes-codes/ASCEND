--!strict
-- Register last, after Tower has assigned Sanctuary and Combat owns cleanup.
local Players = game:GetService("Players")
local Services = require(script.Parent.ServiceTypes)

local function create(combat: Services.CombatService)
    local joined: {[Player]: boolean} = {}
    local started = false
    local function join(player: Player)
        if player.Parent ~= Players or joined[player] then return end
        joined[player] = true
        combat.SpawnPlayer(player)
    end
    local function start()
        assert(not started and not Players.CharacterAutoLoads, "Invalid C22 startup")
        started = true
        Players.PlayerRemoving:Connect(function(player)
            joined[player] = nil
        end)
        Players.PlayerAdded:Connect(join)
        for _, player in Players:GetPlayers() do
            join(player)
        end
    end
    return {
        name = "PlayerSpawn",
        init = function()
            assert(not Players.CharacterAutoLoads and type(combat.SpawnPlayer) == "function",
                "C22 requires manual character loading and CombatService")
        end,
        start = start,
    }
end

return table.freeze({ create = create })
