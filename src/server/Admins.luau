--!strict
-- Who may skip floors, and what such a request looks like. Pure: the game's owner and the group's are passed in.
-- Joshua, 2027-01-01: "give only admin the ability to skip floors".
local Climb = require("./Tower/Climb")

export type Place = {
    isStudio: boolean,
    -- game.CreatorId: a player, or a group.
    creatorId: number,
    isGroup: boolean,
    -- The UserId of who owns this group. Asks Roblox, so it can fail.
    ownerOf: (groupId: number) -> number,
    extra: { number }?,
}

-- UserIds of further admins. Only Joshua adds somebody here.
local extra: { number } = table.freeze({}) :: any

local function isAdmin(player: any, place: Place): boolean
    if place.isStudio or table.find(place.extra or extra, player.UserId) then
        -- Only whoever builds the game can open it in Studio.
        return true
    elseif place.creatorId <= 0 then
        return false
    elseif not place.isGroup then
        return player.UserId == place.creatorId
    end
    local ran, owner = pcall(place.ownerOf, place.creatorId)
    return ran and owner == player.UserId
end

-- { floor = 12 } and nothing else. Everything comes from the client.
local function parse(payload: any): number?
    if type(payload) ~= "table" then
        return nil
    end
    for key in payload do
        if key ~= "floor" then
            return nil
        end
    end
    local floor = rawget(payload, "floor")
    return if type(floor) == "number" and floor % 1 == 0 and floor >= 1 and floor <= Climb.TOP then floor else nil
end

return table.freeze({ isAdmin = isAdmin, parse = parse, extra = extra })
