--!strict
-- The screen where a player picks how to play: the same modes as the server, and every card can be read and hit on every screen.
local ModeScreen = require("../src/client/UI/ModeScreen") :: any
local Modes = require("../src/shared/Modes") :: any
local Theme = require("../src/client/UI/Slice0UITheme") :: any
local LimitlessService = require("../src/server/Limitless/LimitlessService") :: any
local TowerService = require("../src/server/Tower/TowerService") :: any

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

-- A press counts, and the picture that goes with a choice --
check(ModeScreen.mayChoose(nil, 5) and not ModeScreen.mayChoose(5, 5.15), "a double tap is one choice")
check(ModeScreen.mayChoose(5, 6.1), "no answer came, so it can be pressed again")
check(ModeScreen.find(Modes.list, "Tower", 3) == Modes.get("Trio"), "three into the tower")
check(ModeScreen.find(Modes.list, "Limitless", 4) == Modes.get("LimitlessSquad"), "four into Limitless")
check(ModeScreen.find(Modes.list, "Tower", 9) == nil, "nobody asks for nine")
for _, mode in Modes.list do
    check(type(Modes.pictures[ModeScreen.pictureOf(mode)]) == "number", `{mode.id}: a picture`)
end
check(ModeScreen.pictureOf(Modes.get("Duo")) == "Duo" and ModeScreen.pictureOf(Modes.get("LimitlessDuo")) == "Limitless", "swords grow with the party")

-- Where everything is --
local SCREENS = {
    { 1920, 1080 }, { 1280, 720 }, { 1198, 419 }, { 1040, 520 }, { 844, 390 }, { 768, 1024 }, { 736, 356 }, { 667, 317 },
    { 568, 320 }, { 568, 262 }, { 390, 786 }, { 375, 667 }, { 360, 640 }, { 320, 568 }, { 320, 510 },
}
local function apart(at: string, items: { { name: string, rect: any } }, w: number, h: number)
    for first, one in items do
        local rect = one.rect
        check(rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= w + 0.01 and rect.y + rect.h <= h + 0.01, `{at}: {one.name} sticks out`)
        for second = first + 1, #items do
            check(not Theme.rectsOverlap(rect, items[second].rect), `{at}: {one.name} covers {items[second].name}`)
        end
    end
end
for _, size in SCREENS do
    local width, height = size[1], size[2]
    local at = `{width}x{height}`
    local layout = ModeScreen.measure(width, height)
    local panel = layout.panel
    check(panel.x >= 0 and panel.y >= 0 and panel.x + panel.w <= width and panel.y + panel.h <= height, `{at}: the panel leaves the screen`)
    local top = {
        { name = "title", rect = layout.title }, { name = "store", rect = layout.store }, { name = "close", rect = layout.close },
    }
    check(#layout.worlds == 2 and #layout.sizes == 4, `{at}: two places, four sizes`)
    for index, world in layout.worlds do
        table.insert(top, { name = `place {index}`, rect = world.frame })
        apart(`{at} place {index}`, {
            { name = "picture", rect = world.picture }, { name = "name", rect = world.name }, { name = "line", rect = world.line },
        }, world.frame.w, world.frame.h)
        check(world.name.w >= 118 and world.name.h >= 28 and world.line.w >= 118 and world.line.h >= 18, `{at}: words of place {index}`)
        check(world.picture.w >= 64 and world.picture.h >= 64, `{at}: picture {index} is {world.picture.w}x{world.picture.h}`)
    end
    local picking, waiting = table.clone(top), table.clone(top)
    table.insert(picking, { name = "players", rect = layout.players })
    for index, rect in layout.sizes do
        check(rect.w >= 40 and rect.h >= 44, `{at}: size {index} is {rect.w}x{rect.h}`)
        table.insert(picking, { name = `size {index}`, rect = rect })
    end
    table.insert(picking, { name = "action", rect = layout.action })
    table.insert(waiting, { name = "wait", rect = layout.wait })
    table.insert(waiting, { name = "cancel", rect = layout.cancel })
    apart(at, picking, panel.w, panel.h)
    apart(`{at} waiting`, waiting, panel.w, panel.h)
    check(layout.action.w >= 150 and layout.action.h >= 44, `{at}: the main button is {layout.action.w}x{layout.action.h}`)
    check(layout.wait.w >= 200 and layout.cancel.w >= 116 and layout.cancel.h >= 44, `{at}: waiting`)
    check(layout.close.w >= 44 and layout.close.h >= 44 and layout.store.h >= 44 and layout.store.w >= 96, `{at}: small buttons`)
end

print(`Mode screen checks passed ({count})`)
