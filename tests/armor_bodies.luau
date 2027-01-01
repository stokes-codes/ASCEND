--!strict
-- Armor on every kind of avatar. Joshua, 2026-12-31: "we also got reports of the armour pout on being clunky depending on
-- what was using it" and "the armour equipe anumation looks clunky on different bodies". No Roblox instances.
-- The bodies were measured in Studio on 2026-12-31: sizes of the limbs and where their joints are.
local ArmorFlight = require("../src/client/Art/ArmorFlight") :: any
local ArmorSlots = require("../src/client/Art/ArmorSlots") :: any
local ChestMotion = require("../src/client/Effects/ChestMotion") :: any

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
    count += 1
    local ok, err = pcall(body)
    if not ok then
        table.insert(failures, name .. "\n    " .. tostring(err))
    end
end
local function near(actual: number, expected: number, label: string, within: number?)
    if math.abs(actual - expected) > (within or 1e-6) then
        error(`{label}: expected {expected}, got {actual}`, 2)
    end
end

local function v(x: number, y: number, z: number): vector
    return vector.create(x, y, z)
end

test("a straight limb keeps the armor as the artist drew it", function()
    local lean = ArmorSlots.lean(v(0, 0.27, 0), v(0, -0.53, 0))
    near(lean.x, 0, "x")
    near(lean.y, 1, "y")
    near(lean.z, 0, "z")
    local w, h, d = ArmorSlots.thickness(1, 1.12, 1, lean)
    near(w, 1, "width")
    near(h, 1.12, "height")
    near(d, 1, "depth")
end)

test("a gauntlet follows an arm that leans, so the hand comes out of its end and not of its side", function()
    for name, arm in {
        Woman = { from = v(-0.19, 0.36, 0.07), to = v(0.19, -0.40, -0.20), size = { 0.66, 0.90, 0.59 } },
        Man = { from = v(-0.14, 0.30, 0), to = v(0.07, -0.45, -0.20), size = { 0.81, 1.16, 0.90 } },
    } :: { [string]: any } do
        local lean = ArmorSlots.lean(arm.from, arm.to)
        near(vector.magnitude(lean), 1, name)
        -- How far the wrist is from the middle line of the gauntlet.
        local wrist = arm.to - (arm.from + arm.to) / 2
        local beside = vector.magnitude(wrist - lean * vector.dot(wrist, lean))
        assert(beside < 0.01, `{name}: the wrist is {beside} beside the gauntlet`)
        local w, h, d = ArmorSlots.thickness(arm.size[1], arm.size[2], arm.size[3], lean)
        assert(w < arm.size[1] and w > 0.3 and d <= arm.size[3] and d > 0.3 and h > 0, `{name}: {w} {h} {d}`)
    end
end)

test("a gauntlet sits on an arm that is not in the middle of its part", function()
    -- John: the arm runs along x 0.19.
    local x, z, w = ArmorSlots.centre(v(0.19, 0.3, 0), v(0.19, -0.45, 0), 1, 1)
    near(x, 0.19, "x")
    near(z, 0, "z")
    near(w, 0.62, "only as wide as the arm")
    local straight, deep, whole = ArmorSlots.centre(v(0, 0.27, 0), v(0, -0.53, 0), 1, 1)
    near(straight, 0, "blocky x")
    near(deep, 0, "blocky z")
    near(whole, 1, "blocky width")
    for _, pair in { { v(0, 0, 0), v(0, 0, 0) }, { v(9, 1, -9), v(9, -1, -9) }, { v(3, 0.01, 0), v(-3, 0, 0) } } do
        local far, back, wide = ArmorSlots.centre(pair[1], pair[2], 1, 1)
        assert(math.abs(far) <= 0.25 and math.abs(back) <= 0.25 and wide >= 0.5, `{far} {back} {wide}`)
    end
end)

test("odd joints never turn a piece over", function()
    for _, pair in { { v(0, 0, 0), v(0, 0, 0) }, { v(1, 0, 0), v(-1, 0, 0) }, { v(0, -1, 0), v(0, 1, 0) }, { v(2, 0.1, 1), v(-2, -0.1, -1) } } do
        local lean = ArmorSlots.lean(pair[1], pair[2])
        near(vector.magnitude(lean), 1, "length")
        assert(lean.y >= math.cos(math.rad(45)) - 1e-6, `it leans to {lean}`)
    end
end)

test("a round ornament stays round on a thin body", function()
    local slot = ArmorSlots.of("Accent_trim", true)
    local x, y = ArmorSlots.ornament(slot, 1.27, 2.02, 0.86)
    near(x, y, "round")
    assert(x > 0.6 and x < 1.1, `{x} times the size`)
    near(ArmorSlots.ornament(slot, 2, 1.6, 1), 1, "the artist's own body")
    assert(slot.isOrnament and not ArmorSlots.of("Cuirass_trim", true).isOrnament, "only the accent")
end)

test("what sticks out of armor is put away, and the rest of the player's own look stays", function()
    for name, zone in {
        Hat = "Head", Hair = "Head", Face = "Head", Back = "Body", Front = "Body", Shoulder = "Body", Neck = "Body", Waist = "Body",
        Jacket = "Body", Sweater = "Body", Shirt = "Body", TShirt = "Body",
    } :: { [string]: string } do
        assert(ArmorSlots.zone(name, nil) == zone, name)
    end
    for _, name in { "Pants", "Shorts", "DressSkirt", "LeftShoe", "RightShoe", "Eyebrow", "Eyelash" } do
        assert(ArmorSlots.zone(name, nil) == nil, name)
    end
    -- Old accessories do not say what they are, only where they hang.
    for name, zone in { HatAttachment = "Head", HairAttachment = "Head", FaceFrontAttachment = "Head", BodyBackAttachment = "Body", NeckAttachment = "Body", LeftShoulderAttachment = "Body", WaistBackAttachment = "Body" } :: { [string]: string } do
        assert(ArmorSlots.zone("Unknown", name) == zone, name)
    end
    assert(ArmorSlots.zone("Unknown", "RightFootAttachment") == nil and ArmorSlots.zone("Unknown", nil) == nil, "left alone")
end)

-- In the player's own space: right +X, up +Y, the chest at -Z. `half` is from the middle to the outside of an arm.
type Body = { name: string, half: number, feet: number, top: number, at: { [string]: vector } }
local function body(name: string, half: number, hip: number, torso: number): Body
    return {
        name = name, half = half, feet = -hip - 1, top = torso / 2 + 1.5,
        at = {
            Head = v(0, torso / 2 + 0.9, 0), UpperTorso = v(0, 0.2, 0), Torso = v(0, 0, 0),
            LeftUpperArm = v(-half + 0.4, 0.4, 0), RightUpperArm = v(half - 0.4, 0.4, 0),
            LeftLowerArm = v(-half + 0.3, -0.7, -0.1), RightLowerArm = v(half - 0.3, -0.7, -0.1),
            LeftLowerLeg = v(-0.4, -hip, 0), RightLowerLeg = v(0.4, -hip, 0),
        },
    }
end
local BODIES = { body("blocky", 2, 2, 1.7), body("tall", 1.35, 2.9, 2), body("woman", 1.2, 1.9, 1.7), body("man", 1.8, 2, 1.9), body("short", 2, 1.6, 1.5), body("giant", 3, 4, 3) }
local SET: { { any } } = {
    { "LeftUpperArm", false }, { "Head", false }, { "UpperTorso", true }, { "RightLowerLeg", false }, { "RightUpperArm", false },
    { "UpperTorso", false }, { "LeftLowerArm", false }, { "LeftLowerLeg", false }, { "RightLowerArm", false },
}

test("the legs come first, then the body, the arms, the shoulders and the helmet last, both sides of a pair together", function()
    local stages: any = {}
    for _, item in SET do stages[item[1] .. (if item[2] then "Back" else "")] = ArmorFlight.stage(item[1], item[2]) end
    assert(stages.LeftLowerLeg == stages.RightLowerLeg and stages.LeftLowerArm == stages.RightLowerArm and stages.LeftUpperArm == stages.RightUpperArm, "pairs")
    assert(stages.LeftLowerLeg < stages.UpperTorso and stages.UpperTorso <= stages.UpperTorsoBack and stages.UpperTorsoBack < stages.LeftLowerArm
        and stages.LeftLowerArm < stages.LeftUpperArm and stages.LeftUpperArm < stages.Head, "order")
    -- The body of six parts has the same order.
    assert(ArmorFlight.stage("Left Leg", false) == stages.LeftLowerLeg and ArmorFlight.stage("Torso", false) == stages.UpperTorso and ArmorFlight.stage("Right Arm", false) < stages.Head, "R6")
end)

test("no piece flies through the player, whatever body they have", function()
    for _, one in BODIES do
        for _, item in SET do
            local goal = one.at[item[1]]
            local path = ArmorFlight.path(item[1], item[2], goal, v(0, one.feet + 1.2, -5), one.half, one.top)
            local what = `{one.name} {item[1]}{if item[2] then " back" else ""}`
            local before = path(0)
            near(vector.magnitude(before - v(0, one.feet + 1.2, -5)), 0, what .. " starts in the chest", 1e-4)
            near(vector.magnitude(path(1) - goal), 0, what .. " ends on the body", 1e-4)
            for step = 1, 200 do
                local part = step / 200
                local now = path(part)
                assert(vector.magnitude(now - before) < 0.28, `{what} jumps {vector.magnitude(now - before)} at {part}`)
                if part <= ArmorFlight.HOVER then
                    local inside = math.abs(now.x) < one.half and math.abs(now.z) < 0.7 and now.y < one.top and now.y > one.feet
                    assert(not inside, `{what} is inside the player at {part}: {now}`)
                end
                before = now
            end
            -- The last stretch goes straight on, from outside.
            local hover = path(ArmorFlight.HOVER)
            local out = vector.normalize(hover - goal)
            assert(vector.magnitude(hover - goal) > 0.8, what .. " has no room to close")
            local middle = path((1 + ArmorFlight.HOVER) / 2)
            near(vector.dot(vector.normalize(middle - goal), out), 1, what .. " turns off its line", 1e-4)
        end
    end
end)

test("the back plate goes round the player and closes from behind", function()
    for _, one in BODIES do
        local path = ArmorFlight.path("UpperTorso", true, one.at.UpperTorso, v(0, one.feet + 1.2, -5), one.half, one.top)
        assert(path(ArmorFlight.HOVER).z > 1, one.name)
    end
end)

test("a piece is small in the chest, whole before it closes, and gives a little as it lands", function()
    near(ArmorFlight.size(0, 0, false), 0.3, "in the chest")
    near(ArmorFlight.size(ArmorFlight.HOVER, 0, false), 1, "before it closes")
    assert(ArmorFlight.size(1, 0.04, false) > 1.02 and ArmorFlight.size(1, 0.04, false) < 1.12, "lands")
    near(ArmorFlight.size(1, 1, false), 1, "at rest")
    near(ArmorFlight.size(1, 0.04, true), 1, "no knock with reduced motion")
    near(ArmorFlight.turn(ArmorFlight.HOVER, false), 0, "it is turned right before it closes")
    near(ArmorFlight.turn(0.2, true), 0, "no spin with reduced motion")
end)

test("every piece has its time: nothing before the chest is open, all on when the light flashes", function()
    for total = 1, 6 do
        local last = -1
        for index = 1, total do
            local early = ChestMotion.flight(index, total, 1.6)
            near(ChestMotion.flight(index, total, ChestMotion.OPENS), 0, "too early")
            near(ChestMotion.flight(index, total, ChestMotion.WORN), 1, "too late")
            assert(index == 1 or early <= last + 1e-9, "the next one is ahead")
            last = early
        end
    end
end)

test("a new body after a revive gets its armor only when the head and the legs are there too", function()
    -- The order in which a new body arrived in Studio on 2026-12-31. The head came last, up to 0.07 seconds later.
    local order = {
        "HumanoidRootPart", "LeftHand", "RightHand", "LeftLowerArm", "RightLowerArm", "LeftUpperArm", "RightUpperArm", "LeftFoot",
        "LeftLowerLeg", "UpperTorso", "LeftUpperLeg", "RightFoot", "RightLowerLeg", "LowerTorso", "RightUpperLeg", "Head",
    }
    local here: { [string]: boolean } = {}
    local function has(limb: string): boolean
        return here[limb] == true
    end
    for index, limb in order do
        assert(not ArmorSlots.isWhole(has), `dressed before {limb} came`)
        here[limb] = true
    end
    assert(ArmorSlots.isWhole(has), "never dressed")
    for _, limb in { "Head", "UpperTorso", "LeftLowerLeg", "RightLowerLeg", "LeftLowerArm", "RightUpperArm", "RightHand" } do
        here[limb] = nil
        assert(not ArmorSlots.isWhole(has), `dressed without {limb}`)
        here[limb] = true
    end
    local old: { [string]: boolean } = {}
    for _, limb in { "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg", "Head" } do
        assert(not ArmorSlots.isWhole(function(name: string) return old[name] == true end), `R6 dressed before {limb} came`)
        old[limb] = true
    end
    assert(ArmorSlots.isWhole(function(name: string) return old[name] == true end), "R6 never dressed")
end)

if #failures > 0 then
    error(`{#failures} of {count} armor body tests failed:\n` .. table.concat(failures, "\n"), 0)
end
print(`Armor body tests passed: {count}`)
