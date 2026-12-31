--!strict
-- The label double lets us choose when IsLoaded changes, including across a power switch.
local Pictures = require("../src/client/UI/PowerPicture") :: any
local Icons = require("../src/client/Art/PowerIcons")
local ready = function() end
local connections, writes = 0, 0
local label: any = setmetatable({ IsLoaded = false }, {
    __newindex = function(self: any, key: string, value: any)
        if key == "Image" then
            writes += 1
            self.source = value
            self.IsLoaded = false
        else
            rawset(self, key, value)
        end
    end,
})
function label:GetPropertyChangedSignal(key: string)
    assert(key == "IsLoaded")
    return { Connect = function(_: any, fn: () -> ())
        ready = fn
        connections += 1
    end }
end
local fallback = { Visible = true }
local show = Pictures.bind(label, fallback)
for _, id in { "Flame", "Frost", "Lightning" } do
    for _, action in { "Basic", "Block", "Parry", "Dodge", "Skill1", "Skill2", "Skill3", "Ultimate" } do
        local set = assert(Icons.of(id, action))
        for _, asset in { set.ready, set.cooldown, set.locked } do
            show(asset)
            assert(fallback.Visible and label.ImageTransparency == 1)
            assert(label.source == "rbxassetid://" .. string.format("%.0f", asset))
            label.IsLoaded = true
            ready()
            assert(not fallback.Visible and label.ImageTransparency == 0)
            local before = writes
            show(asset)
            assert(writes == before)
        end
    end
end
show(Icons.icons.FlameSkill1.ready)
show(Icons.icons.FrostSkill1.ready)
ready()
assert(fallback.Visible and label.ImageTransparency == 1)
label.IsLoaded = true
ready()
assert(not fallback.Visible and label.source == "rbxassetid://" .. tostring(Icons.icons.FrostSkill1.ready))
show(nil)
ready()
assert(fallback.Visible and label.ImageTransparency == 1 and connections == 1)
print("Power pictures passed (72 action states, delayed load, power switch, reset)")
