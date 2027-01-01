--!strict
-- Run: luau tests/screen_look.luau
-- What the screen itself does for a dash, a power and a parry.
local ScreenLook = require("../src/client/Effects/ScreenLook") :: any

local count, failures = 0, {}
local function test(name: string, run: () -> ())
    count += 1
    local ok, message = pcall(run)
    if not ok then
        table.insert(failures, `{name}\n    {message}`)
    end
end
local function check(condition: boolean, message: string)
    if not condition then
        error(message, 3)
    end
end
local KINDS = { "Dash", "Power", "Parry" }
local WAYS = { { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }

test("each effect comes in, is seen, and is over in under a second", function()
    for _, kind in KINDS do
        for _, reduced in { false, true } do
            local seconds, most, last = ScreenLook.seconds(kind), 0, 0
            check(seconds > 0.2 and seconds < 1, `{kind} takes {seconds}`)
            for step = 0, 100 do
                local look = ScreenLook.at(kind, seconds * step / 100, reduced)
                most, last = math.max(most, look.glow), look.glow
                check(look.glow >= 0 and look.glow <= 0.55, `{kind} glow {look.glow} hides the fight`)
                check(look.lines >= 0 and look.lines <= 0.8, `{kind} lines {look.lines}`)
            end
            check(most > 0.1, `{kind} cannot be seen`)
            check(last < 0.01 and ScreenLook.at(kind, seconds, reduced).lines < 0.01, `{kind} pops off`)
        end
    end
end)
test("reduced motion keeps the soft edge and nothing that moves", function()
    for _, kind in KINDS do
        for step = 0, 20 do
            check(ScreenLook.at(kind, ScreenLook.seconds(kind) * step / 20, true).lines == 0, kind)
        end
    end
end)
test("the middle of the screen stays free, so warnings and enemies can be read", function()
    for _, kind in KINDS do
        for _, way in WAYS do
            for index = 1, ScreenLook.LINES do
                for step = 0, 10 do
                    local line = ScreenLook.line(kind, index, step / 10, way[1], way[2])
                    -- Both ends, in half screens from the middle.
                    for _, reach in { -0.5, 0.5 } do
                        local x = line.x + math.cos(line.turn) * line.long * reach
                        local y = line.y + math.sin(line.turn) * line.long * reach
                        check(math.max(math.abs(x), math.abs(y)) >= 0.5, `{kind} line {index} reaches {x}, {y}`)
                    end
                end
            end
        end
    end
end)
test("a dash streams past against the way you go", function()
    local function moved(side: number, ahead: number): (number, number)
        local out, across = 0, 0
        for index = 1, ScreenLook.LINES do
            local first, later = ScreenLook.line("Dash", index, 0.2, side, ahead), ScreenLook.line("Dash", index, 0.6, side, ahead)
            out += math.sqrt(later.x ^ 2 + later.y ^ 2) - math.sqrt(first.x ^ 2 + first.y ^ 2)
            across += later.x - first.x
        end
        return out, across
    end
    check((moved(0, 1)) > 0, "forward: outward")
    check((moved(0, -1)) < 0, "back: inward")
    check(select(2, moved(1, 0)) < 0, "right: to the left")
    check(select(2, moved(-1, 0)) > 0, "left: to the right")
end)
test("the lines differ from each other and stay the same from one run to the next", function()
    local seen = {}
    for index = 1, ScreenLook.LINES do
        local line, again = ScreenLook.line("Dash", index, 0.3, 0, 1), ScreenLook.line("Dash", index, 0.3, 0, 1)
        check(line.x == again.x and line.y == again.y, "steady")
        local key = string.format("%.3f %.3f", line.x, line.y)
        check(not seen[key], "two in one place")
        seen[key] = true
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} screen look checks failed:\n  ` .. table.concat(failures, "\n  "), 0)
end
print(`Screen look checks passed ({count})`)
