--!strict
-- Bind once from server integration when both remotes and CombatService exist.
local Players = game:GetService("Players")
local Contracts = require(script.Parent.Parent.ServiceTypes)
local ActionRequest = require(script.Parent.Parent.Combat.ActionRequest)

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

local function facing(player: Player): vector?
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    if root and root:IsA("BasePart") then
        local look = root.CFrame.LookVector
        return vector.create(look.X, look.Y, look.Z)
    end
    return nil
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
        if type(raw) ~= "table" then return end
        local payload = raw :: {[any]: unknown}
        if getmetatable(payload :: any) ~= nil then return end
        local id = payload.actionId
        if type(id) ~= "string" or not actions[id] then return end
        local actionId = id :: ActionId
        local token = payload.requestId
        local requestId: string? = nil
        if type(token) == "string" and #token <= 36 then requestId = token end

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
        if select("#", ...) ~= 0 then return reject("Invalid") end
        -- G01 owns field checks, C16 validation and normalization. The budget
        -- was charged before parsing, including for requests that fail here.
        local parsed = ActionRequest.parse(payload, if actionId == "Dodge" then facing(player) else nil)
        if not parsed.ok then return reject(parsed.reason) end
        local request = parsed.request
        local action = {
            actionId = actionId, requestId = request.requestId,
            aim = Vector3.new(request.aim.x, request.aim.y, request.aim.z),
            -- The parser defaults omitted flags to false internally. Preserve
            -- omission on the wire-shaped record so non-Block actions stay valid.
            released = if payload.released == nil then nil else request.released,
        } :: Contracts.CombatAction
        local ok, result = pcall(handle, player, action)
        if not ok then
            warn("[ASCEND] Combat action handler failed", result)
            reject("Unavailable")
        elseif not result.ok then
            reject(result.reason)
        end
    end)

    return function()
        active = false
        connection:Disconnect()
        leaving:Disconnect()
        table.clear(budgets)
    end
end

return table.freeze({ bind = bind })
