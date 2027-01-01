--!strict
-- The powers before a Limitless run: every card can be read and hit on every screen, and says which attack opens when.
local PowerChoice = require("../src/client/UI/PowerChoice") :: any
local Skills = require("../src/shared/Skills") :: any
local Theme = require("../src/client/UI/Slice0UITheme") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end
local function apart(at: string, items: { [string]: any }, w: number, h: number)
    for name, rect in items do
        check(rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= w + 0.01 and rect.y + rect.h <= h + 0.01, `{at}: {name} leaves its place`)
        check(rect.w > 0 and rect.h > 0, `{at}: {name} has no size`)
        for other, second in items do
            check(name == other or not Theme.rectsOverlap(rect, second), `{at}: {name} and {other}`)
        end
    end
end

local longest = 0
for _, powerId in Skills.powers do
    check(#PowerChoice.lines[powerId] > 0 and #PowerChoice.lines[powerId] <= 28, `{powerId}: a short line`)
    for _, actionId in Skills.order do
        longest = math.max(longest, #`Wave 15  {Skills.get(powerId, actionId).name}`)
    end
end

for _, size in {
    { 1920, 1080 }, { 1280, 720 }, { 1198, 419 }, { 1040, 520 }, { 844, 390 }, { 768, 1024 }, { 736, 356 }, { 667, 317 },
    { 568, 320 }, { 568, 262 }, { 390, 786 }, { 375, 667 }, { 360, 640 }, { 320, 568 }, { 320, 510 },
} do
    local at = `{size[1]}x{size[2]}`
    local layout = PowerChoice.measure(size[1], size[2])
    apart(at, { panel = layout.panel }, size[1], size[2])
    local parts: { [string]: any } = { title = layout.title, timer = layout.timer, action = layout.action }
    for index, card in layout.cards do
        parts[`card {index}`] = card.frame
        apart(`{at}: card {index}`, { icon = card.icon, name = card.name, line = card.line, list = card.list }, card.frame.w, card.frame.h - 4)
        check(card.frame.w >= 96 and card.frame.h >= 48, `{at}: a card for thumbs`)
        -- About half of the size for each letter, and a line is a fifth higher than its letters.
        check(card.list.w >= longest * card.text * 0.5, `{at}: {longest} letters need {longest * card.text * 0.5}, not {card.list.w}`)
        check(card.list.h >= 4 * card.text * 1.2, `{at}: four attacks need {4 * card.text * 1.2}`)
    end
    apart(at, parts, layout.panel.w, layout.panel.h)
    check(#layout.cards == #Skills.powers, `{at}: a card for every power`)
    check(layout.action.h >= 44, `{at}: the button`)
end

check(PowerChoice.listText({ "A", "B", "C", "D" }, 5) == "<b>Start</b>  A\n<b>Wave 5</b>  B\n<b>Wave 10</b>  C\n<b>Wave 15</b>  D", "when they open")
check(PowerChoice.timerText(nil) == "" and PowerChoice.timerText(22.2) == "Your team waits: 23" and PowerChoice.timerText(-3) == "Your team waits: 0", "the limit")
check(PowerChoice.mayChoose(nil, 5) and not PowerChoice.mayChoose(5, 5.2) and PowerChoice.mayChoose(5, 6), "a double tap is one choice")
print(`Power choice checks passed ({count})`)
