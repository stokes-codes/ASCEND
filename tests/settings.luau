--!strict
-- Key binds, HUD choices and how the client treats opened skills. No Roblox instances.
local ActionGate = require("../src/client/Combat/ActionGate") :: any
local Settings = require("../src/client/UI/Settings") :: any
local Skills = require("../src/shared/Skills") :: any
local Theme = require("../src/client/UI/Slice0UITheme") :: any

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
    count += 1
    Settings.reset()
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

local function answerIs(gate: any, id: string, now: number, expected: string)
    local answer = ActionGate.press(gate, id, now)
    equal(answer, expected, `{id} at {now}`)
end

test("the keys start where they always were", function()
    equal(Settings.actionOf("LeftShift"), "Dodge")
    equal(Settings.actionOf("F"), "Parry")
    equal(Settings.actionOf("Q"), "Block")
    equal(Settings.actionOf("E"), "Skill1")
    equal(Settings.actionOf("R"), "Skill2")
    equal(Settings.actionOf("P"), nil)
    for _, actionId in Settings.ORDER do
        equal(Theme.keybinds[actionId], Settings.label(Settings.keyOf(actionId)), actionId)
        assert(Settings.NAMES[actionId] and Theme.controllerKeybinds[actionId], actionId)
    end
end)
test("a free key takes over and the old one does nothing", function()
    local told = 0
    Settings.onChanged(function() told += 1 end)
    equal(Settings.bind("Parry", "C").ok, true)
    equal(Settings.actionOf("C"), "Parry")
    equal(Settings.actionOf("F"), nil)
    equal(told, 1)
    Settings.bind("Parry", "C")
    equal(told, 1, "nothing changed")
end)
test("a used key trades places", function()
    local answer = Settings.bind("Dodge", "Q")
    equal(answer.swapped, "Block")
    equal(Settings.keyOf("Dodge"), "Q")
    equal(Settings.keyOf("Block"), "LeftShift")
end)
test("walking, jumping and menu keys cannot be taken", function()
    for _, key in { "W", "A", "S", "D", "I", "O", "Space", "Escape", "Tab", "Slash", "Unknown", "F9", "Return", "ButtonA" } do
        local answer = Settings.bind("Parry", key)
        equal(answer.ok, false, key)
        equal(Settings.keyOf("Parry"), "F")
    end
    equal(Settings.bind("Basic", "C").ok, false)
end)
test("keys have short names", function()
    equal(Settings.label("LeftShift"), "Shift")
    equal(Settings.label("One"), "1")
    equal(Settings.label("G"), "G")
end)
test("HUD choices change, refuse nonsense and go back", function()
    equal(Settings.nextSize(), "Large")
    Settings.setHud("size", "Large")
    equal(Settings.scale(), 1.15)
    equal(Settings.nextSize(), "Small")
    Settings.setHud("size", "Huge")
    equal(Settings.hud().size, "Large")
    Settings.setHud("effects", false)
    Settings.setHud("skillBar", "no")
    equal(Settings.hud().effects, false)
    equal(Settings.hud().skillBar, true)
    Settings.hud().effects = true
    equal(Settings.hud().effects, false, "a copy")
    Settings.reset()
    equal(Settings.hud().effects, true)
    equal(Settings.scale(), 1)
end)

-- Skills on this side
test("a closed skill is refused at the key, an open one goes out", function()
    local gate = ActionGate.new()
    local answer, reason = ActionGate.press(gate, "Skill2", 10)
    equal(answer, "Refused")
    equal(reason, "Unavailable")
    ActionGate.learn(gate, Skills.open("Flame", 3))
    equal((ActionGate.press(gate, "Skill2", 10)), "Send")
    equal((ActionGate.press(gate, "Skill3", 10)), "Refused")
end)
test("a skill costs its mana, blocks other attacks while it strikes and cools down", function()
    local gate = ActionGate.new()
    ActionGate.learn(gate, Skills.open("Flame", 10))
    ActionGate.sync(gate, { mana = 60, cooldownEndsAt = {} })
    ActionGate.sent(gate, "Ultimate", 10)
    equal(gate.mana, 10)
    answerIs(gate, "Basic", 10.5, "Refused")
    equal((ActionGate.press(gate, "Dodge", 10.5)), "Send")
    answerIs(gate, "Basic", 11.2, "Send")
    answerIs(gate, "Ultimate", 30, "Refused")
    ActionGate.sync(gate, { mana = 100, cooldownEndsAt = {} })
    answerIs(gate, "Ultimate", 56, "Send")
    ActionGate.sync(gate, { mana = 20, cooldownEndsAt = {} })
    local _, reason = ActionGate.press(gate, "Skill3", 60)
    equal(reason, "InsufficientMana")
end)
test("the first skill follows the power", function()
    local gate = ActionGate.new()
    ActionGate.learn(gate, Skills.open("Frost", 1))
    ActionGate.sync(gate, { mana = 100, cooldownEndsAt = {} })
    ActionGate.sent(gate, "Skill1", 10)
    equal(gate.mana, 84)
    answerIs(gate, "Skill1", 13.5, "Refused")
    answerIs(gate, "Skill1", 14.2, "Send")
end)

if #failures > 0 then
    error(`{#failures} of {count} settings tests failed:\n{table.concat(failures, "\n")}`, 0)
end
print("Settings tests passed: " .. count)
