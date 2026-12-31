--!strict
-- The other side of a journey: waits for the team, starts its run and sends everybody back to the lobby. No Roblox.
-- One server here belongs to one team.
local Departure = require("./Departure")

type Player = any
type Waiting = { mode: string, count: number, size: number }
type Mode = Departure.Mode
type Modes = any
export type World = {
    now: () -> number,
    -- A profile and a living character are there.
    isReady: (player: Player) -> boolean,
    begin: (player: Player, modeId: string) -> any,
    -- Whether that worked: in a run, or in the hall before one.
    isInRun: (player: Player) -> boolean,
    goHome: (player: Player, ticket: Departure.Ticket) -> (),
    onWaiting: (player: Player, waiting: Waiting?) -> (),
}

-- How long the first one waits for the others.
local PATIENCE = 30

local Arrival = {}

-- The way to play on a ticket, or nil when it cannot be right.
local function read(ticket: any, modes: Modes): Mode?
    if type(ticket) ~= "table" or ticket.version ~= 1 or type(ticket.mode) ~= "string" then
        return nil
    end
    local mode = modes.get(ticket.mode) :: Mode?
    return mode
end

-- What somebody reached in Limitless, for the screen in the lobby. Nothing is paid for it.
function Arrival.result(ticket: any, modes: Modes): string?
    local mode = read(ticket, modes)
    if not mode or mode.world ~= "Limitless" or type(ticket.result) ~= "string" or #ticket.result > 80 then
        return nil
    end
    return string.match(ticket.result, "^[%w%-]+|%d+|%d+|%d+$")
end

function Arrival.new(world: World, modes: Modes, place: string)
    local expected: Mode? = nil
    local since = 0
    local hasBegun = false
    local team: { Player } = {}
    local service = {}

    -- Tells everybody who waits here how many they are.
    local function tell()
        local mode = expected
        if mode and not hasBegun then
            for _, member in team do
                world.onWaiting(member, { mode = mode.id, count = #team, size = mode.size })
            end
        end
    end

    local function leave(player: Player, result: string?)
        local index = table.find(team, player)
        if index then
            table.remove(team, index)
        end
        world.onWaiting(player, nil)
        local mode = expected or modes.of(place, 1) :: Mode
        local ticket = Departure.ticket(mode)
        ticket.result = result
        world.goHome(player, ticket)
    end

    function service.Arrive(player: Player, ticket: any)
        if table.find(team, player) then
            return
        end
        local mode = read(ticket, modes)
        if not mode or mode.world ~= place or ticket.size ~= mode.size or hasBegun or #team >= mode.size or (expected and expected ~= mode) then
            leave(player)
            return
        end
        if not expected then
            expected, since = mode, world.now()
        end
        table.insert(team, player)
        tell()
    end

    function service.Step()
        local wanted = expected
        if hasBegun or not wanted or #team == 0 then
            return
        end
        local ready: { Player } = {}
        for _, player in team do
            if world.isReady(player) then
                table.insert(ready, player)
            end
        end
        local isLate = world.now() >= since + PATIENCE
        if #ready < wanted.size and not isLate then
            return
        end
        hasBegun = true
        -- Whoever came fights as a smaller team.
        local mode = modes.of(place, #ready) :: Mode?
        for _, player in table.clone(team) do
            world.onWaiting(player, nil)
            if not mode or not table.find(ready, player) then
                leave(player)
            end
        end
        if not mode then
            return
        end
        expected = mode
        for _, player in ready do
            world.begin(player, mode.id)
        end
        for _, player in ready do
            if not world.isInRun(player) then
                leave(player)
            end
        end
    end

    -- A run is over for this player.
    function service.Returned(player: Player, result: string?)
        if table.find(team, player) then
            leave(player, result)
        end
    end

    function service.HandlePlayerLeaving(player: Player)
        local index = table.find(team, player)
        if index then
            table.remove(team, index)
            tell()
        end
    end

    return service
end

return table.freeze(Arrival)
