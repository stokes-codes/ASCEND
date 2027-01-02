--!strict
-- Teleports between the places of the game. The rules are in Departure and Arrival.
-- https://create.roblox.com/docs/projects/teleport : only the server sends, a private server uses ShouldReserveServer=true
-- and reuses TeleportAsyncResult.ReservedServerAccessCode for retries, a refused player gets TeleportInitFailed,
-- and a flooded service wants 15 seconds of rest.
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local Departure = require("../Departure")

export type Carry = {
    -- Puts a player's progress where the next place finds it. May yield. False keeps the player here. Also after true they
    -- may stay, when Roblox does not take them: then they play on here, and it is called again for the next journey.
    leave: (player: Player) -> boolean,
    -- Takes it out again, before anything else happens to the player there. May yield.
    arrive: (player: Player) -> boolean,
}

local TRIES = 3
local REST, FLOOD_REST = 1, 15

local Travel = {}

-- The journey each player is on. An older one that is still trying finds itself replaced and stops.
local current: { [Player]: any } = setmetatable({}, { __mode = "k" }) :: any

local function isValidPlaceId(placeId: any): boolean
    return type(placeId) == "number" and placeId > 0 and placeId % 1 == 0
end

local function readAccessCode(result: any): string?
    if result == nil then
        return nil
    end
    local ok, code = pcall(function()
        return result.ReservedServerAccessCode
    end)
    return if ok and type(code) == "string" and code ~= "" then code else nil
end

-- `isPrivate` reserves a server for this team via ShouldReserveServer=true. Everything here takes time, so `isGoing`
-- is asked again before every try. `done` gets everybody who could not go, each of them once.
function Travel.send(team: { Player }, placeId: number, ticket: Departure.Ticket, isPrivate: boolean, carry: Carry, isGoing: (player: Player) -> boolean, done: (left: { Player }) -> ())
    if not isValidPlaceId(placeId) then
        warn(`[ASCEND] Refusing teleport to invalid or unconfigured placeId: {tostring(placeId)}`)
        if #team > 0 then
            done(table.clone(team))
        end
        return
    end
    local journey = {}
    for _, player in team do
        current[player] = journey
    end
    local function mayGo(player: Player): boolean
        return current[player] == journey and player.Parent == Players and isGoing(player)
    end
    local function giveUp(players: { Player })
        local left: { Player } = {}
        for _, player in players do
            if current[player] == journey then
                current[player] = nil
                table.insert(left, player)
            end
        end
        if #left > 0 then
            done(left)
        end
    end
    task.spawn(function()
        local saved: { Player } = {}
        local kept: { Player } = {}
        for _, player in team do
            local ok, isSaved = pcall(carry.leave, player)
            table.insert(if ok and isSaved then saved else kept, player)
        end
        giveUp(kept)
        if #saved == 0 then
            return
        end
        local reservedAccessCode: string? = nil
        local function makeOptions(isRetry: boolean): TeleportOptions
            local options = Instance.new("TeleportOptions")
            options:SetTeleportData(ticket :: any)
            if isPrivate then
                if isRetry and reservedAccessCode then
                    options.ReservedServerAccessCode = reservedAccessCode
                else
                    options.ShouldReserveServer = true
                end
            end
            return options
        end
        -- Those of `players` who still want to go. True when Roblox took them, or when nobody is left to take.
        local function try(players: { Player }, isRetry: boolean): boolean
            local going: { Player } = {}
            for _, player in players do
                if mayGo(player) then
                    table.insert(going, player)
                end
            end
            if #going == 0 then
                return true
            end
            local options = makeOptions(isRetry)
            local ok, resultOrProblem: any = pcall(TeleportService.TeleportAsync, TeleportService, placeId, going, options)
            if not ok then
                warn("[ASCEND] A journey failed: " .. tostring(resultOrProblem))
            elseif isPrivate and not reservedAccessCode then
                reservedAccessCode = readAccessCode(resultOrProblem)
            end
            return ok
        end
        -- Whoever was refused is sent again on their own, by `failed` alone. `resting` is the time before that.
        local tries: { [Player]: number } = {}
        local resting: { [Player]: boolean } = {}
        local function together(): { Player }
            local remaining: { Player } = {}
            for _, player in saved do
                if not tries[player] then
                    table.insert(remaining, player)
                end
            end
            return remaining
        end
        local failed: RBXScriptConnection
        failed = TeleportService.TeleportInitFailed:Connect(function(player: any, result: Enum.TeleportResult, _message: string, place: number, used: any)
            if place ~= placeId or not table.find(saved, player) or not mayGo(player) or resting[player] then
                return
            end
            -- An older journey to the same place had a different reserved server access code.
            local usedCode = readAccessCode(used)
            if isPrivate and reservedAccessCode and usedCode and usedCode ~= reservedAccessCode then
                return
            end
            tries[player] = (tries[player] or 0) + 1
            local again = result == Enum.TeleportResult.Flooded or result == Enum.TeleportResult.Failure
            local rest = if result == Enum.TeleportResult.Flooded then FLOOD_REST else REST
            while again and tries[player] < TRIES do
                resting[player] = true
                task.wait(rest)
                resting[player] = nil
                -- The call may fail and be told as a failure too. Then that one goes on.
                if try({ player }, true) or resting[player] then
                    return
                end
                tries[player] += 1
            end
            warn(`[ASCEND] A journey failed: {result.Name}`)
            giveUp({ player })
        end)
        for count = 1, TRIES do
            if try(together(), count > 1) then
                break
            elseif count == TRIES then
                giveUp(together())
            else
                task.wait(REST * count)
            end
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
