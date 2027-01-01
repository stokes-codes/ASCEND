--!strict
-- The short lesson for a new attack: which one comes next, when it counts, and when it lets go. Plain data.
local PracticeGround = require("../src/shared/PracticeGround") :: any
local SkillDrill = require("../src/client/Combat/SkillDrill") :: any
local Skills = require("../src/shared/Skills") :: any

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
    count += 1
    local ok, err = pcall(body)
    if not ok then
        table.insert(failures, name .. "\n    " .. tostring(err))
    end
end
local function equal(actual: any, expected: any, label: string)
    if actual ~= expected then
        error(`{label}: expected {expected}, got {actual}`, 2)
    end
end
local function slotOf(drill: any, now: number): string?
    local hint = SkillDrill.hint(drill, now)
    return if hint then hint.slot else nil
end

test("what somebody can do when they join is no news", function()
    local drill = SkillDrill.new()
    SkillDrill.sync(drill, "Flame", Skills.open("Flame", 6), false)
    equal(slotOf(drill, 0), nil, "first look")
    SkillDrill.sync(drill, "Flame", Skills.open("Flame", 10), false)
    equal(slotOf(drill, 1), "Ultimate", "level 10")
end)

test("somebody without a power gets the lesson with their first one, but never twice from two cards", function()
    local drill = SkillDrill.new()
    SkillDrill.sync(drill, nil, {}, true)
    SkillDrill.sync(drill, "Flame", Skills.open("Flame", 1), true)
    equal(slotOf(drill, 0), nil, "the tips of the first floor teach the first attack")
    SkillDrill.sync(drill, "Flame", Skills.open("Flame", 3), false)
    equal(slotOf(drill, 0), "Skill2", "level 3")
    local other = SkillDrill.new()
    SkillDrill.sync(other, nil, {}, false)
    SkillDrill.sync(other, "Frost", Skills.open("Frost", 1), false)
    equal(slotOf(other, 0), "Skill1", "somebody who knows the game")
end)

test("another power is new, and the old one is not when it comes back", function()
    local drill = SkillDrill.new()
    SkillDrill.sync(drill, "Flame", Skills.open("Flame", 5), false)
    SkillDrill.sync(drill, "Lightning", Skills.open("Lightning", 5), false)
    equal(slotOf(drill, 0), "Skill1", "first")
    SkillDrill.sync(drill, "Flame", Skills.open("Flame", 5), false)
    equal(slotOf(drill, 0), nil, "the old one")
end)

test("an attack is learned when it lands, and one that helps the player when it is used", function()
    local drill = SkillDrill.new()
    SkillDrill.sync(drill, nil, {}, false)
    SkillDrill.sync(drill, "Lightning", Skills.open("Lightning", 10), false)
    SkillDrill.landed(drill, 0)
    equal(slotOf(drill, 0), "Skill1", "a hit without the attack")
    SkillDrill.used(drill, "Skill2", 1)
    SkillDrill.landed(drill, 1.5)
    equal(slotOf(drill, 1.5), "Skill1", "the hit of another attack")
    SkillDrill.used(drill, "Skill1", 2)
    equal(slotOf(drill, 2.1), "Skill1", "before it lands")
    SkillDrill.landed(drill, 2.2)
    equal(slotOf(drill, 2.3), "Skill3", "Skill2 landed before, so it is not asked for again")
    SkillDrill.used(drill, "Skill3", 3)
    SkillDrill.landed(drill, 3.5)
    equal(slotOf(drill, 3.6), "Ultimate", "third")
    SkillDrill.used(drill, "Ultimate", 5)
    equal(slotOf(drill, 5), nil, "Stormstride hits nobody")
end)

test("a miss says so, and after three it lets go", function()
    local drill = SkillDrill.new()
    SkillDrill.sync(drill, nil, {}, false)
    SkillDrill.sync(drill, "Flame", Skills.open("Flame", 1), false)
    for try = 1, 3 do
        equal(SkillDrill.hint(drill, try * 10).hasMissed, try > 1, `try {try}`)
        SkillDrill.used(drill, "Skill1", try * 10)
        -- Cinder Sweep strikes after 0.18 seconds. The news needs a moment.
        equal(SkillDrill.hint(drill, try * 10 + 1).hasMissed, try > 1, "still in the air")
    end
    equal(slotOf(drill, 40), nil, "after three")
end)

test("a hit long after the attack is not its work", function()
    local drill = SkillDrill.new()
    SkillDrill.sync(drill, nil, {}, false)
    SkillDrill.sync(drill, "Flame", Skills.open("Flame", 1), false)
    SkillDrill.used(drill, "Skill1", 0)
    SkillDrill.landed(drill, 3)
    equal(slotOf(drill, 3), "Skill1", "three seconds later")
    -- The fire of an Ultimate falls after a whole second.
    local late = SkillDrill.new()
    SkillDrill.sync(late, "Flame", Skills.open("Flame", 6), false)
    SkillDrill.sync(late, "Flame", Skills.open("Flame", 10), false)
    SkillDrill.used(late, "Ultimate", 0)
    SkillDrill.landed(late, 1.3)
    equal(slotOf(late, 1.4), nil, "Ashen Verdict")
end)

test("skipping ends it, and walking into practice again starts it over", function()
    local drill = SkillDrill.new()
    SkillDrill.sync(drill, "Flame", Skills.open("Flame", 6), false)
    SkillDrill.restart(drill)
    equal(slotOf(drill, 0), "Skill1", "replay")
    local hint = SkillDrill.hint(drill, 0)
    equal(`{hint.step} of {hint.of}`, "1 of 3", "steps")
    SkillDrill.used(drill, "Skill1", 0)
    SkillDrill.landed(drill, 0.3)
    hint = SkillDrill.hint(drill, 0.4)
    equal(`{hint.slot} {hint.step} of {hint.of}`, "Skill2 2 of 3", "steps")
    SkillDrill.skip(drill)
    equal(slotOf(drill, 1), nil, "skipped")
    SkillDrill.sync(drill, "Flame", Skills.open("Flame", 6), false)
    equal(slotOf(drill, 1), nil, "skipped for good")
    SkillDrill.restart(drill)
    equal(slotOf(drill, 2), "Skill1", "again")
end)

test("in a fight it stays for half a minute at most", function()
    local drill = SkillDrill.new()
    SkillDrill.sync(drill, "Frost", Skills.open("Frost", 1), false)
    SkillDrill.sync(drill, "Frost", Skills.open("Frost", 6), false)
    for _ = 1, 29 do
        SkillDrill.shown(drill, 1)
    end
    equal(slotOf(drill, 0), "Skill2", "29 seconds")
    SkillDrill.shown(drill, 2)
    equal(slotOf(drill, 0), "Skill3", "31 seconds")
    SkillDrill.shown(drill, 2)
    equal(slotOf(drill, 0), "Skill3", "the next one has its own time")
end)

test("nothing is asked for that is closed again", function()
    local drill = SkillDrill.new()
    SkillDrill.sync(drill, nil, {}, false)
    SkillDrill.sync(drill, "Flame", Skills.first("Flame", 2), false)
    SkillDrill.sync(drill, nil, {}, false)
    equal(slotOf(drill, 0), nil, "the run is over")
end)

test("the words fit every attack: what to do, and short enough for the card", function()
    for power in Skills.kits do
        for _, slot in Skills.order do
            local skill = Skills.get(power, slot)
            local text = SkillDrill.words(skill)
            assert(string.find(text, skill.name, 1, true), `{power} {slot} without its name`)
            assert(#text <= 58, `{text} is {#text} long`)
            -- With a free mouse it goes where the pointer is, not where the body looks.
            assert(skill.shape ~= "arc" or string.find(text, "aim at them", 1, true), text)
        end
    end
end)

test("the practice corner keeps clear of the way in, the altar, the Keeper and the gate", function()
    local inside = PracticeGround.isInside
    for _, spot in { { 0, 10 }, { 3.5, 10 }, { 0, 0 }, { -9, -8 }, { 0, -18 }, { 4, -16.5 }, { 3.9, 0 } } do
        equal(inside(spot[1], spot[2], PracticeGround.margin), false, `{spot[1]}, {spot[2]}`)
    end
    for _, at in PracticeGround.dummies do
        equal(inside(at[1], at[2], 0), true, "a target")
        -- There is room to stand in front of it, in the corner.
        equal(inside(at[1] - 5, at[2], 0), true, "in front of a target")
        assert(math.abs(at[1]) < 17 and math.abs(at[2]) < 17, "in the wall")
    end
    local a, b = PracticeGround.dummies[1], PracticeGround.dummies[2]
    local apart = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
    assert(apart > 4 and apart < 10, "a chain must reach from one to the other")
end)

if #failures > 0 then
    error(`{#failures} of {count} skill drill tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Skill drill tests passed: {count}`)
