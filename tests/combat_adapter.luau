-- Run through check_adapter.py. Production source is inserted without rewrites.
local function signal()
    local self = {}
    function self:Connect(callback)
        assert(self.callback == nil)
        self.callback = callback
        return { Disconnect = function() self.callback = nil end }
    end
    return self
end

local players = { PlayerRemoving = signal() }
local game = { GetService = function(_, name) assert(name == "Players") return players end }
local script = { Parent = { Parent = {
    ServiceTypes = "./ServiceTypes",
    Combat = {ActionRequest = "./Combat/ActionRequest"},
} } }
local Vector3 = {new = vector.create}
local warnings = 0
local function warn() warnings += 1 end
local function loadAdapter()
    -- INSERT ADAPTER
end

local adapter = loadAdapter()
local input = { OnServerEvent = signal() }
local calls, replies = {}, {}
local now = 0
local result = {ok = true}
local output = { FireClient = function(_, target, message)
    for key in pairs(message) do
        assert(key == "actionId" or key == "reason" or key == "requestId")
    end
    table.insert(replies, {player = target, message = message})
end }
local function handle(player, action)
    table.insert(calls, {player = player, action = action})
    return result
end
local disconnect = adapter.bind(input, output, handle, function() return now end)
local send = input.OnServerEvent.callback
local a, b = {Parent = players}, {Parent = players}
local v = vector.create
local function action(id, flag)
    return {actionId = id, aim = v(3, 4, 0), released = flag}
end

-- Pass only the event sender and a fresh normalized record to the handler.
for _, id in {"Basic", "Dodge", "Block", "Parry", "Skill1", "Skill2", "Skill3", "Ultimate"} do
    local raw = action(id)
    raw.requestId = string.rep("a", 36)
    local before = #calls
    send(a, raw)
    local routed = calls[#calls]
    assert(#calls == before + 1 and routed.player == a and routed.action ~= raw)
    assert(routed.action.released == nil)
    assert(routed.action.actionId == id and routed.action.requestId == raw.requestId)
    assert(routed.action.aim == (if id == "Dodge" then v(1,0,0) else v(0.6,0.8,0)))
end
assert(#replies == 0)
now = 0.99
send(a, action("Block", true))
assert(#calls == 8 and replies[1].message.reason == "RateLimited")
send(a, action("Basic", true))
assert(#calls == 8 and replies[2].message.reason == "RateLimited")
send(b, action("Basic"))
assert(#calls == 9 and calls[9].player == b)
now = 1
for _, flag in {false, true, true} do
    local before = #calls
    send(a, action("Block", flag))
    assert(#calls == before + 1 and calls[#calls].action.released == flag)
end
assert(#replies == 2) -- late release goes to G01, which decides whether it is a no-op

local function invalid(payload, ...)
    now += 2
    local n, r = #calls, #replies
    send(a, payload, ...)
    assert(#calls == n and #replies == r + 1)
    local rejection = replies[#replies]
    assert(rejection.player == a and rejection.message.reason == "Invalid")
    assert(rejection.message.requestId == nil)
end
for _, bad in {false, true} do
    invalid(action("Parry", bad))
end
for _, bad in {1, 0, "true", {}, v(1,0,0)} do invalid(action("Block", bad)) end
for _, key in {"damage","gold","xp","runId","floor","player","target","hasIFrames","transactionId",1} do
    local raw = action("Basic")
    raw[key] = b
    invalid(raw)
end
invalid(action("Block"), nil)
invalid({actionId = "Basic"})
for _, bad in {string.rep("a",37), string.rep("é",19), 2, false, {}} do
    invalid({actionId = "Block", aim = v(1,0,0), requestId = bad})
end
for _, bad in {12, false, {X=1,Y=0,Z=0}, v(0,0,0), v(0.0009,0,0), v(0/0,0,0),
    v(0,math.huge,0), v(0,0,-math.huge)} do
    invalid({actionId = "Basic", aim = bad})
end
local n, r = #calls, #replies
send(a, nil)
send(a, "Basic")
send(a, {})
send(a, action("Fake"))
send(a, action({}))
assert(#calls == n and #replies == r)

local function unavailableDodge()
    now += 2
    local before = #calls
    send(a, {actionId = "Dodge", aim = v(0,1,0)})
    assert(#calls == before and replies[#replies].message.reason == "Unavailable")
end
unavailableDodge() -- no character
local root = {IsA = function(_, class) return class == "BasePart" end, CFrame = {LookVector = v(0,1,0)}}
a.Character = {FindFirstChild = function(_, name) assert(name == "HumanoidRootPart") return root end}
unavailableDodge()
root.CFrame.LookVector = v(0,1,-3)
invalid({actionId = "Dodge", aim = v(0,math.huge,0)})
send(a, {actionId = "Dodge", aim = v(0,1,0)})
assert(calls[#calls].action.aim == v(0,0,-1))
invalid({actionId = "Basic", aim = v(1e30,0,0)})

for _, reason in {"Invalid","Unavailable","Conflict","Duplicate","Cooldown","InsufficientMana",
    "Dead","WrongPhase","RateLimited","internal-only"} do
    now += 2
    result = {ok = false, reason = reason, hasIFrames = true}
    local raw = action("Skill1")
    raw.requestId = "abc"
    send(a, raw)
    local message = replies[#replies].message
    assert(message.actionId == "Skill1" and message.requestId == "abc")
    assert(message.reason == (if reason == "internal-only" then "Unavailable" else reason))
end
now += 2
n, r = #calls, #replies
for _ = 1, 100 do send(a, action("Basic", false)) end
assert(#calls == n and #replies == r + 4)
send(b, action("Parry", true))
assert(#replies == r + 5 and replies[#replies].player == b)
now += 0.99
send(a, action("Basic"))
assert(#calls == n and #replies == r + 5)
now += 0.02
send(a, action("Basic", false))
assert(#replies == r + 6) -- no backlog
result = {ok = true}
for _ = 1, 7 do send(a, action("Basic")) end
assert(#calls == n + 7)
players.PlayerRemoving.callback(a)
a.Parent = nil
send(a, action("Basic"))
assert(#calls == n + 7)
a.Parent = players
send(a, action("Basic"))
assert(#calls == n + 8)
disconnect()
assert(not input.OnServerEvent.callback and not players.PlayerRemoving.callback)
send(a, action("Basic"))
assert(#calls == n + 8)
print("CombatAction adapter checks passed")


-- Use real G01 rules for a burst of valid late releases. Each accepted action
-- must reach tryAction once. A malformed attempt consumes only transport budget.
local PlayerCombat = require("./Combat/PlayerCombat")
local state = PlayerCombat.new(now)
local routed = 0
local function gameplay(player, request)
    assert(player == a)
    routed += 1
    if routed == 9 then error("internal handler details") end
    local answer = PlayerCombat.tryAction(state, request, now)
    assert(answer.ok and answer.ignored)
    return answer
end
disconnect = adapter.bind(input, output, gameplay, function() return now end)
send = input.OnServerEvent.callback
r = #replies
for _ = 1, 8 do send(a, action("Block", true)) end
assert(routed == 8 and warnings == 0 and #replies == r)
send(a, action("Block", true))
assert(routed == 8 and replies[#replies].message.reason == "RateLimited")
now += 2
send(a, action("Block", true))
assert(warnings == 1 and replies[#replies].message.reason == "Unavailable")
send(a, action("Block", true))
assert(routed == 10 and warnings == 1)
disconnect()
print("G01 parser, guard release burst and handler failure checks passed")
