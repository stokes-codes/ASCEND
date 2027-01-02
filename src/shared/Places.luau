--!strict
-- The places of the game on Roblox: the lobby, where a way to play is picked, the tower and the Limitless arena. The same
-- files are published to all three, and the ID of a place says what it is. Joshua makes the places; until all three IDs are
-- here, one place is everything.
export type Role = "Lobby" | "Tower" | "Limitless" | "Whole"
export type Ids = { Lobby: number, Tower: number, Limitless: number }

local ids: Ids = { Lobby = 0, Tower = 0, Limitless = 0 }

local function isSplit(list: Ids?): boolean
    local all = list or ids
    return all.Lobby > 0 and all.Tower > 0 and all.Limitless > 0
        and all.Lobby ~= all.Tower and all.Lobby ~= all.Limitless and all.Tower ~= all.Limitless
end

-- What the place with this ID is. A file that is not published is everything, so it can be played alone.
local function roleOf(placeId: number, list: Ids?): Role
    local all = list or ids
    if not isSplit(all) then
        return "Whole"
    end
    return if placeId == all.Lobby then "Lobby" elseif placeId == all.Tower then "Tower" elseif placeId == all.Limitless then "Limitless" else "Whole"
end

-- Validates a teleport destination before calling TeleportService. Never falls back to another mode.
local function validateDestination(destination: any, list: Ids?): (number?, ("InvalidDestination" | "UnconfiguredPlaceId")?)
    if destination ~= "Lobby" and destination ~= "Tower" and destination ~= "Limitless" then
        return nil, "InvalidDestination"
    end
    local all = list or ids
    if not isSplit(all) then
        return nil, "UnconfiguredPlaceId"
    end
    local id = (all :: any)[destination]
    if type(id) ~= "number" or id <= 0 or id % 1 ~= 0 then
        return nil, "UnconfiguredPlaceId"
    end
    return id, nil
end

return table.freeze({ ids = table.freeze(ids), isSplit = isSplit, roleOf = roleOf, validateDestination = validateDestination })
