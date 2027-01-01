--!strict
-- What Limitless shows: where it is on many screens, and what it says before, during and after the waves.
local Theme = require("../src/client/UI/Slice0UITheme") :: any
local WavePanel = require("../src/client/UI/WavePanel") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end
local function inside(rect: any, width: number, height: number, label: string)
    check(rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= width and rect.y + rect.h <= height, label .. " leaves the screen")
end
local function apart(a: any, b: any, label: string)
    check(not Theme.rectsOverlap(a, b), label)
end

local SCREENS = {
    { 1920, 1080 }, { 1280, 720 }, { 1040, 520 }, { 844, 390 }, { 736, 356 }, { 667, 317 }, { 568, 320 }, { 568, 262 },
    { 390, 786 }, { 360, 640 }, { 320, 568 }, { 320, 510 },
}
for _, size in SCREENS do
    local width, height = size[1], size[2]
    for _, scale in { 0.85, 1, 1.15 } do
        local at = `{width}x{height} at {scale}`
        local hud, boss = Theme.sanctuaryHud(width, height, scale), Theme.bossRows(width, height)
        local fight = Theme.fightRows(width, height, scale)
        local layout = WavePanel.measure(hud.floor, boss.message, width, height)
        inside(layout.chip, width, height, `{at}: chip`)
        inside(layout.banner, width, height, `{at}: banner`)
        inside(layout.hint, width, height, `{at}: hint`)
        check(layout.hint.h >= (if height < 300 then 14 else 40), `{at}: room for a hint`)
        inside(layout.card, width, height, `{at}: card`)
        apart(layout.chip, boss.boss, `{at}: the wave is over the boss bar`)
        for name, rect in { boss = boss.boss, message = boss.message, chip = layout.chip, actions = fight.actions, skills = fight.skills, vitals = fight.vitals } :: { [string]: any } do
            apart(layout.banner, rect, `{at}: the banner is over the {name}`)
            apart(layout.hint, rect, `{at}: the hint is over the {name}`)
        end
        apart(layout.hint, layout.banner, `{at}: hint and banner`)
        -- They take the place of the boss bar, which no break has.
        for name, rect in { banner = layout.banner, chip = layout.chip, actions = fight.actions, skills = fight.skills, vitals = fight.vitals } :: { [string]: any } do
            apart(layout.shop, rect, `{at}: the way to the shop is over the {name}`)
            apart(layout.goOn, rect, `{at}: the way to the next wave is over the {name}`)
        end
        apart(layout.shop, layout.goOn, `{at}: the buttons of the break`)
        inside(layout.shop, width, height, `{at}: shop`)
        inside(layout.goOn, width, height, `{at}: next wave`)
        check(layout.shop.w >= 96 and layout.goOn.w >= 96 and layout.shop.h >= 40, `{at}: buttons of the break for thumbs`)
        local all = { layout.title, layout.again, layout.close, table.unpack(layout.rows) }
        for index, a in all do
            inside(a, layout.card.w, layout.card.h, `{at}: part {index} of the card`)
            for other = index + 1, #all do
                apart(a, all[other], `{at}: parts {index} and {other} of the card`)
            end
        end
        check(layout.again.w >= 96 and layout.again.h >= 44 and layout.close.w >= 96, `{at}: buttons for thumbs`)
        -- "Wave 100 · 59:59 · 1000" at 13 has to fit.
        check(layout.chip.w >= 100, `{at}: the wave has {layout.chip.w}`)
    end
end

-- Words --
local before = { number = 5, kind = "Elite", nextAt = 105, kills = 12, startedAt = 40 }
check(WavePanel.chipText(before, 101.2) == "Wave 5 · 1:01 · 12", WavePanel.chipText(before, 101.2))
check(WavePanel.bannerText(before, 101.2, nil) == "Elite wave 5 in 4", "counting down")
check(WavePanel.bannerText(before, 106, nil) == "Elite wave 5 in 1", "a late server never shows 0")
local here = { number = 10, kind = "Boss", nextAt = nil, kills = 30, startedAt = 40 }
check(WavePanel.bannerText(here, 200.5, 200) == "Boss wave 10", "it came")
check(WavePanel.bannerText(here, 202, 200) == nil, "the name stays in the way")
check(WavePanel.bannerText({ number = 2, kind = "Wave", nextAt = 9, kills = 0, startedAt = 0 }, 7, nil) == "Wave 2 in 2", "a plain wave")
local rest = { number = 6, kind = "Wave", nextAt = 130, kills = 12, startedAt = 40, isBreak = true }
check(WavePanel.bannerText(rest, 101.2, nil) == "Shop open. Wave 6 in 29", tostring(WavePanel.bannerText(rest, 101.2, nil)))
check(WavePanel.bannerText(rest, 131, nil) == "Shop open. Waiting for your team", "somebody is still in the shop")

-- Before the first wave, and the attacks one after the other --
local choosing = { number = 1, kind = "Wave", kills = 0, startedAt = 104, isChoosing = true, skills = 0 }
check(WavePanel.chipText(choosing, 101) == "Wave 1", "no time and no kills yet")
check(WavePanel.bannerText(choosing, 101, 90) == nil, "the screen with the powers is open")
choosing.skills = 1
check(WavePanel.bannerText(choosing, 101, 90) == "Waiting for your team", "chosen before the others")
local attacks = {
    { name = "Cinder Sweep", line = "Burns.", key = "E" }, { name = "Hearthstep", line = "Keeps burning.", key = "R" },
    { name = "Pyre Ring", line = "All around.", key = "" }, { name = "Ashen Verdict", line = "Falls.", key = "G" },
}
local function hint(skills: number?, nextAt: number?, isFresh: boolean): string?
    return WavePanel.hintText({ number = 2, kind = "Wave", kills = 0, startedAt = 0, skills = skills, nextAt = nextAt }, attacks, 5, isFresh)
end
check(hint(1, 9, true) == "Your attack: Cinder Sweep [E]\nBurns.", tostring(hint(1, 9, true)))
check(hint(2, 9, true) == "New attack: Hearthstep [R]\nKeeps burning.", tostring(hint(2, 9, true)))
check(hint(3, nil, true) == "New attack: Pyre Ring\nAll around.", "a thumb needs no key")
check(hint(1, 9, false) == "Next attack after wave 5: Hearthstep", tostring(hint(1, 9, false)))
check(hint(3, 9, false) == "Next attack after wave 15: Ashen Verdict", tostring(hint(3, 9, false)))
check(hint(3, nil, false) == nil, "nothing to read in a fight")
check(hint(4, 9, false) == nil and hint(nil, 9, true) == nil and hint(0, 9, true) == nil, "nothing to say")

-- The result, as the server writes it --
local result = WavePanel.parse("0b9f6d64-6a5e-4e33-9b46-3f3a3a0f7a11|6|41|312")
check(result.cleared == 6 and result.kills == 41 and result.seconds == 312, "result")
check(table.concat(WavePanel.summaryRows(result), ";") == "Waves cleared: 6;Enemies defeated: 41;Time survived: 5:12", "rows")
for _, junk in { nil, 5, "", "run|1|2", "|1|2|3", "run|a|2|3" } :: { any } do
    check(WavePanel.parse(junk) == nil, `took {tostring(junk)}`)
end
print(`Wave panel checks passed ({count})`)
