--!strict
-- The card of a lesson: what to press, a sentence, and "Skip tips". TutorialController and DrillController fill it.
local Players = game:GetService("Players")

local Theme = require(script.Parent.Slice0UITheme)

local CARD = Vector2.new(430, 80)
local SKIP_WIDTH = 180
-- Smaller than this nobody can read it.
local LEAST = 0.72
-- A controller has no pointer for the button. This key does nothing in a fight.
local SKIP_KEY = Enum.KeyCode.DPadDown

export type Card = {
    skip: TextLabel, panel: Frame,
    gui: ScreenGui, scale: UIScale, key: TextLabel, text: TextLabel, note: TextLabel, bar: Frame, fill: Frame,
}

local function ink(name: string): Color3
    return assert(Theme.color(name))
end

local function build(guiName: string, onSkip: () -> ()): Card
    local gui = Instance.new("ScreenGui")
    gui.Name = guiName
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 5
    gui.Enabled = false
    local panel = Instance.new("Frame")
    panel.Name = "Card"
    panel.AnchorPoint = Vector2.new(0.5, 0)
    panel.Size = UDim2.fromOffset(CARD.X, CARD.Y)
    Theme.stylePanel(panel)
    panel.Parent = gui
    local scale = Instance.new("UIScale")
    scale.Parent = panel

    local function label(name: string, size: number, color: string, title: boolean): TextLabel
        local item = Instance.new("TextLabel")
        item.Name = name
        Theme.styleLabel(item, size, color, title)
        item.TextXAlignment = Enum.TextXAlignment.Left
        item.Parent = panel
        return item
    end
    local key = label("Key", 17, "obsidian", false)
    key.AnchorPoint = Vector2.new(0, 0.5)
    key.Position = UDim2.new(0, 16, 0, 36)
    key.Size = UDim2.fromOffset(0, 36)
    key.AutomaticSize = Enum.AutomaticSize.X
    key.BackgroundTransparency = 0
    key.BackgroundColor3 = ink("ivory")
    key.TextStrokeTransparency = 1
    key.TextXAlignment = Enum.TextXAlignment.Center
    Theme.applyCorner(key, 3)
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
    pad.Parent = key
    local text = label("Text", 18, "ivory", false)
    text.TextWrapped = true
    local note = label("Note", 13, "silver", false)

    local bar = Instance.new("Frame")
    bar.Name = "Time"
    bar.AnchorPoint = Vector2.new(0.5, 1)
    bar.Position = UDim2.new(0.5, 0, 1, -10)
    bar.Size = UDim2.new(1, -32, 0, 6)
    bar.BorderSizePixel = 0
    bar.BackgroundColor3 = ink("recess")
    bar.Parent = panel
    Theme.applyCorner(bar, 3)
    local fill = Instance.new("Frame")
    fill.Name = "Left"
    fill.BorderSizePixel = 0
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = ink("ember")
    fill.Parent = bar
    Theme.applyCorner(fill, 3)

    -- Big enough for a thumb.
    local skip = Instance.new("TextButton")
    skip.Name = "SkipTips"
    skip.AnchorPoint = Vector2.new(0.5, 0)
    skip.Position = UDim2.new(0.5, 0, 1, 4)
    skip.Size = UDim2.fromOffset(SKIP_WIDTH, 44)
    skip.BackgroundTransparency = 1
    skip.Text = ""
    -- On its own dark ground: the monster and its name are often right behind it.
    local skipText = Instance.new("TextLabel")
    skipText.Name = "Label"
    skipText.AnchorPoint = Vector2.new(0.5, 0)
    skipText.Position = UDim2.fromScale(0.5, 0)
    skipText.Size = UDim2.fromOffset(0, 28)
    skipText.AutomaticSize = Enum.AutomaticSize.X
    skipText.BackgroundColor3 = panel.BackgroundColor3
    skipText.BackgroundTransparency = panel.BackgroundTransparency
    skipText.BorderSizePixel = 0
    skipText.Text = "Skip tips"
    skipText.Font = Enum.Font.BuilderSansMedium
    skipText.TextSize = 16
    skipText.TextColor3 = ink("silver")
    local skipPadding = Instance.new("UIPadding")
    skipPadding.PaddingLeft, skipPadding.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
    skipPadding.Parent = skipText
    skipText.Parent = skip
    skip.Selectable = false
    skip.Activated:Connect(function()
        onSkip()
    end)
    skip.Parent = panel
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    return { skip = skipText, panel = panel, gui = gui, scale = scale, key = key, text = text, note = note, bar = bar, fill = fill }
end

-- Places the words beside the key, and the card on the screen. `isAside`: at the left, where it does not cover what the
-- player looks at. Where the screen is too narrow for that it stays in the middle.
local function arrange(shown: Card, isAside: boolean?)
    local width = if shown.key.Visible then shown.key.AbsoluteSize.X / shown.scale.Scale + 14 else 0
    shown.text.Position = UDim2.fromOffset(16 + width, 12)
    shown.text.Size = UDim2.new(1, -32 - width, 0, 48)
    shown.note.Position = UDim2.new(0, 16 + width, 0, 53)
    shown.note.Size = UDim2.new(1, -32 - width, 0, 16)
    -- Under the floor's name and the Gold, on every screen.
    local view = shown.gui.AbsoluteSize
    local center, scale = view.X / 2, math.clamp(math.min(view.X / 900, view.Y / 560), LEAST, 1.15)
    if isAside then
        center, scale = Theme.aside(view.X, CARD.X, scale, LEAST)
    end
    shown.panel.Position = UDim2.fromOffset(math.round(center), Theme.tutorialTop(view.Y))
    shown.scale.Scale = scale
    local button = shown.skip.Parent :: GuiObject
    button.Position = UDim2.new(0.5, Theme.skipAt(CARD.X, SKIP_WIDTH, isAside == true), 1, 4)
end

local function skipText(kind: string): string
    return if kind == "gamepad" then "Skip tips: D-pad down" else "Skip tips"
end

return table.freeze({ SKIP_KEY = SKIP_KEY, build = build, arrange = arrange, skipText = skipText })
