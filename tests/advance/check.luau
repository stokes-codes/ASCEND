--!strict
local new = require("./Eligibility")
local owner, other, body = {}, {}, {}
local function sample(): any
    return {
        player = owner, character = body, encounter = "a:1", alive = true,
        inside = true, atGate = false, choicePending = false, now = 100,
    }
end

-- A crossing can finish before a yielding room loader fails or is superseded.
for _, outcome in {"failed", "superseded", "reset"} do
    local session = new(owner)
    local input = sample()
    local poll, complete = session(body, input.encounter, 1, input.now)
    assert(not complete(true))
    input.atGate = true
    assert(poll(input) == "StartCrossing")
    input.now += 1.2
    assert(poll(input) == "Advance" and poll(input) == "Ignore")
    if outcome == "failed" then
        assert(not complete(false) and not complete(true))
    elseif outcome == "reset" then
        input.character = nil
        assert(poll(input) == "Release" and not complete(true))
        input.character = body
    end
    input.atGate = false
    input.encounter = "retry:1"
    local retry = session(body, input.encounter, 1, input.now)
    assert(not complete(true))
    assert(retry(input) == "Gate")
end

local start = new(owner)
local s = sample()
local first, finish = start(body, "a:1", 1, 100)
s.now = 200
assert(first(s) == "Gate")
s.atGate = true
s.player = other
assert(first(s) == "Ignore")
s.player = owner
s.encounter = "a:2"
assert(first(s) == "Ignore")
s.encounter = "a:1"
s.choicePending = true
assert(first(s) == "Choose")
s.choicePending = false
assert(first(s) == "StartCrossing")
assert(first(s) == "Crossing")
s.atGate = false
s.now = 201.199
assert(first(s) == "Crossing")
s.now = 201.2
s.player = other
assert(first(s) == "Ignore")
s.player = owner
assert(first(s) == "Advance" and first(s) == "Ignore")
assert(finish(true) and not finish(true))
s.encounter = "b:1"
local replay = start(body, s.encounter, 1, 202)
s.now = 205.999
assert(replay(s) == "Timer")
s.now = 206
s.choicePending = true
assert(replay(s) == "Choose")
s.choicePending = false
assert(replay(s) == "Advance" and replay(s) == "Ignore")
assert(new(owner)(body, s.encounter, 1, 206)(s) == "Gate")
s.encounter = "b:2"
local abandoned = start(body, s.encounter, 2, 206)
assert(abandoned(s) == "Gate")
s.atGate = true
assert(abandoned(s) == "StartCrossing")
local nextRun = start(body, "c:2", 2, 206)
assert(abandoned(s) == "Ignore" and nextRun(s) == "Ignore")
s.encounter = "c:2"
s.atGate = false
assert(nextRun(s) == "Gate")
s.encounter = "c:5"
assert(start(body, s.encounter, 5, 206)(s) == "Terminal")
for _, crossing in {false, true} do
    for _, fault in {"dead", "fall", "respawn", "leave"} do
        local input = sample()
        local session = new(owner)
        local decision = session(body, input.encounter, 1, 100)
        if crossing then
            input.atGate = true
            assert(decision(input) == "StartCrossing")
            input.now += 1.2
        end
        if fault == "dead" then input.alive = false
        elseif fault == "fall" then input.inside = false
        elseif fault == "respawn" then input.character = {}
        else input.character = nil end
        input.atGate = true
        assert(decision(input) == "Release")
        assert(decision(sample()) == "Ignore")
        assert(session(body, input.encounter, 1, 100)(sample()) == "Gate")
    end
end
print("Advance policy passed: first crossing, replay, terminal, stale and interrupted transitions")

-- Probe the existing #124 settlement boundary only. Do not run a second Tower.
local harness = require("../tower_service")
for _, outcome in {"paid", "duplicate", "pending", "timeout"} do
    local t = harness.tower()
    local id = t.begin()
    t.service.OnEncounterCleared(id)
    assert(harness.last(t).phase == "Securing")
    if outcome == "duplicate" then t.grantResult = { ok = false, reason = "Duplicate" }
    elseif outcome ~= "paid" then t.grantResult = { ok = false, reason = "Unavailable" } end
    t.service.Step()
    if outcome == "timeout" then
        t.play(110.1)
        t.grantResult = { ok = true }
        t.play(116)
        assert(harness.last(t).phase == "Returned")
    end
    local snapshot = harness.last(t)
    local eligible = snapshot.phase == "Cleared"
    assert(eligible == (outcome == "paid" or outcome == "duplicate"))
    if eligible then
        local input = sample()
        input.player, input.encounter = t.player, id
        local poll = new(t.player)(body, id, snapshot.floor, t.now)
        assert(poll(input) == "Gate")
    end
end
print("Tower settlement boundary passed: paid, settled duplicate, pending, timeout with late success")
