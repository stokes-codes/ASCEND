--!strict
-- Teleports between the places of the game. The rules are in Departure and Arrival.
-- https://create.roblox.com/docs/projects/teleport : only the server sends, a reserved server has an ID of our own making,
-- a refused player gets TeleportInitFailed, and a flooded service wants 15 seconds of rest.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local Departure = require("../Departure")

export type Carry = {
    -- Puts a player's progress where the next place finds it. May yield. False keeps the player here.
    leave: (player: Player) -> boolean,
    -- Takes it out again, before anything else happens to the player there. May yield.
    arrive: (player: Player) -> boolean,
}

local TRIES = 3
local REST, FLOOD_REST = 1, 15

local Travel = {}

-- `isPrivate` reserves a server for this team. `done` gets everybody who could not go.
function Travel.send(team: { Player }, placeId: number, ticket: Departure.Ticket, isPrivate: boolean, carry: Carry, done: (left: { Player }) -> ())
    task.spawn(function()
        local going: { Player } = {}
        local left: { Player } = {}
        for _, player in team do
            local ok, isSaved = pcall(carry.leave, player)
            table.insert(if ok and isSaved then going else left, player)
        end
        if #going == 0 then
            done(left)
            return
        end
        local options = Instance.new("TeleportOptions")
        options:SetTeleportData(ticket :: any)
        if isPrivate then
            options.ReservedServerId = HttpService:GenerateGUID(false)
        end
        local tries: { [Player]: number } = {}
        local failed: RBXScriptConnection
        failed = TeleportService.TeleportInitFailed:Connect(function(player: any, result: Enum.TeleportResult, _message: string, place: number)
            if place ~= placeId or not table.find(going, player) then
                return
            end
            tries[player] = (tries[player] or 0) + 1
            local again = result == Enum.TeleportResult.Flooded or result == Enum.TeleportResult.Failure
            if not again or tries[player] >= TRIES then
                warn(`[ASCEND] A journey failed: {result.Name}`)
                done({ player })
                return
            end
            task.wait(if result == Enum.TeleportResult.Flooded then FLOOD_REST else REST)
            if player.Parent == Players then
                pcall(TeleportService.TeleportAsync, TeleportService, placeId, { player }, options)
            end
        end)
        local ok, problem: any = false, nil
        for try = 1, TRIES do
            ok, problem = pcall(TeleportService.TeleportAsync, TeleportService, placeId, going, options)
            if ok then
                break
            end
            task.wait(REST * try)
        end
        if not ok then
            warn("[ASCEND] A journey failed: " .. tostring(problem))
            for _, player in going do
                table.insert(left, player)
            end
        end
        if #left > 0 then
            done(left)
        end
        -- Failures come in within seconds, or a good minute after a flood.
        task.delay(90, function()
            failed:Disconnect()
        end)
    end)
end

-- What a player brought along. Anything can be in there.
function Travel.ticketOf(player: Player): any
    local ok, data = pcall(player.GetJoinData, player)
    return if ok and type(data) == "table" then (data :: any).TeleportData else nil
end

return table.freeze(Travel)
