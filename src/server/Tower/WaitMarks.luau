--!strict
-- Writes on a player what they wait for, for every screen: the row with the buttons and the signs over the spots of the lobby.
local Gathering = require("./Gathering")

local function write(player: any, waiting: Gathering.Waiting?)
    player:SetAttribute("WaitMode", if waiting then waiting.mode else nil)
    player:SetAttribute("WaitCount", if waiting then waiting.count else nil)
    player:SetAttribute("WaitSize", if waiting then waiting.size else nil)
    -- UserIds. Arrival counts a team that is complete already and names no owner.
    player:SetAttribute("WaitOwner", if waiting and waiting.owner then waiting.owner.UserId else nil)
    player:SetAttribute("WaitLocked", if waiting and waiting.isLocked then true else nil)
    player:SetAttribute("WaitDoor", if waiting then waiting.door else nil)
    player:SetAttribute("WaitAsks", if waiting and waiting.asks then waiting.asks.UserId else nil)
end

return table.freeze({ write = write })
