--!strict
local UI = require("../src/client/UI/Slice0UIState")

-- A full bar, the gear panel's loading defaults and a damage bonus plateau are not a cap.
assert(not UI.isMaxLevel(1, 0))
assert(not UI.isMaxLevel(99, 500))
assert(not UI.isMaxLevel(100, 800))
assert(not UI.isMaxLevel(99, -1))
assert(UI.isMaxLevel(100, 0))
assert(UI.isMaxLevel(70, 0)) -- tuning can move without another client constant

assert(UI.rewardProgress(99, 500, 500, false) == "XP  500")
assert(UI.rewardProgress(99, 12, 500, true) == "XP  12/500")
for _, crossing in { true, false } do
    for _, xp in { 0, 31, 500 } do
        assert(UI.rewardProgress(100, xp, 0, crossing) == "Level 100  ·  highest")
    end
end
assert(UI.rewardProgress(2, 10, 80, false) == "XP  10")
print("MAX level presentation passed")
