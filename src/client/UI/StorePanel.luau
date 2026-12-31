--!strict
-- The Robux shop's screen: one card per item, with its colors, its price and one button. Controllers/Store holds the state.
-- The pictures are Gemini's to make. Until then a card shows the two colors of the item and what kind of thing it is.
local Panel = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Card = { frame: Rect, picture: Rect, name: Rect, line: Rect, button: Rect }
export type Layout = { panel: Rect, title: Rect, close: Rect, note: Rect, list: Rect, cards: { Card }, canvas: number }
export type Item = { id: string, name: string, line: string, kinds: string, main: Color3, core: Color3 }
export type State = { isOwned: boolean, isWorn: boolean, isFree: boolean, price: number?, isBusy: boolean }
export type Handle = {
    open: () -> (),
    close: () -> (),
    isOpen: () -> boolean,
    -- By item ID. An item without a state is not for sale and has no card.
    render: (states: { [string]: State }) -> (),
}

Panel.copy = table.freeze({ title = "Shop & VIP", note = "Looks only. Nothing here makes you stronger.", busy = "One moment..." })

local EDGE, PAD, GAP = 8, 14, 10
local HEAD, NOTE = 44, 20
local CARD_HEIGHT, CARD_WIDTH = 118, 272
local BAR = 10
local ORDER = 41
local RIM = 2

function Panel.measure(width: number, height: number, count: number): Layout
    local w, h = math.min(width - EDGE * 2, 940), math.min(height - EDGE * 2, 620)
    local pad = if h < 340 then 8 else PAD
    local listY = pad + HEAD + NOTE + 6
    local listW = w - pad * 2
    -- The list cuts off what lies outside, and a card's border does.
    local inner = listW - BAR - RIM * 2
    local columns = math.clamp(math.floor((inner + GAP) / (CARD_WIDTH + GAP)), 1, 3)
    local cardW = (inner - GAP * (columns - 1)) / columns
    local cards: { Card } = {}
    for index = 1, count do
        local column, row = (index - 1) % columns, (index - 1) // columns
        local x, textW = 76, cardW - 76 - 8
        cards[index] = {
            frame = { x = RIM + (cardW + GAP) * column, y = RIM + (CARD_HEIGHT + GAP) * row, w = cardW, h = CARD_HEIGHT },
            picture = { x = 8, y = 8, w = 60, h = CARD_HEIGHT - 16 },
            name = { x = x, y = 6, w = textW, h = 22 },
            line = { x = x, y = 28, w = textW, h = 36 },
            button = { x = x, y = CARD_HEIGHT - 44 - 7, w = textW, h = 44 },
        }
    end
    return {
        panel = { x = (width - w) / 2, y = (height - h) / 2, w = w, h = h },
        title = { x = pad, y = pad, w = w - pad * 2 - HEAD - GAP, h = HEAD },
        close = { x = w - pad - HEAD, y = pad, w = HEAD, h = HEAD },
        note = { x = pad, y = pad + HEAD, w = w - pad * 2, h = NOTE },
        list = { x = pad, y = listY, w = listW, h = h - pad - listY },
        cards = cards,
        canvas = math.ceil(count / columns) * (CARD_HEIGHT + GAP) - GAP + RIM * 2,
    }
end

function Panel.buttonText(state: State): string
    if state.isBusy then
        return Panel.copy.busy
    elseif state.isOwned then
        return if state.isWorn then "Take off" else "Wear"
    elseif state.isFree then
        return "Try it free"
    end
    return if state.price then `{state.price} Robux` else "Buy"
end

function Panel.new(playerGui: Instance, items: { Item }, onPress: (id: string) -> ()): Handle
    local GuiService = game:GetService("GuiService")
    local UserInputService = game:GetService("UserInputService")
    local Theme = require(script.Parent.Slice0UITheme)

    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "ASCENDStore", false, ORDER, false
    gui.Parent = playerGui
    local shade = Instance.new("TextButton")
    shade.Name, shade.Text, shade.AutoButtonColor, shade.Selectable = "Shade", "", false, false
    shade.BackgroundColor3, shade.BackgroundTransparency, shade.BorderSizePixel = assert(Theme.color("void"), "void"), 0.35, 0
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
    local function button(parent: Instance, name: string, text: string, accent: string?, act: () -> ()): TextButton
        local made = Instance.new("TextButton")
        made.Name, made.Text = name, text
        Theme.styleButton(made, accent)
        made.Parent = parent
        made.Activated:Connect(function()
            act()
        end)
        return made
    end

    local hide: () -> ()
    local title = label(panel, "Title", Panel.copy.title, 24, "ivory", true)
    local note = label(panel, "Note", Panel.copy.note, 13, "silver", false)
    local close = button(panel, "Close", "×", nil, function()
        hide()
    end)
    close.TextSize = 26
    local list = Instance.new("ScrollingFrame")
    list.Name, list.BackgroundTransparency, list.BorderSizePixel, list.ScrollBarThickness = "List", 1, 0, 5
    list.ScrollBarImageColor3 = assert(Theme.color("lilac"), "lilac")
    list.ScrollingDirection = Enum.ScrollingDirection.Y
    list.Parent = panel

    type Made = { frame: Frame, picture: Frame, name: TextLabel, line: TextLabel, button: TextButton }
    local cards: { [string]: Made } = {}
    local shown: { string } = {}
    for _, item in items do
        local frame = Instance.new("Frame")
        frame.Name, frame.BorderSizePixel, frame.Visible = item.id, 0, false
        frame.BackgroundColor3, frame.BackgroundTransparency = assert(Theme.color("panelRaised"), "panelRaised"), 0.15
        frame.Parent = list
        Theme.applyCorner(frame, 10)
        Theme.applyStroke(frame, if item.id == "Vip" then "gold" else "violet", if item.id == "Vip" then 2 else 1)
        local picture = Instance.new("Frame")
        picture.Name, picture.BorderSizePixel, picture.BackgroundColor3 = "Picture", 0, Color3.new(1, 1, 1)
        picture.Parent = frame
        Theme.applyCorner(picture, 8)
        local shades = Instance.new("UIGradient")
        shades.Color, shades.Rotation = ColorSequence.new(item.core, item.main), 70
        shades.Parent = picture
        local kinds = label(picture, "Kinds", item.kinds, 13, "ivory", true)
        kinds.TextXAlignment = Enum.TextXAlignment.Center
        kinds.Size = UDim2.fromScale(1, 1)
        kinds.TextStrokeTransparency = 0.4
        cards[item.id] = {
            frame = frame, picture = picture,
            name = label(frame, "Name", item.name, 16, "ivory", true), line = label(frame, "Line", item.line, 13, "silver", false),
            button = button(frame, "Act", "", "violet", function()
                onPress(item.id)
            end),
        }
    end

    local function place()
        local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
        if width <= 1 or height <= 1 then
            return
        end
        local layout = Panel.measure(width, height, #shown)
        put(panel, layout.panel)
        put(title, layout.title)
        put(close, layout.close)
        put(note, layout.note)
        put(list, layout.list)
        list.CanvasSize = UDim2.fromOffset(0, layout.canvas)
        for index, id in shown do
            local made, at = cards[id], layout.cards[index]
            put(made.frame, at.frame)
            put(made.picture, at.picture)
            put(made.name, at.name)
            put(made.line, at.line)
            put(made.button, at.button)
        end
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

    function hide()
        local selected = GuiService.SelectedObject
        if selected and selected:IsDescendantOf(gui) then
            GuiService.SelectedObject = nil
        end
        gui.Enabled = false
    end
    UserInputService.InputBegan:Connect(function(input)
        if gui.Enabled and input.KeyCode == Enum.KeyCode.ButtonB then
            hide()
        end
    end)

    return {
        open = function()
            place()
            -- A controller starts on the first item, so the list has to show it.
            list.CanvasPosition = Vector2.zero
            gui.Enabled = true
            if string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) then
                GuiService.SelectedObject = if shown[1] then cards[shown[1]].button else close
            end
        end,
        close = hide,
        isOpen = function()
            return gui.Enabled
        end,
        render = function(states)
            table.clear(shown)
            for _, item in items do
                local state, made = states[item.id], cards[item.id]
                made.frame.Visible = state ~= nil
                if state then
                    table.insert(shown, item.id)
                    made.button.Text = Panel.buttonText(state)
                    made.button.Active = not state.isBusy
                end
            end
            place()
        end,
    }
end

return table.freeze(Panel)
