--!strict
-- Before the first wave of Limitless: three powers, what each one does and which attacks open when, and one button to confirm.
-- Controllers/Limitless holds the state. The words are proposals.
local Screen = {}

export type Rect = { x: number, y: number, w: number, h: number }
-- `attacks` are the names in the order in which they open.
export type Option = { id: string, line: string, attacks: { string }, color: Color3, icon: number? }
export type Card = { frame: Rect, icon: Rect, name: Rect, line: Rect?, list: Rect, text: number }
export type Layout = { panel: Rect, title: Rect, timer: Rect, cards: { Card }, action: Rect }
export type Handle = {
    -- `left` is how long the team still waits. Nil without a limit.
    show: (left: number?) -> (),
    hide: () -> (),
    isOpen: () -> boolean,
}

Screen.copy = table.freeze({ title = "Choose your power", wait = "Your team waits" })
Screen.lines = table.freeze({
    Flame = "Burns whole groups.", Lightning = "Fast dashes and long bolts.", Frost = "Slows and freezes enemies.",
} :: { [string]: string })

local EDGE, GAP = 8, 8
local HEAD, ACTION = 40, 48
local ORDER = 45
-- As long as the server counts its requests.
local CHOICE_SECONDS = 1

-- The list has one line for each of the four attacks.
local function cardIn(frame: Rect): Card
    local w, h = frame.w, frame.h
    if w > h * 1.5 then
        local side = math.min(h - 16, 88, w * 0.28)
        local x = side + 20
        return {
            frame = frame, icon = { x = 10, y = (h - side) / 2, w = side, h = side }, name = { x = x, y = 6, w = w - x - 8, h = 24 },
            line = { x = x, y = 30, w = w - x - 8, h = 16 }, list = { x = x, y = 48, w = w - x - 8, h = 64 }, text = 12,
        }
    elseif h < 300 then
        local hasLine = h >= 168
        local isWide = h >= 200 and w >= 200
        local listY = if isWide then 92 elseif hasLine then 84 else 48
        return {
            frame = frame, icon = { x = 8, y = 6, w = 38, h = 38 }, name = { x = 52, y = 6, w = w - 58, h = 38 },
            line = if hasLine then { x = 10, y = 48, w = w - 20, h = 32 } else nil, list = { x = 10, y = listY, w = w - 20, h = if isWide then 92 else 72 }, text = if isWide then 15 else 12,
        }
    end
    return {
        frame = frame, icon = { x = 18, y = 18, w = 96, h = 96 }, name = { x = 18, y = 126, w = w - 36, h = 36 },
        line = { x = 18, y = 164, w = w - 36, h = 40 }, list = { x = 18, y = h - 18 - 92, w = w - 36, h = 92 }, text = 16,
    }
end

function Screen.measure(width: number, height: number): Layout
    local isTall = height > width or width < 560
    local w = math.min(width - EDGE * 2, if isTall then 560 else 940)
    local h = math.min(height - EDGE * 2, if isTall then 620 else 500)
    local pad = if h < (if isTall then 540 else 380) then 8 else 16
    local inner = w - pad * 2
    local head = if h < 260 then 30 else HEAD
    local top = pad + head + GAP
    local room = h - pad - ACTION - GAP - top
    local cards: { Card } = {}
    for index = 1, 3 do
        if isTall then
            local each = (room - GAP * 2) / 3
            cards[index] = cardIn({ x = pad, y = top + (each + GAP) * (index - 1), w = inner, h = each })
        else
            local each = (inner - GAP * 2) / 3
            cards[index] = cardIn({ x = pad + (each + GAP) * (index - 1), y = top, w = each, h = room })
        end
    end
    local timerW = math.min(190, inner * 0.38)
    return {
        panel = { x = (width - w) / 2, y = (height - h) / 2, w = w, h = h },
        title = { x = pad, y = pad, w = inner - timerW - GAP, h = head },
        timer = { x = w - pad - timerW, y = pad, w = timerW, h = head },
        cards = cards,
        action = { x = pad, y = h - pad - ACTION, w = inner, h = ACTION },
    }
end

-- One line for each attack: the first from the start, the others after so many waves.
function Screen.listText(attacks: { string }, every: number): string
    local lines: { string } = {}
    for index, name in attacks do
        lines[index] = if index == 1 then `<b>Start</b>  {name}` else `<b>Wave {(index - 1) * every}</b>  {name}`
    end
    return table.concat(lines, "\n")
end

function Screen.timerText(left: number?): string
    return if left then `{Screen.copy.wait}: {math.max(0, math.ceil(left))}` else ""
end

-- The server needs a moment to answer, and a double tap is one choice.
function Screen.mayChoose(chosenAt: number?, now: number): boolean
    return chosenAt == nil or now - chosenAt >= CHOICE_SECONDS
end

-- `every` is how many waves open one more attack.
function Screen.new(playerGui: Instance, options: { Option }, every: number, choose: (id: string) -> ()): Handle
    local GuiService = game:GetService("GuiService")
    local UserInputService = game:GetService("UserInputService")
    local PowerPicture = require(script.Parent.PowerPicture)
    local Theme = require(script.Parent.Slice0UITheme)
    local function ink(name: string): Color3
        return assert(Theme.color(name), name)
    end

    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "ASCENDPowerChoice", false, ORDER, false
    gui.Parent = playerGui
    -- Covers the HUD, so a tap beside the panel is no attack.
    local shade = Instance.new("TextButton")
    shade.Name, shade.Text, shade.AutoButtonColor, shade.Selectable = "Shade", "", false, false
    shade.BackgroundColor3, shade.BackgroundTransparency, shade.BorderSizePixel = ink("void"), 0.35, 0
    shade.Position, shade.Size = UDim2.fromScale(0, -0.2), UDim2.fromScale(1, 1.4)
    shade.Parent = gui
    local panel = Instance.new("Frame")
    panel.Name, panel.SelectionGroup = "Panel", true
    for _, way in { "SelectionBehaviorUp", "SelectionBehaviorDown", "SelectionBehaviorLeft", "SelectionBehaviorRight" } do
        (panel :: any)[way] = Enum.SelectionBehavior.Stop
    end
    panel.Parent = gui
    Theme.stylePanel(panel)

    local function put(item: GuiObject, rect: Rect)
        item.Position, item.Size = UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h)
    end
    local function label(parent: Instance, name: string, text: string, size: number, color: string, title: boolean): TextLabel
        local made = Instance.new("TextLabel")
        made.Name, made.Text, made.TextWrapped = name, text, true
        Theme.styleLabel(made, size, color, title)
        made.TextXAlignment = Enum.TextXAlignment.Left
        made.Parent = parent
        return made
    end
    local function button(name: string, accent: string?, onPress: () -> ()): TextButton
        local made = Instance.new("TextButton")
        made.Name, made.Text = name, ""
        Theme.styleButton(made, accent)
        made.Parent = panel
        made.Activated:Connect(function()
            onPress()
        end)
        return made
    end
    local function usesGamepad(): boolean
        return string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) ~= nil
    end

    -- The power of the last run is marked at the next one.
    local chosen = 1
    local chosenAt: number? = nil
    label(panel, "Title", Screen.copy.title, 26, "ivory", true)
    local title = panel:FindFirstChild("Title") :: TextLabel
    local timer = label(panel, "Timer", "", 15, "silver", false)
    timer.TextXAlignment = Enum.TextXAlignment.Right

    type Made = { frame: TextButton, icon: ImageLabel, name: TextLabel, line: TextLabel, list: TextLabel, mark: Frame }
    local cards: { Made } = {}
    local action: TextButton
    local function draw()
        for index, made in cards do
            local isChosen = index == chosen
            made.mark.Visible = isChosen
            made.frame.BackgroundColor3 = ink(if isChosen then "slate" else "locked")
            made.line.TextColor3, made.list.TextColor3 = ink(if isChosen then "ivory" else "silver"), ink(if isChosen then "ivory" else "silver")
        end
        action.Text = `Fight with {options[chosen].id}`
    end
    local function confirm()
        if gui.Enabled and Screen.mayChoose(chosenAt, os.clock()) then
            chosenAt = os.clock()
            choose(options[chosen].id)
        end
    end
    action = button("Action", "ember", confirm)
    action.TextSize = 20
    Theme.bindHoverPress(action, "emberHot", "ember")
    local function pick(index: number)
        -- The time can run out while a button is down.
        if not gui.Enabled then
            return
        end
        chosen = index
        draw()
        if usesGamepad() then
            GuiService.SelectedObject = action
        end
    end
    for index, option in options do
        local frame = button(option.id, nil, function()
            pick(index)
        end)
        frame.ClipsDescendants = true
        local picture = PowerPicture.new(frame, nil)
        picture.show(option.icon)
        local mark = Instance.new("Frame")
        mark.Name, mark.BorderSizePixel, mark.BackgroundColor3 = "Mark", 0, option.color
        mark.AnchorPoint, mark.Position, mark.Size = Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.new(1, 0, 0, 4)
        mark.Parent = frame
        local name = label(frame, "Name", option.id, 26, "ivory", true)
        name.TextColor3 = option.color
        local list = label(frame, "Attacks", Screen.listText(option.attacks, every), 15, "silver", false)
        list.RichText, list.TextWrapped = true, false
        list.TextYAlignment, list.TextTruncate = Enum.TextYAlignment.Top, Enum.TextTruncate.AtEnd
        local line = label(frame, "Line", option.line, 15, "silver", false)
        line.TextYAlignment = Enum.TextYAlignment.Top
        cards[index] = { frame = frame, icon = picture.image, name = name, line = line, list = list, mark = mark }
    end

    local function place()
        local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
        if width <= 1 or height <= 1 then
            return
        end
        local layout = Screen.measure(width, height)
        put(panel, layout.panel)
        put(title, layout.title)
        put(timer, layout.timer)
        put(action, layout.action)
        for index, made in cards do
            local at = layout.cards[index]
            put(made.frame, at.frame)
            put(made.icon, at.icon)
            put(made.name, at.name)
            put(made.list, at.list)
            made.line.Visible = at.line ~= nil
            if at.line then
                put(made.line, at.line)
            end
            Theme.resizeLabel(made.name, if at.text < 15 then 18 elseif at.text < 16 then 22 else 28, true)
            Theme.resizeLabel(made.line, at.text, false)
            Theme.resizeLabel(made.list, at.text, false)
        end
        Theme.resizeLabel(title, if layout.panel.w < 400 then 18 else 26, true)
        Theme.resizeLabel(timer, if layout.panel.w < 400 then 12 else 15, false)
    end
    place()
    draw()
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

    UserInputService.LastInputTypeChanged:Connect(function()
        if not gui.Enabled then
            return
        end
        local selected = GuiService.SelectedObject
        local inside = selected and selected:IsDescendantOf(gui)
        if usesGamepad() then
            if not inside then GuiService.SelectedObject = cards[chosen].frame end
        elseif inside then
            GuiService.SelectedObject = nil
        end
    end)
    local KEYS = { [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3 }
    UserInputService.InputBegan:Connect(function(input, processed)
        if not gui.Enabled or processed then
            return
        end
        local index = KEYS[input.KeyCode]
        if index and options[index] then
            pick(index)
        elseif input.KeyCode == Enum.KeyCode.Return then
            confirm()
        end
    end)

    return {
        show = function(left)
            timer.Text = Screen.timerText(left)
            if gui.Enabled then
                return
            end
            chosenAt = nil
            place()
            draw()
            gui.Enabled = true
            if usesGamepad() then
                GuiService.SelectedObject = cards[chosen].frame
            end
        end,
        hide = function()
            if not gui.Enabled then
                return
            end
            local selected = GuiService.SelectedObject
            if selected and selected:IsDescendantOf(gui) then
                GuiService.SelectedObject = nil
            end
            gui.Enabled = false
        end,
        isOpen = function()
            return gui.Enabled
        end,
    }
end

return table.freeze(Screen)
