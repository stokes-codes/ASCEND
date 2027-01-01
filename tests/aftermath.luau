--!strict
-- What an attack leaves on the floor: short, flat marks inside its own area. Plain numbers, no Roblox instances.
local Aftermath = require("../src/client/Effects/Aftermath") :: any
local Skills = require("../src/shared/Skills") :: any
local SkillLook = require("../src/client/Effects/SkillLook") :: any
local Timing = require("../src/client/Combat/Timing") :: any

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
    count += 1
    local ok, err = pcall(body)
    if not ok then
        table.insert(failures, name .. "\n    " .. tostring(err))
    end
end
local function check(condition: boolean, message: string)
    if not condition then
        error(message, 2)
    end
end

local SLOTS = { "Skill1", "Skill2", "Skill3", "Ultimate" }
local KINDS: { [string]: string } = { Flame = "Scorch", Lightning = "Crack", Frost = "Frost" }
local origin, aim, center = vector.create(4, 0, -7), vector.create(0.6, 0, -0.8), vector.create(10, 0, -15)
local hops = { vector.create(6, 0, -11), vector.create(12, 0, -14), vector.create(9, 0, -5) }

local function half(): number
    return 0.5
end

local function each(body: (name: string, power: string, slot: string, skill: any, trace: any) -> ())
    for power in KINDS do
        for _, slot in SLOTS do
            local name = power .. slot
            body(name, power, slot, Skills.get(power, slot), Aftermath.plan(name, origin, aim, center, hops, half))
        end
    end
end

test("every attack of every power leaves the marks of its own power", function()
    each(function(name, power, _, _, trace)
        check(trace ~= nil, `{name} leaves nothing`)
        check(trace.kind == KINDS[power], `{name} leaves {trace.kind}`)
        check(#trace.marks >= 1, `{name} has no marks`)
    end)
    for _, name in { "Basic1", "Dodge", "", "FlameSkill9" } do
        check(Aftermath.plan(name, origin, aim, center, hops, half) == nil, `{name} leaves marks`)
    end
end)

test("few and short, so they cost little and clear away by themselves", function()
    each(function(name, _, slot, _, trace)
        check(#trace.marks <= 7, `{name}: {#trace.marks} marks`)
        check(trace.stays >= 1.5 and trace.stays <= 4, `{name} stays {trace.stays}`)
        check(slot == "Ultimate" or trace.stays <= 3, `{name} stays {trace.stays}`)
        for _, mark in trace.marks do
            check(mark.delay >= 0 and mark.delay <= 0.5, `{name} waits {mark.delay}`)
            check(mark.size >= 0.8 and mark.size <= 7, `{name} is {mark.size} wide`)
        end
    end)
    check(Aftermath.MOST <= 40 and Aftermath.MOST >= 14, "marks on the floor at once")
end)

test("they lie under the enemy warnings", function()
    -- TellParts and StalkerBody: the lowest warning starts 0.05 above the floor, a round one reaches from 0.02 to 0.08.
    check(Aftermath.TOP > 0 and Aftermath.TOP < 0.05, `{Aftermath.TOP} high`)
    for kind, color in Aftermath.COLORS do
        local r, g, b = color[1], color[2], color[3]
        check(not (r > 200 and g > 0.8 * r and b < 0.6 * r), `{kind} looks like a warning`)
        check(not (r > 150 and g < 0.5 * r and b < 0.5 * r), `{kind} looks like danger`)
    end
end)

test("no mark lies outside the attack's own area", function()
    each(function(name, _, _, skill, trace)
        for _, mark in trace.marks do
            local out, side = mark.at - origin, vector.create(-aim.z, 0, aim.x)
            local ahead, across = vector.dot(out, aim), math.abs(vector.dot(out, side))
            check(mark.at.y == 0, `{name} leaves the floor`)
            if skill.shape == "path" or skill.shape == "arc" then
                check(ahead > 0 and ahead + mark.size / 2 <= skill.reach + 0.5, `{name}: {ahead} ahead`)
                check(skill.shape == "arc" or across < 0.01, `{name}: {across} beside the lane`)
                check(skill.shape == "path"
                    or math.deg(math.atan2(across, ahead)) <= Timing.Skill1.arcDegrees / 2, `{name} beside the cone`)
            elseif skill.shape == "ring" then
                check(vector.magnitude(out) + mark.size / 2 <= skill.reach + 0.5, `{name} beside the ring`)
            elseif skill.shape == "area" then
                check(vector.magnitude(mark.at - center) + mark.size / 2 <= SkillLook.get(name).size + 0.5, `{name} beside the area`)
            elseif skill.shape == "chain" then
                check(table.find(hops, mark.at) ~= nil, `{name} where nobody was hit`)
            else
                check(vector.magnitude(out) <= 6, `{name} far from the body`)
            end
        end
    end)
end)

test("a chain marks exactly those it hit, one after the other, and nothing when nobody was hit", function()
    local trace = Aftermath.plan("LightningSkill3", origin, aim, center, hops, half)
    check(#trace.marks == 3, `{#trace.marks} marks`)
    for index, mark in trace.marks do
        check(mark.at == hops[index], `mark {index}`)
        check(math.abs(mark.delay - (index - 1) * 0.11) < 1e-6, `mark {index} at {mark.delay}`)
    end
    check(Aftermath.plan("LightningSkill3", origin, aim, center, {}, half) == nil, "marks without a hit")
end)

test("no two marks of one attack lie on each other, and none looks the same twice", function()
    local seed = 0
    local function random(): number
        seed = (seed * 16807 + 11) % 2147483647
        return seed / 2147483647
    end
    each(function(name)
        local trace = Aftermath.plan(name, origin, aim, center, hops, random)
        for a = 1, #trace.marks do
            for b = a + 1, #trace.marks do
                local one, two = trace.marks[a], trace.marks[b]
                check(vector.magnitude(one.at - two.at) > 1, `{name}: {a} and {b}`)
                check(one.turn ~= two.turn, `{name}: {a} and {b} are turned alike`)
            end
        end
    end)
end)

-- Hearthstep and Shatterstep strike along the way, so their marks wait for the body to pass.
test("the marks of a step come behind the player, and those of every other attack at once", function()
    each(function(name, _, _, _, trace)
        check(trace.late == (name == "FlameSkill2" or name == "FrostSkill2"), `{name}: late is {trace.late}`)
    end)
end)

test("Ashen Verdict burns the middle of its area", function()
    local trace = Aftermath.plan("FlameUltimate", origin, aim, center, hops, half)
    local nearest = math.huge
    for _, mark in trace.marks do
        local at = mark.at
        nearest = math.min(nearest, vector.magnitude(vector.create(at.x - center.x, 0, at.z - center.z)))
    end
    check(nearest < 0.5, `nothing within {nearest} studs of the middle`)
end)

test("the oldest marks go first when there are too many", function()
    local gone: { number } = {}
    local shelf = Aftermath.shelf(3, function(item: number)
        table.insert(gone, item)
    end)
    for item = 1, 5 do
        shelf.add(item)
    end
    check(table.concat(gone, " ") == "1 2", table.concat(gone, " "))
    -- One that faded by itself makes room and is not removed twice.
    shelf.remove(4)
    shelf.add(6)
    check(table.concat(gone, " ") == "1 2", table.concat(gone, " "))
    shelf.add(7)
    check(table.concat(gone, " ") == "1 2 3", table.concat(gone, " "))
    shelf.remove(99)
end)

test("Frost Bolt, Volt Dash and Static Needle are three different pictures", function()
    local seen: { [string]: boolean } = {}
    for _, name in { "FrostSkill1", "LightningSkill1", "LightningSkill2" } do
        local picture = SkillLook.get(name).picture
        check(picture ~= nil and not seen[picture], `{name} draws {picture}`)
        seen[picture] = true
    end
end)

test("Cinder Sweep gathers at the hands until it strikes, like every other skill", function()
    local look = SkillLook.get("FlameSkill1")
    check(look ~= nil, "nothing")
    check(look.strikeAt == Timing.Skill1.windup, `strikes at {look.strikeAt}`)
    check(look.size == Timing.Skill1.reach, `{look.size} long`)
end)

test("a bolt puffs on those in its lane, in the order it reaches them", function()
    local from, way = vector.create(0, 3, 0), vector.create(0, 0, -1)
    local a, b, beside, behind, far = vector.create(0.5, 3, -6), vector.create(-1, 3, -15), vector.create(5, 3, -9), vector.create(0, 3, 4), vector.create(0, 3, -40)
    local found = SkillLook.inLane(from, way, { far, b, beside, a, behind }, 26, 2)
    check(#found == 2 and found[1].at == a and found[2].at == b, `{#found} found`)
    check(math.abs(found[1].share - 6 / 26) < 1e-4, `reached at {found[1].share}`)
end)

if #failures > 0 then
    error(`{#failures} of {count} aftermath tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Aftermath tests passed: {count}`)
