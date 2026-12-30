--!strict
-- Test usable GUI sizes after screen insets. Physical taps still need Studio.
local Theme = require("../src/client/UI/Slice0UITheme") :: any
local Layout = require("../src/client/UI/GearLayout") :: any
local function overlaps(a: any, b: any)
    return a.x < b.x+b.w and b.x < a.x+a.w and a.y < b.y+b.h and b.y < a.y+a.h
end
local tested, oldHits, skipHits = 0, 0, 0
for _, size in {{320,568},{360,640},{375,667},{390,844},{412,915},{430,932},{480,854}} do
    for _, tall in {true,false} do
        local w, h = if tall then size[1] else size[2], if tall then size[2] else size[1]
        for _, inset in {0,36,58} do
            for _, scale in {0.85,1,1.15} do
                local height = h-inset
                local v = Theme.victoryLayout(w,height)
                local old = Layout.entries(w,height,Theme.sanctuaryHud(w,height,scale))
                local hit = false
                for _, r in v do
                    if overlaps(old,r) then hit = true end
                end
                if hit then oldHits += 1 end
                if overlaps(old,v.skip) then skipHits += 1 end
                local button = Layout.gateEntry(w,v.skip)
                assert(button.h >= 44 and button.w >= 44)
                assert(button.x >= 0 and button.y >= 0 and button.x+button.w <= w and button.y+button.h <= height)
                for name,r in v do
                    assert(not overlaps(button,r), `{w}x{height} covers {name}`)
                end
                assert(button.x >= v.skip.x+v.skip.w+12)
                tested += 1
            end
        end
    end
end
print(tested,"layouts",oldHits,"original victory overlaps",skipHits,"original skip overlaps")
