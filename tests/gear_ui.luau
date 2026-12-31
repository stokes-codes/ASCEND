--!strict
-- What the chest screen says, how it fits every screen, how armor fits a body and how the chest opens.
-- Pure code only. Expected values are written out by hand.
local ArmorFit = require("../src/client/Art/ArmorFit") :: any
local ChestMotion = require("../src/client/Effects/ChestMotion") :: any
local Gear = require("../src/shared/Gear") :: any
local GearBoxes = require("../src/client/Art/GearBoxes") :: any
local ArmorSlots = require("../src/client/Art/ArmorSlots") :: any
local KitIndex = require("../src/client/Art/KitIndex") :: any
local GearLayout = require("../src/client/UI/GearLayout") :: any
local Trials = require("../src/shared/Trials") :: any
local GearState = require("../src/client/UI/GearState") :: any
local UIState = require("../src/client/UI/Slice0UIState") :: any
local Theme = require("../src/client/UI/Slice0UITheme") :: any

local SwordShapes = require("../src/client/Art/SwordShapes") :: any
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
test("team shop seconds follow server time across delayed opens, expiry and departure", function()
    local function check(deadline: any, now: number, expected: number?)
        local got = GearState.shopSeconds(deadline, now)
        equal(got, expected)
    end
    local t = 1800000000.125
    check(nil, t, nil)
    check("30", t, nil)
    check(false, t, nil)
    check(0/0, t, nil)
    check(math.huge, t, nil)
    check(-math.huge, t, nil)
    local ends = t + 30
    check(ends, t, 30)
    check(ends, t + 0.9375, 30)
    check(ends, t + 1, 29)
    check(ends, t + 13.5, 17) -- first display after delayed replication
    check(ends, t + 24, 6) -- reopen
    check(ends, t + 29.9375, 1)
    check(ends, ends, nil)
    check(ends, ends + 1, nil)
    check(nil, t + 15, nil) -- teammate left
    check(t + 90, t + 60, 30) -- next floor
end)

test("a chest that can be paid offers to open for its price", function()
    local card = GearState.card(CACHE, view({ gold = 80 }))
    equal(card.button, "Open for 80 Gold")
    equal(card.action, "Buy")
    equal(card.id, "cinder-cache")
    equal(card.look, "Buy")
end)
test("a chest that is too expensive says how much is missing", function()
    local card = GearState.card(CACHE, view({ gold = 35 }))
    equal(card.button, "45 more Gold")
    equal(card.action, nil)
    equal(card.look, "Short")
end)
test("owned armor can be worn, and worn armor says so", function()
    local owned = GearState.card(CACHE, view({ owned = { ashen_guard = true }, worn = "sentinel_plate" }))
    equal(owned.button, "Wear")
    equal(owned.action, "Wear")
    equal(owned.id, "ashen_guard")
    local worn = GearState.card(CACHE, view({ owned = { ashen_guard = true }, worn = "ashen_guard" }))
    equal(worn.button, "Wearing")
    equal(worn.action, nil)
end)
test("nothing can be pressed while an answer is on its way", function()
    local waiting = GearState.card(CACHE, view({ gold = 500, pending = "cinder-cache" }))
    equal(waiting.button, "...")
    equal(waiting.action, nil)
    equal(GearState.card(Gear.chests[2], view({ gold = 500, pending = "cinder-cache" })).action, nil, "the other chest")
end)
-- Swords
test("the shop shows three weapons or chests: the best one you own and what comes after it", function()
    local count = #Gear.swords
    equal(GearState.shelf(Gear.swords, {}), 1)
    equal(GearState.shelf(Gear.swords, { cinder_pick = true }), 1)
    local second = table.find(Gear.swords, Gear.swordById("keepers_oath"))
    equal(GearState.shelf(Gear.swords, { cinder_edge = true, keepers_oath = true }), second)
    equal(GearState.shelf(Gear.swords, { keepers_oath = true, ashen_guard = true }), second, "armor is no sword")
    equal(GearState.shelf(Gear.chests, { sentinel_plate = true, crownless = true }), 3, "a sword is no armor")
    equal(GearState.shelf(Gear.swords, { [Gear.swords[count].id] = true }), count - 2, "never fewer than three")
end)
test("the arrows move the shelf by a whole page and stop at both ends", function()
    equal(GearState.turnShelf(1, 1, 25), 4)
    equal(GearState.turnShelf(4, -1, 25), 1)
    equal(GearState.turnShelf(2, -1, 25), 1)
    equal(GearState.turnShelf(22, 1, 25), 23)
    equal(GearState.turnShelf(23, 1, 25), 23)
    equal(GearState.turnShelf(1, 1, 3), 1)
    equal(GearState.turnShelf(1, 1, 2), 1)
    equal(GearState.turnShelf(1, 1, 3, 2), 2, "two at a time")
end)
test("a sword is bought, taken in hand and shown as held", function()
    local sword = { id = "cinder_edge", price = 120, power = 0.10 }
    local function hold(change: any): any
        local shown: any = { gold = 0, owned = {}, worn = "ashen_guard", sword = nil, pending = nil }
        for key, value in change do shown[key] = value end
        return GearState.swordCard(sword, shown)
    end
    local offer = hold({ gold = 120 })
    equal(offer.button, "Buy for 120 Gold")
    equal(offer.action, "Buy")
    equal(offer.id, "cinder_edge")
    equal(hold({ gold = 100 }).button, "20 more Gold")
    equal(hold({ gold = 100 }).action, nil)
    local mine = hold({ owned = { cinder_edge = true } })
    equal(mine.button, "Take")
    equal(mine.action, "Wear")
    equal(mine.id, "cinder_edge")
    equal(hold({ owned = { cinder_edge = true }, sword = "cinder_edge" }).button, "In hand")
    equal(hold({ owned = { cinder_edge = true }, sword = "cinder_edge" }).action, nil)
    equal(hold({ gold = 120, pending = "cinder_edge" }).look, "Wait")
    equal(hold({ gold = 120, pending = "cinder-cache" }).action, nil, "one press at a time")
end)
test("every weapon for sale has a shape or a model a hand can hold, and every armor one a body can wear", function()
    for _, chest in Gear.chests do
        local found, boxes = KitIndex.find(chest.armorId), GearBoxes.armor[chest.armorId]
        assert((found ~= nil) ~= (boxes ~= nil), chest.armorId .. " needs one look")
        if found then
            for name in found.pieces do
                assert(ArmorSlots.of(name, true) and ArmorSlots.of(name, false), `{chest.armorId}: where does {name} go?`)
            end
        end
    end
    local last: any = 0
    for _, sword in Gear.swords do
        local found = KitIndex.find(sword.id)
        local shape = SwordShapes.shapes[sword.id]
        assert((found ~= nil) ~= (shape ~= nil), sword.id .. " needs one look")
        if found then
            local top, bottom = -math.huge, math.huge
            for _, piece in found.pieces do
                top = math.max(top, piece.at[2] + piece.size[2] / 2)
                bottom = math.min(bottom, piece.at[2] - piece.size[2] / 2)
            end
            assert(bottom < 0 and top > 1.5 and top < 8, `{sword.id} goes from {bottom} to {top}`)
            continue
        end
        local top: any, bottom: any = -math.huge, math.huge
        for _, box in shape.boxes do
            for index = 4, 6 do assert(box[index] > 0, "a box without a size") end
            top = math.max(top, box[2] + box[5] / 2)
            bottom = math.min(bottom, box[2] - box[5] / 2)
            assert(shape.paints[box[7]], "a box without a paint")
        end
        assert(bottom < 0 and top > 2.5, "the hand holds it at zero and the blade goes up")
        near(shape.length, top)
        assert(top > last, "a better sword is longer")
        last = top
    end
end)
test("a power can be used from its level on", function()
    local function power(change: any): any
        local shown: any = { powerId = "Flame", level = 5, pending = nil }
        for key, value in change do shown[key] = value end
        return GearState.powerCard("Frost", shown, 5)
    end
    equal(power({}).action, "Power")
    equal(power({}).id, "Frost")
    equal(power({ level = 4 }).button, "Level 5")
    equal(power({ level = 4 }).action, nil)
    equal(power({ powerId = "Frost" }).look, "Worn")
    equal(power({ pending = "Frost" }).look, "Wait")
    equal(power({ pending = "Lightning" }).action, nil)
end)
test("a power that is not earned yet shows how far the player is", function()
    local trial = Trials.Frost
    local function power(level: number, done: number): any
        return GearState.powerCard("Frost", { powerId = "Flame", level = level, pending = nil }, 5, trial, done)
    end
    equal(power(4, 0).button, "Level 5")
    equal(power(5, 0).button, "Parried 0 / 15")
    equal(power(9, 14).button, "Parried 14 / 15")
    equal(power(9, 14).action, nil)
    equal(power(9, 15).action, "Power")
    -- The card says what to do until it is done.
    equal(power(4, 0).task, trial.line)
    equal(power(9, 14).task, trial.line)
    equal(power(9, 15).task, nil)
end)
test("the shop tabs are big enough to tap and stay in the header", function()
    for _, screen in { { 1280, 720 }, { 1920, 1080 }, { 844, 390 }, { 667, 375 }, { 375, 667 }, { 390, 844 }, { 768, 1024 } } do
        local layout = GearLayout.measure(screen[1], screen[2], 3)
        equal(#layout.tabs, 3)
        for index, tab in layout.tabs do
            assert(tab.h >= 44 and tab.w >= 76, `{screen[1]}: too small`)
            assert(tab.y >= 0 and tab.y + tab.h <= layout.level.y, "over the level line")
            local after = layout.tabs[index + 1] or layout.close
            assert(tab.x + tab.w <= after.x, "over the next button")
        end
        local gold, last = layout.gold, layout.tabs[3]
        assert(gold.y >= last.y + last.h or (gold.x >= last.x + last.w and gold.x + gold.w <= layout.close.x), "no room for the Gold")
        assert(gold.w >= 90 and gold.x + gold.w <= layout.panel.w)
        assert(gold.y < layout.level.y or gold.x >= layout.level.x + layout.level.w, "Gold over the level line")
        assert(layout.message.y + layout.message.h <= layout.header, "the message is over the cards")
        assert(layout.level.y + layout.level.h <= layout.header, "over the cards")
    end
end)
test("effects are plain sentences", function()
    equal(table.concat(GearState.effects(ASHEN), "|"), "10% less damage taken")
    equal(table.concat(GearState.effects(Gear.armor.sentinel_plate), "|"), "15% less damage taken|15% more damage dealt")
end)
test("the level line says what the level gives and what comes next", function()
    equal(GearState.levelLine(1, 0, 50), "Level 1     50 mana")
    equal(GearState.levelLine(3, 0.06, 70), "Level 3     +6% damage     70 mana")
    equal(GearState.nextLine(12, 70, 0.03), "58 XP to the next level: +3% damage")
    equal(GearState.nextLine(12, 160, 0), "148 XP to the next level")
end)
test("a sword says how long it stays sharp, and the shop says when the one in hand is dull", function()
    equal(GearState.sharpLine(12), "Sharp up to Floor 12")
    equal(GearState.sharpLine(100), "Never goes dull")
    equal(GearState.dullLine(13, 0.95), "Your sword does 95% damage on Floor 13")
    equal(GearState.dullLine(13, 1), nil)
    equal(GearState.dullNote(0.95), "Dull: 95% damage")
    equal(GearState.dullNote(1), nil)
end)
test("the shop is offered after a floor, but not after the last one", function()
    equal(UIState.betweenFloors("Cleared", nil), true)
    equal(UIState.betweenFloors("Cleared", 500), false)
    equal(UIState.betweenFloors("Combat", nil), false)
    equal(UIState.betweenFloors("Defeat", nil), false)
end)
test("a refusal is explained", function()
    equal(GearState.refusal("NotEnoughGold"), "Not enough Gold yet. Clear floors to earn more.")
    equal(GearState.refusal("InRun"), "Clear this floor first.")
    equal(GearState.refusal("something new"), "That did not work. Try again.")
end)
test("an answer only counts for the try it belongs to", function()
    local bought = { ok = true, action = "Buy", id = "cinder-cache", armorId = "ashen_guard", token = 1 }
    equal(GearState.outcome(1, bought), "Open")
    -- That try ran out of time. Another chest, or the same chest again, is waiting now.
    equal(GearState.outcome(2, bought), "Ignore")
    equal(GearState.outcome(nil, bought), "Ignore")
    local refused = { ok = false, action = "Buy", id = "cinder-cache", reason = "InRun", token = 1 }
    equal(GearState.outcome(1, refused), "Refuse")
    equal(GearState.outcome(2, refused), "Ignore", "an old refusal")
    equal(GearState.outcome(2, { ok = true, action = "Buy", id = "cinder-cache", armorId = "ashen_guard", token = 2 }), "Open")
    equal(GearState.outcome(3, { ok = true, action = "Wear", id = "ashen_guard", armorId = "ashen_guard", token = 3 }), "Done")
    equal(GearState.outcome(3, { ok = false, reason = "Invalid" }), "Ignore")
    equal(GearState.outcome(3, "nonsense"), "Ignore")
end)
test("a second try for a chest the first one already paid opens it", function()
    equal(GearState.outcome(2, { ok = false, action = "Buy", id = "cinder-cache", reason = "Owned", token = 2 }), "Open")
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
        assert(#layout.cards == 3 or (#layout.cards == 2 and math.min(size[1], size[2]) < 400), `{name}: {#layout.cards} cards`)
        for key, arrow in { back = layout.back, next = layout.next } :: { [string]: any } do
            assert(arrow.w >= 44 and arrow.h >= 44, `{name} {key} is too small`)
            assert(arrow.x >= 0 and arrow.x + arrow.w <= p.w and arrow.y >= layout.header and arrow.y + arrow.h <= p.h, `{name} {key} leaves the panel`)
            for _, card in layout.cards do
                assert(arrow.x + arrow.w <= card.x or card.x + card.w <= arrow.x or arrow.y + arrow.h <= card.y or card.y + card.h <= arrow.y, `{name} {key} covers a card`)
            end
        end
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

test("the text of a card never runs under its button, down to tiny windows", function()
    for width = 320, 920, 8 do
        for height = 320, 920, 8 do
            local inside = GearLayout.measure(width, height, 3).inside
            for a, first in { "picture", "name", "effects", "button" } do
                for b, second in { "picture", "name", "effects", "button" } do
                    local r, q = inside[first], inside[second]
                    assert(a >= b or r.y + r.h <= q.y + 0.01 or q.y + q.h <= r.y + 0.01 or r.x + r.w <= q.x + 0.01 or q.x + q.w <= r.x + 0.01,
                        `{width}x{height} {first} covers {second}`)
                end
                assert(inside[first].w >= 60 and inside[first].h >= 20, `{width}x{height} {first} is too small`)
            end
        end
    end
end)

test("the button in the Sanctuary never covers another control", function()
    local checked, short, shared = 0, 0, 0
    local function checkAt(width: number, height: number, scale: number, real: boolean?)
        local hud = Theme.sanctuaryHud(width, height, scale)
        local at = GearLayout.entry(width, height, hud)
        local name = `{width}x{height} at {scale}`
        assert(at.h >= 44 and at.w >= 88, name .. " is too small to touch")
        assert(at.x >= 0 and at.y >= 0 and at.x + at.w <= width and at.y + at.h <= height, name .. " leaves the screen")
        for _, key in { "sanctuary", "progress", "floor", "vitals", "menu" } do
            local r = hud[key]
            assert(at.x >= r.x + r.w or r.x >= at.x + at.w or at.y >= r.y + r.h or r.y >= at.y + at.h,
                `{name} covers {key}: {at.x},{at.y} {at.w}x{at.h}`)
        end
        checked += 1
        if at.w < 168 then
            short += 1
        end
        -- The settings button goes beside it, not on it. On a tiny window they share the place.
        local shop, other = GearLayout.entries(width, height, hud)
        assert(shop.h >= 44 and shop.w >= 60 and other.h >= 44 and other.w >= 44, name .. " too small to touch")
        if other.w < 88 then
            shared += 1
            assert(not real, name .. " has to share the place")
        end
        local all = { shop, other, hud.sanctuary, hud.progress, hud.floor, hud.vitals, hud.menu }
        for index = 1, 2 do
            local mine = all[index]
            assert(mine.x >= 0 and mine.x + mine.w <= width and mine.y >= 0 and mine.y + mine.h <= height, name .. " leaves the screen")
            for k = index + 1, #all do
                local r = all[k]
                assert(mine.x >= r.x + r.w or r.x >= mine.x + mine.w or mine.y >= r.y + r.h or r.y >= mine.y + mine.h,
                    `{name}: button {index} covers {k}`)
            end
        end
    end
    local function check(width: number, height: number, real: boolean?)
        for _, scale in { 0.85, 1, 1.15 } do
            -- A phone may let the buttons share one place, but only when the player made everything larger.
            checkAt(width, height, scale, real and scale <= 1)
        end
    end
    -- The limits of the box and its size, as the HUD draws it, from the right edge.
    local large = Theme.sanctuaryHud(320, 480, 1.15).progress
    assert(math.abs(large.x - 160.2) < 0.1 and math.abs(large.x + large.w - 312) < 0.1 and math.abs(large.h - 57.5) < 0.1)
    for _, size in { { 844, 390 }, { 480, 320 }, { 568, 320 }, { 667, 375 }, { 874, 402 }, { 320, 568 }, { 375, 667 }, { 390, 844 },
        { 768, 1024 }, { 1437, 722 }, { 1920, 1080 } } do
        check(size[1], size[2], true)
    end
    for width = 320, 1920, 40 do
        for height = 320, 1080, 38 do check(width, height) end
    end
    for width = 320, 440, 4 do
        for height = 320, 480, 4 do check(width, height) end
    end
    check(320, 480)
    print(`  button places checked: {checked}, short label on {short}, shared place on {shared}`)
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
