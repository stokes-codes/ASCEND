--!strict
local Layout = require("../src/client/UI/SanctuaryLayout")
local Theme = require("../src/client/UI/Slice0UITheme")
local count = 0
for _, w in { 320, 360, 390, 568, 640, 768, 844, 960, 1280, 1920 } do
    for _, h in { 320, 360, 390, 480, 640, 720, 844, 1080 } do
        local panel = Theme.hudLayout(w, h).sanctuary
        local layout = Layout.measure(panel.w, panel.h)
        local boxes = {layout.title, layout.primary, layout.close, layout.locked, layout.crest}
        if layout.detail then table.insert(boxes, layout.detail) end
        if layout.kicker then table.insert(boxes, layout.kicker) end
        for i, box in boxes do
            assert(box.x >= 0 and box.y >= 0 and box.w > 0 and box.h > 0)
            assert(box.x + box.w <= panel.w and box.y + box.h <= panel.h)
            for j = 1, i - 1 do
                assert(not Theme.rectsOverlap(box, boxes[j]), `{w}x{h}: boxes {i}/{j}`)
            end
        end
        assert(layout.primary.h >= 48 and layout.primary.w >= 180)
        assert(layout.close.h >= 48 and layout.close.w >= 48)
        assert(layout.title.w >= 140 and layout.locked.w >= 162)
        count += 1
    end
end
-- The entry panel: to choose the first power, then for a moment to show it, and never again.
local MOMENT = Layout.BOUND_SECONDS
assert(Layout.entry(false, false, nil, false) == nil, "nothing is known yet, so nothing is asked")
assert(Layout.entry(true, false, nil, false) == "Choose")
assert(Layout.entry(true, true, 0, false) == "Bound", "the power has just come")
assert(Layout.entry(true, true, MOMENT - 0.01, false) == "Bound")
assert(Layout.entry(true, true, MOMENT, false) == nil, "the moment is over")
assert(Layout.entry(true, true, nil, false) == nil, "back from a run, out of the shop or on joining with a power")
assert(Layout.entry(true, false, nil, true) == nil and Layout.entry(true, true, 0, true) == nil, "a run or the shop is in front")
assert(MOMENT >= 2 and MOMENT <= 4)
print("Sanctuary layout and action checks passed", count)

local LevelPulse = require("../src/client/UI/LevelPulse")
local pulse = LevelPulse.new()
assert(not pulse.observe(10, 3, true)) -- initial sync
assert(not pulse.observe(10, 3, true))
assert(not pulse.observe(9, 4, true))
assert(not pulse.observe(10, 4, true))
assert(pulse.observe(11, 4, true))
assert(not pulse.observe(12, 4, true))
assert(pulse.observe(13, 7, true)) -- one cue for a multi-level grant
assert(not pulse.observe(14, 8, false))
assert(not pulse.observe(15, 9, false))
assert(pulse.reveal())
assert(not pulse.reveal())
assert(not pulse.observe(16, 8, true))
assert(pulse.observe(17, 9, true))
print("Level pulse checks passed")

-- Portrait previously left 26 px for LEVEL 1 under the shop button.
for _, w in {320, 360, 402, 430, 568, 874, 1280} do
    for _, h in {320, 390, 640, 874} do
        local panel = Theme.hudLayout(w, h).progress
        local hud = Layout.progress(panel.w, panel.h)
        assert(hud.level.w >= 46 and hud.xp.w >= 48)
        for _, rect in {hud.level, hud.xp} do
            assert(rect.x + rect.w <= panel.w and rect.y + rect.h <= panel.h)
            assert(not Theme.rectsOverlap(rect, hud.shop))
        end
        assert(not Theme.rectsOverlap(hud.level, hud.xp))
    end
end
print("Progress layout checks passed")
