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
assert(Layout.action(false, true, false) == "ChoosePower")
assert(Layout.action(true, true, false) == "StartRun")
assert(Layout.action(true, false, false) == nil)
assert(Layout.action(false, true, true) == nil)
assert(Layout.action(true, true, true) == nil)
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
