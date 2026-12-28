--!strict
-- What each locked skill draws: shape, size, timing and color. Plain numbers, no Roblox instances.
-- Sizes and durations come from docs/MILESTONE_1_FIVE_FLOOR.md, not from SkillLook.
local LockedSkillPose = require("../src/client/Effects/LockedSkillPose") :: any
local SkillLook = require("../src/client/Effects/SkillLook") :: any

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
local function check(condition: boolean, message: string)
    if not condition then
        error(message, 2)
    end
end

test("every skill pose has an effect", function()
    for _, name in LockedSkillPose.names() do
        check(SkillLook.get(name) ~= nil, `{name} draws nothing`)
    end
    equal(SkillLook.get("Basic1"), nil, "a Basic")
end)

test("sizes and durations match the documented skills", function()
    local rows: { any } = {
        { "FlameSkill2", "lane", 10, 3 }, { "FlameSkill3", "circle", 12, 0 }, { "FlameUltimate", "circle", 18, 0 },
        { "LightningSkill2", "lane", 28, 0 }, { "LightningSkill3", "chain", 10, 0 }, { "LightningUltimate", "aura", 0, 4 },
        { "FrostSkill2", "circle", 10, 4 }, { "FrostSkill3", "aura", 0, 4 }, { "FrostUltimate", "circle", 16, 0 },
    }
    for _, row in rows do
        local look = SkillLook.get(row[1])
        equal(look.shape, row[2], `{row[1]} shape`)
        equal(look.size, row[3], `{row[1]} size`)
        equal(look.lasts, row[4], `{row[1]} duration`)
    end
end)

test("the strike lands while the pose is striking", function()
    for _, name in LockedSkillPose.names() do
        local look, seconds = SkillLook.get(name), LockedSkillPose.seconds(name)
        local share = look.strikeAt / seconds
        check(share >= 0.4 and share <= 0.8, `{name} strikes at {share} of its pose`)
    end
end)

test("only Static Needle follows the camera until it fires", function()
    for _, name in LockedSkillPose.names() do
        equal(SkillLook.get(name).followsCamera, name == "LightningSkill2", name)
    end
end)

test("Ashen Verdict warns for 1 second", function()
    equal(SkillLook.get("FlameUltimate").strikeAt, 1, "delay")
end)

test("no player color can be taken for an enemy's gold warning", function()
    -- Hostile gold is a yellow: hue 35 to 60 with green close to red.
    for _, name in LockedSkillPose.names() do
        for _, color in { SkillLook.get(name).core, SkillLook.get(name).main } do
            local r, g, b = color[1], color[2], color[3]
            check(not (r > 200 and g > 0.8 * r and b < 0.6 * r), `{name} looks gold`)
        end
    end
end)

test("the area goes at the enemy that was aimed at, inside its range", function()
    local origin, aim = vector.create(0, 3, 0), vector.create(0, 0, -1)
    local near, side, far = vector.create(1, 3, -9), vector.create(9, 3, 0), vector.create(0, 3, -30)
    equal(SkillLook.areaCenter(origin, aim, { side, near }, 18), near, "enemy ahead")
    equal(SkillLook.areaCenter(origin, aim, { side, far }, 18), vector.create(0, 3, -12), "nobody in reach")
end)

test("Chain Flash links the aimed enemy and at most two others within 10 studs of it", function()
    local origin, aim = vector.zero, vector.create(0, 0, -1)
    local a, b, c, d, e = vector.create(0, 0, -6), vector.create(3, 0, -6), vector.create(0, 0, -14), vector.create(-9, 0, -6), vector.create(0, 0, -17)
    local hops = SkillLook.chain(origin, aim, { e, d, c, b, a }, 18, 10)
    equal(#hops, 3, "links")
    equal(hops[1], a, "first")
    equal(hops[2], b, "second")
    equal(hops[3], c, "third")
    equal(#SkillLook.chain(origin, aim, { a }, 18, 10), 1, "one enemy")
    equal(#SkillLook.chain(origin, aim, {}, 18, 10), 0, "no enemies")
end)

test("a jagged bolt keeps its ends and bends in between", function()
    local from, to = vector.create(0, 0, 0), vector.create(0, 0, -20)
    local points = SkillLook.jagged(from, to, 6, 1, function() return 1 end)
    equal(#points, 7, "points")
    equal(points[1], from, "start")
    equal(points[7], to, "end")
    check(vector.magnitude(points[4] - vector.create(0, 0, -10)) > 0.5, "straight")
    for _, point in points do
        check(math.abs(point.x) <= 1.5 and math.abs(point.y) <= 1.5, "bends too far")
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} skill look tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Skill look tests passed: {count}`)
