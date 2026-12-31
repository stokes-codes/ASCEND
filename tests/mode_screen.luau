--!strict
-- The screen where a player picks how to play: the same modes as the server, and every card can be read and hit on every screen.
local ModeScreen = require("../src/client/UI/ModeScreen") :: any
local Modes = require("../src/shared/Modes") :: any
local Theme = require("../src/client/UI/Slice0UITheme") :: any
local LimitlessService = require("../src/server/Limitless/LimitlessService") :: any
local TowerService = require("../src/server/Tower/TowerService") :: any

local CARDS = 5
local CARDS = 5
local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end

-- The list --
local seen: { [string]: boolean } = {}
for _, mode in Modes.list do
    check(not seen[mode.id], `{mode.id} is there twice`)
    seen[mode.id] = true
    check(#mode.name > 0 and #mode.line > 0 and #mode.line <= 46, `{mode.id}: words`)
    local sizes = if mode.world == "Tower" then TowerService.SIZES else LimitlessService.SIZES
    check(sizes[mode.id] == mode.size, `{mode.id}: the server starts it with {tostring(sizes[mode.id])} players`)
    check(Modes.of(mode.world, mode.size) == mode, `{mode.id}: found by place and size`)
end
for _, sizes in { TowerService.SIZES, LimitlessService.SIZES } do
    for id in sizes do
        check(seen[id], `{id} cannot be picked`)
    end
end
for size = 1, 4 do
    check(Modes.of("Tower", size) ~= nil and Modes.of("Limitless", size) ~= nil, `both places take {size}`)
end
check(Modes.get("Duo").size == 2 and Modes.get("Nothing") == nil and Modes.get(nil) == nil, "looking up a mode")

-- What a card and the line below say --
check(ModeScreen.actionText(Modes.get("Solo")) == "Climb", "alone it starts at once")
check(ModeScreen.actionText(Modes.get("Limitless")) == "Fight", "limitless is open")
check(ModeScreen.actionText(Modes.get("Trio")) == "Find 2 players", "a trio needs two more")
check(ModeScreen.actionText(Modes.get("Duo")) == "Find 1 player", "a duo needs one more")
check(ModeScreen.actionText({ id = "X", size = 1, isOpen = false }) == "Coming soon", "a closed mode")

-- When the cards are drawn again, and when a second press counts --
local duo, trio = { mode = "Duo", count = 1, size = 2 }, { mode = "Trio", count = 1, size = 3 }
check(ModeScreen.isOther(nil, duo) and ModeScreen.isOther(duo, nil), "waiting begins or ends")
check(ModeScreen.isOther(duo, trio), "the Duo card stays bright while a trio is waited for")
check(not ModeScreen.isOther(duo, { mode = "Duo", count = 2, size = 2 }) and not ModeScreen.isOther(nil, nil), "nothing to draw again")
check(ModeScreen.mayChoose(nil, 5) and not ModeScreen.mayChoose(5, 5.15), "a double tap is one choice")
check(ModeScreen.mayChoose(5, 6.1), "no answer came, so it can be pressed again")

-- Where everything is --
local SCREENS = {
    { 1920, 1080 }, { 1280, 720 }, { 1198, 419 }, { 1040, 520 }, { 844, 390 }, { 768, 1024 }, { 736, 356 }, { 667, 317 },
    { 568, 320 }, { 568, 262 }, { 390, 786 }, { 375, 667 }, { 360, 640 }, { 320, 568 }, { 320, 510 },
}
for _, size in SCREENS do
    local width, height = size[1], size[2]
    local at = `{width}x{height}`
    local layout = ModeScreen.measure(width, height, CARDS)
    local panel = layout.panel
    check(panel.x >= 0 and panel.y >= 0 and panel.x + panel.w <= width and panel.y + panel.h <= height, `{at}: the panel leaves the screen`)
    local all: { { name: string, rect: any } } = {
        { name = "title", rect = layout.title }, { name = "close", rect = layout.close },
        { name = "store", rect = layout.store }, { name = "wait", rect = layout.wait },
    }
    check(#layout.cards == CARDS, `{at}: cards`)
    for index, card in layout.cards do
        table.insert(all, { name = `card {index}`, rect = card.frame })
        check(card.frame.w >= 88 and card.frame.h >= 44, `{at}: card {index} is {card.frame.w}x{card.frame.h}`)
        local inner = { card.picture, card.name, card.action }
        if card.line then
            table.insert(inner, card.line)
        end
        for first, a in inner do
            check(a.x >= 0 and a.y >= 0 and a.x + a.w <= card.frame.w and a.y + a.h <= card.frame.h, `{at}: part {first} leaves card {index}`)
            for second = first + 1, #inner do
                check(not Theme.rectsOverlap(a, inner[second]), `{at}: parts {first} and {second} of card {index}`)
            end
        end
        check(card.name.h >= 18 and card.name.w >= 56 and card.action.h >= 16, `{at}: words of card {index}`)
    end
    for first, one in all do
        local rect = one.rect
        check(rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= panel.w and rect.y + rect.h <= panel.h, `{at}: {one.name} leaves the panel`)
        for second = first + 1, #all do
            local takesTurns = one.name == "store" and all[second].name == "wait" and not layout.isShared
            check(takesTurns or not Theme.rectsOverlap(rect, all[second].rect), `{at}: {one.name} covers {all[second].name}`)
        end
    end
    check(layout.close.w >= 44 and layout.close.h >= 44 and layout.store.h >= 44, `{at}: small buttons`)
end
-- Who a team waits for can be read on every screen. Where the shop's button leaves no room, it makes way.
for _, size in { { 320, 568 }, { 320, 510 }, { 360, 640 }, { 375, 667 }, { 390, 786 }, { 568, 262 }, { 844, 390 }, { 1920, 1080 } } do
    local layout = ModeScreen.measure(size[1], size[2], 5)
    local at = `{size[1]}x{size[2]}`
    check(layout.wait.w - ModeScreen.CANCEL >= 150, `{at}: no room for the waiting text ({layout.wait.w - ModeScreen.CANCEL})`)
    check(layout.wait.x >= 0 and layout.wait.x + layout.wait.w <= layout.panel.w, `{at}: the waiting line leaves the panel`)
    check(not layout.isShared or layout.wait.x >= layout.store.x + layout.store.w, `{at}: the waiting line covers the shop's button`)
end
check(ModeScreen.measure(1920, 1080, 5).isShared and not ModeScreen.measure(320, 568, 5).isShared, "a wide screen shows both")

print(`Mode screen checks passed ({count})`)
