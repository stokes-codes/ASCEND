--!strict
-- Slice 0 combat rules. Expected values come from docs/SLICE_0_VERTICAL_SLICE.md, not from Tuning.
local ActionRequest = require("../src/server/Combat/ActionRequest") :: any
local HitShape = require("../src/server/Combat/HitShape")
local PlayerCombat = require("../src/server/Combat/PlayerCombat")
local DodgeLimit = require("../src/server/Combat/DodgeLimit") :: any
local StateWatch = require("../src/server/Combat/StateWatch") :: any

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
local function near(actual: any, expected: number, label: string?)
    if type(actual) ~= "number" or math.abs(actual - expected) > 1e-4 then
        error(`{label or "value"}: expected about {expected}, got {actual}`, 2)
    end
end

local FORWARD = vector.create(0, 0, -1)
local NAN = 0 / 0

---- ActionRequest

local function rejected(payload: any, reason: string, facing: vector?)
    local result = ActionRequest.parse(payload, facing or FORWARD)
    equal(result and result.ok, false, "ok")
    equal(result.reason, reason, "reason")
    return result
end

test("a valid action is accepted with a unit aim", function()
    local result = ActionRequest.parse({ actionId = "Basic", aim = vector.create(0, 0, -5), requestId = "r1" }, FORWARD)
    equal(result and result.ok, true, "ok")
    equal(result.request.actionId, "Basic")
    equal(result.request.aim, FORWARD)
    equal(result.request.requestId, "r1")
    equal(result.request.released, false)
end)
test("non-table payloads, unknown actions and unknown fields are Invalid", function()
    rejected(nil, "Invalid")
    rejected("Basic", "Invalid")
    rejected({ actionId = "Fly", aim = FORWARD }, "Invalid")
    rejected({ actionId = 1, aim = FORWARD }, "Invalid")
    rejected({ actionId = "Basic", aim = FORWARD, damage = 999 }, "Invalid")
    rejected({ actionId = "Basic", aim = FORWARD, targetId = "enemy" }, "Invalid")
end)
test("missing, non-vector, nonfinite, overflowing and near-zero aim are Invalid", function()
    rejected({ actionId = "Basic" }, "Invalid")
    rejected({ actionId = "Basic", aim = { X = 0, Y = 0, Z = 1 } }, "Invalid")
    for _, aim in { vector.create(NAN, 0, 1), vector.create(math.huge, 0, 0), vector.create(0, -math.huge, 0),
        vector.create(3e38, 3e38, 0), vector.zero, vector.create(0, 0, 0.0005) } do
        rejected({ actionId = "Basic", aim = aim }, "Invalid")
    end
end)
test("requestId is capped at 36 bytes and a bad one is never echoed", function()
    local id = string.rep("a", 36)
    equal(ActionRequest.parse({ actionId = "Basic", aim = FORWARD, requestId = id }, FORWARD).request.requestId, id)
    equal(rejected({ actionId = "Basic", aim = FORWARD, requestId = id .. "a" }, "Invalid").requestId, nil)
    equal(rejected({ actionId = "Basic", aim = FORWARD, requestId = 7 }, "Invalid").requestId, nil)
end)
test("a rejection echoes a valid action and requestId", function()
    local result = rejected({ actionId = "Basic", aim = vector.zero, requestId = "r2" }, "Invalid")
    equal(result.actionId, "Basic")
    equal(result.requestId, "r2")
end)
test("released is a boolean accepted on Block only", function()
    equal(ActionRequest.parse({ actionId = "Block", aim = FORWARD, released = true }, FORWARD).request.released, true)
    rejected({ actionId = "Block", aim = FORWARD, released = 1 }, "Invalid")
    rejected({ actionId = "Basic", aim = FORWARD, released = true }, "Invalid")
    rejected({ actionId = "Basic", aim = FORWARD, released = false }, "Invalid")
end)
test("dodge aim is flattened", function()
    local result = ActionRequest.parse({ actionId = "Dodge", aim = vector.create(3, 9, 0) }, FORWARD)
    equal(result.request.aim, vector.create(1, 0, 0))
end)
test("near-zero or vertical dodge aim uses flattened server facing", function()
    local tilted = vector.create(0, 5, 2)
    for _, aim in { vector.zero, vector.create(0, 1, 0) } do
        equal(ActionRequest.parse({ actionId = "Dodge", aim = aim }, tilted).request.aim, vector.create(0, 0, 1))
    end
end)
test("dodge still rejects nonfinite aim, and has no direction without usable facing", function()
    rejected({ actionId = "Dodge", aim = vector.create(NAN, 0, 0) }, "Invalid")
    rejected({ actionId = "Dodge", aim = vector.zero }, "Unavailable", vector.create(0, 1, 0))
    local missing = ActionRequest.parse({ actionId = "Dodge", aim = vector.zero }, nil)
    equal(missing.reason, "Unavailable")
end)

---- HitShape

local function at(degrees: number, distance: number): vector
    local angle = math.rad(degrees)
    return vector.create(math.sin(angle) * distance, 0, -math.cos(angle) * distance)
end
test("a 50 degree arc reaches 25 degrees to each side", function()
    for _, side in { 1, -1 } do
        equal(HitShape.inArc(vector.zero, FORWARD, at(24.9 * side, 5), 8, 50), true)
        equal(HitShape.inArc(vector.zero, FORWARD, at(25.1 * side, 5), 8, 50), false)
    end
end)
test("reach is inclusive and measured from the origin", function()
    local origin = vector.create(100, 0, 100)
    equal(HitShape.inArc(origin, FORWARD, origin + at(0, 8), 8, 50), true)
    equal(HitShape.inArc(origin, FORWARD, origin + at(0, 8.01), 8, 50), false)
end)
test("targets behind miss a narrow arc and hit a full circle", function()
    equal(HitShape.inArc(vector.zero, FORWARD, at(180, 3), 8, 80), false)
    equal(HitShape.inArc(vector.zero, FORWARD, at(180, 3), 8, 360), true)
end)
test("arcs wider than 180 degrees are measured correctly", function()
    equal(HitShape.inArc(vector.zero, FORWARD, at(119, 3), 8, 240), true)
    equal(HitShape.inArc(vector.zero, FORWARD, at(121, 3), 8, 240), false)
end)
test("aim pitch does not narrow the arc, but height counts toward reach", function()
    equal(HitShape.inArc(vector.zero, vector.create(0, -3, -1), at(20, 5), 8, 50), true)
    equal(HitShape.inArc(vector.zero, FORWARD, vector.create(0, 7, -5), 8, 50), false)
end)
test("an overlapping target is hit and a vertical aim has no arc", function()
    equal(HitShape.inArc(vector.zero, FORWARD, vector.zero, 8, 50), true)
    equal(HitShape.inArc(vector.zero, vector.create(0, 1, 0), at(0, 5), 8, 50), false)
end)

---- PlayerCombat

local function request(actionId: string, released: boolean?): any
    return { actionId = actionId, aim = FORWARD, released = released == true }
end
local function act(state: any, actionId: string, now: number, released: boolean?): any
    local result = PlayerCombat.tryAction(state, request(actionId, released), now)
    assert(result, "no result")
    return result
end
local function accept(state: any, actionId: string, now: number, released: boolean?): any
    local result = act(state, actionId, now, released)
    if not result.ok then
        error(`{actionId} at {now}: rejected as {result.reason}`, 2)
    end
    return result
end
local function refuse(state: any, actionId: string, now: number, reason: string)
    local result = act(state, actionId, now)
    if result.ok then
        error(`{actionId} at {now}: expected {reason}, was accepted`, 2)
    end
    equal(result.reason, reason, `{actionId} at {now}`)
end
local function hit(state: any, amount: number, hitAt: number, frontal: boolean?, grace: number?): any
    return PlayerCombat.resolveHit(state, { amount = amount, hitAt = hitAt, frontal = frontal ~= false }, grace or 0)
end
local function manaAt(state: any, now: number): number
    PlayerCombat.advance(state, now)
    return state.mana
end

test("a new player has full Slice 0 stats", function()
    local state = PlayerCombat.new(100)
    equal(state.health, 100)
    equal(state.mana, 100)
    equal(state.dead, false)
end)
test("the combo runs 10, 12, 18 and wraps", function()
    local state = PlayerCombat.new(100)
    local damages, arcs, reaches, windups, actives = {}, {}, {}, {}, {}
    for i = 0, 3 do
        local attack = accept(state, "Basic", 100 + i * 0.3).attack
        table.insert(damages, attack.damage)
        table.insert(arcs, attack.arcDegrees)
        table.insert(reaches, attack.reach)
        table.insert(windups, attack.windup)
        table.insert(actives, attack.active)
    end
    equal(table.concat(damages, ","), "10,12,18,10")
    equal(table.concat(arcs, ","), "50,50,80,50")
    equal(table.concat(reaches, ","), "8,8,10,8")
    equal(table.concat(windups, ","), "0.08,0.08,0.12,0.08")
    equal(table.concat(actives, ","), "0.12,0.12,0.16,0.12")
end)
test("Basic waits 0.28 s between hits", function()
    local state = PlayerCombat.new(100)
    accept(state, "Basic", 100)
    near(state.cooldownEndsAt.Basic, 100.28)
    refuse(state, "Basic", 100.27, "Cooldown")
    accept(state, "Basic", state.cooldownEndsAt.Basic)
end)
test("the combo resets after 0.70 s without a Basic", function()
    local state = PlayerCombat.new(100)
    accept(state, "Basic", 100)
    equal(accept(state, "Basic", 100.69).attack.damage, 12)
    equal(accept(state, "Basic", 101.4).attack.damage, 10)
end)
test("Cinder Sweep costs 22 mana, cools down for 5 s and carries Burn", function()
    local state = PlayerCombat.new(100)
    local attack = accept(state, "Skill1", 100).attack
    equal(attack.damage, 22)
    equal(attack.arcDegrees, 70)
    equal(attack.reach, 16)
    equal(attack.windup, 0.18)
    equal(attack.active, 0.10)
    equal(attack.burn.damagePerTick, 4)
    equal(attack.burn.tickInterval, 1)
    equal(attack.burn.ticks, 3)
    near(state.mana, 78)
    refuse(state, "Skill1", 104.99, "Cooldown")
    accept(state, "Skill1", 105)
end)
test("locked skills are Unavailable", function()
    local state = PlayerCombat.new(100)
    for _, id in { "Skill2", "Skill3", "Ultimate" } do
        refuse(state, id, 100, "Unavailable")
    end
end)
test("Dodge moves 12 studs in 0.28 s, costs 10 and cools down for 1.10 s", function()
    local state = PlayerCombat.new(100)
    local dash = accept(state, "Dodge", 100).dash
    equal(dash.distance, 12)
    equal(dash.duration, 0.28)
    equal(dash.direction, FORWARD)
    near(state.mana, 90)
    refuse(state, "Dodge", 101.09, "Cooldown")
    accept(state, "Dodge", 101.11)
end)
test("spending needs enough mana and a refused action costs nothing", function()
    local state = PlayerCombat.new(100)
    state.mana = 9
    refuse(state, "Dodge", 100, "InsufficientMana")
    refuse(state, "Skill1", 100, "InsufficientMana")
    near(state.mana, 9)
    equal(state.cooldownEndsAt.Dodge, nil)
end)
test("mana regenerates 8 per second from 0.60 s after spending, up to 100", function()
    local state = PlayerCombat.new(100)
    accept(state, "Skill1", 100)
    near(manaAt(state, 100.6), 78)
    near(manaAt(state, 101.6), 86)
    near(manaAt(state, 120), 100)
end)
test("mana does not depend on how often it is updated", function()
    local often, once = PlayerCombat.new(100), PlayerCombat.new(100)
    accept(often, "Skill1", 100)
    accept(once, "Skill1", 100)
    for i = 1, 200 do
        PlayerCombat.advance(often, 100 + i * 0.01)
    end
    near(manaAt(often, 102), manaAt(once, 102))
    near(once.mana, 89.2)
end)

test("dodge i-frames run from 0.04 s for 0.22 s", function()
    for _, case in { { 100.03, false }, { 100.05, true }, { 100.25, true }, { 100.27, false } } do
        local state = PlayerCombat.new(100)
        accept(state, "Dodge", 100)
        local result = hit(state, 12, case[1] :: number)
        equal(result.outcome, if case[2] then "Evaded" else "Hit", `hit at {case[1]}`)
        equal(state.health, if case[2] then 100 else 88)
    end
end)
test("parry negates a hit within 0.18 s, restores 8 mana and staggers for 0.80 s", function()
    local state = PlayerCombat.new(100)
    state.mana = 50
    accept(state, "Parry", 100)
    local result = hit(state, 18, 100.17)
    equal(result.outcome, "Parried")
    equal(result.stagger, 0.8)
    equal(state.health, 100)
    near(state.mana, 59.36) -- 50, plus 0.17 s of regeneration, plus 8
end)
test("parry misses after its window", function()
    local state = PlayerCombat.new(100)
    accept(state, "Parry", 100)
    equal(hit(state, 18, 100.19).outcome, "Hit")
end)
test("a parry negates only one hit", function()
    local state = PlayerCombat.new(100)
    accept(state, "Parry", 100)
    equal(hit(state, 12, 100.05).outcome, "Parried")
    equal(hit(state, 12, 100.06).outcome, "Hit")
end)
test("parry mana is capped at the maximum", function()
    local state = PlayerCombat.new(100)
    accept(state, "Parry", 100)
    hit(state, 12, 100.1)
    near(state.mana, 100)
end)
-- Joshua, 2026-12-29: the bar is too high for the first run of the tower. The numbers are provisional.
test("mana starts small and grows with each level, up to 100", function()
    for _, case in { { 1, 50 }, { 2, 60 }, { 5, 90 }, { 6, 100 }, { 7, 100 }, { 100, 100 } } do
        equal(PlayerCombat.maxManaAt(case[1]), case[2], `level {case[1]}`)
    end
end)
test("regeneration and a parry stop at the player's own maximum", function()
    local state = PlayerCombat.new(100, 50)
    near(state.mana, 50)
    accept(state, "Dodge", 100)
    near(manaAt(state, 120), 50)
    accept(state, "Parry", 120)
    hit(state, 12, 120.1)
    near(state.mana, 50)
end)
test("a level gained mid-run adds its mana at once and never takes any away", function()
    local state = PlayerCombat.new(100, 50)
    state.mana = 20
    PlayerCombat.setMaxMana(state, 60)
    near(state.mana, 30)
    PlayerCombat.setMaxMana(state, 60)
    near(state.mana, 30, "the same level again")
    PlayerCombat.setMaxMana(state, 50)
    near(state.mana, 30, "a smaller maximum")
    PlayerCombat.setMaxMana(state, 25)
    near(state.mana, 25, "never above the maximum")
    PlayerCombat.refill(state)
    near(state.mana, 25)
end)
test("health grows by 8 with every level above 5, up to level 100", function()
    for level, health in { [1] = 100, [5] = 100, [6] = 108, [50] = 460, [100] = 860, [500] = 860 } do
        equal(PlayerCombat.maxHealthAt(level), health, `level {level}`)
    end
end)
test("a cleared wave gives back a share of the whole health, never too much and never to the dead", function()
    local state = PlayerCombat.new(0, nil, 460)
    state.health = 100
    PlayerCombat.mend(state, 0.25)
    equal(state.health, 215)
    PlayerCombat.mend(state, 1)
    equal(state.health, 460)
    PlayerCombat.kill(state)
    PlayerCombat.mend(state, 1)
    equal(state.health, 0)
end)
test("the end of a fight stops the attack and the parry, so the next one starts free", function()
    for _, id in { "Basic", "Parry" } do
        local state = PlayerCombat.new(0)
        equal(PlayerCombat.tryAction(state, { actionId = id, aim = FORWARD, released = false }, 1).ok, true, id)
        PlayerCombat.stop(state, 1.01)
        equal(PlayerCombat.flags(state, 1.01).isParrying, false)
        equal(PlayerCombat.tryAction(state, { actionId = "Skill1", aim = FORWARD, released = false }, 1.02).ok, true, `after {id}`)
    end
end)
test("latency grace lets a late parry count, capped at 0.10 s", function()
    local function late(by: number, grace: number): string
        local state = PlayerCombat.new(99)
        accept(state, "Parry", 100)
        return hit(state, 12, 100 - by, true, grace).outcome
    end
    equal(late(0.05, 0), "Hit")
    equal(late(0.05, 0.08), "Parried")
    equal(late(0.09, 0.08), "Hit")
    equal(late(0.09, 5), "Parried")
    equal(late(0.11, 5), "Hit")
    equal(late(0.05, NAN), "Hit")
    equal(late(0.05, -1), "Hit")
end)
test("a failed parry recovers for 0.35 s and a successful one does not", function()
    local failed = PlayerCombat.new(100)
    accept(failed, "Parry", 100)
    refuse(failed, "Basic", 100.1, "Conflict")
    refuse(failed, "Dodge", 100.52, "Conflict")
    accept(failed, "Dodge", 100.54)
    local success = PlayerCombat.new(100)
    accept(success, "Parry", 100)
    hit(success, 12, 100.05)
    accept(success, "Basic", 100.06)
    refuse(success, "Parry", 101.39, "Cooldown")
    accept(success, "Parry", 101.41)
end)

test("parry misses a hit from behind", function()
    local state = PlayerCombat.new(100)
    accept(state, "Parry", 100)
    local behind = hit(state, 12, 100.05, false)
    equal(behind.outcome, "Hit")
    equal(behind.damage, 12)
    equal(behind.stagger, nil)
    equal(state.mana, 100)
    refuse(state, "Basic", 100.5, "Conflict")
end)
test("attacks wait until the 0.28 s dodge dash ends, defense does not", function()
    for _, id in { "Basic", "Skill1" } do
        local state = PlayerCombat.new(100)
        accept(state, "Dodge", 100)
        refuse(state, id, 100.27, "Conflict")
        equal(state.cooldownEndsAt[id], nil)
        accept(state, id, 100.29)
    end
    for _, id in { "Parry", "Block" } do
        local state = PlayerCombat.new(100)
        accept(state, "Dodge", 100)
        accept(state, id, 100.1)
    end
end)
test("Block halves frontal damage only", function()
    local state = PlayerCombat.new(100)
    accept(state, "Block", 100)
    local front = hit(state, 12, 100.1)
    equal(front.outcome, "Blocked")
    equal(front.damage, 6)
    local back = hit(state, 12, 101, false)
    equal(back.outcome, "Hit")
    equal(state.health, 82)
end)
test("Block drains 8 mana per second and regeneration waits for release", function()
    local state = PlayerCombat.new(100)
    accept(state, "Block", 100)
    near(manaAt(state, 102), 84)
    accept(state, "Block", 102, true)
    near(manaAt(state, 102.6), 84)
    near(manaAt(state, 103.6), 92)
end)
test("Block breaks when mana runs out, even between updates", function()
    local state = PlayerCombat.new(100)
    state.mana = 8
    accept(state, "Block", 100)
    near(manaAt(state, 101.5), 0)
    equal(PlayerCombat.flags(state, 101.5).isBlocking, false)
    near(manaAt(state, 102.6), 8)
    equal(hit(state, 12, 102.6).outcome, "Hit")
end)
test("Block needs mana to start", function()
    local state = PlayerCombat.new(100)
    state.mana = 0
    refuse(state, "Block", 100, "InsufficientMana")
end)
test("releasing Block when not blocking is a silent no-op", function()
    local state = PlayerCombat.new(100)
    equal(accept(state, "Block", 100, true).ignored, true)
    near(state.mana, 100)
end)
test("another accepted action ends Block, a refused one does not", function()
    local state = PlayerCombat.new(100)
    accept(state, "Block", 100)
    refuse(state, "Skill2", 100.1, "Unavailable")
    equal(PlayerCombat.flags(state, 100.1).isBlocking, true)
    accept(state, "Basic", 100.2)
    equal(PlayerCombat.flags(state, 100.2).isBlocking, false)
end)

test("an attack locks out offence until its active window ends", function()
    local state = PlayerCombat.new(100)
    accept(state, "Skill1", 100)
    refuse(state, "Basic", 100.27, "Conflict")
    accept(state, "Basic", 100.29)
end)
test("a defensive action cancels an attack in progress", function()
    for _, id in { "Dodge", "Parry", "Block" } do
        local state = PlayerCombat.new(100)
        local attack = accept(state, "Basic", 100).attack
        equal(PlayerCombat.isAttackLive(state, attack.serial, 100.05), true)
        accept(state, id, 100.06)
        equal(PlayerCombat.isAttackLive(state, attack.serial, 100.1), false, id)
    end
end)
test("an attack expires after its active window", function()
    local state = PlayerCombat.new(100)
    local attack = accept(state, "Basic", 100).attack
    equal(PlayerCombat.isAttackLive(state, attack.serial, 100.19), true)
    equal(PlayerCombat.isAttackLive(state, attack.serial, 100.21), false)
    equal(PlayerCombat.isAttackLive(state, attack.serial + 1, 100.1), false)
end)

test("taking damage gives 0.35 s of i-frames", function()
    local state = PlayerCombat.new(100)
    equal(hit(state, 12, 100).outcome, "Hit")
    equal(hit(state, 18, 100.34).outcome, "Evaded")
    equal(hit(state, 18, 100.36).outcome, "Hit")
    equal(state.health, 70)
end)
test("death happens once, ends everything and refuses actions", function()
    local state = PlayerCombat.new(100)
    state.health = 10
    accept(state, "Basic", 100)
    local result = hit(state, 12, 100.05)
    equal(result.killed, true)
    equal(state.health, 0)
    equal(PlayerCombat.isAttackLive(state, 1, 100.06), false)
    local again = hit(state, 12, 101)
    equal(again.outcome, "Ignored")
    equal(again.killed, false)
    refuse(state, "Basic", 101, "Dead")
    equal(accept(PlayerCombat.new(102), "Basic", 102).attack.damage, 10)
end)
test("releasing Block after death is a silent no-op", function()
    local state = PlayerCombat.new(100)
    state.health = 1
    accept(state, "Block", 100)
    equal(hit(state, 12, 100.1).killed, true)
    equal(accept(state, "Block", 100.2, true).ignored, true)
    refuse(state, "Block", 100.3, "Dead")
end)
test("mana does not change after death", function()
    local state = PlayerCombat.new(100)
    state.health, state.mana = 1, 40
    hit(state, 12, 100)
    near(manaAt(state, 110), 40)
end)
test("bad damage amounts are refused as programming errors", function()
    for _, amount in { NAN, -5, math.huge } do
        local state = PlayerCombat.new(100)
        equal(pcall(hit, state, amount, 100), false, `amount {amount}`)
        equal(state.health, 100)
    end
end)

test("at most 8 actions are accepted in any one second", function()
    local state = PlayerCombat.new(100)
    for i = 0, 7 do
        refuse(state, "Skill2", 100 + i * 0.01, "Unavailable")
    end
    refuse(state, "Skill2", 100.5, "RateLimited")
    refuse(state, "Basic", 100.99, "RateLimited")
    accept(state, "Basic", 101.005)
end)
test("rate limiting is counted per player", function()
    local a, b = PlayerCombat.new(100), PlayerCombat.new(100)
    for _ = 1, 8 do
        act(a, "Skill2", 100)
    end
    refuse(a, "Basic", 100, "RateLimited")
    accept(b, "Basic", 100)
end)
test("time never runs backwards", function()
    local state = PlayerCombat.new(100)
    accept(state, "Skill1", 100)
    PlayerCombat.advance(state, 102)
    local mana = state.mana
    PlayerCombat.advance(state, 101)
    near(state.mana, mana)
    PlayerCombat.advance(state, 102)
    near(state.mana, mana)
end)

test("a full combo chains at exactly 0.28 s, also on real server clocks", function()
    for _, start in { 0, 100, 1798300000.123 } do
        local state = PlayerCombat.new(start)
        local now = start
        for _, damage in { 10, 12, 18, 10, 12, 18, 10 } do
            equal(accept(state, "Basic", now).attack.damage, damage)
            now = state.cooldownEndsAt.Basic
        end
    end
end)
test("Block raised after a hit landed does not reduce that hit", function()
    local state = PlayerCombat.new(99)
    accept(state, "Block", 100)
    local result = hit(state, 12, 99.95)
    equal(result.outcome, "Hit")
    equal(result.damage, 12)
end)
test("Block that was up when a hit landed still reduces it after release or a mana break", function()
    local released = PlayerCombat.new(99)
    accept(released, "Block", 99)
    accept(released, "Block", 100, true)
    equal(hit(released, 12, 99.95).outcome, "Blocked")
    local late = PlayerCombat.new(99)
    accept(late, "Block", 99)
    accept(late, "Block", 100, true)
    equal(hit(late, 12, 100.05).outcome, "Hit")
    local broken = PlayerCombat.new(99)
    broken.mana = 8
    accept(broken, "Block", 99)
    PlayerCombat.advance(broken, 100.1)
    equal(hit(broken, 12, 99.95).outcome, "Blocked")
end)
test("pressing Block again while holding it keeps the original guard", function()
    local state = PlayerCombat.new(99)
    accept(state, "Block", 99)
    equal(accept(state, "Block", 100).ignored, true)
    equal(hit(state, 12, 99.95).outcome, "Blocked")
    equal(PlayerCombat.flags(state, 100).isBlocking, true)
end)
test("snapshot flags follow the dodge, parry, block and hit windows", function()
    local function check(state: any, now: number, expected: string)
        local f = PlayerCombat.flags(state, now)
        local on = {}
        for _, name in { "isDodging", "isParrying", "isBlocking", "hasIFrames" } do
            if (f :: any)[name] then
                table.insert(on, name)
            end
        end
        equal(table.concat(on, ","), expected, `flags at {now}`)
    end
    local state = PlayerCombat.new(100)
    check(state, 100, "")
    accept(state, "Dodge", 100)
    check(state, 100.02, "isDodging")
    check(state, 100.1, "isDodging,hasIFrames")
    check(state, 100.27, "isDodging")
    check(state, 100.29, "")
    accept(state, "Parry", 101)
    check(state, 101.17, "isParrying")
    check(state, 101.19, "")
    accept(state, "Block", 102)
    check(state, 102.1, "isBlocking")
    hit(state, 12, 102.2)
    check(state, 102.3, "isBlocking,hasIFrames")
    state.health = 1
    hit(state, 12, 103)
    check(state, 103.1, "")
end)

---- StateWatch

local function view(changes: { [string]: any }?): any
    local base: { [string]: any } = {
        health = 100, mana = 100, isDodging = false, isParrying = false, isBlocking = false, isStunned = false,
        activeStatuses = {}, cooldownEndsAt = {},
    }
    for key, value in changes or {} do
        base[key] = value
    end
    return base
end

test("the HUD gets a first update and then nothing while nothing changes", function()
    local watch = StateWatch.new()
    equal(StateWatch.step(watch, view(), 10), true)
    for frame = 1, 60 do
        equal(StateWatch.step(watch, view(), 10 + frame / 60), false)
    end
end)

test("health, flags, statuses and cooldowns reach the HUD on the next frame", function()
    for key, value in {
        health = 88, isDodging = true, isParrying = true, isBlocking = true, isStunned = true,
        activeStatuses = { "Slow" }, cooldownEndsAt = { Dodge = 11.1 },
    } :: { [string]: any } do
        local watch = StateWatch.new()
        StateWatch.step(watch, view(), 10)
        equal(StateWatch.step(watch, view({ [key] = value }), 10.001), true, key)
        equal(StateWatch.step(watch, view({ [key] = value }), 10.002), false, key .. " again")
        equal(StateWatch.step(watch, view(), 10.003), true, key .. " back")
    end
end)

test("mana that drains or refills is sent at most ten times a second", function()
    local watch = StateWatch.new()
    local sent = 0
    for frame = 0, 119 do
        if StateWatch.step(watch, view({ mana = 20 + frame * 0.5 }), 10 + frame / 60) then
            sent += 1
        end
    end
    if sent < 15 or sent > 21 then
        error(`{sent} updates in 2 seconds`)
    end
end)

test("a change smaller than one point of mana is not worth a message", function()
    local watch = StateWatch.new()
    StateWatch.step(watch, view({ mana = 50.1 }), 10)
    equal(StateWatch.step(watch, view({ mana = 50.9 }), 11), false)
    equal(StateWatch.step(watch, view({ mana = 51 }), 12), true)
end)

---- DodgeLimit

test("a dash that starts before the last one is checked adds its ground", function()
    local dashes = { { at = 9.9, distance = 16 }, { at = 10, distance = 12 }, { at = 10.3, distance = 16 } }
    equal(DodgeLimit.ground(dashes, 10), 28)
    equal(DodgeLimit.ground(dashes, 10.3), 16)
    equal(DodgeLimit.ground({}, 10), 0)
end)
test("a dodge with walking around it is left alone", function()
    equal(DodgeLimit.clamp(vector.zero, vector.create(12, 0, 0), 0.53), nil)
    equal(DodgeLimit.clamp(vector.zero, vector.create(16, 0, 0), 0.53), nil, "12 studs and a quarter second of walking")
    equal(DodgeLimit.clamp(vector.zero, vector.create(19, 0, 0), 0.53), nil, "and some network delay")
    equal(DodgeLimit.clamp(vector.zero, vector.create(5, -60, 0), 0.53), nil, "falling is not dodging")
end)

test("walking adds nothing to a dodge that is still going", function()
    for _, case in { { 17, 0.2 }, { 21, 0.53 } } do
        if not DodgeLimit.clamp(vector.zero, vector.create(case[1], 0, 0), case[2]) then
            error(`{case[1]} studs in {case[2]} s was allowed`)
        end
    end
end)

test("a dodge that covers too much ground is pulled back along its own path", function()
    local back = DodgeLimit.clamp(vector.create(0, 3, 0), vector.create(60, 5, 80), 0.53)
    equal(back.y, 5)
    local flat = vector.magnitude(vector.create(back.x, 0, back.z))
    if flat < 12 or flat > 20.01 then
        error(`allowed {flat} studs`)
    end
    near(back.z / back.x, 80 / 60)
end)

test("a pull-back with a clear path still reaches the allowed point", function()
    local from = vector.create(0, 3, 0)
    local current = vector.create(60, 5, 80)
    local allowed = DodgeLimit.clamp(from, current, 0.53)
    local safe = DodgeLimit.stopBeforeWall(from, allowed, nil)
    equal(safe.x, allowed.x)
    equal(safe.y, allowed.y)
    equal(safe.z, allowed.z)
end)

test("a pull-back stops in front of a wall and stays inside the cap", function()
    local from = vector.zero
    local allowed = vector.create(20, 7, 0)
    local safe = DodgeLimit.stopBeforeWall(from, allowed, 8)
    equal(safe.y, 7)
    near(safe.x, 7, "8 studs to the wall, then 1 stud of body gap")
    near(safe.z, 0)
    local fromStart = vector.magnitude(vector.create(safe.x - from.x, 0, safe.z - from.z))
    local cap = vector.magnitude(vector.create(allowed.x - from.x, 0, allowed.z - from.z))
    if fromStart > cap then
        error(`pull-back stayed {fromStart} studs from the start, past the {cap} stud cap`)
    end
    if safe.x >= 8 then
        error("the pull-back entered the wall")
    end
end)

test("a wall within the body gap still pulls the player back to the start", function()
    local from = vector.create(0, 4, 2)
    local allowed = vector.create(20, 4, 2)
    local safe = DodgeLimit.stopBeforeWall(from, allowed, 0.4)
    equal(safe.x, 0)
    equal(safe.z, 2)
    equal(safe.y, 4)
end)

if #failures > 0 then
    error(`{#failures} of {count} combat checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Combat checks passed ({count})`)
