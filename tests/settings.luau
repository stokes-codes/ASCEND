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
test("everything is shown until somebody turns it off, and nonsense changes nothing", function()
    local function isAllOn(label: string)
        local hud = Settings.hud()
        equal(hud.size, "Normal", label)
        for _, name in { "skillBar", "effects", "numbers" } do
            equal(hud[name], true, `{label}: {name}`)
        end
    end
    isAllOn("reset")
    for _, name in { "skillBar", "effects", "numbers" } do
        local told = 0
        Settings.onChanged(function() told += 1 end)
        Settings.setHud(name, false)
        equal(told, 1, `{name} is told`)
        for _, other in { "skillBar", "effects", "numbers" } do
            equal(Settings.hud()[other], other ~= name, `{name} changes only itself`)
        end
        Settings.setHud(name, "yes")
        Settings.setHud("everything", true)
        equal(told, 1, "nonsense is not told")
        equal(Settings.hud().everything, nil)
        Settings.reset()
        equal(told, 2, "going back is told")
        isAllOn("back")
    end
end)
test("the key an action already has is a fine choice", function()
    equal(Settings.bind("Parry", "F").ok, true)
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

local function apart(a: any, b: any): boolean
    return a.x + a.w <= b.x + 0.01 or b.x + b.w <= a.x + 0.01 or a.y + a.h <= b.y + 0.01 or b.y + b.h <= a.y + 0.01
end
test("visible HUD panels stay apart at each settings size", function()
    local failures: { [string]: string } = {}
    local function check(width: number, height: number, size: string)
        local scale = Settings.scale()
        local hud = Theme.sanctuaryHud(width, height, scale)
        local rows = Theme.fightRows(width, height, scale)
        local boss = Theme.bossRows(width, height)
        local label = `{width}x{height} {size}`
        local function verify(panels: { [string]: any })
            -- The HUD is inset. The Roblox controls occupy the strip above GUI y=0.
            local inset = 44
            local roblox = { x = 0, y = -inset, w = 200, h = inset }
            for name, rect in panels do
                if not Theme.rectInside(rect, width, height) then failures[name] = label end
                if not apart(rect, roblox) then failures[name .. "/Roblox"] = label end
                for other, box in panels do
                    if name < other and not apart(rect, box) then
                        failures[name .. "/" .. other] = label
                    end
                end
            end
        end
        -- SanctuaryReopen only appears with the Sanctuary collapsed. TutorialController
        -- only shows its card in first-floor Combat, never during a boss or cutscene.
        verify({ progress = hud.progress, floor = hud.floor, vitals = hud.vitals, menu = hud.menu, message = hud.reject })
        verify({
            progress = hud.progress, floor = hud.floor, vitals = rows.vitals, actions = rows.actions,
            skills = rows.skills, boss = boss.boss, message = boss.message,
        })
        local k = math.clamp(math.min(width / 900, height / 560), 0.72, 1.15)
        -- The 276px inset case requires TutorialController to consume this minimum.
        local top = Theme.tutorialTop(height)
        if height >= 320 then assert(math.abs(top - height * 0.165) < 0.5, label) end
        verify({
            progress = hud.progress, floor = hud.floor, vitals = rows.vitals, actions = rows.actions,
            skills = rows.skills, message = hud.reject,
            tutorial = { x = (width - 430*k)/2, y = top, w = 430*k, h = 80*k },
            skipTips = { x = (width - 180*k)/2, y = top + 84*k, w = 180*k, h = 44*k },
        })
        -- In the practice yard the card is at the left: on the screen, off the middle, and clear of everything else.
        local center, small = Theme.aside(width, 430, k, 0.72)
        assert(center == width/2 or center + 430*small/2 <= width/2 - 23.9, label)
        assert((center < width/2) == (width >= 700), label)
        assert(small <= k and small >= 0.72, label)
        k = small
        -- A tap at the middle of the screen is for a target, never for "Skip tips".
        local skipLeft = center + (Theme.skipAt(430, 180, true) - 90)*k
        assert(skipLeft + 180*k < width/2 or skipLeft > width/2, label)
        assert(skipLeft >= center - 215*k and Theme.skipAt(430, 180, false) == 0, label)
        verify({
            progress = hud.progress, floor = hud.floor, vitals = rows.vitals, actions = rows.actions,
            skills = rows.skills, message = hud.reject,
            tutorial = { x = center - 215*k, y = top, w = 430*k, h = 80*k },
            skipTips = { x = center + (Theme.skipAt(430, 180, true) - 90)*k, y = top + 84*k, w = 180*k, h = 44*k },
        })
    end
    for _, size in { "Small", "Normal", "Large" } do
        Settings.setHud("size", size)
        for _, screen in {
            { 320, 568 }, { 375, 667 }, { 390, 844 }, { 430, 932 }, { 768, 1024 },
            { 820, 1180 }, { 1280, 720 }, { 1366, 768 }, { 1437, 810 },
        } do
            check(screen[1], screen[2], size)
            if screen[1] < screen[2] then
                check(screen[2], screen[1], size)
                check(screen[2], screen[1] - 44, size)
            end
        end
    end
    Settings.reset()
    local errors = {}
    for pair, example in failures do table.insert(errors, pair .. " at " .. example) end
    assert(#errors == 0, table.concat(errors, ", "))
end)

test("in a fight the two rows and the health bar never cover each other, at any size", function()
    local function check(width: number, height: number, scale: number)
        local rows = Theme.fightRows(width, height, scale)
        local name = `{width}x{height} at {scale}`
        for _, key in { "actions", "skills", "vitals" } do
            local r = rows[key]
            assert(r.x >= 0 and r.y >= 0 and r.x + r.w <= width + 0.01 and r.y + r.h <= height + 0.01, `{name}: {key} leaves the screen`)
        end
        assert(apart(rows.actions, rows.skills), name .. ": rows")
        assert(apart(rows.actions, rows.vitals), name .. ": vitals and actions")
        assert(apart(rows.skills, rows.vitals), name .. ": vitals and skills")
        assert(rows.scale <= scale and rows.scale >= math.min(scale, 0.8), `{name}: buttons {rows.scale}`)
        -- The buttons really are that wide.
        assert(math.abs(rows.actions.w - (5 * 58 + 4 * 8) * rows.scale) < 0.01 and math.abs(rows.skills.w - (3 * 50 + 2 * 8) * rows.scale) < 0.01, name)
    end
    for _, scale in { 0.85, 1, 1.15 } do
        for width = 320, 1920, 16 do
            for height = 320, 1080, 20 do check(width, height, scale) end
        end
        check(390, 844, scale)
        check(844, 390, scale)
    end
    local big = Theme.fightRows(1437, 722, 1)
    equal(big.scale, 1, "a big screen keeps its buttons")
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
test("the keys know that Stormstride shortens the wait between dodges", function()
    local gate = ActionGate.new()
    ActionGate.learn(gate, Skills.open("Lightning", 10))
    ActionGate.sent(gate, "Ultimate", 100)
    ActionGate.sent(gate, "Dodge", 101)
    equal(ActionGate.press(gate, "Dodge", 101.82), "Send")
    ActionGate.sent(gate, "Dodge", 106)
    equal(ActionGate.press(gate, "Dodge", 106.9), "Queued", "the storm is over")
    ActionGate.sent(gate, "Ultimate", 200)
    ActionGate.refused(gate, "Ultimate", "Cooldown", 200.1)
    ActionGate.sent(gate, "Dodge", 201)
    equal(ActionGate.press(gate, "Dodge", 201.9), "Queued", "a refused storm does not count")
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
