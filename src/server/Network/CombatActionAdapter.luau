--!strict
-- Bind once from server integration when both remotes and CombatService exist.
local Players = game:GetService("Players")
local Contracts = require(script.Parent.Parent.ServiceTypes)
local BlockRelease = require(script.Parent.BlockRelease)

type ActionId = Contracts.ActionId
type Handler = (Player, Contracts.CombatAction) -> Contracts.Result
type Budget = { requests: {number}, replies: {number} }

local actions: {[string]: boolean} = {
    Basic = true, Dodge = true, Parry = true, Block = true,
    Skill1 = true, Skill2 = true, Skill3 = true, Ultimate = true,
}
local reasons: {[string]: boolean} = {
    Invalid = true, Unavailable = true, Conflict = true, Duplicate = true,
    Cooldown = true, InsufficientMana = true, Dead = true, WrongPhase = true, RateLimited = true,
}

-- Rolling one-second windows. Each queue contains at most its configured limit.
local function take(times: {number}, limit: number, now: number): boolean
    while times[1] and times[1] <= now - 1 do
        table.remove(times, 1)
    end
    if #times >= limit then
        return false
    end
    table.insert(times, now)
    return true
end

local function unit(v: Vector3, horizontal: boolean): Vector3?
    local x, y, z = v.X, v.Y, v.Z
    -- Check all components before discarding Dodge elevation. Calculate the
    -- length in Luau numbers to avoid overflow in large finite float vectors.
    if not (math.abs(x) < math.huge and math.abs(y) < math.huge and math.abs(z) < math.huge) then
        return nil
    end
    if horizontal then y = 0 end
    local length = math.sqrt(x*x + y*y + z*z)
    if length < 1e-3 then return nil end
    return Vector3.new(x / length, y / length, z / length)
end

local function aimFor(player: Player, actionId: ActionId, aim: unknown): Vector3?
    if typeof(aim) ~= "Vector3" then return nil end
    if actionId ~= "Dodge" then return unit(aim, false) end
    -- Only finite, near-zero horizontal input may use server facing.
    if aim.X*aim.X + aim.Z*aim.Z < 1e-6 and math.abs(aim.Y) < math.huge then
        local character = player.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not root or not root:IsA("BasePart") then return nil end
        return unit(root.CFrame.LookVector, true)
    end
    return unit(aim, true)
end

local function bind(input: RemoteEvent, output: RemoteEvent, handle: Handler, clock: (() -> number)?)
    local now = clock or os.clock
    local budgets: {[Player]: Budget} = {}
    local active = true
    local leaving = Players.PlayerRemoving:Connect(function(player)
        budgets[player] = nil
    end)

    local connection = input.OnServerEvent:Connect(function(player: Player, raw: unknown, ...: unknown)
        if not active or player.Parent ~= Players then return end
        local budget = budgets[player]
        if not budget then
            budget = { requests = {}, replies = {} }
            budgets[player] = budget
        end
        -- Malformed attempts also consume capacity. Never reflect an unknown
        -- action ID: ActionRejected requires a valid ActionId.
        local allowed = take(budget.requests, 8, now())
        if type(raw) ~= "table" or getmetatable(raw) ~= nil then return end
        local payload = raw :: {[any]: unknown}
        local id = payload.actionId
        if type(id) ~= "string" or not actions[id] then return end
        local actionId = id :: ActionId
        local request = payload.requestId
        local requestId: string? = nil
        if type(request) == "string" and #request <= 36 then requestId = request end

        local function reject(reason: Contracts.FailureReason)
            if not active or budgets[player] ~= budget or player.Parent ~= Players then return end
            if not take(budget.replies, 4, now()) then return end
            output:FireClient(player, {
                actionId = actionId,
                reason = if reasons[reason] then reason else "Unavailable",
                requestId = requestId,
            })
        end

        if not allowed then return reject("RateLimited") end
        if select("#", ...) ~= 0 or (request ~= nil and requestId == nil) then
            return reject("Invalid")
        end
        for key in pairs(payload) do
            if key ~= "actionId" and key ~= "aim" and key ~= "requestId" and key ~= "released" then
                return reject("Invalid")
            end
        end
        local aim = aimFor(player, actionId, payload.aim)
        if not aim or not BlockRelease.isValid(actionId, payload.released) then
            return reject("Invalid")
        end
        local result = handle(player, {
            actionId = actionId, aim = aim, requestId = requestId,
            released = payload.released :: boolean?,
        })
        if not result.ok then reject(result.reason) end
    end)

    return function()
        active = false
        connection:Disconnect()
        leaving:Disconnect()
        table.clear(budgets)
    end
end

return table.freeze({ bind = bind })
