--!strict
-- Joins the places of the game: the lobby sends teams away, the tower and the arena take them in and send them back.
-- With one place for everything, or without a way to carry progress, there is nothing here and all of it stays in one place.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local root = game:GetService("ReplicatedStorage").ASCEND
local Arrival = require(script.Parent.Places.Arrival)
local Departure = require(script.Parent.Places.Departure)
local Travel = require(script.Parent.Places.Roblox.Travel)
local Modes = require(root.Modes)
local Places = require(root.Places)
local Services = require(script.Parent.ServiceTypes)

export type Dependencies = {
    network: Folder,
    -- Who may play: a profile and a power are there.
    isReady: (player: Player) -> boolean,
    begin: (player: Player, modeId: any) -> Services.Result,
    isInRun: (player: Player) -> boolean,
    -- Until progress is saved there is none, and the places stay together.
    carry: Travel.Carry?,
}

type Wiring = {
    startRun: (player: Player, modeId: any) -> Services.Result,
    onReturned: (player: Player) -> (),
    component: { name: string, init: () -> (), start: () -> () },
}

-- Until somebody goes home after a run: a breath, or the whole closing scene after the last floor.
local HOME_SECONDS, ENDING_SECONDS = 1, 24

-- What this server is.
local function role(carry: Travel.Carry?): Places.Role
    local found: Places.Role = Places.roleOf(game.PlaceId)
    if found ~= "Whole" and not carry then
        warn("[ASCEND] The places stay together until progress can travel")
        return "Whole"
    end
    return found
end

local function create(deps: Dependencies): Wiring?
    local place = role(deps.carry)
    deps.network:SetAttribute("Place", place)
    if place == "Whole" then
        return nil
    end
    local carry = deps.carry :: Travel.Carry
    local function hasBody(player: Player): boolean
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        return player.Parent == Players and character ~= nil and character:IsDescendantOf(workspace) and humanoid ~= nil and humanoid.Health > 0
    end
    local function onWaiting(player: Player, waiting: { mode: string, count: number, size: number }?)
        player:SetAttribute("WaitMode", if waiting then waiting.mode else nil)
        player:SetAttribute("WaitCount", if waiting then waiting.count else nil)
        player:SetAttribute("WaitSize", if waiting then waiting.size else nil)
    end

    local startRun: (player: Player, modeId: any) -> Services.Result
    local onReturned: (player: Player) -> () = function() end
    local arrive: (player: Player, ticket: any) -> ()
    local leaving: (player: Player) -> ()
    local step: () -> ()
    if place == "Lobby" then
        local departure = Departure.new({
            now = os.clock, isReady = deps.isReady, hasBody = hasBody, onWaiting = onWaiting,
            send = function(team, destination, ticket, done)
                Travel.send(team, (Places.ids :: any)[destination], ticket, true, carry, done)
            end,
            -- The client covers the screen while this is set. The count tells two failures apart.
            onCrossing = function(player: Player, destination: string?, hasFailed: boolean)
                player:SetAttribute("Crossing", destination)
                if hasFailed then
                    player:SetAttribute("CrossingFailed", (tonumber(player:GetAttribute("CrossingFailed")) or 0) + 1)
                end
            end,
        }, Modes)
        startRun, leaving, step = departure.BeginRun, departure.HandlePlayerLeaving, departure.Step
        arrive = function(player: Player, ticket: any)
            player:SetAttribute("WaveMode", if type(ticket) == "table" and Modes.get(ticket.mode) then ticket.mode else nil)
            player:SetAttribute("WaveResult", Arrival.result(ticket, Modes))
        end
    else
        local arrival: typeof(Arrival.new({} :: Arrival.World, Modes, ""))
        arrival = Arrival.new({
            now = os.clock,
            isReady = function(player: Player): boolean
                return hasBody(player) and deps.isReady(player)
            end,
            begin = deps.begin, isInRun = deps.isInRun, onWaiting = onWaiting,
            goHome = function(player: Player, ticket: Departure.Ticket)
                player:SetAttribute("Crossing", "Lobby")
                local function go()
                    Travel.send({ player }, Places.ids.Lobby, ticket, false, carry, function()
                        -- Nobody can do anything here, so it goes on trying.
                        task.wait(15)
                        if player.Parent == Players then
                            go()
                        end
                    end)
                end
                go()
            end,
        }, Modes, place)
        -- The pick was made in the lobby.
        startRun = function(): Services.Result
            return { ok = false, reason = "Unavailable" }
        end
        local endings: { [Player]: any } = {}
        onReturned = function(player: Player)
            local answered = player:GetAttribute("Endings")
            local hasEnded = answered ~= endings[player]
            endings[player] = answered
            local result = player:GetAttribute("WaveResult")
            task.delay(if hasEnded then ENDING_SECONDS else HOME_SECONDS, function()
                if player.Parent == Players then
                    arrival.Returned(player, if type(result) == "string" then result else nil)
                end
            end)
        end
        arrive, step = arrival.Arrive, arrival.Step
        leaving = function(player: Player)
            endings[player] = nil
            arrival.HandlePlayerLeaving(player)
        end
    end

    local function join(player: Player)
        local ok, hasProgress = pcall(carry.arrive, player)
        if player.Parent ~= Players then
            return
        elseif ok and hasProgress then
            arrive(player, Travel.ticketOf(player))
        else
            -- Better out than in with an empty hand that would be saved over the full one.
            player:Kick("Your progress could not be loaded. Please join again.")
        end
    end
    return {
        startRun = startRun,
        onReturned = onReturned,
        component = {
            name = "Places",
            init = function() end,
            start = function()
                Players.PlayerAdded:Connect(join)
                Players.PlayerRemoving:Connect(function(player: Player)
                    leaving(player)
                end)
                for _, player in Players:GetPlayers() do
                    task.spawn(join, player)
                end
                RunService.Heartbeat:Connect(function()
                    step()
                end)
            end,
        },
    }
end

return table.freeze({ create = create })
