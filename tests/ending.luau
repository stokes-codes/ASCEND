--!strict
-- Run: luau tests/ending.luau
-- The question after Floor 100 on every screen size, and the two closing scenes (docs/plans/2027-01-01-boss-endings.md). The server's part is in tower_service.luau.
local Climb = require("../src/server/Tower/Climb") :: any
local CutsceneShots = require("../src/client/Effects/CutsceneShots") :: any
local EndingShots = require("../src/client/Effects/EndingShots") :: any
local Tuning = require("../src/server/Tower/Tuning") :: any
local Prompt = require("../src/client/UI/EndingPrompt") :: any
local UIState = require("../src/client/UI/Slice0UIState") :: any

local count = 0
local function test(name: string, run: () -> ())
    count += 1
    local ok, message = pcall(run)
    if not ok then
        error(`{name}\n    {message}`, 0)
    end
end
local function check(condition: boolean, message: string)
    if not condition then
        error(message, 2)
    end
end

test("both choices are the same size, easy to touch and inside the panel, and the panel is on the screen", function()
    for _, size in { { 320, 480 }, { 360, 640 }, { 390, 844 }, { 568, 320 }, { 667, 375 }, { 812, 340 }, { 844, 390 }, { 1024, 768 }, { 1280, 720 }, { 1721, 752 }, { 2560, 1080 } } do
        local w, h = size[1], size[2]
        local layout = Prompt.layout(w, h)
        local at, panel, home, stay = `{w}x{h}`, layout.panel, layout.home, layout.stay
        check(home.w == stay.w and home.h == stay.h, at .. " sizes differ")
        check(home.w >= 200 and home.h >= 56, at .. " too small to touch")
        check(panel.x >= 0 and panel.y >= 0 and panel.x + panel.w <= w and panel.y + panel.h <= h, at .. ` panel is {panel.h} high`)
        local rects = { layout.line, layout.question, home, stay, layout.note }
        for index, rect in rects do
            check(rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= panel.w and rect.y + rect.h <= panel.h, `{at} item {index} leaves the panel`)
            for other = index + 1, #rects do
                local b = rects[other]
                local apart = rect.x + rect.w <= b.x or b.x + b.w <= rect.x or rect.y + rect.h <= b.y or b.y + b.h <= rect.y
                check(apart, `{at} items {index} and {other} overlap`)
            end
        end
    end
end)
test("the client and the server agree where the tower ends", function()
    check(UIState.LAST_FLOOR == Climb.TOP, "different last floors")
    check(Prompt.IS_STAY_OPEN == Tuning.isStayOpen, "one of them has staying open, the other not")
end)
local CHOICES = { "Home", "Stay" }
local function eachMoment(choice: string, run: (ending: any, time: number, camera: vector, look: vector, hero: any) -> ())
    local ending = EndingShots.Endings[choice]
    local total = CutsceneShots.duration(ending.shots)
    for step = 0, 400 do
        local time = total * step / 401
        local camera, look = CutsceneShots.sample(ending.shots, time)
        run(ending, time, camera, look, EndingShots.heroAt(ending, time))
    end
end
test("each ending lasts 12 to 20 s, says its lines one after another and then shows its title", function()
    for _, choice in CHOICES do
        local ending = EndingShots.Endings[choice]
        local total = CutsceneShots.duration(ending.shots)
        check(total >= 12 and total <= 20 + 1e-6, `{choice} lasts {total}`)
        local before = 0
        for _, line in ending.lines do
            check(line.at >= before and line.ends - line.at >= 2 and #line.text <= 48, choice .. " a line cannot be read")
            before = line.ends
        end
        check(ending.lines[1].speaker == "Keeper" and ending.lines[2].speaker == "You", choice .. " speakers")
        check(ending.words[1] == "ASCENDED" and #ending.words == 2, choice .. " title")
        check(ending.card.from >= before and ending.card.to - ending.card.from >= 2.5, choice .. " title is hidden or too short")
        check(ending.card.to <= ending.cover.to and ending.cover.to <= total + 1e-6, choice .. " title stays after the end")
    end
end)
test("the picture begins open, is covered exactly at every change of place, and ends covered", function()
    for _, choice in CHOICES do
        local ending = EndingShots.Endings[choice]
        local total = CutsceneShots.duration(ending.shots)
        check(EndingShots.coverAt(ending, 2) == 0 and EndingShots.coverAt(ending, total) == 1, choice .. " cover")
        check(EndingShots.coverAt(ending, ending.leaves) == 1, choice .. " shows the jump outside")
        for index, line in ending.lines do
            check(EndingShots.coverAt(ending, line.at) < 0.5, `{choice} line {index} starts on an empty picture`)
        end
    end
end)
test("the camera and the hero are at the same place, and never inside each other", function()
    for _, choice in CHOICES do
        eachMoment(choice, function(ending, time, camera, look, hero)
            local isOutside = time >= ending.leaves
            check((camera.x > EndingShots.OUTSIDE / 2) == isOutside and (look.x > EndingShots.OUTSIDE / 2) == isOutside, `{choice} camera at {time}`)
            check((hero.at.x > EndingShots.OUTSIDE / 2) == isOutside, `{choice} hero at {time}`)
            check(vector.magnitude(camera - (hero.at + vector.create(0, 3, 0))) > 3.5, `{choice} hero is in the camera at {time}`)
            check(camera.y >= 1, `{choice} camera is in the floor at {time}`)
        end)
    end
end)
test("the hero walks at a walking pace, without a jump, and stands still to turn", function()
    for _, choice in CHOICES do
        local last, lastTime = nil :: any, 0
        eachMoment(choice, function(ending, time, _, _, hero)
            if last and (lastTime < ending.leaves) == (time < ending.leaves) then
                local seconds = time - lastTime
                local way = vector.magnitude((hero.at - last.at) * vector.create(1, 0, 1)) / seconds
                check(way <= 8, `{choice} runs {way} at {time}`)
                -- Not across the moment somebody starts or stops.
                check(hero.speed ~= last.speed or math.abs(way - hero.speed) < 1.2, `{choice} legs do not match the way at {time}: {way} and {hero.speed}`)
                check(math.abs(hero.yaw - last.yaw) / seconds < 260, `{choice} spins at {time}`)
            end
            last, lastTime = hero, time
        end)
    end
end)
test("going home leads up the steps of light, and every step is there before the foot", function()
    local ending = EndingShots.Endings.Home
    local highest = 0
    eachMoment("Home", function(_, time, _, _, hero)
        if time < ending.leaves then
            highest = math.max(highest, hero.at.y)
            for index = 1, EndingShots.TREADS do
                local tread = EndingShots.treadAt(index)
                if hero.at.z <= tread.z + 1 and hero.at.y > 0 then
                    check(EndingShots.litAt(ending, index, time) == 1, `step {index} is missing at {time}`)
                end
            end
        end
    end)
    check(highest > 12, `only {highest} high`)
end)
test("the one who goes home looks back at the tower and then away from it, the one who stays turns from the light", function()
    local home, stay = EndingShots.Endings.Home, EndingShots.Endings.Stay
    local back, away = false, false
    eachMoment("Home", function(_, time, _, _, hero)
        if time > home.leaves then
            back = back or math.abs(hero.yaw) < 20
            away = back and math.abs(hero.yaw) > 90
        end
    end)
    check(back and away, "does not look back and turn away")
    check(EndingShots.heroAt(stay, 1).yaw == 0 and EndingShots.heroAt(stay, stay.leaves - 0.5).yaw == 180, "does not turn back")
    local _, deepest = EndingShots.lampAt(stay, 0), EndingShots.lampAt(stay, 99)
    check(EndingShots.lampAt(stay, 0) == 0 and deepest == 1 and not home.lamp, "the light goes down the tower")
end)
print(`Ending checks passed ({count})`)
