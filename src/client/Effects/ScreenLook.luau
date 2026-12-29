--!strict
-- The shape of the effects on the screen itself: lines that stream past on a dash, a warm rush on Cinder Sweep, a short
-- flash of light on a parry. Plain numbers, no Roblox instances. ScreenEffects draws them.
-- Places are in half screens from the middle: x and y go from -1 to 1. Provisional: every number.
local MotionMath = require("./MotionMath")

local smooth = MotionMath.smooth
local LINES = 26
-- Nothing is drawn nearer to the middle than this. Enemies and their warnings are there.
local FREE = 0.54
local GOLDEN = 0.61803399

export type Kind = "Dash" | "Power" | "Parry"
export type Look = { glow: number, lines: number, part: number }
export type Line = { x: number, y: number, turn: number, long: number, thick: number }

-- How long it lasts, when it is strongest, and how strong the coloured edge and the lines get.
type Shape = { seconds: number, peak: number, glow: number, lines: number }
local KINDS: { [string]: Shape } = {
    Dash = { seconds = 0.42, peak = 0.22, glow = 0.22, lines = 0.7 },
    Power = { seconds = 0.65, peak = 0.25, glow = 0.45, lines = 0.6 },
    Parry = { seconds = 0.5, peak = 0.12, glow = 0.4, lines = 0.8 },
}
table.freeze(KINDS)

local function seconds(kind: Kind): number
    return KINDS[kind].seconds
end

local function at(kind: Kind, age: number, reduced: boolean): Look
    local shape = KINDS[kind]
    local part = math.clamp(age / shape.seconds, 0, 1)
    local strength = if part < shape.peak then smooth(part / shape.peak) else 1 - smooth((part - shape.peak) / (1 - shape.peak))
    return { glow = shape.glow * strength, lines = if reduced then 0 else shape.lines * strength, part = part }
end

-- A number from 0 to 1 that looks random and is always the same.
local function mixed(index: number, salt: number): number
    return (index * GOLDEN + salt * 0.37 + (index * index * 0.137)) % 1
end

-- `side` and `ahead` are the way you go, as the camera sees it: right is 1, forward is 1.
local function line(kind: Kind, index: number, part: number, side: number, ahead: number): Line
    local half = 0.08 + 0.07 * mixed(index, 1)
    local thick = 1.5 + 2.5 * mixed(index, 2)
    if kind == "Dash" and math.abs(side) > math.abs(ahead) then
        -- Across: in a band above and a band below, against the way you go.
        local height = FREE + (0.97 - FREE) * mixed(index, 3)
        local way = if side > 0 then -1 else 1
        local from = -1 + 2 * (index - 0.5) / LINES
        return {
            x = from + way * (part - 0.5) * (0.5 + 0.5 * mixed(index, 4)), y = if index % 2 == 0 then height else -height,
            turn = 0, long = half * 3, thick = thick,
        }
    end
    local turn = (index + 0.6 * mixed(index, 5)) / LINES * 2 * math.pi
    local x, y = math.cos(turn), math.sin(turn)
    local edge = 1 / math.max(math.abs(x), math.abs(y))
    local inner, outer = FREE + half, 1.05
    local travel = math.clamp(part * (0.7 + 0.3 * mixed(index, 6)) + 0.25 * mixed(index, 7) * (1 - part), 0, 1)
    if kind == "Dash" and ahead < 0 then
        travel = 1 - travel
    end
    local out = (inner + (outer - inner) * travel) * edge
    return { x = x * out, y = y * out, turn = turn, long = 2 * half * edge, thick = thick }
end

return table.freeze({ LINES = LINES, seconds = seconds, at = at, line = line })
