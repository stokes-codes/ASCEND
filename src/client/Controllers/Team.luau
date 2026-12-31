--!strict
-- Who climbs together, from what the server writes on the players: RunId, Fallen, Part, Health and MaxHealth.
local HitFeed = require(script.Parent.Parent.Combat.HitFeed)

local Team = {}

-- Everybody else in the same run, in a fixed order.
function Team.mates(): { Player }
    local Players = game:GetService("Players")
    local me = Players.LocalPlayer
    local run = me:GetAttribute("RunId")
    local mates: { Player } = {}
    for _, player in Players:GetPlayers() do
        if run ~= nil and player ~= me and player:GetAttribute("RunId") == run then
            table.insert(mates, player)
        end
    end
    table.sort(mates, function(a: Player, b: Player)
        return a.UserId < b.UserId
    end)
    return mates
end

-- Whether an enemy left together with a fallen teammate. Nobody killed it.
function Team.isGone(enemyId: string): boolean
    for _, mate in Team.mates() do
        local part = mate:GetAttribute("Part")
        if mate:GetAttribute("Fallen") == true and type(part) == "string" and HitFeed.belongs(enemyId, part) then
            return true
        end
    end
    return false
end

return table.freeze(Team)
