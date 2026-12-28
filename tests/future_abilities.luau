--!strict
-- Elemental skill shapes and Chill with plain positions. No player can use them yet.
-- Expected values come from docs/MILESTONE_1_FIVE_FLOOR.md, not from AbilityTuning.
local AbilityShape = require("../src/server/Powers/AbilityShape") :: any
local AbilityTuning = require("../src/server/Powers/AbilityTuning") :: any
local Chill = require("../src/server/Powers/Chill") :: any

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
local function near(actual: number, expected: number, label: string?)
    if math.abs(actual - expected) > 1e-6 then
        error(`{label or "value"}: expected {expected}, got {actual}`, 2)
    end
end
local function at(x: number, z: number): vector
    return vector.create(x, 0, z)
end
local function enemy(id: string, x: number, z: number): any
    return { id = id, position = at(x, z) }
end
local function ids(list: { any }): string
    local names: { string } = {}
    for _, entry in list do
        table.insert(names, entry.id)
    end
    return table.concat(names, " ")
end
local FORWARD = at(0, -1)

test("every skill has its documented mana cost and cooldown", function()
    local rows: { any } = {
        { "Flame", "Skill2", "Hearthstep", 18, 7 }, { "Flame", "Skill3", "Pyre Ring", 28, 10 },
        { "Flame", "Ultimate", "Ashen Verdict", 50, 45 }, { "Lightning", "Skill1", "Volt Dash", 16, 4.5 },
        { "Lightning", "Skill2", "Static Needle", 14, 3.5 }, { "Lightning", "Skill3", "Chain Flash", 26, 9 },
        { "Lightning", "Ultimate", "Stormstride", 50, 45 }, { "Frost", "Skill1", "Frost Bolt", 16, 4 },
        { "Frost", "Skill2", "Rime Field", 24, 9 }, { "Frost", "Skill3", "Iceguard", 20, 12 },
        { "Frost", "Ultimate", "Stillheart", 50, 45 },
    }
    for _, row in rows do
        local skill = AbilityTuning[row[1]][row[2]]
        equal(skill.name, row[3], `{row[1]} {row[2]} name`)
        equal(skill.manaCost, row[4], `{row[3]} mana`)
        equal(skill.cooldown, row[5], `{row[3]} cooldown`)
    end
end)

test("skill damage and reach match the documents", function()
    local flame, lightning, frost = AbilityTuning.Flame, AbilityTuning.Lightning, AbilityTuning.Frost
    local rows: { any } = {
        { flame.Skill2, 14, "length", 10 }, { flame.Skill3, 26, "radius", 12 }, { flame.Ultimate, 55, "radius", 18 },
        { lightning.Skill1, 12, "length", 16 }, { lightning.Skill2, 18, "length", 28 },
        { frost.Skill1, 16, "length", 26 }, { frost.Ultimate, 30, "radius", 16 },
    }
    for _, row in rows do
        equal(row[1].damage, row[2], `{row[1].name} damage`)
        equal(row[1][row[3]], row[4], `{row[1].name} {row[3]}`)
    end
    equal(table.concat(lightning.Skill3.damages, " "), "20 14 10", "Chain Flash damage")
    equal(frost.Skill2.damagePerSecond, 6, "Rime Field damage")
end)

test("a circle reaches its radius on every side", function()
    local hit = AbilityShape.circle({ enemy("near", 0, 11.9), enemy("side", -12, 0), enemy("far", 12.1, 0) }, vector.zero, 12)
    equal(ids(hit), "near side")
end)

test("a line hits what it crosses, nearest first, and nothing behind it", function()
    local list = { enemy("end", 0, -27.9), enemy("first", 1, -5), enemy("behind", 0, 4), enemy("past", 0, -31), enemy("wide", 5, -10) }
    equal(ids(AbilityShape.line(list, vector.zero, FORWARD, 28, 2)), "first end")
end)

test("a line ignores looking up or down", function()
    local list = { enemy("ahead", 0, -10) }
    equal(ids(AbilityShape.line(list, vector.zero, vector.create(0, -5, -1), 28, 2)), "ahead")
    equal(#AbilityShape.line(list, vector.zero, vector.create(0, 1, 0), 28, 2), 0, "no direction")
end)

test("Chain Flash jumps to the two nearest others within 10 studs of the first", function()
    local list = { enemy("first", 0, 0), enemy("third", 0, 9), enemy("second", 3, 0), enemy("fourth", 0, -9.5), enemy("far", 10.5, 0) }
    equal(ids(AbilityShape.chain(list, "first", 10, 2)), "first second third")
    equal(ids(AbilityShape.chain({ enemy("first", 0, 0) }, "first", 10, 2)), "first", "alone")
    equal(#AbilityShape.chain(list, "gone", 10, 2), 0, "target is gone")
end)

test("equal distances are ordered by id, so the server always picks the same enemy", function()
    local list = { enemy("c", 5, 0), enemy("a", 0, 0), enemy("b", -5, 0), enemy("d", 0, 5) }
    equal(ids(AbilityShape.chain(list, "a", 10, 2)), "a b c")
end)

test("each Chill stack slows by 6 percent for 4 seconds", function()
    local chill = Chill.new()
    Chill.apply(chill, 2, false, 100)
    equal(Chill.stacks(chill, 100), 2)
    near(Chill.moveScale(chill, 100), 0.88)
    equal(Chill.stacks(chill, 103.9), 2, "before it ends")
    equal(Chill.stacks(chill, 104), 0, "after 4 s")
    near(Chill.moveScale(chill, 104), 1)
end)

test("a new Chill stack refreshes the time", function()
    local chill = Chill.new()
    Chill.apply(chill, 1, false, 100)
    Chill.apply(chill, 1, false, 103)
    equal(Chill.stacks(chill, 106.9), 2)
end)

test("five stacks freeze a regular enemy for 1 second and then clear", function()
    local chill = Chill.new()
    Chill.apply(chill, 4, false, 100)
    equal(Chill.isFrozen(chill, 100), false, "four stacks")
    Chill.apply(chill, 3, false, 100)
    equal(Chill.isFrozen(chill, 100.9), true, "frozen")
    equal(Chill.moveScale(chill, 100.9), 0, "cannot move")
    equal(Chill.isFrozen(chill, 101), false, "thawed")
    equal(Chill.stacks(chill, 101), 0, "cleared")
end)

test("Chill added during a freeze does not chain a second freeze", function()
    local chill = Chill.new()
    Chill.apply(chill, 5, false, 100)
    Chill.apply(chill, 5, false, 100.5)
    equal(Chill.isFrozen(chill, 101), false)
    equal(Chill.stacks(chill, 101), 0)
end)

test("Stillheart freezes for 1.25 seconds", function()
    local chill = Chill.new()
    Chill.apply(chill, 2, false, 100)
    Chill.apply(chill, 3, false, 100, AbilityTuning.Frost.Ultimate.freeze)
    equal(Chill.isFrozen(chill, 101.24), true)
    equal(Chill.isFrozen(chill, 101.25), false)
end)

test("a boss never freezes: it slows for 1 second and drops to 2 stacks", function()
    local chill = Chill.new()
    Chill.apply(chill, 5, true, 100)
    equal(Chill.isFrozen(chill, 100), false)
    equal(Chill.stacks(chill, 100), 2)
    near(Chill.moveScale(chill, 100.9), 0.60, "slowed")
    near(Chill.moveScale(chill, 101), 0.88, "two stacks left")
end)

if #failures > 0 then
    error(`{#failures} of {count} future ability tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Future ability tests passed: {count}`)
