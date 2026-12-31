--!strict
-- Receives ChoosePower and StartRun, and answers a refusal with RequestRejected (C12).
-- Bind once from server integration, after Tower. StarterPower and Tower own the rules.
local Players = game:GetService("Players")
local Contracts = require(script.Parent.Parent.ServiceTypes)
local StarterPower = require(script.Parent.Parent.Powers.StarterPower)

type RequestName = "ChoosePower" | "StartRun"
-- Cancel is a StartRun that must still work after a double tap on a mode, so it is counted alone.
type Budget = { ChoosePower: { number }, StartRun: { number }, Cancel: { number }, replies: { number } }
export type Dependencies = {
    ChoosePower: RemoteEvent,
    StartRun: RemoteEvent,
    RequestRejected: RemoteEvent,
    power: StarterPower.StarterPower,
    -- TowerService.BeginRun
    startRun: (player: Player, modeId: "Solo") -> Contracts.Result,
    -- C01: sends the player a full StateChanged after a request that worked.
    publish: (player: Player) -> boolean,
}

-- Presses of one button, per player and second. The contracts give no number.
local REQUESTS = 2
-- C12: refusals are limited the same way as C02.
local REPLIES = 4
local MAX_ID = 36
local reasons: { [string]: boolean } = {
    Invalid = true, Conflict = true, Unavailable = true, WrongPhase = true, RateLimited = true,
}

-- Rolling one-second windows. Each queue contains at most its limit.
local function take(times: { number }, limit: number, now: number): boolean
    while times[1] and times[1] <= now - 1 do
        table.remove(times, 1)
    end
    if #times >= limit then
        return false
    end
    table.insert(times, now)
    return true
end

-- The ID in a payload that holds that one field and nothing else.
local function readId(payload: any, field: string): string?
    if type(payload) ~= "table" then
        return nil
    end
    for key in pairs(payload) do
        if key ~= field then
            return nil
        end
    end
    local id = rawget(payload, field)
    return if type(id) == "string" and #id <= MAX_ID then id else nil
end

local function checkRemote(remote: RemoteEvent, name: string)
    assert(remote and remote:IsA("RemoteEvent") and remote.Name == name, "Invalid remote " .. name)
end

local function bind(deps: Dependencies, clock: (() -> number)?): () -> ()
    -- Check everything first, so a failed bind leaves nothing connected.
    checkRemote(deps.ChoosePower, "ChoosePower")
    checkRemote(deps.StartRun, "StartRun")
    checkRemote(deps.RequestRejected, "RequestRejected")
    assert(type(deps.startRun) == "function" and type(deps.publish) == "function", "Missing Tower or snapshot handler")
    local now = clock or os.clock
    local budgets: { [Player]: Budget } = {}

    local function listen(request: RequestName, remote: RemoteEvent, field: string, handle: (Player, any) -> Contracts.Result)
        return remote.OnServerEvent:Connect(function(player: Player, payload: any, ...)
            if player.Parent ~= Players then
                return
            end
            local budget = budgets[player]
            if not budget then
                budget = { ChoosePower = {}, StartRun = {}, Cancel = {}, replies = {} }
                budgets[player] = budget
            end
            local function reject(reason: string)
                if player.Parent == Players and take(budget.replies, REPLIES, now()) then
                    deps.RequestRejected:FireClient(player, {
                        request = request,
                        reason = if reasons[reason] then reason else "Unavailable",
                    })
                end
            end

            -- Malformed requests use up the limit too.
            local id = if select("#", ...) == 0 then readId(payload, field) else nil
            local times = if request == "ChoosePower" then budget.ChoosePower elseif id == "Cancel" then budget.Cancel else budget.StartRun
            if not take(times, REQUESTS, now()) then
                return reject("RateLimited")
            end
            if not id then
                return reject("Invalid")
            end
            local ok, result = pcall(handle, player, id)
            if not ok then
                warn(`[ASCEND] {request} failed`, result)
                return reject("Unavailable")
            elseif not result.ok then
                return reject(result.reason)
            end
            -- The request already worked, so a missed snapshot must not look like a refusal.
            local sent, problem = pcall(deps.publish, player)
            if not sent then
                warn(`[ASCEND] Snapshot after {request} failed`, problem)
            end
        end)
    end

    local connections = {
        listen("ChoosePower", deps.ChoosePower, "powerId", deps.power.ChoosePower),
        listen("StartRun", deps.StartRun, "modeId", deps.startRun),
        Players.PlayerRemoving:Connect(function(player)
            budgets[player] = nil
            deps.power.CleanupPlayer(player)
        end),
    }
    return function()
        for _, connection in connections do
            connection:Disconnect()
        end
        table.clear(budgets)
    end
end

return table.freeze({ bind = bind })
