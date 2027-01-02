--!strict
-- The lobby's side of a journey: a pick, the line for a team, and off to another place together. No Roblox.
-- It answers StartRun in the lobby as TowerService and LimitlessService do where the runs are.
local Gathering = require("../Tower/Gathering")

type Player = any
type Result = Gathering.Result
export type Mode = { id: string, world: string, size: number }
-- shared/Modes. It is frozen, and no exact type fits a frozen table.
type Modes = any
-- What travels along. Players can read it and may make one up, so it holds nothing worth lying about.
export type Ticket = { version: number, mode: string, size: number, result: string? }
export type World = {
    now: () -> number,
    isReady: (player: Player) -> boolean,
    hasBody: (player: Player) -> boolean,
    -- Optional check ensuring destination place ID is configured before locking players into a journey.
    validateDestination: ((place: string) -> boolean)?,
    -- Sends a team to one private server of a place. That takes a while, and whoever is not `isGoing` any more must stay.
    -- `done` gets everybody who is still here; it may come late or never.
    send: (team: { Player }, place: string, ticket: Ticket, isGoing: (player: Player) -> boolean, done: (left: { Player }) -> ()) -> (),
    onWaiting: (player: Player, waiting: Gathering.Waiting?) -> (),
    -- `place` is nil when the player goes nowhere any more.
    onCrossing: (player: Player, place: string?, hasFailed: boolean) -> (),
}

-- After this long somebody who is still here may pick again.
local PATIENCE = 60

local Departure = {}

function Departure.ticket(mode: Mode): Ticket
    return { version = 1, mode = mode.id, size = mode.size, result = nil }
end

function Departure.new(world: World, modes: Modes)
    local sizes: { [string]: number } = {}
    for _, mode in modes.list do
        sizes[mode.id] = mode.size
    end
    -- One table for each journey, so a late answer to an old one changes nothing.
    local journeys: { [Player]: { since: number } } = {}

    local function stay(player: Player, journey: any)
        if journeys[player] == journey then
            journeys[player] = nil
            world.onCrossing(player, nil, true)
        end
    end

    local gathering = Gathering.new({
        sizes = sizes, isReady = world.isReady, hasBody = world.hasBody, onWaiting = world.onWaiting,
        start = function(team: { Player }, modeId: string): Result
            local mode = modes.get(modeId) :: Mode
            if world.validateDestination and not world.validateDestination(mode.world) then
                for _, player in team do
                    world.onCrossing(player, nil, true)
                end
                return { ok = false, reason = "Unavailable" }
            end
            local journey = { since = world.now() }
            for _, player in team do
                journeys[player] = journey
                world.onCrossing(player, mode.world, false)
            end
            world.send(team, mode.world, Departure.ticket(mode), function(player)
                return journeys[player] == journey
            end, function(left)
                for _, player in left do
                    stay(player, journey)
                end
            end)
            return { ok = true }
        end,
    })

    local service = {}

    function service.BeginRun(player: Player, modeId: any): Result
        if journeys[player] then
            return { ok = false, reason = "Conflict" }
        elseif modeId == "Cancel" then
            return if gathering.Leave(player) then { ok = true } else { ok = false, reason = "WrongPhase" }
        elseif Gathering.isAct(modeId) then
            return gathering.Act(player, modeId)
        elseif type(modeId) ~= "string" or not sizes[modeId] then
            return { ok = false, reason = "Invalid" }
        elseif not world.isReady(player) then
            return { ok = false, reason = "Unavailable" }
        end
        return gathering.Join(player, modeId)
    end

    function service.HandlePlayerLeaving(player: Player)
        gathering.Leave(player)
        journeys[player] = nil
    end

    function service.Step()
        for player, journey in table.clone(journeys) do
            if world.now() >= journey.since + PATIENCE then
                stay(player, journey)
            end
        end
        gathering.Step()
    end

    return service
end

return table.freeze(Departure)
