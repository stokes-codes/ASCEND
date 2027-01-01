--!strict
-- The Robux shop's screen: one card per item, with its colors, its price and one button. Controllers/Store holds the state.
-- The pictures are Gemini's. Without one a card asks for the item's model (`preview`). Until something is there, it shows what
-- kind of thing the item is, on a dark shade of its colors.
local Panel = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Card = { frame: Rect, picture: Rect, name: Rect, line: Rect, button: Rect }
export type Layout = { panel: Rect, header: Rect, title: Rect, crates: Rect, close: Rect, note: Rect, list: Rect, cards: { Card }, canvas: number }
export type Item = { id: string, name: string, line: string, kinds: string, main: Color3, core: Color3, picture: number }
-- Image IDs, 0 for none yet.
export type Art = { header: number, vipRibbon: number }
export type State = { isOwned: boolean, isWorn: boolean, isFree: boolean, price: number?, isBusy: boolean,
    -- A look that is not for sale: the floor that gives it.
    floor: number?,
    -- A sword or an armor: another one takes its place, it is not taken off.
    isGear: boolean?,
}
export type Handle = {
    open: () -> (),
    close: () -> (),
    isOpen: () -> boolean,
    -- This server has crates.
    setCrates: (isThere: boolean) -> (),
    -- By item ID. An item without a state is not for sale and has no card.
    render: (states: { [string]: State }) -> (),
}

Panel.copy = table.freeze({ title = "Shop & VIP", note = "One sword and one armor make you stronger. The rest is looks.", busy = "One moment...", crates = "Crates" })

local EDGE, PAD, GAP = 8, 14, 10
local HEAD, NOTE = 44, 20
local CRATES = 108
-- Lying: the picture on the left. Standing: a large picture on top, where there is room for three in a row.
local LYING_HEIGHT, LYING_WIDTH = 118, 300
local STANDING_WIDTH, STANDING_TEXT, STANDING_ROOM = 200, 130, 440
-- More of the painted strip shows above the title of a large shop.
local STRIP = 36
local BAR = 10
local ORDER = 41
local RIM = 2

function Panel.imageOf(id: number): string
    return if id > 0 then `rbxassetid://{id}` else ""
end

function Panel.measure(width: number, height: number, count: number): Layout
    local w, h = math.min(width - EDGE * 2, 940), math.min(height - EDGE * 2, 780)
    local pad = if h < 340 then 8 else PAD
    local listW = w - pad * 2
    -- Room for the frame of a controller's selection, which the list would cut off.
    local inner = listW - BAR - RIM * 2
    local standing = math.floor((inner + GAP) / (STANDING_WIDTH + GAP))
    local stands = standing >= 3 and h >= STANDING_ROOM
    local top = if stands then pad + STRIP else pad
    local listY = top + HEAD + NOTE + 6
    local columns = if stands then math.min(standing, 4) else math.clamp(math.floor((inner + GAP) / (LYING_WIDTH + GAP)), 1, 3)
    local cardW = math.floor((inner - GAP * (columns - 1)) / columns)
    local side = if stands then cardW else LYING_HEIGHT
    local cardH = if stands then side + STANDING_TEXT else LYING_HEIGHT
    local cards: { Card } = {}
    for index = 1, count do
        local column, row = (index - 1) % columns, (index - 1) // columns
        local x, y = if stands then 12 else side + 12, if stands then side + 10 else 6
        local textW = cardW - x - (if stands then 12 else 8)
        cards[index] = {
            frame = { x = RIM + (cardW + GAP) * column, y = RIM + (cardH + GAP) * row, w = cardW, h = cardH },
            picture = { x = 0, y = 0, w = side, h = side },
            name = { x = x, y = y, w = textW, h = 24 },
            line = { x = x, y = y + 24, w = textW, h = 34 },
            button = { x = x, y = cardH - 44 - 7, w = textW, h = 44 },
        }
    end
    return {
        panel = { x = (width - w) / 2, y = (height - h) / 2, w = w, h = h },
        header = { x = 0, y = 0, w = w, h = listY - 6 },
        title = { x = pad, y = top, w = w - pad * 2 - HEAD - CRATES - GAP * 2, h = HEAD },
        crates = { x = w - pad - HEAD - GAP - CRATES, y = pad, w = CRATES, h = HEAD },
        close = { x = w - pad - HEAD, y = pad, w = HEAD, h = HEAD },
        note = { x = pad, y = top + HEAD, w = w - pad * 2, h = NOTE },
        list = { x = pad, y = listY, w = listW, h = h - pad - listY },
        cards = cards,
        canvas = math.ceil(count / columns) * (cardH + GAP) - GAP + RIM * 2,
    }
end

-- In sight, or one card below it.
function Panel.isNear(frame: Rect, scroll: number, height: number): boolean
    return frame.y + frame.h >= scroll and frame.y <= scroll + height + frame.h
end

function Panel.buttonText(state: State): string
    if state.isBusy then
        return Panel.copy.busy
    elseif state.isOwned then
        return if not state.isWorn then "Wear" elseif state.isGear then "Wearing" else "Take off"
    elseif state.floor then
        return `Clear Floor {state.floor}`
    elseif state.isFree then
        return "Try it free"
    end
    return if state.price then `{state.price} Robux` else "Buy"
end

function Panel.new(playerGui: Instance, items: { Item }, art: Art, onPress: (id: string) -> (),
    -- Puts the item's model on its card. Yields, and says whether it is there.
    preview: ((id: string, parent: GuiObject) -> boolean)?,
    onCrates: (() -> ())?
): Handle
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
    Theme.styleMistPanel(panel)

    local function put(item: GuiObject, rect: Rect)
        item.Position, item.Size = UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h)
    end
    local function image(parent: Instance, name: string, id: number, corner: number): ImageLabel
        local made = Instance.new("ImageLabel")
        made.Name, made.Image, made.Visible = name, Panel.imageOf(id), id > 0
        made.BackgroundTransparency, made.BorderSizePixel, made.ScaleType = 1, 0, Enum.ScaleType.Crop
        made.Size = UDim2.fromScale(1, 1)
        if corner > 0 then
            Theme.applyCorner(made, corner)
        end
        made.Parent = parent
        return made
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
    -- First, so everything else is drawn over it.
    local header = image(panel, "Header", art.header, Theme.panelCornerRadius())
    local fade = Instance.new("UIGradient")
    fade.Rotation, fade.Transparency = 90, NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.15), NumberSequenceKeypoint.new(1, 1),
    })
    fade.Parent = header
    local title = label(panel, "Title", Panel.copy.title, 24, "ivory", true)
    local note = label(panel, "Note", Panel.copy.note, 13, "silver", false)
    local close = button(panel, "Close", "×", nil, function()
        hide()
    end)
    close.TextSize = 26
    local toCrates = button(panel, "Crates", Panel.copy.crates, "ember", function()
        if onCrates then
            onCrates()
        end
    end)
    toCrates.Visible = false
    local list = Instance.new("ScrollingFrame")
    list.Name, list.BackgroundTransparency, list.BorderSizePixel, list.ScrollBarThickness = "List", 1, 0, 5
    list.ScrollBarImageColor3 = assert(Theme.color("lifted"), "lifted")
    list.ScrollingDirection = Enum.ScrollingDirection.Y
    list.Parent = panel

    local dark = assert(Theme.color("void"), "void")
    type Made = { frame: Frame, picture: Frame, kinds: TextLabel, name: TextLabel, line: TextLabel, button: TextButton }
    local cards: { [string]: Made } = {}
    local shown: { string } = {}
    -- Items that asked for their model, or need none.
    local asked: { [string]: boolean } = {}
    for _, item in items do
        local frame = Instance.new("Frame")
        frame.Name, frame.BorderSizePixel, frame.Visible = item.id, 0, false
        frame.BackgroundColor3, frame.BackgroundTransparency = assert(Theme.color("charcoal"), "charcoal"), 0
        frame.Parent = list
        Theme.applyCorner(frame, 4)
        local picture = Instance.new("Frame")
        picture.Name, picture.BorderSizePixel, picture.BackgroundColor3 = "Picture", 0, Color3.new(1, 1, 1)
        picture.Parent = frame
        Theme.applyCorner(picture, 4)
        local shades = Instance.new("UIGradient")
        shades.Color, shades.Rotation = ColorSequence.new(dark:Lerp(item.main, 0.45), dark:Lerp(item.core, 0.12)), 90
        shades.Parent = picture
        local kinds = label(picture, "Kinds", item.kinds, 13, "ivory", true)
        kinds.TextXAlignment = Enum.TextXAlignment.Center
        kinds.Size = UDim2.fromScale(1, 1)
        Theme.liftLabel(kinds)
        asked[item.id] = image(picture, "Preview", item.picture, 4).Visible
        if item.id == "Vip" then
            local ribbon = image(picture, "Ribbon", art.vipRibbon, 0)
            ribbon.AnchorPoint, ribbon.Position, ribbon.Size = Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.4, 0.4)
        end
        cards[item.id] = {
            frame = frame, picture = picture, kinds = kinds,
            name = label(frame, "Name", item.name, 18, if item.id == "Vip" then "gold" else "ivory", true), line = label(frame, "Line", item.line, 13, "silver", false),
            button = button(frame, "Act", "", if item.id == "Vip" then "ember" else "lilac", function()
                onPress(item.id)
            end),
        }
    end

    local function drawNear()
        local draw = preview
        if not gui.Enabled or not draw then
            return
        end
        for _, id in shown do
            local made = cards[id]
            local frame = made.frame
            if not asked[id] and Panel.isNear({ x = 0, y = frame.Position.Y.Offset, w = 0, h = frame.Size.Y.Offset }, list.CanvasPosition.Y, list.Size.Y.Offset) then
                asked[id] = true
                task.spawn(function()
                    if draw(id, made.picture) then
                        made.kinds.Visible = false
                    end
                end)
            end
        end
    end
    list:GetPropertyChangedSignal("CanvasPosition"):Connect(drawNear)

    local function place()
        local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
        if width <= 1 or height <= 1 then
            return
        end
        local layout = Panel.measure(width, height, #shown)
        put(panel, layout.panel)
        put(header, layout.header)
        put(title, layout.title)
        put(close, layout.close)
        put(toCrates, layout.crates)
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
        drawNear()
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

    local function focus()
        if not gui.Enabled then return end
        local selected = GuiService.SelectedObject
        if not string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) then
            if selected and selected:IsDescendantOf(gui) then GuiService.SelectedObject = nil end
            return
        end
        if selected == close or (selected == toCrates and toCrates.Visible) then return end
        local first: TextButton? = nil
        for _, id in shown do
            local button = cards[id].button
            if button.Active then
                if button == selected then return end
                first = first or button
            end
        end
        GuiService.SelectedObject = first or close
    end
    UserInputService.LastInputTypeChanged:Connect(focus)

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
            drawNear()
            focus()
        end,
        close = hide,
        isOpen = function()
            return gui.Enabled
        end,
        setCrates = function(isThere)
            toCrates.Visible = isThere
        end,
        render = function(states)
            table.clear(shown)
            for _, item in items do
                local state, made = states[item.id], cards[item.id]
                made.frame.Visible = state ~= nil
                if state then
                    table.insert(shown, item.id)
                    made.button.Text = Panel.buttonText(state)
                    made.button.Active = not state.isBusy and (state.isOwned or not state.floor) and not (state.isGear and state.isWorn)
                    made.button.Selectable = made.button.Active
                end
            end
            place()
            focus()
        end,
    }
end

return table.freeze(Panel)
