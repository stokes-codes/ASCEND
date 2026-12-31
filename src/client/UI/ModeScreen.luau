--!strict
-- The lobby's screen: one card for every way to play, the way to the shop, and who a team still waits for.
-- TeamController holds the state. The pictures are Gemini's to make; until then a card shows a number.
local Screen = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Mode = { id: string, name: string, line: string, size: number, isOpen: boolean, gate: number }
export type Card = { frame: Rect, picture: Rect, name: Rect, line: Rect?, action: Rect }
-- `isShared`: the shop's button and the waiting line fit side by side. If not, the button makes way while a team waits.
export type Layout = { panel: Rect, title: Rect, close: Rect, cards: { Card }, store: Rect, wait: Rect, isShared: boolean }
export type Waiting = { mode: string, count: number, size: number }
export type Handle = {
    -- `chosen` is the card that a controller starts on.
    open: (chosen: string?) -> (),
    close: () -> (),
    isOpen: () -> boolean,
    setWaiting: (waiting: Waiting?) -> (),
    setStore: (isThere: boolean) -> (),
}
export type Actions = {
    choose: (mode: string) -> (),
    cancel: () -> (),
    store: () -> (),
}

Screen.copy = table.freeze({ title = "Choose how to play", store = "Shop & VIP", cancel = "Stop waiting", soon = "Coming soon" })
local GLYPHS: { [string]: string } = { Solo = "I", Duo = "II", Trio = "III", Squad = "IV", Limitless = "∞" }

local EDGE, PAD, GAP = 8, 14, 8
local HEAD, FOOT = 44, 48
local ORDER = 40
-- As long as the server counts its requests.
local CHOICE_SECONDS = 1
-- What the button to stop waiting takes from its line, and the least that is left for the words.
Screen.CANCEL = 124
local WORDS = 150

function Screen.measure(width: number, height: number, count: number): Layout
    local isTall = height > width or width < 560
    local w = math.min(width - EDGE * 2, if isTall then 520 else 1000)
    local h = math.min(height - EDGE * 2, if isTall then 640 else 430)
    local pad = if h < 340 then 8 else PAD
    local top, bottom = pad + HEAD + 6, h - pad - FOOT - 8
    local cards: { Card } = {}
    if isTall then
        local cardH = (bottom - top - GAP * (count - 1)) / count
        local cardW = w - pad * 2
        local picture = math.min(cardH - 8, 72)
        local actionW = if cardW < 340 then 88 else 128
        for index = 1, count do
            local x = picture + 14
            local textW = cardW - x - actionW - 8
            local hasLine = cardH >= 66
            cards[index] = {
                frame = { x = pad, y = top + (cardH + GAP) * (index - 1), w = cardW, h = cardH },
                picture = { x = 4, y = (cardH - picture) / 2, w = picture, h = picture },
                name = if hasLine then { x = x, y = 5, w = textW, h = 22 } else { x = x, y = (cardH - 22) / 2, w = textW, h = 22 },
                line = if hasLine then { x = x, y = 27, w = textW, h = cardH - 31 } else nil,
                action = { x = cardW - actionW - 6, y = (cardH - 32) / 2, w = actionW, h = 32 },
            }
        end
    else
        local cardW, cardH = (w - pad * 2 - GAP * (count - 1)) / count, bottom - top
        local lineH = if cardW < 130 then 44 else 34
        local hasLine = cardH >= 170
        local below = 6 + 22 + (if hasLine then lineH + 2 else 0) + 4 + 24 + 6
        local picture = math.min(cardW - 16, cardH - below - 6)
        for index = 1, count do
            local y = 6 + picture + 6
            cards[index] = {
                frame = { x = pad + (cardW + GAP) * (index - 1), y = top, w = cardW, h = cardH },
                picture = { x = (cardW - picture) / 2, y = 6, w = picture, h = picture },
                name = { x = 4, y = y, w = cardW - 8, h = 22 },
                line = if hasLine then { x = 4, y = y + 24, w = cardW - 8, h = lineH } else nil,
                action = { x = 4, y = cardH - 30, w = cardW - 8, h = 24 },
            }
        end
    end
    local storeW = math.min(170, (w - pad * 2 - GAP) * 0.42)
    local isShared = w - pad * 2 - storeW - GAP - Screen.CANCEL >= WORDS
    local waitX = if isShared then pad + storeW + GAP else pad
    return {
        panel = { x = (width - w) / 2, y = (height - h) / 2, w = w, h = h },
        title = { x = pad, y = pad, w = w - pad * 2 - HEAD - GAP, h = HEAD },
        close = { x = w - pad - HEAD, y = pad, w = HEAD, h = HEAD },
        cards = cards,
        store = { x = pad, y = h - pad - FOOT, w = storeW, h = FOOT },
        wait = { x = waitX, y = h - pad - FOOT, w = w - pad - waitX, h = FOOT },
        isShared = isShared,
    }
end

function Screen.actionText(mode: Mode): string
    if not mode.isOpen then
        return Screen.copy.soon
    elseif mode.size == 1 then
        return if mode.id == "Solo" then "Climb" else "Fight"
    end
    return if mode.size == 2 then "Find 1 player" else `Find {mode.size - 1} players`
end

function Screen.waitText(waiting: Waiting): string
    return `{waiting.mode}: {waiting.count} of {waiting.size} are here`
end

-- Whether the cards have to be drawn again: waiting began, ended, or is for another mode now.
function Screen.isOther(before: Waiting?, after: Waiting?): boolean
    return (if before then before.mode else nil) ~= (if after then after.mode else nil)
end

-- The server needs a moment to answer, and a double tap is one choice.
function Screen.mayChoose(chosenAt: number?, now: number): boolean
    return chosenAt == nil or now - chosenAt >= CHOICE_SECONDS
end

function Screen.new(playerGui: Instance, modes: { Mode }, actions: Actions): Handle
    local GuiService = game:GetService("GuiService")
    local UserInputService = game:GetService("UserInputService")
    local Theme = require(script.Parent.Slice0UITheme)

    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "ASCENDModes", false, ORDER, false
    gui.Parent = playerGui
    -- Covers the HUD, so a tap beside a card does nothing.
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
        made.Parent = parent
        return made
    end
    local function button(parent: Instance, name: string, text: string, accent: string?, onPress: () -> ()): TextButton
        local made = Instance.new("TextButton")
        made.Name, made.Text = name, text
        Theme.styleButton(made, accent)
        made.TextWrapped = true
        made.Parent = parent
        made.Activated:Connect(function()
            onPress()
        end)
        return made
    end

    local title = label(panel, "Title", Screen.copy.title, 24, "ivory", true)
    title.TextXAlignment = Enum.TextXAlignment.Left
    local hide: () -> ()
    local close = button(panel, "Close", "×", nil, function()
        hide()
    end)
    close.TextSize = 26
    local waitingNow: Waiting? = nil
    local chosenAt: number? = nil

    type Made = { frame: TextButton, picture: Frame, glyph: TextLabel, name: TextLabel, line: TextLabel, action: TextLabel, mode: Mode }
    local cards: { [string]: Made } = {}
    for _, mode in modes do
        local frame = button(panel, mode.id, "", if mode.isOpen then nil else "locked", function()
            if mode.isOpen and not waitingNow and Screen.mayChoose(chosenAt, os.clock()) then
                chosenAt = os.clock()
                actions.choose(mode.id)
            end
        end)
        local picture = Instance.new("Frame")
        picture.Name, picture.BorderSizePixel = "Picture", 0
        picture.BackgroundColor3 = assert(Theme.color("recess"), "recess")
        picture.Parent = frame
        Theme.applyCorner(picture, 8)
        local glyph = label(picture, "Glyph", GLYPHS[mode.id] or "?", 34, if mode.isOpen then "gold" else "silver", true)
        glyph.Size = UDim2.fromScale(1, 1)
        cards[mode.id] = {
            frame = frame, picture = picture, glyph = glyph, mode = mode,
            name = label(frame, "Name", mode.name, 18, "ivory", true),
            line = label(frame, "Line", mode.line, 13, "silver", false),
            action = label(frame, "Action", Screen.actionText(mode), 14, if mode.isOpen then "gold" else "silver", false),
        }
    end
    local store = button(panel, "Store", Screen.copy.store, nil, actions.store)
    store.Visible = false
    local hasStore, isShared = false, true
    local function showStore()
        store.Visible = hasStore and (isShared or waitingNow == nil)
    end
    local wait = Instance.new("Frame")
    wait.Name, wait.BackgroundTransparency, wait.Visible = "Wait", 1, false
    wait.Parent = panel
    local waitText = label(wait, "Text", "", 15, "ivory", false)
    waitText.Size = UDim2.new(1, -Screen.CANCEL, 1, 0)
    local cancel = button(wait, "Cancel", Screen.copy.cancel, "violet", actions.cancel)
    cancel.AnchorPoint, cancel.Position, cancel.Size = Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.new(0, Screen.CANCEL - GAP, 1, 0)

    local function place()
        local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
        if width <= 1 or height <= 1 then
            return
        end
        local layout = Screen.measure(width, height, #modes)
        put(panel, layout.panel)
        put(title, layout.title)
        put(close, layout.close)
        put(store, layout.store)
        put(wait, layout.wait)
        isShared = layout.isShared
        showStore()
        for index, mode in modes do
            local made, at = cards[mode.id], layout.cards[index]
            put(made.frame, at.frame)
            put(made.picture, at.picture)
            put(made.name, at.name)
            put(made.action, at.action)
            made.glyph.TextSize = math.clamp(at.picture.h * 0.45, 16, 64)
            made.line.Visible = at.line ~= nil
            if at.line then
                put(made.line, at.line)
            end
        end
    end
    place()
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

    local function usesGamepad(): boolean
        return string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) ~= nil
    end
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
        open = function(chosen)
            place()
            gui.Enabled = true
            if usesGamepad() then
                local made = cards[chosen or "Solo"] or cards.Solo
                GuiService.SelectedObject = if waitingNow then cancel else (if made then made.frame else close)
            end
        end,
        close = hide,
        isOpen = function()
            return gui.Enabled
        end,
        setWaiting = function(waiting)
            local isNew = Screen.isOther(waitingNow, waiting)
            waitingNow = waiting
            showStore()
            wait.Visible = waiting ~= nil
            if waiting then
                waitText.Text = Screen.waitText(waiting)
            end
            if not isNew then
                return
            end
            chosenAt = nil
            for _, made in cards do
                local isDim = waiting ~= nil and waiting.mode ~= made.mode.id
                made.frame.BackgroundTransparency = if isDim then 0.6 else 0
                made.name.TextTransparency, made.line.TextTransparency = if isDim then 0.5 else 0, if isDim then 0.5 else 0
                made.action.TextTransparency, made.glyph.TextTransparency = if waiting then 0.5 else 0, if isDim then 0.6 else 0
            end
            if gui.Enabled and usesGamepad() then
                GuiService.SelectedObject = if waiting then cancel else close
            end
        end,
        setStore = function(isThere)
            hasStore = isThere
            showStore()
        end,
    }
end

return table.freeze(Screen)
