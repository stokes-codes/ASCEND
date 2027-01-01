-- Run via python3 tests/check_random_requests.py [count] [first seed].
-- Real listeners and parsers. Local service doubles record dispatch separately
-- from game-state changes so even a refused call counts against the budget.
local countArg, firstArg = ...
local count, first = tonumber(countArg) or 40, tonumber(firstArg) or 1
assert(count > 0 and count % 1 == 0 and first > 0 and first % 1 == 0)
local function signal()
    local callbacks = {}
    return {
        Connect = function(_, fn)
            callbacks[fn] = true
            return { Disconnect = function() callbacks[fn] = nil end }
        end,
        fire = function(...) for fn in callbacks do fn(...) end end,
    }
end

local now, total = 10, 0
local os = { clock = function() return now end }
local players = { PlayerRemoving = signal(), PlayerAdded = signal(), GetPlayers = function() return {} end }
local services = {
    Players = players, RunService = { IsStudio = function() return true end },
    MarketplaceService = { PromptGamePassPurchaseFinished = signal() },
    ReplicatedStorage = { ASCEND = { Store = { all = {}, slots = {}, gearOf = function() return nil end }, Crates = { crates = {}, rarities = {}, pool = function() return {} end } } },
}
local game = { GetService = function(_, name) return assert(services[name]) end }
local network = { SetAttribute = function() end, IsDescendantOf = function() return false end }
local Random = { new = function() return {} end }
local Vector3 = { new = vector.create }
local task = { delay = function(_, fn, ...) fn(...) end }
local function warn(...) error(table.concat({...}, " ")) end
local function event(name)
    return {
        Name = name, IsA = function(_, kind) return kind == "RemoteEvent" end,
        OnServerEvent = signal(),
        FireClient = function(self, p)
            p.replies[self.Name] = (p.replies[self.Name] or 0) + 1
        end,
    }
end
local created = {}
local Instance = { new = function()
    local remote = event("")
    table.insert(created, remote)
    return remote
end }
local function record(p, name)
    table.insert(p.calls, name)
end
local success = { ok = true }
local invalid = { ok = false, reason = "Invalid" }
local function storeAction(p, id)
    record(p, "StoreRequest")
    if id == "Cape" then p.look += 1 end
    return success
end
local store = {
    parse = require("./Store/StoreService").parse,
    new = function()
        return { Buy = storeAction, Wear = storeAction, TakeOff = storeAction, Forget = function() end }
    end,
}
local crates = {
    parse = require("./Store/CrateService").parse,
    new = function()
        return { Owned = function() return {} end, Open = function(p, id)
            record(p, "CrateRequest")
            if id ~= "ashen" then return invalid end
            p.gold -= 1
            p.look += 1
            return success
        end }
    end,
}
local script = { Parent = {
    Parent = { ServiceTypes = "./ServiceTypes", Combat = { ActionRequest = "./Combat/ActionRequest" },
        Powers = { StarterPower = "./Powers/StarterPower" } },
    Tower = { Revives = "./Tower/Revives", Skips = "./Tower/Skips", Tuning = { reviveProduct = 0, skipProduct = 0, safeSeconds = 2 } },
    Store = { StoreService = store, CrateService = crates }, ServiceTypes = "./ServiceTypes", Progression = { GearService = "./Progression/GearService" },
} }
local loadModule = require
local function require(module)
    if type(module) == "table" then return module end
    return loadModule(module)
end
local GearWiring = (function()
-- INSERT GearWiring
end)()
local StoreWiring = (function()
-- INSERT StoreWiring
end)()
local CrateWiring = (function()
-- INSERT CrateWiring
end)()
local ReviveWiring = (function()
-- INSERT ReviveWiring
end)()
local SkipAheadWiring = (function()
-- INSERT SkipAheadWiring
end)()
local SkipReturnAdapter = (function()
-- INSERT SkipReturnAdapter
end)()
local admitted = signal()
local SkipFloorAdapter = (function()
    local services = {
        Players = players, RunService = services.RunService, GroupService = {},
    }
    local game = { GetService = function(_, name) return assert(services[name]) end, CreatorId = 0 }
    local Enum = { CreatorType = { Group = 1 } }
    local script = { Parent = { Parent = { Admins = "./Admins" } } }
-- INSERT SkipFloorAdapter
end)()
local EndingAdapter = (function()
-- INSERT EndingAdapter
end)()
local SessionRequestAdapter = (function()
-- INSERT SessionRequestAdapter
end)()
local CombatActionAdapter = (function()
-- INSERT CombatActionAdapter
end)()
local SnapshotRequestAdapter = (function()
-- INSERT SnapshotRequestAdapter
end)()

local run = string.rep("r", 36)
local events = {}
for _, name in {"Revive", "SkipAhead", "ChoosePower", "StartRun", "CombatAction", "SkipReturn", "SkipFloor", "ChooseEnding", "RequestSnapshot"} do
    events[name] = event(name)
end
local function gearAction(p, id)
    record(p, "GearRequest")
    if id ~= "Iron" then return invalid end
    p.gold -= 1
    p.gear += 1
    return success
end
local function publish() return true end
GearWiring.create({
    network = network, publish = publish, browse = function(p) record(p, "GearBrowse") end,
    gear = { Buy = gearAction, Wear = gearAction, Get = function() return { owned = {} } end },
}).component.start()
StoreWiring.create({ network = network }).component.start()
CrateWiring.create({
    network = network, publish = publish, data = { GetProfile = function(p) return { gold = p.gold } end },
    looks = { give = function() end, keep = function() end },
}).component.start()
for _, remote in created do events[remote.Name] = remote end
ReviveWiring.create({
    network = network, Revive = events.Revive,
    stateOf = function(p)
        record(p, "Revive")
        return if p.health == 0 then "Down" else "Alive"
    end,
    revive = function(p) p.health = 100 return success end, protect = function() end,
}).component.start()
SkipAheadWiring.create({
    network = network, SkipAhead = events.SkipAhead, floorOf = function() return 2 end,
    mayPass = function(p) record(p, "SkipAhead") return true end,
    pass = function(p) p.run += 1 return success end,
}).component.start()
local function finish(name)
    return function(p, id)
        record(p, name)
        if id == run then p.run += 1 end
    end
end
SkipReturnAdapter.bind(events.SkipReturn, finish("SkipReturn"))
-- The others need no player that joins.
local joined = players.PlayerAdded
players.PlayerAdded = admitted
SkipFloorAdapter.bind(events.SkipFloor, function(p, floor)
    record(p, "SkipFloor")
    assert(floor == 12)
    p.run += 1
end)
players.PlayerAdded = joined
EndingAdapter.bind(events.ChooseEnding, finish("ChooseEnding"))
SnapshotRequestAdapter.bind(events.RequestSnapshot, function(p)
    record(p, "RequestSnapshot")
    return true
end, publish)
SessionRequestAdapter.bind({
    ChoosePower = events.ChoosePower, StartRun = events.StartRun,
    RequestRejected = event("RequestRejected"), publish = publish,
    power = { CleanupPlayer = function() end, ChoosePower = function(p, id)
        record(p, "ChoosePower")
        if id ~= "Flame" then return invalid end
        p.power += 1
        return success
    end },
    startRun = function(p, id)
        record(p, "StartRun")
        if id ~= "Solo" and id ~= "Cancel" then return invalid end
        p.run += 1
        return success
    end,
})
CombatActionAdapter.bind(events.CombatAction, event("ActionRejected"), function(p)
    record(p, "CombatAction")
    if p.health > 0 then p.health -= 1 end
    return success
end)

-- Each round is one instant, separated by more than the longest cooldown.
-- Malformed requests consume the combat, gear and session budgets. Store
-- charges only a single argument. Snapshot ignores payloads by design.
local specs = {
    { "GearRequest", 4, { action = "Buy", token = 1, id = "Iron" }, "id" },
    { "GearBrowse", math.huge, true },
    { "StoreRequest", 1, { action = "Wear", id = "Cape" }, "id" },
    { "CrateRequest", 1, { token = 1, id = "ashen" }, "id" },
    { "Revive", 1 },
    { "SkipAhead", 1 },
    { "SkipReturn", 1, { runId = run }, "runId" },
    { "SkipFloor", 1, { floor = 12 }, "floor" },
    { "ChooseEnding", 1, { runId = run, choice = "Home" }, "runId" },
    { "ChoosePower", 2, { powerId = "Flame" }, "powerId" },
    { "StartRun", 2, { modeId = "Solo" }, "modeId" },
    { "CombatAction", 8, { actionId = "Basic", aim = vector.create(1, 0, 0) }, "actionId" },
    { "RequestSnapshot", 1, { version = 1 } },
}
local wide, long = table.create(4096, 1), string.rep("z", 65536)
local nested = {}
for _ = 1, 48 do nested = { nested } end
local bad = { 0/0, math.huge, -math.huge, -1, 1.5, nested, wide, long }
-- The last ones are not a direction at all.
local badAims: { any } = {
    vector.create(0/0, 1, 0), vector.create(math.huge, 0, 0), vector.create(0, 0, -math.huge), vector.zero,
    vector.create(3e38, 3e38, 0), { X = 1, Y = 0, Z = 0 }, "1, 0, 0", 1, false,
}
local departed = setmetatable({}, { __mode = "k" })
local function player(id)
    local p = { UserId = id, Parent = players, SetAttribute = function() end, calls = {}, replies = {},
        gold = 100, gear = 0, look = 0, power = 0, run = 0, health = 100 }
    departed[p] = id
    admitted.fire(p)
    return p
end
local fields = { "gold", "gear", "look", "power", "run", "health" }
local function play(seed)
    local state = seed * 7919 % 2147483646 + 1
    local function pick(n)
        state = state * 48271 % 2147483647
        return 1 + state % n
    end
    local a, b = player(1), player(2)
    local step = 0
    for round = 1, 8 do
        now += 3
        local budgets = {}
        for _, p in {a, b} do
            budgets[p] = {}
            p.replies = {}
            p.health = if pick(2) == 1 then 0 else 100
        end
        local function send(p, spec, kind)
            total += 1
            step += 1
            local name, limit, good, key = table.unpack(spec)
            local function check(ok, why)
                if not ok then error(`seed {seed} step {step} {name} case {kind}: {why}`, 0) end
            end
            local args = if good == nil then table.pack() else table.pack(good)
            local valid, known = kind == 1, true
            local wrong = bad[pick(#bad)]
            if kind == 2 then
                args = table.pack(good, nil)
            elseif kind == 3 then
                args = table.pack(wrong)
            elseif kind == 4 then
                args = table.pack({})
            elseif kind > 4 then
                if name == "Revive" or name == "SkipAhead" or name == "GearBrowse" then
                    args = table.pack(nil)
                else
                    local copy = table.clone(good)
                    args = table.pack(copy)
                    if kind == 5 then
                        copy.extra = wrong
                    elseif kind == 6 and key then
                        copy[key] = nil
                    elseif kind == 7 and key then
                        copy[key] = if pick(2) == 1 then "__index" else "Absent"
                        -- These services, rather than their adapters, own the catalog.
                        valid = name == "StartRun" or name == "ChoosePower" or name == "GearRequest" or name == "StoreRequest" or name == "CrateRequest"
                        known = false
                    elseif kind == 8 and name == "StartRun" then
                        copy.modeId, valid = "Cancel", true
                    elseif name == "GearRequest" then
                        copy.token = wrong
                    elseif name == "CombatAction" then
                        copy.aim = badAims[pick(#badAims)]
                    elseif key then
                        copy[key] = wrong
                    end
                end
            end
            if name == "RequestSnapshot" then valid = true end
            local slot = if name == "StartRun" and kind == 8 then "Cancel" else name
            local charges = valid or name == "ChoosePower" or name == "StartRun"
                or name == "CombatAction" or name == "GearRequest"
                or ((name == "StoreRequest" or name == "CrateRequest" or name == "SkipFloor") and kind ~= 2)
            local used = budgets[p][slot] or 0
            local allowed = p.Parent == players and used < limit
            if allowed and charges then budgets[p][slot] = used + 1 end
            local dispatch = allowed and valid
            local before = table.clone(p)
            local other = if p == a then b else a
            local untouched = table.clone(other)
            table.clear(p.calls)
            table.clear(other.calls)
            local ok, err = pcall(events[name].OnServerEvent.fire, p, table.unpack(args, 1, args.n))
            check(ok, tostring(err))
            check(#other.calls == 0, "other player received call")
            check(if dispatch then #p.calls == 1 and p.calls[1] == name else #p.calls == 0, "wrong dispatch")
            if dispatch and known then
                if name == "GearRequest" then before.gold -= 1 before.gear += 1
                elseif name == "ChoosePower" then before.power += 1
                elseif name == "StoreRequest" then before.look += 1
                elseif name == "CrateRequest" then before.gold -= 1 before.look += 1
                elseif name == "CombatAction" then before.health = math.max(0, before.health - 1)
                elseif name == "Revive" and before.health == 0 then before.health = 100
                elseif name == "StartRun" or name == "SkipReturn" or name == "SkipAhead" or name == "SkipFloor" or name == "ChooseEnding" then before.run += 1 end
            end
            for _, field in fields do
                check(p[field] == before[field] and other[field] == untouched[field], field)
            end
            for _, replies in p.replies do check(replies <= 4, "reply cap") end
        end
        for _, spec in specs do
            for _ = 1, 12 do send(a, spec, if round == 1 then 1 else pick(9)) end
            send(b, spec, 1)
        end
        -- A late event from the old server must have no effect. Reusing the
        -- exact same object immediately afterwards exposes stale budget keys.
        players.PlayerRemoving.fire(a)
        a.Parent = if round % 2 == 0 then nil else {}
        for _, spec in specs do send(a, spec, 1) end
        a.Parent = players
        admitted.fire(a)
        budgets[a], a.replies = {}, {}
        for _, spec in specs do send(a, spec, 1) end
    end
    players.PlayerRemoving.fire(a)
    players.PlayerRemoving.fire(b)
end
for seed = first, first + count - 1 do
    play(seed)
    if seed % 40 == 0 or seed == first + count - 1 then
        collectgarbage("collect")
        assert(next(departed) == nil, `player retained after seed {seed}`)
    end
end
print(`Request checks passed: {total} messages, seeds {first} through {first + count - 1}`)
