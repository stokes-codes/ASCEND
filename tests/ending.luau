--!strict
-- Run: luau tests/ending.luau
-- The question after Floor 100 on every screen size, and the two closing scenes. The server's part is in tower_service.luau.
local Climb = require("../src/server/Tower/Climb") :: any
local CutsceneShots = require("../src/client/Effects/CutsceneShots") :: any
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
end)
test("each ending says its lines, covers the picture before the card, and holds the card to the end", function()
    for _, choice in { "Home", "Stay" } do
        local ending = CutsceneShots.Endings[choice]
        local total = CutsceneShots.duration(ending.shots)
        check(#ending.words == 3, choice .. " needs a card")
        local before = 0
        for _, line in ending.lines do
            check(line.at >= before and line.ends - line.at >= 1.2, choice .. " lines overlap or are too short")
            check(line.ends <= ending.cover.to, choice .. " somebody talks after the picture is gone")
            before = line.ends
        end
        check(ending.cover.to <= ending.card.from and ending.card.to <= total, choice .. " card is not on the sheet")
        check(ending.card.to - ending.card.from >= 4, choice .. " card is too short to read")
        check(CutsceneShots.coverAt(ending, 0) == 0 and CutsceneShots.coverAt(ending, total) == 1, choice .. " cover")
        check(CutsceneShots.cardAt(ending, 0) == 0 and CutsceneShots.cardAt(ending, (ending.card.from + ending.card.to) / 2) == 1, choice .. " card")
        check(ending.shots[1].seconds <= ending.walk.from, choice .. " walks during the first shot")
    end
end)
test("the hero walks a visible way and stays between the Keeper and the gate", function()
    -- Roblox's normal walking speed. The gate stands at z -19.
    local SPEED, GATE, ALTAR = 16, -19, 5
    for _, choice in { "Home", "Stay" } do
        local ending = CutsceneShots.Endings[choice]
        local way = (ending.walk.to - ending.walk.from) * ending.walk.pace * SPEED
        local ends = ending.pad.z + way
        check(math.abs(way) >= 6, choice .. " hardly moves")
        check(ends > GATE + 3 and ends < 12, `{choice} ends at {ends}`)
        -- The altar stands in the middle, and whoever walks into it climbs it (seen in Studio).
        check(math.max(ending.pad.z, ends) <= -ALTAR or math.min(ending.pad.z, ends) >= ALTAR, `{choice} walks over the altar`)
        -- Never through the camera.
        for step = 0, 200 do
            local time = CutsceneShots.duration(ending.shots) * step / 201
            local at = CutsceneShots.sample(ending.shots, time)
            local z = ending.pad.z + math.clamp(time - ending.walk.from, 0, ending.walk.to - ending.walk.from) * ending.walk.pace * SPEED
            if CutsceneShots.coverAt(ending, time) < 0.9 then
                check(math.sqrt(at.x ^ 2 + (at.z - z) ^ 2) > 3, `{choice} walks into the camera at {time}`)
            end
        end
    end
end)
print(`Ending checks passed ({count})`)
