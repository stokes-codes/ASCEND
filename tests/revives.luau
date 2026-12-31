--!strict
-- Paid revives. A paid one is only taken when the player really stands again, and never twice.
local Revives = require("../src/server/Tower/Revives") :: any

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
    count += 1
    local ok, err = pcall(body)
    if not ok then
        table.insert(failures, name .. "\n    " .. tostring(err))
    end
end
local function equal(actual: any, expected: any, label: string?)
    if actual ~= expected then
        error(`{label or "value"}: expected {expected}, got {actual}`, 2)
    end
end

local function desk(options: any?): any
    local d: any = { product = 77, free = false, state = "Down", prompts = 0, revives = 0, holds = 0, here = true, credits = 0, now = 0, stands = true, waiters = {} }
    for key, value in options or {} :: any do
        d[key] = value
    end
    d.player = { name = "Ada" }
    d.service = Revives.new({
        product = d.product, isFree = d.free,
        stateOf = function() return d.state end,
        revive = function()
            if d.state ~= "Down" then
                return { ok = false, reason = "WrongPhase" } :: any
            end
            d.revives += 1
            d.state = "Arriving"
            return { ok = true }
        end,
        hold = function() d.holds += 1 end,
        prompt = function(_player: any, product: number)
            equal(product, 77)
            d.prompts += 1
        end,
        isHere = function(player: any) return d.here and not player.isGone end,
        wait = function() coroutine.yield() end,
        onCredits = function(_player: any, credits: number) d.credits = credits end,
    })
    -- The tower tells about every fall and every arrival, between two looks of the handler too.
    function d.fall()
        d.state = "Down"
        d.service.Changed(d.player, "Down")
    end
    function d.stand()
        d.state = "Fighting"
        d.service.Changed(d.player, "Fighting")
    end
    -- Runs a receipt until it answers. Every pass is one wait of the handler.
    function d.receipt(id: string, player: any?): any
        local receipt: any = { answer = nil }
        local thread = coroutine.create(function()
            receipt.answer = d.service.Receive(player or d.player, id)
        end)
        function receipt.pass(times: number?)
            for _ = 1, times or 1 do
                if receipt.answer == nil then
                    local ok, err = coroutine.resume(thread)
                    if not ok then
                        error(err)
                    end
                end
            end
        end
        receipt.pass()
        return receipt
    end
    return d
end

test("asking opens the purchase and holds the countdown, and gives nothing yet", function()
    local d = desk()
    equal(d.service.Offers(d.player), true)
    d.service.Ask(d.player)
    equal(d.prompts, 1)
    equal(d.holds, 1)
    equal(d.revives, 0)
end)
test("asking while standing, on the way or in the Sanctuary does nothing", function()
    for _, state in { "Fighting", "Arriving", "none" } do
        local d = desk({ state = state })
        d.service.Ask(d.player)
        equal(d.prompts + d.revives + d.holds, 0)
    end
end)
test("without a product nothing is offered, except for free in a test place", function()
    local d = desk({ product = 0 })
    equal(d.service.Offers(d.player), false)
    d.service.Ask(d.player)
    equal(d.prompts + d.revives, 0)
    local free = desk({ product = 0, free = true })
    equal(free.service.Offers(free.player), true)
    free.service.Ask(free.player)
    equal(free.prompts, 0)
    equal(free.revives, 1)
end)
test("a paid revive is granted only once the player stands", function()
    local d = desk()
    d.service.Ask(d.player)
    local receipt = d.receipt("p1")
    equal(d.revives, 1)
    receipt.pass(5)
    equal(receipt.answer, nil, "still on the way")
    d.stand()
    receipt.pass(2)
    equal(receipt.answer, true)
    equal(d.credits, 0)
end)
test("the same purchase never counts twice", function()
    local d = desk()
    d.service.Ask(d.player)
    local receipt = d.receipt("p1")
    d.stand()
    receipt.pass(2)
    d.fall()
    local again = d.receipt("p1")
    equal(again.answer, true)
    equal(d.revives, 1)
end)
test("the same receipt delivered again while the first waits is not a second revive", function()
    local d = desk({ state = "none" })
    local first, second = d.receipt("p1"), d.receipt("p1")
    equal(d.credits, 1)
    d.fall()
    d.service.Ask(d.player)
    first.pass(2)
    second.pass(2)
    equal(d.revives, 1)
    d.stand()
    first.pass(3)
    second.pass(3)
    equal(first.answer, true)
    equal(second.answer, true)
    equal(d.credits, 0)
end)
test("paid too late, it is kept and used at the next fall without paying again", function()
    local d = desk({ state = "none" })
    local receipt = d.receipt("p1")
    receipt.pass(20)
    equal(receipt.answer, nil)
    equal(d.credits, 1)
    d.fall()
    receipt.pass(20)
    equal(d.revives, 0, "the player decides when")
    d.service.Ask(d.player)
    equal(d.prompts, 0)
    receipt.pass(2)
    equal(d.revives, 1)
    d.stand()
    receipt.pass(2)
    equal(receipt.answer, true)
    equal(d.credits, 0)
end)
test("a player who leaves first has not used it, so it comes again", function()
    local d = desk({ state = "none" })
    local receipt = d.receipt("p1")
    d.here = false
    receipt.pass(2)
    equal(receipt.answer, false)
end)
test("a player who could not come back keeps the revive", function()
    local d = desk()
    d.service.Ask(d.player)
    local receipt = d.receipt("p1")
    d.state = "none"
    receipt.pass(3)
    equal(receipt.answer, nil)
    equal(d.credits, 1)
    d.fall()
    d.service.Ask(d.player)
    receipt.pass(2)
    d.stand()
    receipt.pass(2)
    equal(receipt.answer, true)
end)
test("two purchases are two revives", function()
    local d = desk({ state = "none" })
    local first, second = d.receipt("p1"), d.receipt("p2")
    equal(d.credits, 2)
    for round = 1, 2 do
        d.fall()
        d.service.Ask(d.player)
        first.pass(2)
        second.pass(2)
        equal(d.revives, round)
        d.stand()
        first.pass(3)
        second.pass(3)
        equal(d.credits, 2 - round)
    end
    equal(first.answer, true)
    equal(second.answer, true)
end)
test("whoever leaves is forgotten", function()
    local d = desk({ state = "none" })
    local receipt = d.receipt("p1")
    d.here = false
    receipt.pass(2)
    d.service.Forget(d.player)
    d.here = true
    d.fall()
    d.service.Ask(d.player)
    equal(d.prompts, 1, "nothing is left over from before")
end)

test("standing up and falling again between two looks still uses it up", function()
    local d = desk()
    d.service.Ask(d.player)
    local receipt = d.receipt("p1")
    d.stand()
    d.fall()
    receipt.pass(3)
    equal(receipt.answer, true)
    equal(d.credits, 0)
    equal(d.revives, 1)
end)
test("standing up and leaving between two looks still uses it up", function()
    local d = desk()
    d.service.Ask(d.player)
    local receipt = d.receipt("p1")
    d.stand()
    d.here = false
    receipt.pass()
    equal(receipt.answer, true)
end)
test("a late purchase from an earlier fall waits until the player asks", function()
    local d = desk()
    d.service.Ask(d.player)
    d.state = "none"
    d.fall()
    local receipt = d.receipt("p1")
    receipt.pass(5)
    equal(d.revives, 0)
    equal(d.credits, 1, "and the screen says that it is there")
    d.service.Ask(d.player)
    receipt.pass(2)
    equal(d.revives, 1)
    equal(d.prompts, 1, "not paid again")
end)
test("one press gets one revive, also with two late purchases", function()
    local d = desk()
    d.service.Ask(d.player)
    local first, second = d.receipt("p1"), d.receipt("p2")
    d.stand()
    first.pass()
    d.fall()
    second.pass(5)
    equal(d.revives, 1)
    equal(d.credits, 1)
end)
test("back on the server before the old visit is over, the purchase moves along", function()
    local d = desk({ state = "none" })
    local old = d.receipt("p1")
    local again = { name = "Ada" }
    local new = d.receipt("p1", again)
    d.player.isGone = true
    new.pass(2)
    old.pass(2)
    d.service.Forget(d.player)
    equal(old.answer, false)
    d.credits = 0
    new.pass(3)
    equal(new.answer, nil)
    equal(d.credits, 1)
    d.state = "Down"
    d.service.Changed(again, "Down")
    d.service.Ask(again)
    new.pass(2)
    d.service.Changed(again, "Fighting")
    new.pass(2)
    equal(new.answer, true)
end)
test("somebody who used a revive and left is not held in memory", function()
    local d = desk()
    d.service.Ask(d.player)
    local receipt = d.receipt("p1")
    d.stand()
    receipt.pass(2)
    d.service.Forget(d.player)
    local weak: any = setmetatable({ d.player }, { __mode = "v" })
    d.player, receipt = nil, nil
    local collect = (getfenv() :: any).collectgarbage
    collect("collect")
    equal(weak[1], nil)
end)

if #failures > 0 then
    error(`{#failures} of {count} revive checks failed:\n  {table.concat(failures, "\n  ")}`)
end
print(`Revive checks passed ({count})`)
