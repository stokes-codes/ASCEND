--!strict
-- Isolated proposals for #130. Never use the client hint as server authority.
local new = require("./Eligibility")

-- A replacement may be alive, inside the arena and owned by the same Player.
-- Only the body captured at settlement may complete this replay.
for _, elapsed in { 0, 3.999, 4, 4.469 } do
    local player, body, replacement = {}, {}, {}
    local start = new(player)
    local input = {
        player = player, character = body :: {}?, encounter = "first:1",
        alive = true, inside = true, atGate = true, choicePending = false, now = 100,
    }
    local first, entered = start(body, input.encounter, 1, input.now)
    assert(first(input) == "StartCrossing")
    input.now += 1.2
    assert(first(input) == "Advance" and entered(true))

    input.atGate = false
    input.encounter = "replay:1"
    input.now = 200
    local replay, finish = start(body, input.encounter, 1, input.now)
    assert(replay(input) == "Timer")
    input.character = replacement
    input.now += elapsed
    assert(replay(input) == "Release")
    assert(replay(input) == "Ignore" and not finish(true))

    -- The previous crossing remains earned, but only a fresh run can use it.
    input.encounter = "retry:1"
    local retry = start(replacement, input.encounter, 1, input.now)
    assert(retry(input) == "Timer")
    input.now += 4
    assert(retry(input) == "Advance" and retry(input) == "Ignore")
end

-- v31 can uncover the room before the next Combat snapshot arrives.
-- Gate discovery is asynchronous. Keep checking after uncover, but never
-- announce another room's gate or repeat the hint on a snapshot replay.
local function hintFor(encounter: string)
    local closed = false
    return function(current: string, phase: string, uncovered: boolean, gateRoom: string?, crossing: boolean): boolean
        if current ~= encounter or phase ~= "Cleared" or crossing then closed = true end
        if closed or not uncovered or gateRoom ~= encounter then return false end
        closed = true
        return true
    end
end

local id = "run:2"
local hint = hintFor(id)
assert(not hintFor(id)(id, "Securing", true, id, false))
assert(not hint(id, "Cleared", false, id, false))
assert(not hint(id, "Cleared", true, nil, false)) -- delayed replay, no gate
assert(not hint(id, "Cleared", true, "run:1", false))
assert(not hint("run:3", "Combat", true, id, false))
assert(not hint(id, "Cleared", true, id, false)) -- stale completion
local returned = hintFor(id)
assert(not returned(id, "Returned", true, id, false))
assert(not returned(id, "Cleared", true, id, false))
local crossing = hintFor(id)
assert(not crossing(id, "Cleared", true, id, true))
assert(not crossing(id, "Cleared", true, id, false))
local late = hintFor(id)
assert(not late(id, "Cleared", true, nil, false))
assert(late(id, "Cleared", true, id, false))
assert(not late(id, "Cleared", true, id, false))
print("Replay replacement and delayed gate hint model passed")
