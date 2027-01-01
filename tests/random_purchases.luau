--!strict
-- luau tests/random_purchases.luau -a 1000 [first seed]
-- Offline only. The shop and receipt services are real. Product numbers below are
-- local doubles. The ledger counts arrivals in the world, independently of Receive.
local Revives = require("../src/server/Tower/Revives") :: any
local Store = require("../src/server/Store/StoreService") :: any
local gamesArg, firstArg = ...
local games, first = tonumber(gamesArg) or 40, tonumber(firstArg) or 1
assert(games >= 1 and games % 1 == 0 and first >= 1 and first % 1 == 0, "expected positive integer count and seed")
local seen: { [string]: number } = {}
local function note(key: string)
    seen[key] = (seen[key] or 0) + 1
end

local function play(seed: number): (any, any)
    local value = seed * 7919 % 2147483646 + 1
    local function pick(n: number): number
        value = value * 48271 % 2147483647
        return 1 + value % n
    end
    local step = 0
    local function check(ok: any, why: string)
        if not ok then error(`seed {seed}, step {step}: {why}`, 0) end
    end
    local everybody = setmetatable({} :: { [any]: string }, { __mode = "k" })
    local jobs: { thread } = {}
    local function resume(job: thread)
        local ok, message = coroutine.resume(job)
        if not ok then error(message, 0) end
        if coroutine.status(job) == "suspended" then table.insert(jobs, job) end
    end
    local function start(fn: () -> ())
        resume(coroutine.create(fn))
    end
    -- Each waiter wakes once per round, in a different order.
    local function poll()
        local batch = jobs
        jobs = {}
        while #batch > 0 do
            resume(table.remove(batch, pick(#batch)) :: thread)
        end
    end
    local function wait() coroutine.yield() end
    local function here(p: any): boolean return p.here end
    local owner: { [string]: number } = {}
    local used: { [string]: boolean } = {}
    local acknowledged: { [string]: boolean } = {}
    local delivering: { [thread]: string } = {}
    local draining = false
    local revives: any
    local function land(p: any)
        local id = p.rising
        check(id and not used[id], "landing twice")
        used[id] = true
        p.state, p.rising = "Fighting", nil
        revives.Changed(p, "Fighting")
        note("landed")
    end
    revives = Revives.new({
        product = 1, isFree = false, isHere = here, wait = wait,
        stateOf = function(p: any) return p.state end,
        prompt = function(p: any)
            check(p.state == "Down", "prompt outside a fall")
            note("prompt")
        end,
        hold = function(p: any) check(p.state == "Down", "held outside a fall") end,
        onCredits = function(p: any, credits: number) p.credits = credits end,
        revive = function(p: any)
            local id = delivering[coroutine.running()]
            check(id and owner[id] == p.UserId and p.here, "wrong receipt owner")
            check(p.state == "Down" and not p.rising and not used[id], "duplicate or invalid revive")
            if not draining and pick(4) == 1 then
                note("refused")
                return { ok = false }
            end
            p.rising, p.state = id, "Arriving"
            if not draining and pick(5) == 1 then
                note("synchronous arrival")
                land(p)
            end
            return { ok = true }
        end,
    })
    local function deliver(p: any, id: string)
        note(if owner[id] then "duplicate" else "new")
        check(not owner[id] or owner[id] == p.UserId, "receipt changed owner")
        owner[id] = p.UserId
        start(function()
            local job = coroutine.running()
            delivering[job] = id
            local granted = revives.Receive(p, id)
            delivering[job] = nil
            if granted == true then
                check(used[id], `{id} acknowledged before landing`)
                acknowledged[id] = true
            else
                check(not p.here and granted == false, `{id} abandoned while present`)
            end
        end)
    end
    local function down(p: any)
        p.state, p.rising = "Down", nil
        revives.Changed(p, "Down")
    end
    local passes = {
        { id = "red", passId = 1, gives = { "redCape", "trail" } },
        { id = "blue", passId = 2, gives = { "blueCape" } },
    }
    local looks = { redCape = { slot = "Cape" }, blueCape = { slot = "Cape" }, trail = { slot = "Trail" } }
    local store = Store.new({
        passes = passes, looks = looks, isHere = here, isFree = false, wait = wait,
        prompt = function() note("buy") end,
        ownsPass = function(p: any, id: number)
            local answer = p.entitled[id]
            wait()
            if pick(5) == 1 then
                note("load failure")
                error("simulated outage")
            end
            return answer == true
        end,
        onChanged = function(p: any, owned: { string }, worn: { [string]: string })
            check(p.here, "late shop callback after leaving")
            for i, pass in passes do
                local has = table.find(owned, pass.id) ~= nil
                check(not has or p.entitled[i], "unverified pass")
                for _, look in pass.gives do
                    local slot = (looks :: any)[look].slot
                    if worn[slot] == look then
                        check(has and p.entitled[i], "wearing unowned look")
                        note("worn")
                    end
                end
            end
            p.worn, p.owned = worn, owned
        end,
    })
    local rights: { [number]: { boolean } } = { { true, false }, { false, true } }
    local function join(user: number): any
        local p: any = { UserId = user, here = true, credits = 0, entitled = rights[user], worn = {}, owned = {} }
        everybody[p] = `user {user} joined at {step}`
        start(function() store.Load(p) end)
        -- The first ownership lookup has yielded.
        local id = passes[pick(2)].id
        store.Buy(p, id)
        local rejected = false
        start(function()
            local result = store.Wear(p, id)
            rejected = not result.ok and result.reason == "NotOwned"
        end)
        check(rejected, "wear not rejected before first confirmation")
        store.TakeOff(p, id)
        return p
    end
    local function leave(p: any)
        p.here = false
        store.Forget(p)
    end
    local function replay(p: any)
        for id, user in owner do
            if user == p.UserId then deliver(p, id) end
        end
    end
    local players = { join(1), join(2) }
    local function audit(p: any)
        local balance = 0
        for id, user in owner do
            if user == p.UserId then
                if used[id] then
                    check(acknowledged[id], `{id} landed without acknowledgement`)
                else
                    balance += 1
                end
            end
        end
        check(p.credits + (if p.rising then 1 else 0) == balance, `user {p.UserId} expected {balance} credits including arrivals, got {p.credits} and {p.rising}`)
        for slot, look in p.worn do
            local info = (looks :: any)[look]
            local i = if look == "blueCape" then 2 else 1
            check(info and info.slot == slot and p.entitled[i] and table.find(p.owned, passes[i].id), "wrong look")
        end
    end
    for tick = 1, 120 do
        step = tick
        local user, action, i = pick(2), pick(12), pick(2)
        local p = players[user]
        local pass = passes[i]
        if action <= 2 then
            local id = `{user}-{pick(8)}`
            deliver(p, id)
            if pick(2) == 1 then deliver(p, id) end
        elseif action == 3 then
            note(p.state or "home")
            revives.Ask(p)
        elseif action == 4 then
            if p.rising and pick(3) ~= 1 then land(p) else down(p) end
        elseif action == 5 then
            if p.rising then land(p) end
            p.state = nil
        elseif action == 6 then
            leave(p)
            local nextVisit = join(user)
            players[user] = nextVisit
            replay(nextVisit)
            if pick(2) == 1 then poll() end
            revives.Forget(p)
            note("rejoin")
        elseif action == 7 then
            store.Buy(p, pass.id)
        elseif action == 8 then
            start(function() store.Wear(p, pass.id) end)
        elseif action == 9 then
            store.TakeOff(p, pass.id)
        elseif action == 10 then
            if pick(2) == 1 then p.entitled[i] = true end
            start(function() store.Purchased(p, i, true) end)
        elseif action == 11 then
            start(function() store.Load(p) end)
        elseif p.rising then
            land(p)
            down(p)
        else
            down(p)
            revives.Ask(p)
        end
        -- A waiter that wakes before the previous visit is forgotten may
        -- need a second poll to observe the transfer.
        poll()
        poll()
        for _, active in players do audit(active) end
    end
    -- Spend every remaining credit without new deliveries, then replay all IDs.
    draining = true
    for _, p in players do
        for _ = 1, 9 do
            if p.rising then land(p) end
            if p.credits == 0 then break end
            down(p)
            revives.Ask(p)
            poll()
        end
        poll()
        audit(p)
        check(not p.rising and p.credits == 0, "could not spend every credit")
        replay(p)
        audit(p)
        leave(p)
        revives.Forget(p)
    end
    for _ = 1, 12 do poll() end
    check(#jobs == 0 and next(delivering) == nil, "a waiter never ended")
    return everybody, { revives, store }
end

local collect = (getfenv() :: any).collectgarbage
for seed = first, first + games - 1 do
    local everybody, services = play(seed)
    collect("collect")
    local _, held = next(everybody)
    assert(not held and services, `seed {seed}: retained {held}`)
end
if gamesArg then
    for key, count in seen do print(key, count) end
end
if not gamesArg then
    for _, key in { "prompt", "new", "duplicate", "refused", "synchronous arrival", "rejoin", "load failure",
        "worn", "buy", "home", "Down", "Arriving", "Fighting" } do
        assert(seen[key], `missing coverage: {key}`)
    end
end
print(`Random purchases passed: {games}`)
