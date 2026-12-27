--!strict
local Config = require("../src/shared/Config")
local Lifecycle = require("../src/shared/Lifecycle")
local UIState = require("../src/client/UI/Slice0UIState")

assert(UIState.formatBar("HP", 75, 100) == "HP 75/100")
assert(UIState.formatNumber(-1) == "0")
assert(UIState.cooldownRemaining(10, {["Dodge"] = 12}, "Dodge") == 2)
assert(UIState.cooldownRemaining(10, {["Dodge"] = 8}, "Dodge") == 0)
local actionCopy, actionCue = UIState.actionRejectCopy("InsufficientMana")
assert(actionCopy == "Not enough mana." and actionCue == "hatch")
local requestCopy, requestCue = UIState.requestRejectCopy("RateLimited")
assert(requestCopy == "Wait." and requestCue == "hourglass")
local revisions: {[string]: number} = {}
assert(UIState.isCurrent(revisions, "state", {version = 1, revision = 4}))
assert(not UIState.isCurrent(revisions, "state", {version = 1, revision = 3}))
assert(not UIState.isCurrent(revisions, "run", {version = 2, revision = 1}))
assert(UIState.isTellSnapshot({
    sourceId = "Stalker-1",
    tellId = "StalkerSwipe",
    duration = 0.55,
    startedAt = 10,
}))
assert(not UIState.isTellSnapshot({sourceId = "Stalker-1", tellId = "StalkerSwipe", duration = -1, startedAt = 10}))
assert(UIState.isEnemySnapshot({enemyId = "Stalker-1", archetypeId = "HollowStalker", health = 60, maxHealth = 60, isBoss = false}))
assert(not UIState.isEnemySnapshot({enemyId = "Stalker-1", archetypeId = "HollowStalker", health = "60", maxHealth = 60, isBoss = false}))
assert(UIState.isRejectSnapshot({reason = "Cooldown"}))
assert(not UIState.isRejectSnapshot("Cooldown"))
assert(UIState.isStateSnapshot({
    version = 1,
    level = 1,
    xp = 0,
    xpToNextLevel = 40,
    gold = 0,
    health = 100,
    maxHealth = 100,
    mana = 100,
    maxMana = 100,
    cooldownEndsAt = {},
    isDodging = false,
    isParrying = false,
    isBlocking = false,
    isStunned = false,
    activeStatuses = {},
}))
assert(not UIState.isStateSnapshot({
    version = 1,
    level = 1,
    xp = 0,
    xpToNextLevel = 40,
    gold = 0,
    health = 100,
    maxHealth = 100,
    mana = 100,
    maxMana = 100,
    cooldownEndsAt = false,
    isDodging = false,
    isParrying = false,
    isBlocking = false,
    isStunned = false,
    activeStatuses = {},
}))
assert(UIState.isRunSnapshot({
    version = 1,
    runId = "run-1",
    floor = 1,
    phase = "Combat",
    enemies = {},
}))
assert(UIState.isRunSnapshot({
    version = 1,
    runId = "run-1",
    floor = 1,
    phase = "Cleared",
    returnsAt = 15,
    enemies = {},
}))
assert(not UIState.isRunSnapshot({
    version = 1,
    runId = "run-1",
    floor = 1,
    phase = "Combat",
    returnsAt = 15,
    enemies = {},
}))
assert(not UIState.isRunSnapshot({
    version = 1,
    runId = "run-1",
    floor = 1,
    phase = "Cleared",
    returnsAt = math.huge,
    enemies = {},
}))
assert(not UIState.isRunSnapshot({version = 1, runId = "run-1", floor = 1, phase = "Unknown", enemies = {}}))
assert(not UIState.isRunSnapshot({version = 1, floor = 1, phase = "Cleared", enemies = {}}))
assert(UIState.victoryCountdownRemaining(15, 10) == 5)
assert(UIState.victoryCountdownRemaining(12.25, 10) == 2.25)
assert(UIState.victoryCountdownRemaining(9, 10) == 0)
assert(UIState.victoryCountdownRemaining(nil, 10) == nil)
local combatState = {
    revision = 5,
    health = 40,
    maxHealth = 100,
    mana = 55,
    maxMana = 100,
    level = 1,
    xp = 0,
    gold = 0,
}
local returnedState = {
    revision = 6,
    health = 100,
    maxHealth = 100,
    mana = 100,
    maxMana = 100,
    level = 1,
    xp = 0,
    gold = 0,
}
local identicalPaid = {
    revision = 7,
    health = 100,
    maxHealth = 100,
    mana = 100,
    maxMana = 100,
    level = 2,
    xp = 8,
    gold = 40,
}
local identicalPaidAgain = {
    revision = 8,
    health = 100,
    maxHealth = 100,
    mana = 100,
    maxMana = 100,
    level = 2,
    xp = 8,
    gold = 40,
}
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, returnedState, combatState, 5, 10, false))
assert(UIState.isVictoryReturnSnapshot("Cleared", 15, returnedState, combatState, 5, 10, true))
assert(UIState.isVictoryReturnSnapshot("Cleared", 15, returnedState, combatState, 5, 15, false))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, returnedState, combatState, 6, 15, false))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, identicalPaidAgain, identicalPaid, 6, 15, false))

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

local function assertFailed(ok: boolean, err: any, needle: string)
    assert(not ok, "expected boot to fail")
    assert(string.find(tostring(err), needle, 1, true), tostring(err))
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
local initOk, initErr = pcall(Lifecycle.boot, {a, b})
assertFailed(initOk, initErr, "[ASCEND] init failed: B")
assert(string.find(tostring(initErr), "init failure", 1, true), tostring(initErr))
assert(string.find(tostring(initErr), "foundation.luau", 1, true), tostring(initErr))
assert(table.concat(events) == "init A")

table.clear(events)
a.start = function(): () error("start failure") end
local startOk, startErr = pcall(Lifecycle.boot, {a, component("B")})
assertFailed(startOk, startErr, "[ASCEND] start failed: A")
assert(string.find(tostring(startErr), "start failure", 1, true), tostring(startErr))
assert(table.concat(events, ",") == "init A,init B")

table.clear(events)
local yieldingInit = component("YieldInit")
yieldingInit.init = function()
    table.insert(events, "init YieldInit")
    coroutine.yield()
end
local afterInit = component("AfterInit")
local yieldInitOk, yieldInitErr = pcall(Lifecycle.boot, {yieldingInit, afterInit})
assertFailed(yieldInitOk, yieldInitErr, "[ASCEND] init yielded: YieldInit")
assert(table.concat(events, ",") == "init YieldInit")

table.clear(events)
local yieldingStart = component("YieldStart")
yieldingStart.start = function()
    table.insert(events, "start YieldStart")
    coroutine.yield()
end
local afterStart = component("AfterStart")
local yieldStartOk, yieldStartErr = pcall(Lifecycle.boot, {yieldingStart, afterStart})
assertFailed(yieldStartOk, yieldStartErr, "[ASCEND] start yielded: YieldStart")
assert(table.concat(events, ",") == "init YieldStart,init AfterStart,start YieldStart")
print("Foundation checks passed")
