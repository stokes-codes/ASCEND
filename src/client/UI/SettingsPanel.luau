--!strict
-- The settings tab: one row per action with its key, and the choices for the HUD. Settings holds the values.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Settings = require(script.Parent.Settings)
local Theme = require(script.Parent.Slice0UITheme)

export type Panel = { open: () -> (), close: () -> (), isOpen: () -> boolean, focus: () -> () }

local ROW, GAP, HEADER = 44, 6, 58
local HINT = "Press a key to change it. A controller keeps its own buttons."
local TOUCH_HINT = "Changes count at once."
local CHOICES: { { id: string, name: string } } = {
    { id = "size", name = "HUD size" },
    { id = "skillBar", name = "Skill buttons" },
    { id = "effects", name = "Screen effects" },
    { id = "numbers", name = "Damage numbers" },
    { id = "vfxQuality", name = "VFX quality" },
    { id = "reducedFlash", name = "Reduced flash" },
    { id = "reducedShake", name = "Reduced shake" },
}

local function ink(name: string): Color3
    return assert(Theme.color(name), name)
end

-- A phone has no keys to change.
local function hasKeys(): boolean
    return UserInputService.KeyboardEnabled
end

local function hint(): string
    return if hasKeys() then HINT else TOUCH_HINT
end

local function onController(): boolean
    return UserInputService:GetLastInputType().Name:find("Gamepad", 1, true) ~= nil
end

local function text(parent: Instance, name: string, copy: string, size: number, color: string, title: boolean): TextLabel
    local label = Instance.new("TextLabel")
    label.Name = name
    label.Text = copy
    label.TextWrapped = true
    label.TextXAlignment = Enum.TextXAlignment.Left
    Theme.styleLabel(label, size, color, title)
    label.Parent = parent
    return label
end

local function press(parent: Instance, name: string, copy: string): TextButton
    local button = Instance.new("TextButton")
    button.Name = name
    button.Text = copy
    button.Font = Enum.Font.BuilderSansBold
    button.TextSize = 16
    button.TextColor3 = ink("ivory")
    button.BackgroundColor3 = ink("slate")
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Selectable = true
    button.Parent = parent
    Theme.applyCorner(button, 3)
    return button
end

local function new(gui: ScreenGui, onClosed: () -> ()): Panel
    local shade = Instance.new("TextButton")
    shade.Name = "SettingsShade"
    shade.Text = ""
    shade.AutoButtonColor = false
    shade.Selectable = false
    shade.BackgroundColor3 = ink("void")
    shade.BackgroundTransparency = 0.35
    shade.BorderSizePixel = 0
    shade.Size = UDim2.new(1, 0, 1, 200)
    shade.Position = UDim2.fromOffset(0, -100)
    shade.Visible = false
    shade.Parent = gui

    local panel = Instance.new("Frame")
    panel.Name = "Settings"
    panel.AnchorPoint = Vector2.new(0.5, 0.5)
    panel.Position = UDim2.fromScale(0.5, 0.5)
    panel.Visible = false
    panel.Parent = gui
    -- A controller stays inside while this is open.
    panel.SelectionGroup = true
    for _, way in { "SelectionBehaviorUp", "SelectionBehaviorDown", "SelectionBehaviorLeft", "SelectionBehaviorRight" } do
        (panel :: any)[way] = Enum.SelectionBehavior.Stop
    end
    Theme.stylePanel(panel)
    Theme.styleMistPanel(panel)
    local title = text(panel, "Title", "Settings", 26, "ivory", true)
    title.Position, title.Size = UDim2.fromOffset(16, 2), UDim2.new(1, -90, 0, 38)
    local note = text(panel, "Note", hint(), 13, "silver", false)
    note.Position = UDim2.fromOffset(16, 40)
    note.TextTruncate = Enum.TextTruncate.AtEnd
    local close = press(panel, "Close", "×")
    close.TextSize = 28
    close.BackgroundTransparency = 1
    close.AnchorPoint = Vector2.new(1, 0)
    close.Position, close.Size = UDim2.new(1, -6, 0, 6), UDim2.fromOffset(46, 46)

    local body = Instance.new("ScrollingFrame")
    body.Name = "Body"
    body.BackgroundTransparency = 1
    body.BorderSizePixel = 0
    body.ScrollBarThickness = 5
    body.ScrollBarImageColor3 = ink("lifted")
    body.Parent = panel

    local rows: { { frame: Frame, column: number, order: number } } = {}
    local function row(name: string, copy: string, column: number, order: number): TextButton
        local frame = Instance.new("Frame")
        frame.Name = name
        frame.BackgroundColor3 = ink("charcoal")
        frame.BackgroundTransparency = 0
        frame.BorderSizePixel = 0
        frame.Parent = body
        Theme.applyCorner(frame, 3)
        local label = text(frame, "Label", copy, 16, "ivory", false)
        label.Position, label.Size = UDim2.fromOffset(12, 0), UDim2.new(1, -142, 1, 0)
        local button = press(frame, "Change", "")
        button.AnchorPoint = Vector2.new(1, 0.5)
        button.Position, button.Size = UDim2.new(1, 0, 0.5, 0), UDim2.fromOffset(120, ROW)
        table.insert(rows, { frame = frame, column = column, order = order })
        return button
    end

    local waiting: string? = nil
    local keys: { [string]: TextButton }, choices: { [string]: TextButton } = {}, {}
    local function render()
        for actionId, button in keys do
            local listening = waiting == actionId
            button.Text = if listening then "Press a key" else Settings.label(Settings.keyOf(actionId) or "")
            button.BackgroundColor3 = ink(if listening then "ember" else "slate")
            button.TextColor3 = ink(if listening then "obsidian" else "ivory")
        end
        local hud: any = Settings.hud()
        for id, button in choices do
            local value = hud[id]
            button.Text = if type(value) == "string" then value elseif value then "On" else "Off"
            button.BackgroundColor3 = ink(if value == false then "locked" else "lifted")
            button.TextColor3 = ink(if value == false then "muted" else "ivory")
        end
    end
    local attack = row("Basic", "Attack", 1, 0)
    attack.Text, attack.TextColor3, attack.Selectable = "Left click", ink("muted"), false
    for index, actionId in Settings.ORDER do
        local button = row(actionId, Settings.NAMES[actionId], 1, index)
        keys[actionId] = button
        button.Activated:Connect(function()
            -- These are keys of a keyboard.
            if onController() then
                return
            end
            waiting = if waiting == actionId then nil else actionId
            note.Text = if waiting then `Press the new key for {Settings.NAMES[actionId]}.` else hint()
            render()
        end)
    end
    for index, choice in CHOICES do
        local button = row(choice.id, choice.name, 2, index - 1)
        choices[choice.id] = button
        button.Activated:Connect(function()
            if choice.id == "size" then
                Settings.setHud("size", Settings.nextSize())
            elseif choice.id == "vfxQuality" then
                Settings.setHud("vfxQuality", Settings.nextVfxQuality())
            else
                Settings.setHud(choice.id, not (Settings.hud() :: any)[choice.id])
            end
        end)
    end
    local back = row("Reset", "Start over", 2, #CHOICES)
    back.Text = "Reset"
    back.Activated:Connect(function()
        waiting, note.Text = nil, hint()
        Settings.reset()
    end)

    UserInputService.InputBegan:Connect(function(input: InputObject)
        local actionId = waiting
        -- Not `processed`: the dodge key always arrives as processed, and it can be picked too.
        if not actionId or input.UserInputType ~= Enum.UserInputType.Keyboard or UserInputService:GetFocusedTextBox() then
            return
        end
        waiting = nil
        local answer = Settings.bind(actionId, input.KeyCode.Name)
        if answer.ok then
            note.Text = if answer.swapped then `Traded places with {Settings.NAMES[answer.swapped]}.` else hint()
        else
            note.Text = answer.reason
        end
        render()
    end)
    Settings.onChanged(render)

    -- Scrolls the row of the selected button into view.
    local function reveal()
        local selected = GuiService.SelectedObject
        if not panel.Visible or not selected or not selected:IsDescendantOf(body) then
            return
        end
        local row = selected.Parent :: Frame
        local top, shown = row.Position.Y.Offset, body.AbsoluteWindowSize.Y
        local at = math.clamp(body.CanvasPosition.Y, top + ROW + GAP - shown, top)
        body.CanvasPosition = Vector2.new(0, math.max(at, 0))
    end

    local function resize()
        local screen = gui.AbsoluteSize
        if screen.X < 1 or screen.Y < 1 then
            return
        end
        local keyed = hasKeys()
        if not waiting then
            note.Text = hint()
        end
        local wide = keyed and screen.X >= 640
        local width = math.min(screen.X - 20, if wide then 820 else 460)
        -- Reserve a second hint line on phones and keep both lines clear of Close.
        local extra = if width < 460 then 18 else 0
        local header = HEADER + extra
        note.Size = UDim2.new(1, -74, 0, 18 + extra)
        body.Position = UDim2.fromOffset(12, header + 4)
        body.Size = UDim2.new(1, -24, 1, -header - 14)
        local tall = if keyed then #Settings.ORDER + 1 else 0
        local lines = if wide then tall else tall + #CHOICES + 1
        local needed = lines * (ROW + GAP)
        panel.Size = UDim2.fromOffset(width, math.min(screen.Y - 20, header + 18 + needed))
        body.CanvasSize = UDim2.fromOffset(0, needed)
        local across = if wide then (width - 24 - 18) / 2 else width - 24 - 8
        for _, item in rows do
            item.frame.Visible = keyed or item.column == 2
            local line = if wide or item.column == 1 then item.order else tall + item.order
            item.frame.Position = UDim2.fromOffset(if wide and item.column == 2 then across + 10 else 0, line * (ROW + GAP))
            item.frame.Size = UDim2.fromOffset(across, ROW)
        end
        task.defer(reveal)
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(reveal)
    resize()
    render()
    Theme.hidePanelNow(panel)

    local opened = false
    -- A controller starts at the HUD, because the keys belong to a keyboard.
    local function focus()
        local controller = onController()
        for _, button in keys do
            button.Selectable = not controller
        end
        if not opened or not controller then
            return
        end
        if waiting then
            waiting, note.Text = nil, hint()
            render()
        end
        local selected = GuiService.SelectedObject
        if not selected or not selected:IsDescendantOf(panel) or not selected.Selectable then
            GuiService.SelectedObject = choices.size
        end
        reveal()
    end
    local function shut()
        if not opened then
            return
        end
        opened, waiting, note.Text = false, nil, hint()
        shade.Visible = false
        render()
        Theme.playPanelClose(panel)
        onClosed()
    end
    close.Activated:Connect(shut)
    return {
        open = function()
            opened, shade.Visible = true, true
            resize()
            body.CanvasPosition = Vector2.zero
            Theme.playPanelOpen(panel)
            focus()
        end,
        close = shut,
        isOpen = function()
            return opened
        end,
        focus = focus,
    }
end

return table.freeze({ new = new })
