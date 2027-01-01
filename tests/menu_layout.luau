--!strict
-- These panels use absolute GUI pixels even when the player scales the combat HUD.
local Theme = require("../src/client/UI/Slice0UITheme") :: any
local Gear = require("../src/client/UI/GearLayout")
local Collection = require("../src/client/UI/CollectionState")
local Settings = require("../src/client/UI/Settings")
local errors: { [string]: string } = {}
local count = 0

local function check(w: number, h: number)
    count += 1
    local function expect(pass: boolean, name: string)
        if not pass then errors[name] = `{w}x{h} at {Settings.scale()}` end
    end
    local function group(name: string, rects: { [string]: any }, width: number, height: number)
        for id, a in rects do
            expect(Theme.rectInside(a, width, height), name .. " outside " .. id)
            for key, b in rects do
                if id < key then
                    expect(not Theme.rectsOverlap(a,b), name .. " " .. id .. "/" .. key)
                end
            end
        end
    end
    local function target(r: any, id: string)
        expect(r.w >= 44 and r.h >= 44, id .. " too small")
    end

    local shop = Gear.measure(w,h,3)
    expect(Theme.rectInside(shop.panel,w,h), "shop panel")
    expect(shop.panel.h - shop.header - 6 >= 68, "locker row clipped")
    local controls: { [string]: any } = { gold=shop.gold, level=shop.level, message=shop.message, close=shop.close }
    local start = shop.tabs[1]
    local limit = if shop.gold.y > start.y then shop.close.x else shop.gold.x
    local width = Collection.tabWidth(start.x,limit)
    for i = 1,4 do
        local tab = { x=start.x+(i-1)*(width+4), y=start.y, w=width, h=start.h }
        controls["tab"..i] = tab
        target(tab,"shop tab")
    end
    for i, card in shop.cards do
        controls["card"..i] = card
        group("card",shop.inside :: any,card.w,card.h)
    end
    group("shop",controls,shop.panel.w,shop.panel.h)
    target(shop.close,"shop close")
    target(shop.inside.button,"card action")

    local win = Theme.victoryLayout(w,h)
    local victory = {title=win.title, floor=win.floor, rule=win.rule, xp=win.xp, gold=win.gold,
        level=win.levelUp, track=win.countdown, text=win.countdownText, skip=win.skip, shop=Gear.gateEntry(w,win.skip)}
    group("victory",victory,w,h)
    target(win.skip,"skip")
    target(victory.shop,"gate shop")
    local defeat = Theme.defeatLayout(w,h)
    group("defeat",defeat,w,h)
    -- Estimate the visible glyphs at maximum enlargement, excluding the
    -- TextLabel padding. The approved desktop reveal must keep its scale.
    local function titleFits(rect: any, factor: number, zoom: number, text: string, below: number, name: string)
        local base = rect.h * factor
        local font = Theme.resultTitleSize(w, #text, base, zoom)
        expect(Theme.resultTitleSize(w, #text, base, 1) == base, name .. " settled size")
        if w >= 960 and w > h then
            expect(font == base * zoom, name .. " desktop zoom")
        end
        expect(font * 0.72 * #text <= w, name .. " title width")
        expect(rect.y + rect.h/2 + font * 0.5 <= below, name .. " title bottom")
    end
    titleFits(win.title,0.78, Theme.victoryLook(Theme.VICTORY_WAIT+0.16,false).titleScale,
        Theme.victoryTitle(1),win.floor.y,"victory")
    titleFits(defeat.title,0.8, Theme.defeatLook(0.65,false).titleScale,
        Theme.copy.fallen,defeat.rule.y,"defeat")
end

for _, size in { "Small", "Normal", "Large" } do
    Settings.setHud("size",size)
    for _, screen in {
        {320,568}, {375,667}, {390,844}, {430,932}, {768,1024},
        {820,1180}, {1280,720}, {1366,768}, {1437,810},
    } do
        check(screen[1],screen[2])
        if screen[1] < screen[2] then
            check(screen[2],screen[1])
            check(screen[2],screen[1]-44)
        end
    end
end
Settings.reset()
local problems = {}
for key, example in errors do table.insert(problems, key .. " at " .. example) end
assert(#problems == 0, table.concat(problems,"\n"))
assert(count == 63)
print("Menu and result layouts passed",count)
