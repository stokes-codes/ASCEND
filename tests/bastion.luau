--!strict
-- The Cliffside Bastion, the lobby Joshua picked on 2026-12-31: where everything stands, and the spots a team walks onto.
local Bastion = require("../src/shared/Bastion") :: any
local BayStep = require("../src/client/Effects/BayStep") :: any
local Modes = require("../src/shared/Modes") :: any

local count = 0
local function check(passed: any, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end
local function apart(a: { number }, b: { number }): number
    return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
end

-- The numbers --
check(Bastion.isOpen == false, "the new lobby waits for the models and for Joshua")
local places: { { number } } = { Bastion.spawn, Bastion.shop }
for _, gate in Bastion.gates do
    table.insert(places, gate.at)
end
for _, bay in Bastion.bays do
    table.insert(places, bay.at)
end
for _, at in Bastion.extras do
    table.insert(places, at)
end
for index, at in places do
    check(at[1] % 4 == 0 and at[2] % 4 == 0, `place {index} is off the artist's grid`)
    check(math.abs(at[1]) <= Bastion.width / 2 - 8 and math.abs(at[2]) <= Bastion.depth / 2 - 8, `place {index} is at the edge`)
end
-- One spot for each way to play, and none in another.
local seen: { [string]: boolean } = {}
for index, bay in Bastion.bays do
    local mode = Modes.get(bay.mode)
    check(mode ~= nil and not seen[bay.mode], `{bay.mode}: unknown or there twice`)
    seen[bay.mode] = true
    local gate = nil
    for _, other in Bastion.gates do
        gate = if other.world == mode.world then other else gate
    end
    check(apart(bay.at, gate.at) < 30, `{bay.mode}: far from its gate`)
    for other = index + 1, #Bastion.bays do
        check(apart(bay.at, Bastion.bays[other].at) >= Bastion.bayReach * 2 + 1, `{bay.mode}: touches the next spot`)
    end
    check(Bastion.bayAt(bay.at[1], bay.at[2]) == bay.mode, `{bay.mode}: standing on it`)
    check(Bastion.bayAt(bay.at[1] + Bastion.bayReach + 0.1, bay.at[2]) ~= bay.mode, `{bay.mode}: beside it`)
end
for _, mode in Modes.list do
    check(seen[mode.id], `{mode.id} has no spot`)
end
-- The gates open the picker for their world.
check(Bastion.gateAt(-40, -28) == "Solo" and Bastion.gateAt(40, -28) == "Limitless", "in the gates")
check(Bastion.gateAt(-40, -20) == nil and Bastion.gateAt(-40, -38) == nil and Bastion.gateAt(0, -28) == nil, "not in a gate")
check(Bastion.isAtShop(Bastion.shop[1] + 3, Bastion.shop[2]) and not Bastion.isAtShop(0, 36), "the shop")
-- The light of a portal stands before the middle of its gate. Whoever steps into it is through, and nobody before that.
for _, gate in Bastion.gates do
    local x, surface = gate.at[1], gate.at[2] + gate.front
    for _, side in { -3.9, 0, 3.9 } do
        check(Bastion.gateAt(x + side, surface - 0.1) ~= nil, `{gate.world}: walks through the light and nothing happens`)
        check(Bastion.gateAt(x + side, surface + 0.5) == nil, `{gate.world}: is taken before the light`)
        for step = 0, 20 do
            local z = surface - 0.1 - step * (gate.front - 0.1) / 20
            check(Bastion.gateAt(x + side, z) ~= nil and Bastion.bayAt(x + side, z) == nil, `{gate.world}: a gap on the way in at {z}`)
        end
    end
end
check(Bastion.bayAt(0, 36) == nil and Bastion.gateAt(0, 36) == nil, "whoever arrives has picked nothing")
-- Straight from the pad to a gate, nobody stands on a spot for long.
for _, gate in Bastion.gates do
    local on: { [string]: number } = {}
    local way = apart(Bastion.spawn, gate.at)
    for step = 0, math.floor(way * 10) do
        local share = step / 10 / way
        local bay = Bastion.bayAt(Bastion.spawn[1] + (gate.at[1] - Bastion.spawn[1]) * share, Bastion.spawn[2] + (gate.at[2] - Bastion.spawn[2]) * share)
        if bay then
            on[bay] = (on[bay] or 0) + 0.1 / 16
        end
    end
    for bay, seconds in on do
        check(seconds < BayStep.HOLD, `{bay} takes whoever walks to the gate`)
    end
end

-- Walking onto a spot --
local HOLD = BayStep.HOLD
local function at(bay: string?, waiting: string?, isHere: boolean?): any
    return { isHere = isHere ~= false, bay = bay, waiting = waiting }
end
-- Standing still picks it, once.
local step = BayStep.new()
check(step.step(0, at("Duo")) == nil and step.step(HOLD - 0.1, at("Duo")) == nil, "too early")
check(step.share(HOLD / 2) == 0.5, "how far along")
check(step.step(HOLD + 0.01, at("Duo")) == "Duo", "picked")
check(step.step(HOLD + 0.2, at("Duo")) == nil and step.step(9, at("Duo", "Duo")) == nil, "asked twice")
check(step.share(9) == 0, "nothing to fill up any more")
-- Stepping off stops the wait, once.
check(step.step(9.2, at(nil, "Duo")) == "Cancel" and step.step(9.4, at(nil, "Duo")) == nil, "stepped off")
check(step.step(9.6, at(nil)) == nil, "all quiet")
-- Walking across picks nothing.
step = BayStep.new()
check(step.step(0, at("Trio")) == nil and step.step(0.4, at(nil)) == nil and step.step(HOLD + 1, at("Trio")) == nil, "the time starts anew")
-- From one spot to the next: stop, then wait there.
step = BayStep.new()
step.step(0, at("Duo"))
check(step.step(HOLD, at("Duo")) == "Duo", "the first spot")
check(step.step(5, at("Squad", "Duo")) == "Cancel" and step.step(5.2, at("Squad")) == nil, "off to the next")
check(step.step(5.2 + HOLD, at("Squad")) == "Squad", "the next spot")
-- The button on the screen stops it too, and the spot does not start it again under their feet.
step = BayStep.new()
step.step(0, at("Duo"))
step.step(HOLD, at("Duo"))
step.step(3, at("Duo", "Duo"))
check(step.step(4, at("Duo")) == nil and step.step(4 + HOLD * 3, at("Duo")) == nil, "stopped by hand")
step.step(20, at(nil))
step.step(21, at("Duo"))
check(step.step(21 + HOLD, at("Duo")) == "Duo", "back on it")
-- Off before the server's answer came: it still stops as soon as it comes.
step = BayStep.new()
step.step(0, at("Duo"))
step.step(HOLD, at("Duo"))
check(step.step(HOLD + 0.1, at(nil)) == nil and step.step(HOLD + 0.3, at(nil, "Duo")) == "Cancel", "a late answer")
-- Whoever picked it on the screen may walk over the spots, and off them.
step = BayStep.new()
check(step.step(0, at(nil, "Squad")) == nil and step.step(1, at("Duo", "Squad")) == nil and step.step(1 + HOLD * 2, at("Duo", "Squad")) == nil, "already waiting")
check(step.step(9, at(nil, "Squad")) == nil, "not picked here")
-- The team is complete and is taken away. That is not stepping off, or they would be sent back.
step = BayStep.new()
step.step(0, at("Duo"))
step.step(HOLD, at("Duo"))
step.step(3, at("Duo", "Duo"))
check(step.step(4, at(nil, "Duo", false)) == nil and step.step(4.2, at(nil, nil, false)) == nil, "taken away")
check(step.step(90, at(nil)) == nil and step.step(91, at(nil, "Duo")) == nil, "an old pick is forgotten")
-- The server never took it. The next spot works all the same, and so does the same one after stepping off.
step = BayStep.new()
step.step(0, at("Duo"))
step.step(HOLD, at("Duo"))
step.step(3, at("Trio"))
local again: string? = nil
for tick = 0, 40 do
    again = again or step.step(3.2 + tick * 0.2, at("Trio"))
end
check(again == "Trio", "no answer, and the spots are dead")
-- A menu over the lobby: the wait goes on under it, and standing there picks nothing until it is closed again.
step = BayStep.new()
step.step(0, at("Duo"))
step.step(HOLD, at("Duo"))
step.step(3, at("Duo", "Duo"))
check(step.step(4, { isHere = true, isBusy = true, bay = "Duo", waiting = "Duo" }) == nil and step.step(5, at("Duo", "Duo")) == nil, "a menu is not a step off")
step = BayStep.new()
step.step(0, at("Duo"))
check(step.step(HOLD * 3, { isHere = true, isBusy = true, bay = "Duo" }) == nil, "picked behind a menu")
check(step.step(HOLD * 3 + 0.2, at("Duo")) == nil and step.step(HOLD * 4 + 0.01, at("Duo")) == "Duo", "the whole time again")

-- Found by Original Astra (hub 8252325167): the answer to a Cancel takes a moment. The next spot must not wait for ever.
step = BayStep.new()
step.step(0, at("Duo"))
step.step(HOLD, at("Duo"))
check(step.step(1.4, at("Trio", "Duo")) == "Cancel" and step.step(1.6, at("Trio", "Duo")) == nil and step.step(1.8, at("Trio")) == nil, "still leaving")
check(step.step(1.6 + HOLD - 0.01, at("Trio")) == nil and step.share(1.6 + HOLD / 2) > 0.4, "the time counts from the answer")
check(step.step(1.8 + HOLD, at("Trio")) == "Trio", "the next spot after a slow Cancel")
-- An answer from before that comes in between does not make it forget the spot.
step = BayStep.new()
step.step(0, at("Trio"))
step.step(HOLD, at("Trio"))
step.step(2, at("Trio", "Trio"))
check(step.step(2.2, at("Trio", "Duo")) == nil and step.step(2.4, at("Trio", "Trio")) == nil, "an old answer")
check(step.step(2.6, at(nil, "Trio")) == "Cancel", "stepped off after an old answer")
-- Picked in the menu instead, and off the spot: what the menu says stays, also when it is the same way again.
step = BayStep.new()
step.step(0, at("Trio"))
step.step(HOLD, at("Trio"))
step.step(2, at("Trio", "Trio"))
step.step(3, at("Trio", "Squad"))
check(step.step(4, at(nil, "Squad")) == nil and step.step(5, at(nil, "Trio")) == nil, "a menu pick is kept")
-- Lost their body while waiting. Whoever comes back somewhere else is off the spot; on the spot they go on waiting.
step = BayStep.new()
step.step(0, at("Duo"))
step.step(HOLD, at("Duo"))
step.step(2, at("Duo", "Duo"))
check(step.step(3, at(nil, "Duo", false)) == nil and step.step(6, at(nil, "Duo", false)) == nil, "nothing while gone")
check(step.step(7, at(nil, "Duo")) == "Cancel" and step.step(7.2, at(nil)) == nil, "back off the spot")
step = BayStep.new()
step.step(0, at("Duo"))
step.step(HOLD, at("Duo"))
check(step.step(1.4, at(nil, nil, false)) == nil and step.step(1.6, at(nil, "Duo", false)) == nil, "gone before the answer")
check(step.step(3, at(nil, "Duo")) == "Cancel", "the answer came meanwhile")
step = BayStep.new()
step.step(0, at("Duo"))
step.step(HOLD, at("Duo"))
check(step.step(1.4, at(nil, nil, false)) == nil and step.step(30, at(nil, nil, false)) == nil, "off to a run")
check(step.step(60, at(nil, "Duo")) == nil, "a pick from before the run is forgotten")

-- Lost their body with a Cancel on its way.
step = BayStep.new()
step.step(0, at("Duo"))
step.step(HOLD, at("Duo"))
step.step(2, at("Trio", "Duo"))
step.step(2.2, at(nil, "Duo", false))
check(step.step(2.4, at("Trio", "Duo")) == nil and step.step(2.6, at("Trio")) == nil and step.step(2.6 + HOLD, at("Trio")) == "Trio", "back on a spot")

-- Random walks over the spots, with slow answers and lost bodies. After some quiet seconds the server and the feet agree.
local function dice(seed: number): (number) -> number
    local state = seed * 7919 % 2147483646 + 1
    return function(high: number): number
        state = state * 48271 % 2147483647
        return high * state / 2147483647
    end
end
for seed = 1, tonumber((...)) or 300 do
    local random = dice(seed)
    local walker = BayStep.new()
    local places: { string | false } = { "Duo", "Trio", "LimitlessSquad", false }
    local bay: string | false, goneUntil = false :: string | false, -1
    -- In the order they were sent, as Roblox does it.
    local asks: { { at: number, what: string } }, news: { { at: number, what: string | false } } = {}, {}
    local server: string | false, client: string | false = false, false
    local slow = random(1.2)
    local moves = 0
    local last = 0
    for tick = 1, 600 do
        local now = tick * 0.2
        if tick < 540 and random(1) < 0.08 then
            bay = places[math.floor(random(#places - 1e-6)) + 1]
            moves += 1
            last = now
        elseif tick < 540 and random(1) < 0.01 then
            goneUntil, bay, last = now + random(5), false, now + 5
        end
        while asks[1] and asks[1].at <= now do
            local what = (table.remove(asks, 1) :: any).what
            local after: string | false = if what == "Cancel" then false else what
            if after ~= server then
                server = after
                table.insert(news, { at = now + random(slow), what = server })
            end
        end
        while news[1] and (news[1].at <= now) do
            client = (table.remove(news, 1) :: any).what
        end
        local isHere = now >= goneUntil
        local ask = walker.step(now, { isHere = isHere, bay = if isHere and bay then bay else nil, waiting = client or nil })
        if ask then
            table.insert(asks, { at = now + random(slow), what = ask })
        end
    end
    check(server == bay and client == bay, `walk {seed}: stands on {bay} after {moves} moves (last at {last} s), and the server has {server}`)
end
print(`Bastion checks passed ({count})`)
