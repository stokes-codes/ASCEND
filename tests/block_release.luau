--!strict
local BlockRelease = require("../src/server/Network/BlockRelease")

assert(BlockRelease.isValid("Block", nil))
assert(BlockRelease.isValid("Block", false))
assert(BlockRelease.isValid("Block", true))
for _, action in {"Basic", "Dodge", "Parry", "Skill1", "Skill2", "Skill3", "Ultimate"} do
    assert(BlockRelease.isValid(action, nil))
    assert(not BlockRelease.isValid(action, false))
    assert(not BlockRelease.isValid(action, true))
end
local invalid: {unknown} = {0, 1, "false", "true", {}, function() end}
for _, flag in invalid do
    assert(not BlockRelease.isValid("Block", flag))
end
assert(not BlockRelease.isValid("block", true))
assert(not BlockRelease.isValid(nil, false))
print("Block release field checks passed")
