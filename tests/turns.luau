--!strict
-- Whose turn it is in a crowd, step by step with a clock moved by hand.
local Turns = require("../src/server/Enemies/Turns") :: any

local failures: { string }, count = {}, 0
local function test(name: string, body: () -> ())
    count += 1
    local ok, err = pcall(body)
    if not ok then
        table.insert(failures, `{name}\n    {err}`)
    end
end
local function equal(actual: any, expected: any, label: string?)
    if actual ~= expected then
        error(`{label or "value"}: expected {expected}, got {actual}`, 2)
    end
end

-- Asks for every one of them, in this order, on every step until `till`. Nobody is let through unless the moment is free.
local STEP = 1 / 60
local function asks(turns: any, from: number, till: number, ids: { string }, isFree: boolean): { string }
    local went = {}
    for step = 1, math.round((till - from) / STEP) do
        for _, id in ids do
            if turns.ask(id, isFree, from + step * STEP) then
                table.insert(went, id)
            end
        end
    end
    return went
end

test("alone or in a free moment nobody waits", function()
    local turns = Turns.new(1.5)
    equal(turns.ask("a", true, 0), true)
    equal(turns.ask("a", true, 0), true)
    equal(turns.ask("b", true, 0), true)
end)
test("a moment that is not free is nobody's", function()
    equal(#asks(Turns.new(1.5), 0, 20, { "a", "b" }, false), 0)
end)
test("who was ready for longer than the patience goes first", function()
    local turns = Turns.new(1.5)
    asks(turns, 0, 2, { "a" }, false)
    equal(turns.ask("b", true, 2), false)
    equal(turns.ask("a", true, 2), true)
    equal(turns.ask("b", true, 2), true, "after it")
end)
test("before that the first to ask goes", function()
    local turns = Turns.new(1.5)
    asks(turns, 0, 1.4, { "a" }, false)
    equal(turns.ask("b", true, 1.4), true)
end)
test("the longest wait comes first, whoever asks first", function()
    local turns = Turns.new(1.5)
    asks(turns, 0, 1, { "a" }, false)
    asks(turns, 1, 4, { "b", "a" }, false)
    equal(turns.ask("b", true, 4), false)
    equal(turns.ask("a", true, 4), true)
    equal(turns.ask("b", true, 4), true)
end)
test("a turn ends the wait", function()
    local turns = Turns.new(1.5)
    asks(turns, 0, 3, { "a" }, false)
    equal(turns.ask("a", true, 3), true)
    equal(turns.ask("a", false, 3.1), false)
    equal(turns.ask("b", true, 3.1), true)
end)
-- Once every one of them held the other to be first, and nobody attacked any more.
test("two who began to wait at once never hold each other up", function()
    for _, ids in { { "a", "b" }, { "b", "a" }, { "a", "b", "c", "d" } } do
        local turns = Turns.new(1.5)
        asks(turns, 0, 5, ids, false)
        local went = asks(turns, 5, 5 + STEP, ids, true)
        equal(#went >= 1, true, `{#ids} waiting, somebody goes`)
    end
end)
test("who is not ready holds up nobody", function()
    local turns = Turns.new(1.5)
    asks(turns, 0, 3, { "a" }, false)
    equal(turns.ask("b", true, 3.2), false, "just now it was")
    equal(turns.ask("b", true, 3.3), true)
end)
test("a wait goes on where it stopped, and the time between does not count", function()
    local turns = Turns.new(1.5)
    asks(turns, 0, 1, { "a" }, false)
    -- Away for 10 s. With those it would be long past the patience.
    asks(turns, 11, 11.4, { "a" }, false)
    equal(turns.ask("b", true, 11.4), true, "1.4 s in all")
    asks(turns, 11.4, 11.7, { "a" }, false)
    equal(turns.ask("b", true, 11.7), false, "1.7 s in all")
    equal(turns.ask("a", true, 11.7), true)
end)
test("the dead wait for nothing", function()
    local turns = Turns.new(1.5)
    asks(turns, 0, 3, { "a" }, false)
    turns.forget("a")
    equal(turns.ask("b", true, 3), true)
end)

if #failures > 0 then
    error(`{#failures} of {count} turn tests failed:\n{table.concat(failures, "\n")}`, 0)
end
print(`Turn tests passed: {count}`)
