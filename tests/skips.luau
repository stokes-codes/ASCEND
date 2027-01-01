--!strict
-- Paid floor skips. A purchase is used once, for the floor it was meant for, and never lost.
local Climb = require("../src/server/Tower/Climb") :: any
local EnemyTuning = require("../src/server/Enemies/Tuning") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any
local Skips = require("../src/server/Tower/Skips") :: any

local function check(passed: boolean, label: string)
    if not passed then error(label, 2) end
end
-- Every boss of the tower is on the list of floors that nobody can buy their way past.
for floor = 1, 100 do
    local hasBoss = false
    for _, wave in EnemyTuning.encounterAt(floor).waves do
        for _, slot in wave.slots or { { kind = "HollowStalker" } } do
            hasBoss = hasBoss or Kinds[slot.kind].isBoss
        end
    end
    check(not hasBoss or Climb.isMilestone(floor), `the boss of Floor {floor} can be skipped`)
end
check(Climb.isMilestone(1) and Climb.isMilestone(5) and not Climb.isMilestone(4) and not Climb.isMilestone(6), "scenes")

local function desk(product: number, isFree: boolean): any
    local d: any = { floor = 3, may = true, here = true, passes = 0, prompts = 0, credits = 0, player = {} }
    d.service = Skips.new({
        product = product, isFree = isFree,
        mayPass = function() return d.may end,
        floorOf = function() return d.floor end,
        pass = function()
            if not d.may then return { ok = false } end
            d.passes += 1
            d.floor += 1
            return { ok = true }
        end,
        prompt = function(_: any, id: number) check(id == product, "product") d.prompts += 1 end,
        isHere = function() return d.here end,
        wait = function() coroutine.yield() end,
        onCredits = function(_: any, credits: number) d.credits = credits end,
    })
    function d.receipt(id: string): any
        local receipt: any = {}
        local thread = coroutine.create(function() receipt.answer = d.service.Receive(d.player, id) end)
        function receipt.step()
            local ok, err = coroutine.resume(thread)
            check(ok, tostring(err))
        end
        receipt.step()
        return receipt
    end
    return d
end

-- No product yet: nothing in a live place, free in Studio.
local d = desk(0, false)
d.service.Ask(d.player)
check(d.passes == 0 and d.prompts == 0, "nothing is on sale")
d = desk(0, true)
d.service.Ask(d.player)
check(d.passes == 1 and d.floor == 4, "free in Studio")
d.may = false
d.service.Ask(d.player)
check(d.passes == 1, "a boss")

-- Nobody is asked for money in front of a boss.
d = desk(9, false)
d.may = false
d.service.Ask(d.player)
check(d.prompts == 0, "asked for money at a boss")
-- Bought and used at once.
d.may = true
d.service.Ask(d.player)
check(d.prompts == 1 and d.passes == 0, "only Roblox says what is paid")
local r = d.receipt("a")
check(d.passes == 1 and r.answer == true and d.credits == 0, "paid and used")
check(d.receipt("a").answer == true and d.passes == 1, "the same receipt twice")

-- The fight went on while the window was open, and the floor is another one now: the skip is kept.
d.service.Ask(d.player)
d.floor = 5
d.may = false
r = d.receipt("b")
check(r.answer == nil and d.passes == 1 and d.credits == 1, "kept")
d.service.Ask(d.player)
check(d.credits == 1 and d.passes == 1, "a kept skip is no way past a boss")
d.floor, d.may = 7, true
r.step()
check(d.passes == 1, "only when the player says so")
d.service.Ask(d.player)
check(d.passes == 2 and d.credits == 0 and d.prompts == 2, "the kept one first")
r.step()
check(r.answer == true, "now it is granted")

-- Won the floor while the window was open: not the floor that was meant.
d.service.Ask(d.player)
d.floor = 12
r = d.receipt("c")
check(d.passes == 2 and d.credits == 1, "another floor")
-- Leaves before using it: Roblox keeps it and brings it again.
d.here = false
r.step()
check(r.answer == false, "left")
d.service.Forget(d.player)
d.here = true
r = d.receipt("c")
check(r.answer == nil and d.credits == 1, "back again")
d.service.Ask(d.player)
r.step()
check(r.answer == true and d.passes == 3, "used after all")
-- Two kept ones are two skips.
local x, y = d.receipt("d"), d.receipt("e")
check(d.credits == 2, "two")
d.service.Ask(d.player)
d.service.Ask(d.player)
x.step()
y.step()
check(x.answer and y.answer and d.passes == 5 and d.credits == 0, "both used")
print("Paid skip checks passed")
