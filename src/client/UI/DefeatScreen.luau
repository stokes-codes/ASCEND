--!strict
-- The dark violet screen of a defeat. It closes in from the edges, so the fallen body stays in view, and it is
-- fully dark when the server brings the new one. Timing and places come from the theme; nothing here takes input.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Theme = require("./Slice0UITheme")

local ASH = 34
-- The title is drawn at this size and scaled, because Roblox stops at 100.
local TITLE_SIZE = 50
-- How much the whole screen darkens while the body is in view.
local TINT = 0.28
-- Rounded layers behind the title, small to large. Together they fade out like a glow.
local GLOW_LAYERS = 12
-- If nothing calls hide, the screen still goes away.
local LONGEST = 4

export type DefeatScreen = { show: (isReturning: boolean?) -> (), hide: () -> () }

type Edge = { frame: Frame, strength: number }
type Mote = { frame: Frame, x: number, y: number, speed: number, sway: number, phase: number }

local function paint(name: string): Color3
    return Theme.color(name) or Color3.new()
end

local function box(parent: Instance, name: string, color: string): Frame
    local frame = Instance.new("Frame")
    frame.Name = name
    frame.BackgroundColor3 = paint(color)
    frame.BackgroundTransparency = 1
    frame.BorderSizePixel = 0
    frame.Parent = parent
    return frame
end

local function text(parent: Instance, name: string, words: string, size: number, color: string, isTitle: boolean): TextLabel
    local label = Instance.new("TextLabel")
    label.Name = name
    label.Text = words
    Theme.sceneLabel(label, size, color, isTitle)
    label.TextStrokeTransparency = 1
    label.TextTransparency = 1
    label.AnchorPoint = Vector2.new(0.5, 0.5)
    label.Parent = parent
    return label
end

local function fade(frame: Frame, rotation: number, points: { NumberSequenceKeypoint })
    local gradient = Instance.new("UIGradient")
    gradient.Rotation = rotation
    gradient.Transparency = NumberSequence.new(points)
    gradient.Parent = frame
end

local function new(): DefeatScreen
    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDDefeat"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    -- Over the HUD and the light of the killing hit.
    gui.DisplayOrder = 50
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Enabled = false

    local tint = box(gui, "Tint", "void")
    tint.Size = UDim2.fromScale(1, 1)

    local edges: { Edge } = {}
    local function edge(name: string, color: string, size: UDim2, position: UDim2, rotation: number, strength: number)
        local frame = box(gui, name, color)
        frame.Size, frame.Position, frame.ZIndex = size, position, 2
        fade(frame, rotation, {
            NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.45), NumberSequenceKeypoint.new(1, 1),
        })
        table.insert(edges, { frame = frame, strength = strength })
    end
    edge("Top", "void", UDim2.fromScale(1, 0.62), UDim2.fromScale(0, 0), 90, 0.96)
    edge("Bottom", "violetDeep", UDim2.fromScale(1, 0.5), UDim2.fromScale(0, 0.5), -90, 0.75)
    edge("Left", "violetDeep", UDim2.fromScale(0.42, 1), UDim2.fromScale(0, 0), 0, 0.85)
    edge("Right", "violetDeep", UDim2.fromScale(0.42, 1), UDim2.fromScale(0.58, 0), 180, 0.85)

    local motes: { Mote } = {}
    for _ = 1, ASH do
        local mote = box(gui, "Ash", if math.random() < 0.3 then "lilac" else "violet")
        local size = math.random(2, 6)
        mote.Size = UDim2.fromOffset(size, size)
        mote.Rotation = 45
        mote.ZIndex = 3
        table.insert(motes, {
            frame = mote, x = math.random(), y = math.random(), speed = 0.05 + math.random() * 0.12,
            sway = 0.004 + math.random() * 0.012, phase = math.random() * 6,
        })
    end

    local words = string.upper(Theme.copy.fallen)
    local glows: { Frame } = {}
    for _ = 1, GLOW_LAYERS do
        local glow = box(gui, "Glow", "violet")
        glow.AnchorPoint = Vector2.new(0.5, 0.5)
        glow.ZIndex = 4
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = glow
        table.insert(glows, glow)
    end
    local title = text(gui, "Title", words, TITLE_SIZE, "lilac", true)
    title.ZIndex = 5
    title.TextColor3 = Color3.new(1, 1, 1)
    local shine = Instance.new("UIGradient")
    shine.Rotation = 90
    shine.Color = ColorSequence.new(paint("lilac"), paint("violet"))
    shine.Parent = title
    local titleScale = Instance.new("UIScale")
    titleScale.Parent = title

    local rule = box(gui, "Rule", "violet")
    rule.AnchorPoint = Vector2.new(0.5, 0.5)
    rule.ZIndex = 5
    fade(rule, 0, {
        NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
    })
    local gem = box(gui, "Gem", "lilac")
    gem.AnchorPoint = Vector2.new(0.5, 0.5)
    gem.Size = UDim2.fromOffset(8, 8)
    gem.Rotation = 45
    gem.ZIndex = 6
    local note = text(gui, "Note", Theme.copy.returning, 14, "lilac", false)
    note.ZIndex = 5

    local shownAt: number?, hiddenAt: number? = nil, nil
    local held = 0
    local reduced = false
    local connection: RBXScriptConnection? = nil

    local function stop()
        if connection then
            connection:Disconnect()
            connection = nil
        end
        shownAt, hiddenAt = nil, nil
        gui.Enabled = false
    end

    local function draw(age: number, lift: number)
        local look = Theme.defeatLook(age, reduced)
        local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
        local layout = Theme.defeatLayout(width, height)
        local function middle(rect: Theme.LayoutRect): UDim2
            return UDim2.fromOffset(rect.x + rect.w / 2, rect.y + rect.h / 2)
        end
        local dark = math.max(TINT * look.shade, look.close)
        tint.BackgroundTransparency = 1 - dark * lift
        for _, item in edges do
            item.frame.BackgroundTransparency = 1 - item.strength * look.shade * lift
        end
        -- The words leave with the light.
        local shown = look.title * (1 - look.close) * lift
        title.Position = middle(layout.title)
        title.Size = UDim2.fromOffset(TITLE_SIZE * 10, TITLE_SIZE * 1.25)
        titleScale.Scale = Theme.resultTitleSize(width, #words, layout.title.h * 0.8, look.titleScale) / TITLE_SIZE
        title.TextTransparency = 1 - shown
        for index, glow in glows do
            local spread = index / GLOW_LAYERS
            glow.Position = middle(layout.title)
            glow.Size = UDim2.fromOffset(layout.title.h * (1.5 + 4.5 * spread), layout.title.h * (0.1 + 1.6 * spread))
            glow.BackgroundTransparency = 1 - 0.028 * shown
        end
        rule.Position = middle(layout.rule)
        rule.Size = UDim2.fromOffset(layout.rule.w * look.rule, layout.rule.h)
        rule.BackgroundTransparency = 1 - shown
        gem.Position = middle(layout.rule)
        gem.BackgroundTransparency = 1 - shown
        note.Position = middle(layout.note)
        note.Size = UDim2.fromOffset(layout.note.w, layout.note.h)
        note.TextTransparency = 1 - 0.8 * shown
        for _, mote in motes do
            mote.frame.Visible = look.ash
            if look.ash then
                local rise = (mote.y - age * mote.speed) % 1
                mote.frame.Position = UDim2.fromScale(mote.x + math.sin(age * 2 + mote.phase) * mote.sway, rise)
                -- Thin over the middle, where the body is.
                local fromMiddle = math.min(math.abs(mote.x - 0.5) * 3, 1)
                mote.frame.BackgroundTransparency = 1 - (0.2 + 0.6 * fromMiddle) * look.shade * (1 - look.close) * lift
            end
        end
    end

    local function step()
        local now = os.clock()
        local shown, hidden = shownAt, hiddenAt
        if not shown then
            stop()
        elseif hidden then
            local lift = Theme.defeatLift(now - hidden)
            if lift <= 0 then
                stop()
            else
                draw(held, lift)
            end
        elseif now - shown > LONGEST then
            hiddenAt, held = now, now - shown
        else
            draw(now - shown, 1)
        end
    end

    -- `isReturning` false leaves out the line that says where the player goes.
    local function show(isReturning: boolean?)
        stop()
        note.Visible = isReturning ~= false
        gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
        reduced = Theme.reducedMotionEnabled()
        shownAt = os.clock()
        draw(0, 1)
        gui.Enabled = true
        connection = RunService.RenderStepped:Connect(step)
    end

    local function hide()
        local shown = shownAt
        if shown and not hiddenAt then
            hiddenAt = os.clock()
            held = os.clock() - shown
        end
    end

    return { show = show, hide = hide }
end

return table.freeze({ new = new })
