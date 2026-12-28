--!strict
local catalog = require("./solo/Catalog")
local validate = require("./solo/Trace")
local tuning = require("../src/server/Enemies/Tuning")
local hud = require("../src/client/UI/Slice0UIState")
local theme = require("../src/client/UI/Slice0UITheme")
local overlay = require("../src/client/UI/CutsceneOverlay").new(nil)

local expected = {
    "SS/SS", "SS/SC", "CCW", "SS/CCW", "B",
}
local codes: {[string]: string} = {HollowStalker = "S", AshCantor = "C", VaultWarden = "W", HollowSentinel = "B"}
for i, room in catalog.floors do
    local waves: {string} = {}
    for _, wave in room.waves do
        local key = ""
        for _, enemy in wave do key ..= codes[enemy] end
        table.insert(waves, key)
    end
    assert(table.concat(waves, "/") == expected[i], "review encounter composition")
end
assert(#catalog.floors[1].waves == #tuning.encounters[1].waves)
for i, wave in tuning.encounters[1].waves do
    assert(#catalog.floors[1].waves[i] == wave.count)
    assert(wave.spawnAfter == (if i == 1 then 0 else catalog.secondWaveAt))
end
for i, name in {"Cinderlock", "Glasscrown", "Riftmason", "The Uncrowned"} do
    assert(catalog.milestones[i * 25] == name)
end
assert(catalog.milestones[5] == nil)
local broken = table.clone(catalog.floors)
broken[2] = {name = "Muted Nave", waves = {{}}}
assert(not pcall(catalog.validate, broken))
broken[2] = {name = "Muted Nave", waves = {{"HollowSentinel"}}}
assert(not pcall(catalog.validate, broken))

local events: {validate.Event} = {}
local function emit(id: string, floor: number, phase: string, settled: boolean?)
    if phase ~= "Sanctuary" then
        assert(hud.isRunSnapshot({version = 1, runId = id, phase = phase, floor = floor, enemies = {}}))
    end
    table.insert(events, {run = id, floor = floor, phase = phase, settled = settled})
end

local function play(id: string, loseAt: number?)
    for floor = 1, 5 do
        local skips = 0
        overlay.show({onSkip = function() skips += 1 end})
        overlay.requestSkip()
        overlay.requestSkip()
        assert(skips == 1)
        overlay.hide()
        emit(id, floor, if floor == 5 then "Boss" else "Combat")
        if loseAt == floor then
            emit(id, floor, "Defeat")
            emit(id, floor, "Sanctuary")
            return
        end
        emit(id, floor, if floor == 5 then "Conquest" else "Cleared", true)
    end
    emit(id, 5, "Sanctuary")
end

for floor = 1, 5 do
    play(`loss-{floor}`, floor)
    play(`retry-{floor}`, nil)
end
validate(events)
overlay.destroy()
assert(string.upper(theme.copy.floorClear) == "FLOOR CLEARED")
assert(hud.canonicalSkipReturnPath() == "ASCEND.Network.SkipReturn")
assert(not hud.isRunSnapshot({version = 1, runId = "run", floor = 5, phase = "Conquest", enemies = {}, returnsAt = 5}))

local function reject(index: number, replacement: validate.Event)
    local bad = table.clone(events)
    bad[index] = replacement
    assert(not pcall(validate, bad), `accepted invalid event at {index}`)
end
reject(2, {run = "loss-1", floor = 1, phase = "Defeat", settled = true})
reject(4, {run = "loss-1", floor = 1, phase = "Combat"})
reject(5, {run = "retry-1", floor = 1, phase = "Cleared", settled = false})
reject(6, events[5])
reject(6, {run = "retry-1", floor = 3, phase = "Combat"})
reject(13, {run = "retry-1", floor = 5, phase = "Cleared", settled = true})
table.remove(events)
assert(not pcall(validate, events))
print("Solo QA passed: defeat on each floor, five full retries, stale and incomplete trace rejection")

-- Offline reference only. B01 confirmed these totals in #7, comment 8136176687.
local base: {[string]: {number}} = {
    HollowStalker = {12, 10}, AshCantor = {16, 25}, VaultWarden = {28, 25}, HollowSentinel = {120, 100},
}
local totals = {{48,40}, {57,55}, {72,75}, {110,95}, {120,100}}
local xp, gold = 0, 0
for i, room in catalog.floors do
    local scale = if room.temporaryBoss then 1 else 1 + (i - 1) / 10
    local earned, coins = 0, 0
    for _, wave in room.waves do
        for _, enemy in wave do
            earned += math.round(base[enemy][1] * scale)
            coins += base[enemy][2]
        end
    end
    assert(earned == totals[i][1] and coins == totals[i][2])
    xp += earned
    gold += coins
end
assert(xp == 407 and gold == 365)
