--!strict
-- The panel with which an admin skips floors: where it is on many screens, and what its buttons choose.
local FloorPanel = require("../src/client/UI/FloorPanel") :: any
local SkipOffer = require("../src/client/UI/SkipOffer") :: any
local Theme = require("../src/client/UI/Slice0UITheme") :: any

local function check(passed: boolean, label: string)
    if not passed then error(label, 2) end
end
for _, size in { { 1920, 1080 }, { 1280, 720 }, { 1040, 520 }, { 844, 390 }, { 736, 356 }, { 667, 317 }, { 568, 320 }, { 568, 262 },
    { 390, 786 }, { 360, 640 }, { 320, 568 }, { 320, 510 } } do
    local width, height = size[1], size[2]
    for _, scale in { 0.85, 1, 1.15 } do
        local at = `{width}x{height} at {scale}`
        local layout = FloorPanel.measure(width, height)
        local hud, fight, boss = Theme.sanctuaryHud(width, height, scale), Theme.fightRows(width, height, scale), Theme.bossRows(width, height)
        local entry = layout.entry
        check(entry.x >= 0 and entry.y >= 0 and entry.w >= 72 and entry.h >= 40, `{at}: the button for a thumb`)
        for name, rect in { floor = hud.floor, boss = boss.boss, message = boss.message, actions = fight.actions, skills = fight.skills, vitals = fight.vitals } :: { [string]: any } do
            check(not Theme.rectsOverlap(entry, rect), `{at}: the button is over the {name}`)
        end
        -- The offer to everybody, under the button of an admin.
        local offer = SkipOffer.measure(width, height)
        check(offer.x >= 0 and offer.y + offer.h <= height and offer.w >= 96 and offer.h >= 44, `{at}: the offer for a thumb`)
        check(not Theme.rectsOverlap(entry, offer), `{at}: both buttons`)
        for name, rect in { floor = hud.floor, boss = boss.boss, message = boss.message, actions = fight.actions, skills = fight.skills, vitals = fight.vitals } :: { [string]: any } do
            check(not Theme.rectsOverlap(offer, rect), `{at}: the offer is over the {name}`)
        end
        local panel = layout.panel
        check(panel.x >= 0 and panel.y >= 0 and panel.x + panel.w <= width and panel.y + panel.h <= height, `{at}: the panel leaves the screen`)
        local all = { layout.title, layout.close, layout.number, layout.go, table.unpack(layout.steps) }
        check(#layout.steps == 4, "four steps")
        for index, a in all do
            check(a.x >= 0 and a.y >= 0 and a.x + a.w <= panel.w and a.y + a.h <= panel.h, `{at}: part {index} leaves the panel`)
            check(index == 1 or (a.w >= 44 and a.h >= 44), `{at}: part {index} for a thumb`)
            for other = index + 1, #all do
                check(not Theme.rectsOverlap(a, all[other]), `{at}: parts {index} and {other}`)
            end
        end
    end
end
-- The steps stop at both ends of the tower.
check(FloorPanel.step(11, 1) == 12 and FloorPanel.step(11, -10) == 1 and FloorPanel.step(95, 10) == 100 and FloorPanel.step(1, -1) == 1, "steps")
check(FloorPanel.read("42", 7) == 42 and FloorPanel.read(" 42 ", 7) == 42 and FloorPanel.read("500", 7) == 100 and FloorPanel.read("0", 7) == 1, "typed")
check(FloorPanel.read("", 7) == 7 and FloorPanel.read("abc", 7) == 7 and FloorPanel.read("nan", 7) == 7 and FloorPanel.read("4.6", 7) == 4, "nonsense keeps the number")
check(SkipOffer.text({ credits = 2, isFree = false, price = 50 }) == "Skip floor\n2 left", "paid already")
check(SkipOffer.text({ credits = 0, isFree = false, price = 50 }) == "Skip floor\n50 Robux", "price")
check(SkipOffer.text({ credits = 0, isFree = false, price = nil }) == "Skip floor\nRobux", "no price yet")
check(SkipOffer.text({ credits = 0, isFree = true, price = nil }) == "Skip floor\nFree test", "Studio")
print("Floor panel checks passed")
