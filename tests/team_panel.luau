--!strict
-- Where the team's buttons, health bars and the card after a fall are, on many screens, and which enemies belong to whom.
local HitFeed = require("../src/client/Combat/HitFeed") :: any
local TeamPanel = require("../src/client/UI/TeamPanel") :: any
local Theme = require("../src/client/UI/Slice0UITheme") :: any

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

local SCREENS = { { 1280, 720 }, { 1920, 1080 }, { 1040, 520 }, { 844, 390 }, { 736, 356 }, { 667, 317 }, { 568, 320 }, { 390, 786 }, { 360, 640 }, { 320, 568 }, { 768, 1024 }, { 1024, 768 } }
local function eachScreen(body: (width: number, height: number, name: string) -> ())
    for _, size in SCREENS do
        body(size[1], size[2], `{size[1]}x{size[2]}`)
    end
end
local function apart(a: any, b: any, label: string)
    if Theme.rectsOverlap(a, b) then
        error(`{label}: {a.x},{a.y} {a.w}x{a.h} covers {b.x},{b.y} {b.w}x{b.h}`, 2)
    end
end
local function inside(rect: any, width: number, height: number, label: string)
    if rect.x < 0 or rect.y < 0 or rect.x + rect.w > width or rect.y + rect.h > height then
        error(`{label} leaves the screen: {rect.x},{rect.y} {rect.w}x{rect.h}`, 2)
    end
end

test("the waiting row keeps clear of the Sanctuary, the bars and the menu, and can be hit with a thumb", function()
    eachScreen(function(width, height, name)
        for _, scale in { 0.85, 1, 1.15 } do
            local hud = Theme.sanctuaryHud(width, height, scale)
            local row = TeamPanel.lobby(hud, width, height)
            inside(row, width, height, name)
            for _, other in { "sanctuary", "vitals", "menu", "progress" } do
                apart(row, hud[other], `{name} at {scale}, {other}`)
            end
            equal(row.w >= 200 and row.h >= (if width < 360 then 36 else 44), true, `{name} row {row.w}x{row.h}`)
        end
    end)
end)
test("teammates' bars keep clear of the skills, the buttons and the own bars", function()
    eachScreen(function(width, height, name)
        for _, scale in { 0.85, 1, 1.15 } do
            local rows = Theme.fightRows(width, height, scale)
            for mates = 1, 3 do
                local list = TeamPanel.list(rows, width, height, mates)
                inside(list, width, height, name)
                for part, rect in { actions = rows.actions, skills = rows.skills, vitals = rows.vitals } :: { [string]: any } do
                    apart(list, rect, `{name} at {scale}, {part}`)
                end
            end
        end
    end)
end)
test("the card after a fall fits, with two buttons for thumbs", function()
    eachScreen(function(width, height, name)
        local card = TeamPanel.card(width, height)
        inside(card.panel, width, height, name)
        for _, button in { card.up, card.leave } do
            equal(button.w >= 96 and button.h >= 44, true, name)
            inside(button, card.panel.w, card.panel.h, name)
        end
        apart(card.up, card.leave, name)
        apart(card.line, card.up, name)
        apart(card.line, card.leave, name)
        apart(card.title, card.line, name)
    end)
end)
test("the card says what getting up costs and how long there is", function()
    equal(TeamPanel.upText({ credits = 1, isFree = false, price = 25 }), "Get up (paid)")
    equal(TeamPanel.upText({ credits = 0, isFree = true, price = nil }), "Get up (free test)")
    equal(TeamPanel.upText({ credits = 0, isFree = false, price = 25 }), "Get up · 25 Robux")
    equal(TeamPanel.upText({ credits = 0, isFree = false, price = nil }), "Get up")
    equal(TeamPanel.lineText(0, 9.2), "The run ends in 10.")
    equal(TeamPanel.lineText(0, -3), "The run ends in 0.")
    equal(TeamPanel.lineText(1, nil), "A teammate is still fighting. If they win, you are back.")
    equal(TeamPanel.lineText(2, nil), "2 teammates are still fighting. If they win, you are back.")
    equal(TeamPanel.lineText(0, nil), "A teammate is getting up.")
    equal(TeamPanel.lineText(1, nil, true), "A teammate is still fighting. When the arena is clear, you are back.")
end)
test("the card stays while a teammate gets up, and never shows alone without an offer", function()
    -- held run, teammates, seconds left, waiting for the server
    equal(TeamPanel.showsCard(true, 1, nil, false), true, "a teammate is getting up")
    equal(TeamPanel.showsCard(true, 0, 9, false), true, "alone, with an offer")
    equal(TeamPanel.showsCard(true, 0, nil, true), true, "alone, getting up")
    equal(TeamPanel.showsCard(true, 0, nil, false), false, "alone, without an offer")
    equal(TeamPanel.showsCard(false, 2, 9, true), false, "standing")
end)
test("the row in the hall says what to do, or whom the gate waits for", function()
    equal(TeamPanel.hallText(nil), "Walk through the gate to climb.")
    equal(TeamPanel.hallText("Power"), "A teammate still has no power.")
    equal(TeamPanel.hallText("Team"), "Waiting for your team at the gate.")
end)
test("an enemy belongs to the player it came for", function()
    equal(HitFeed.belongs("run1:F1:3", "run1:F1"), true)
    equal(HitFeed.belongs("run1:F1#2:3", "run1:F1"), false)
    equal(HitFeed.belongs("run1:F1#2:3", "run1:F1#2"), true)
    equal(HitFeed.belongs("run1:F1#2:3", "run1:F1#22"), false)
    equal(HitFeed.belongs("run1:F10:3", "run1:F1"), false)
end)

test("an old message about the run never brings the card of a fall back", function()
    local revisions = {}
    local function read(revision: any, phase: string): any
        return TeamPanel.readRun(revisions, { version = 1, revision = revision, runId = "run1", phase = phase, floor = 3, returnsAt = 9 })
    end
    equal(read(30, "Boss").phase, "Boss")
    equal(read(32, "Boss").returnsAt, 9)
    equal(read(31, "Defeat"), nil)
    equal(read(32, "Boss").floor, 3, "the same one may be sent again")
    equal(read(33, "Defeat").phase, "Defeat")
    equal(read(0 / 0, "Boss"), nil)
    equal(TeamPanel.readRun(revisions, "broken"), nil)
end)

-- Original Astra, issue 7, comment 8292815908: a press meant for Unlock must not let a guest in.
test("a lobby button that has just changed its meaning does not take a press yet", function()
    local function now(asks: any): any
        return TeamPanel.choices({ mode = "Duo", count = 1, size = 2, isLocked = true, isOwner = true, owner = "Me", asks = asks })
    end
    local guard = TeamPanel.pressGuard()
    guard.set(now(nil), 10)
    equal(guard.press(1, 20), "Unlock", "an old button")
    guard.set(now({ id = 7, name = "Guest" }), 21)
    equal(guard.press(1, 21.1), nil, "Unlock became Let in")
    equal(guard.press(2, 21.1), nil, "Cancel became No")
    guard.set(now({ id = 7, name = "Guest" }), 21.5)
    equal(guard.press(1, 21.7), "Yes:7", "the same news again does not start the wait again")
    guard.set(now({ id = 8, name = "Other" }), 30)
    equal(guard.press(1, 30.1), nil, "another guest")
    guard.set(now(nil), 40)
    equal(guard.press(1, 41), "Unlock")
    equal(guard.press(2, 41), "Cancel")
    equal(guard.press(3, 41), nil, "no such button")
end)

if #failures > 0 then
    error(`{#failures} of {count} team panel checks failed:\n  {table.concat(failures, "\n  ")}`)
end
print(`Team panel checks passed ({count})`)
