--!strict
-- The lobby's screen: where to go, how many go together, and one button. While a team gathers, who it still waits for.
-- TeamController holds the state. The pictures are Gemini's; without them a place is a plain field of its own color.
local Screen = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type World = "Tower" | "Limitless"
export type Mode = { id: string, world: World, name: string, line: string, size: number, isOpen: boolean, gate: number? }
export type Place = { frame: Rect, picture: Rect, name: Rect, line: Rect }
export type Layout = {
    panel: Rect, title: Rect, store: Rect, close: Rect, worlds: { Place },
    -- To pick, or in the same room while waiting.
    players: Rect, sizes: { Rect }, action: Rect, wait: Rect, cancel: Rect,
}
-- `text` says more than how many they are.
export type Waiting = { mode: string, count: number, size: number, text: string? }
export type Handle = {
    -- With the ID of a mode it opens on that one.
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

Screen.copy = table.freeze({ title = "Play", store = "Shop & VIP", players = "Players", cancel = "Stop waiting", soon = "Coming soon" })
local WORLDS: { { world: World, name: string, color: string } } = {
    { world = "Tower", name = "Campaign", color = "violetDeep" }, { world = "Limitless", name = "Limitless", color = "crimsonDeep" },
}
local MOST = 4

function Screen.worldName(world: World): string
    for _, entry in WORLDS do
        if entry.world == world then
            return entry.name
        end
    end
    return world
end

local EDGE, PAD, GAP = 8, 16, 8
local HEAD, ROW = 44, 48
local ORDER = 40
-- As long as the server counts its requests.
local CHOICE_SECONDS = 1

local function placeIn(frame: Rect): Place
    local w, h = frame.w, frame.h
    if h < 210 then
        -- The picture on the left.
        local side = math.min(h, w * 0.46)
        local x = side + 12
        return {
            frame = frame, picture = { x = 0, y = 0, w = side, h = h },
            name = { x = x, y = h / 2 - 42, w = w - x - 6, h = 34 }, line = { x = x, y = h / 2 - 6, w = w - x - 6, h = 52 },
        }
    end
    return {
        frame = frame, picture = { x = 0, y = 0, w = w, h = h - 76 },
        name = { x = 16, y = h - 72, w = w - 32, h = 38 }, line = { x = 16, y = h - 34, w = w - 32, h = 22 },
    }
end

function Screen.measure(width: number, height: number): Layout
    local isTall = height > width or width < 560
    local w = math.min(width - EDGE * 2, if isTall then 560 else 1000)
    local h = math.min(height - EDGE * 2, if isTall then 760 else 600)
    local pad = if h < 340 then 8 else PAD
    local inner = w - pad * 2
    local worlds: { Place } = {}
    local sizes: { Rect } = {}
    local top = pad + HEAD + GAP
    local lastY = h - pad - ROW
    local storeW = math.min(140, inner * 0.36)
    local function sizesFrom(x: number, y: number, room: number)
        local each = (room - 4 * (MOST - 1)) / MOST
        for index = 1, MOST do
            sizes[index] = { x = x + (each + 4) * (index - 1), y = y, w = each, h = ROW }
        end
    end
    local players: Rect, action: Rect, wait: Rect, cancel: Rect
    if isTall then
        local sizesY = lastY - GAP - ROW
        local each = (sizesY - GAP * 2 - top) / 2
        for index = 1, 2 do
            worlds[index] = placeIn({ x = pad, y = top + (each + GAP) * (index - 1), w = inner, h = each })
        end
        players = { x = pad, y = sizesY, w = 72, h = ROW }
        sizesFrom(pad + 72 + GAP, sizesY, inner - 72 - GAP)
        action = { x = pad, y = lastY, w = inner, h = ROW }
        wait = { x = pad, y = sizesY, w = inner, h = ROW }
        cancel = action
    else
        local each = (inner - GAP) / 2
        for index = 1, 2 do
            worlds[index] = placeIn({ x = pad + (each + GAP) * (index - 1), y = top, w = each, h = lastY - GAP - top })
        end
        -- The sizes stand below the first place, the button below the second.
        players = { x = pad, y = lastY, w = 72, h = ROW }
        sizesFrom(pad + 72 + GAP, lastY, math.min(each - 72 - GAP, 300))
        action = { x = pad + each + GAP, y = lastY, w = each, h = ROW }
        wait = { x = pad, y = lastY, w = each, h = ROW }
        cancel = action
    end
    return {
        panel = { x = (width - w) / 2, y = (height - h) / 2, w = w, h = h },
        title = { x = pad, y = pad, w = inner - storeW - HEAD - GAP * 2, h = HEAD },
        store = { x = w - pad - HEAD - GAP - storeW, y = pad, w = storeW, h = HEAD },
        close = { x = w - pad - HEAD, y = pad, w = HEAD, h = HEAD },
        worlds = worlds, players = players, sizes = sizes, action = action, wait = wait, cancel = cancel,
    }
end

function Screen.find(modes: { Mode }, world: World, size: number): Mode?
    for _, mode in modes do
        if mode.world == world and mode.size == size then
            return mode
        end
    end
    return nil
end

-- Which of Modes.pictures shows a mode. In the tower the party is counted in swords.
function Screen.pictureOf(mode: Mode): string
    return if mode.world == "Limitless" then "Limitless" else mode.id
end

function Screen.actionText(mode: Mode): string
    if not mode.isOpen then
        return Screen.copy.soon
    elseif mode.size == 1 then
        return if mode.world == "Tower" then "Climb" else "Fight"
    end
    return if mode.size == 2 then "Find 1 player" else `Find {mode.size - 1} players`
end

function Screen.waitText(waiting: Waiting): string
    return waiting.text or `{waiting.mode}: {waiting.count} of {waiting.size} are here`
end

-- The server needs a moment to answer, and a double tap is one choice.
function Screen.mayChoose(chosenAt: number?, now: number): boolean
    return chosenAt == nil or now - chosenAt >= CHOICE_SECONDS
end

function Screen.new(playerGui: Instance, modes: { Mode }, pictures: { [string]: number }, actions: Actions): Handle
    local GuiService = game:GetService("GuiService")
    local UserInputService = game:GetService("UserInputService")
    local Theme = require(script.Parent.Slice0UITheme)
    local function ink(name: string): Color3
        return assert(Theme.color(name), name)
    end

    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "ASCENDModes", false, ORDER, false
    gui.Parent = playerGui
    -- Covers the HUD, so a tap beside the panel does nothing.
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
    local function button(name: string, text: string, accent: string?, onPress: () -> ()): TextButton
        local made = Instance.new("TextButton")
        made.Name, made.Text = name, text
        Theme.styleButton(made, accent)
        made.Parent = panel
        made.Activated:Connect(function()
            onPress()
        end)
        return made
    end

    local world: World, size = "Tower", 1
    local waitingNow: Waiting? = nil
    local chosenAt: number? = nil
    local draw: () -> ()
    local hide: () -> ()

    local title = label(panel, "Title", Screen.copy.title, 28, "ivory", true)
    local store = button("Store", Screen.copy.store, nil, actions.store)
    store.Visible = false
    local close = button("Close", "×", nil, function()
        hide()
    end)
    close.TextSize = 26

    type Made = { frame: TextButton, picture: ImageLabel, name: TextLabel, line: TextLabel, mark: Frame, world: World, shows: string }
    local places: { Made } = {}
    for index, entry in WORLDS do
        local frame = button(entry.world, "", nil, function()
            if not waitingNow then
                world = entry.world
                draw()
            end
        end)
        frame.ClipsDescendants = true
        local picture = Instance.new("ImageLabel")
        picture.Name, picture.BorderSizePixel, picture.ScaleType = "Picture", 0, Enum.ScaleType.Crop
        picture.BackgroundColor3 = ink(entry.color)
        picture.Parent = frame
        Theme.applyCorner(picture, 3)
        local mark = Instance.new("Frame")
        mark.Name, mark.BorderSizePixel, mark.BackgroundColor3 = "Mark", 0, ink("ember")
        mark.AnchorPoint, mark.Position, mark.Size = Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.new(1, 0, 0, 4)
        mark.Parent = frame
        places[index] = {
            frame = frame, picture = picture, mark = mark, world = entry.world, shows = "",
            name = label(frame, "Name", entry.name, 28, "ivory", true), line = label(frame, "Line", "", 14, "silver", false),
        }
    end
    local players = label(panel, "Players", Screen.copy.players, 15, "silver", false)
    local sizes: { TextButton } = {}
    for index = 1, MOST do
        sizes[index] = button(`Size{index}`, tostring(index), nil, function()
            size = index
            draw()
        end)
        sizes[index].TextSize = 20
    end
    local action = button("Action", "", "ember", function()
        local mode = Screen.find(modes, world, size)
        if mode and mode.isOpen and not waitingNow and Screen.mayChoose(chosenAt, os.clock()) then
            chosenAt = os.clock()
            actions.choose(mode.id)
        end
    end)
    action.TextSize = 20
    Theme.bindHoverPress(action, "emberHot", "ember")
    local wait = label(panel, "Wait", "", 17, "ivory", false)
    local cancel = button("Cancel", Screen.copy.cancel, nil, actions.cancel)

    function draw()
        local isWaiting = waitingNow ~= nil
        for _, made in places do
            local mode = Screen.find(modes, made.world, size)
            local isChosen = made.world == world
            made.mark.Visible = isChosen
            made.frame.BackgroundColor3 = ink(if isChosen then "slate" else "locked")
            made.name.TextColor3, made.line.TextColor3 = ink(if isChosen then "ivory" else "muted"), ink(if isChosen then "silver" else "muted")
            made.picture.ImageTransparency = if isChosen then 0 else 0.6
            made.picture.BackgroundTransparency = if isChosen then 0 else 0.5
            if mode then
                made.line.Text = mode.line
                local shows = Screen.pictureOf(mode)
                if made.shows ~= shows then
                    made.shows = shows
                    local id = pictures[shows] or 0
                    made.picture.Image = if id > 0 then `rbxassetid://{id}` else ""
                end
            end
        end
        for index, made in sizes do
            made.Visible = not isWaiting
            made.BackgroundColor3 = ink(if index == size then "ivory" else "slate")
            made.TextColor3 = ink(if index == size then "obsidian" else "ivory")
        end
        local chosen = Screen.find(modes, world, size)
        if chosen then
            action.Text = Screen.actionText(chosen)
        end
        players.Visible, action.Visible = not isWaiting, not isWaiting
        wait.Visible, cancel.Visible = isWaiting, isWaiting
    end

    local function place()
        local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
        if width <= 1 or height <= 1 then
            return
        end
        local layout = Screen.measure(width, height)
        put(panel, layout.panel)
        put(title, layout.title)
        put(store, layout.store)
        put(close, layout.close)
        for index, made in places do
            local at = layout.worlds[index]
            put(made.frame, at.frame)
            put(made.picture, at.picture)
            put(made.name, at.name)
            put(made.line, at.line)
            made.line.TextYAlignment = if at.line.h > 30 then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
            Theme.resizeLabel(made.name, if at.name.w < 170 then 20 else 28, true)
        end
        put(players, layout.players)
        for index, rect in layout.sizes do
            put(sizes[index], rect)
        end
        put(action, layout.action)
        put(wait, layout.wait)
        put(cancel, layout.cancel)
    end
    place()
    draw()
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

    local function usesGamepad(): boolean
        return string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) ~= nil
    end
    UserInputService.LastInputTypeChanged:Connect(function()
        if not gui.Enabled then return end
        local selected = GuiService.SelectedObject
        local inside = selected and selected:IsDescendantOf(gui)
        if usesGamepad() then
            if not inside then GuiService.SelectedObject = if waitingNow then cancel else action end
        elseif inside then
            GuiService.SelectedObject = nil
        end
    end)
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
            for _, mode in modes do
                if mode.id == chosen and not waitingNow then
                    world, size = mode.world, mode.size
                end
            end
            place()
            draw()
            gui.Enabled = true
            if usesGamepad() then
                GuiService.SelectedObject = if waitingNow then cancel else action
            end
        end,
        close = hide,
        isOpen = function()
            return gui.Enabled
        end,
        setWaiting = function(waiting)
            local isNew = (waitingNow ~= nil) ~= (waiting ~= nil)
            waitingNow = waiting
            if waiting then
                wait.Text = Screen.waitText(waiting)
            end
            if not isNew then
                return
            end
            chosenAt = nil
            draw()
            if gui.Enabled and usesGamepad() then
                GuiService.SelectedObject = if waiting then cancel else action
            end
        end,
        setStore = function(isThere)
            if not isThere and GuiService.SelectedObject == store then
                GuiService.SelectedObject = if waitingNow then cancel else action
            end
            store.Visible = isThere
        end,
    }
end

return table.freeze(Screen)
