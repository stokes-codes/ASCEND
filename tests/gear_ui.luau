--!strict
-- What the chest screen says, how it fits every screen, how armor fits a body and how the chest opens.
-- Pure code only. Expected values are written out by hand.
local ArmorFit = require("../src/client/Art/ArmorFit") :: any
local ChestMotion = require("../src/client/Effects/ChestMotion") :: any
local Gear = require("../src/shared/Gear") :: any
local GearBoxes = require("../src/client/Art/GearBoxes") :: any
local GearLayout = require("../src/client/UI/GearLayout") :: any
local GearState = require("../src/client/UI/GearState") :: any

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
    if math.abs(actual - expected) > 1e-3 then
        error(`{label or "value"}: expected about {expected}, got {actual}`, 2)
    end
end

local CACHE, ASHEN = Gear.chests[1], Gear.armor.ashen_guard
local function view(change: any): any
    local v = { gold = 0, owned = {}, worn = nil, pending = nil }
    for key, value in change do v[key] = value end
    return v
end

-- Cards
test("a chest that can be paid offers to open for its price", function()
    local card = GearState.card(CACHE, view({ gold = 80 }))
    equal(card.button, "OPEN  80 GOLD")
    equal(card.action, "Buy")
    equal(card.id, "cinder-cache")
    equal(card.look, "Buy")
end)
test("a chest that is too expensive says how much is missing", function()
    local card = GearState.card(CACHE, view({ gold = 35 }))
    equal(card.button, "45 MORE GOLD")
    equal(card.action, nil)
    equal(card.look, "Short")
end)
test("owned armor can be worn, and worn armor says so", function()
    local owned = GearState.card(CACHE, view({ owned = { ashen_guard = true }, worn = "sentinel_plate" }))
    equal(owned.button, "WEAR")
    equal(owned.action, "Wear")
    equal(owned.id, "ashen_guard")
    local worn = GearState.card(CACHE, view({ owned = { ashen_guard = true }, worn = "ashen_guard" }))
    equal(worn.button, "WEARING")
    equal(worn.action, nil)
end)
test("nothing can be pressed while an answer is on its way", function()
    local waiting = GearState.card(CACHE, view({ gold = 500, pending = "cinder-cache" }))
    equal(waiting.button, "...")
    equal(waiting.action, nil)
    equal(GearState.card(Gear.chests[2], view({ gold = 500, pending = "cinder-cache" })).action, nil, "the other chest")
end)
test("effects are plain sentences", function()
    equal(table.concat(GearState.effects(ASHEN), "|"), "10% less damage taken")
    equal(table.concat(GearState.effects(Gear.armor.sentinel_plate), "|"), "15% less damage taken|15% more damage dealt")
end)
test("the level line says what the level gives and what comes next", function()
    equal(GearState.levelLine(1, 0, 50), "LEVEL 1     50 MANA")
    equal(GearState.levelLine(3, 0.06, 70), "LEVEL 3     +6% DAMAGE     70 MANA")
    equal(GearState.nextLine(12, 70, 0.03), "58 XP to the next level: +3% damage")
    equal(GearState.nextLine(12, 160, 0), "148 XP to the next level")
end)
test("a refusal is explained", function()
    equal(GearState.refusal("NotEnoughGold"), "Not enough Gold yet. Clear floors to earn more.")
    equal(GearState.refusal("InRun"), "Return to the Sanctuary first.")
    equal(GearState.refusal("something new"), "That did not work. Try again.")
end)
test("an answer only settles the request it belongs to", function()
    local late = { ok = true, action = "Buy", id = "cinder-cache", armorId = "ashen_guard" }
    equal(GearState.settles("Buy", "cinder-cache", late), true)
    -- The first request ran out of time and another one is on its way.
    equal(GearState.settles("Buy", "keeper-reliquary", late), false)
    equal(GearState.settles("Wear", "cinder-cache", late), false)
    -- The second answer to the same chest, pressed twice, finds nothing left to settle.
    equal(GearState.settles(nil, nil, { ok = false, action = "Buy", id = "cinder-cache", reason = "Owned" }), false)
    -- A payload the server could not read has no ID.
    equal(GearState.settles("Buy", "cinder-cache", { ok = false, reason = "Invalid" }), true)
    equal(GearState.settles(nil, nil, { ok = false, reason = "Invalid" }), false)
    equal(GearState.settles("Buy", "cinder-cache", "nonsense"), false)
end)
test("the owned list is read back from text", function()
    local owned = GearState.readOwned("ashen_guard,sentinel_plate")
    equal(owned.ashen_guard, true)
    equal(owned.sentinel_plate, true)
    equal(owned.sanctuary_iron, nil)
    equal(next(GearState.readOwned("")), nil)
    equal(next(GearState.readOwned(nil)), nil)
end)

-- Layout
test("the screen fits phones, tablets and desktops", function()
    for _, size in {
        { 320, 480 }, { 480, 320 }, { 375, 667 }, { 667, 375 }, { 390, 844 }, { 844, 390 }, { 568, 320 },
        { 768, 1024 }, { 1024, 768 }, { 1280, 720 }, { 1920, 1080 }, { 2560, 1080 },
    } do
        local name = `{size[1]}x{size[2]}`
        local layout = GearLayout.measure(size[1], size[2], 3)
        local p = layout.panel
        assert(p.x >= 0 and p.y >= 0 and p.x + p.w <= size[1] and p.y + p.h <= size[2], name .. " panel leaves the screen")
        assert(layout.close.w >= 44 and layout.close.h >= 44, name .. " close button")
        equal(#layout.cards, 3)
        for index, card in layout.cards do
            assert(card.x >= 0 and card.x + card.w <= p.w and card.y >= layout.header and card.y + card.h <= p.h, `{name} card {index}`)
            local other = layout.cards[index + 1]
            assert(not other or card.x + card.w <= other.x or card.y + card.h <= other.y, `{name} cards {index} overlap`)
        end
        local inside, card = layout.inside, layout.cards[1]
        for key, rect in inside do
            assert(rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= card.w and rect.y + rect.h <= card.h, `{name} {key} leaves its card`)
        end
        assert(inside.button.h >= 44 and inside.button.w >= 110, name .. " button size")
        assert(inside.picture.h >= 70 and inside.picture.w >= 90, `{name} picture {inside.picture.w}x{inside.picture.h}`)
        for a, first in { "name", "effects", "button" } do
            for b, second in { "name", "effects", "button" } do
                local r, s = inside[first], inside[second]
                assert(a >= b or r.y + r.h <= s.y or s.y + s.h <= r.y, `{name} {first} covers {second}`)
            end
        end
    end
end)

-- Armor on a body
local BLOCKY = { UpperTorso = { 2, 1.6, 1 }, UpperArm = { 1, 1.169, 1 }, LowerArm = { 1, 1.052, 1 } }
local function limbSize(limb: string): { number }
    return BLOCKY[string.gsub(string.gsub(limb, "Left", ""), "Right", "")]
end
test("every armor piece sits around its limb and is wider than it", function()
    for id, pieces in GearBoxes.armor do
        local covered: { [string]: number } = {}
        for _, piece in pieces do
            local size = limbSize(piece.limb)
            assert(size, id .. " " .. piece.limb)
            for _, box in piece.boxes do
                local at = ArmorFit.place(piece.limb, box, size[1], size[2], size[3])
                local label = `{id} {piece.limb}`
                assert(math.abs(at.x) < size[1] * 0.75 and math.abs(at.y) < size[2] * 0.75 and math.abs(at.z) < size[3] * 1.1,
                    `{label} is at {at.x}, {at.y}, {at.z}`)
                covered[piece.limb] = math.max(covered[piece.limb] or 0, at.x + at.w / 2)
            end
        end
        for limb, reach in covered do
            assert(reach > limbSize(limb)[1] / 2 + 0.01, `{id} {limb} hides inside the body at {reach}`)
        end
    end
end)
test("both sides mirror each other", function()
    local left = ArmorFit.place("LeftUpperArm", { -1.24, 0.62, 0, 0.72, 0.36, 0.86, 0, -9.947 }, 1, 1.169, 1)
    local right = ArmorFit.place("RightUpperArm", { 1.24, 0.62, 0, 0.72, 0.36, 0.86, 0, 9.947 }, 1, 1.169, 1)
    near(left.x, -right.x)
    near(left.y, right.y)
    near(left.tiltZ, -right.tiltZ)
end)
test("a slim body gets slim armor", function()
    local box = { 0, 0.24, -0.34, 1.92, 0.96, 0.44 }
    local wide = ArmorFit.place("UpperTorso", box, 2, 1.6, 1)
    local slim = ArmorFit.place("UpperTorso", box, 1.2, 1.6, 0.6)
    near(slim.w / wide.w, 0.6)
    near(slim.d / wide.d, 0.6)
end)

-- The chest opens
test("the lid stays shut, then opens all the way and stays open", function()
    equal(ChestMotion.sample(0.2, false).lid, 0)
    equal(ChestMotion.sample(ChestMotion.OPENS - 0.01, false).lid, 0)
    near(ChestMotion.sample(ChestMotion.OPENS + 0.6, false).lid, 1)
    near(ChestMotion.sample(ChestMotion.SECONDS, false).lid, 1)
end)
test("it shakes harder until it opens, and never without motion", function()
    local early, late = 0, 0
    for step = 0, 20 do
        early = math.max(early, math.abs(ChestMotion.sample(0.4 + step * 0.005, false).shake))
        late = math.max(late, math.abs(ChestMotion.sample(ChestMotion.OPENS - 0.12 + step * 0.005, false).shake))
        equal(ChestMotion.sample(0.4 + step * 0.05, true).shake, 0)
    end
    assert(late > early and early > 0, `shake {early} then {late}`)
end)
test("every piece leaves after the lid opens and arrives before the name is up", function()
    for total = 1, 8 do
        for index = 1, total do
            equal(ChestMotion.piece(index, total, ChestMotion.OPENS), 0, `piece {index} of {total} starts too early`)
            equal(ChestMotion.piece(index, total, ChestMotion.WORN), 1, `piece {index} of {total} arrives too late`)
        end
    end
    assert(ChestMotion.WORN < ChestMotion.SECONDS - 1, "no time to look")
end)
test("a piece flies without jumping", function()
    local before = 0
    for step = 0, 400 do
        local now = ChestMotion.piece(2, 5, step / 100)
        assert(now >= before and now - before < 0.06, `jump at {step / 100}`)
        before = now
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} gear screen tests failed:\n` .. table.concat(failures, "\n"))
end
print(`Gear screen tests passed: {count}`)
