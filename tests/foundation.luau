--!strict
local Config = require("../src/shared/Config")
local Lifecycle = require("../src/shared/Lifecycle")

assert(Config.PrototypeFloors == 5 and Config.CheckpointInterval > Config.PrototypeFloors)
assert(table.concat(Config.StarterPowers, ",") == "Flame,Lightning,Frost")
assert(table.isfrozen(Config) and table.isfrozen(Config.StarterPowers))

local events: {string} = {}
local function component(name: string): Lifecycle.Component
    return {
        name = name,
        init = function() table.insert(events, "init " .. name) end,
        start = function() table.insert(events, "start " .. name) end,
    }
end

Lifecycle.boot({})
local a, b = component("A"), component("B")
assert(not pcall(Lifecycle.boot, {a, component("A")}))
assert(not pcall(Lifecycle.boot, {[1] = a, [3] = b}), "sparse list accepted")
assert(not pcall(Lifecycle.boot, {a, component("")}))
assert(not pcall(Lifecycle.boot, {a, {name = "B", init = b.init}} :: any))
assert(#events == 0)
Lifecycle.boot({a, b})
assert(table.concat(events, ",") == "init A,init B,start A,start B")

table.clear(events)
local list = {component("First"), component("Second")}
list[1].init = function()
    table.clear(list)
end
Lifecycle.boot(list)
assert(table.concat(events, ",") == "init Second,start First,start Second")

table.clear(events)
b.init = function(): () error("init failure") end
assert(not pcall(Lifecycle.boot, {a, b}))
assert(table.concat(events) == "init A")

table.clear(events)
a.start = function(): () error("start failure") end
assert(not pcall(Lifecycle.boot, {a, component("B")}))
assert(table.concat(events, ",") == "init A,init B")
print("Foundation checks passed")
