--!strict
-- A small panel with which an admin jumps to another floor. Controllers/Admin shows it to nobody else, and the server asks again.
local Panel = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Layout = { entry: Rect, panel: Rect, title: Rect, close: Rect, number: Rect, steps: { Rect }, go: Rect }
export type Handle = {
    -- The button, while a floor can be skipped. Hiding it closes the panel too.
    offer: (isOffered: boolean) -> (),
    open: (floor: number) -> (),
    close: () -> (),
    isOpen: () -> boolean,
}

local FIRST, LAST = 1, 100
local STEPS = { -10, -1, 1, 10 }
local PAD, GAP, BUTTON = 12, 8, 46
local ORDER = 40

function Panel.step(floor: number, step: number): number
    return math.clamp(floor + step, FIRST, LAST)
end

-- What somebody typed. Anything that is no number leaves the one from before.
function Panel.read(text: string, before: number): number
    local typed = tonumber(text)
    return if typed and typed == typed then math.clamp(math.floor(typed), FIRST, LAST) else before
end

function Panel.measure(width: number, height: number): Layout
    local w = math.min(width - GAP * 2, 340)
    local inner = w - PAD * 2
    local side = BUTTON + GAP
    local numberW = inner - side * 4
    local row = PAD + 44 + GAP
    local h = row + BUTTON + GAP + BUTTON + PAD
    local steps: { Rect } = {}
    for index = 1, 4 do
        -- Two on the left of the number, two on the right.
        steps[index] = { x = PAD + side * (index - 1) + (if index > 2 then numberW + GAP else 0), y = row, w = BUTTON, h = BUTTON }
    end
    return {
        -- At the left edge, above the middle: the floor, the boss and the attacks have the rest.
        entry = { x = GAP, y = math.floor(height * 0.32), w = 84, h = 40 },
        panel = { x = (width - w) / 2, y = (height - h) / 2, w = w, h = h },
        title = { x = PAD, y = PAD, w = inner - 44 - GAP, h = 44 },
        close = { x = w - PAD - 44, y = PAD, w = 44, h = 44 },
        number = { x = PAD + side * 2, y = row, w = numberW, h = BUTTON },
        steps = steps,
        go = { x = PAD, y = row + BUTTON + GAP, w = inner, h = BUTTON },
    }
end

function Panel.new(playerGui: Instance, onOpen: () -> (), onGo: (floor: number) -> ()): Handle
    local GuiService = game:GetService("GuiService")
    local UserInputService = game:GetService("UserInputService")
    local Theme = require(script.Parent.Slice0UITheme)
    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "ASCENDFloors", false, ORDER, false
    gui.Parent = playerGui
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
    local panel = Instance.new("Frame")
    panel.Name, panel.Visible, panel.Active, panel.SelectionGroup = "Panel", false, true, true
    panel.Parent = gui
    Theme.stylePanel(panel)
    Theme.styleMistPanel(panel)
    local title = Instance.new("TextLabel")
    title.Name, title.Text = "Title", "Skip to floor"
    Theme.styleLabel(title, 20, "ivory", true)
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = panel

    local floor = FIRST
    local number = Instance.new("TextBox")
    number.Name, number.ClearTextOnFocus, number.TextSize, number.Font = "Number", true, 24, Enum.Font.BuilderSansBold
    number.BackgroundColor3, number.BorderSizePixel = assert(Theme.color("void"), "void"), 0
    number.TextColor3 = assert(Theme.color("ivory"), "ivory")
    number.Parent = panel
    Theme.applyCorner(number, 3)
    local function set(to: number)
        floor = to
        number.Text = tostring(to)
    end
    number.FocusLost:Connect(function()
        set(Panel.read(number.Text, floor))
    end)

    local function close()
        local selected = GuiService.SelectedObject
        if selected and selected:IsDescendantOf(panel) then
            GuiService.SelectedObject = nil
        end
        panel.Visible = false
    end
    local entry = button(gui, "Entry", "Floors", nil, onOpen)
    local shut = button(panel, "Close", "×", nil, close)
    shut.TextSize = 26
    local go = button(panel, "Go", "Go", "ember", function()
        set(Panel.read(number.Text, floor))
        close()
        onGo(floor)
    end)
    -- Frees the mouse while the panel is open.
    go.Modal = true
    local steps: { TextButton } = {}
    for index, step in STEPS do
        steps[index] = button(panel, "Step" .. index, if step > 0 then `+{step}` else `−{-step}`, nil, function()
            set(Panel.step(Panel.read(number.Text, floor), step))
        end)
    end

    local function put(item: GuiObject, rect: Rect)
        item.Position, item.Size = UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h)
    end
    local function place()
        local size = gui.AbsoluteSize
        local layout = Panel.measure(size.X, size.Y)
        put(entry, layout.entry)
        put(panel, layout.panel)
        put(title, layout.title)
        put(shut, layout.close)
        put(number, layout.number)
        put(go, layout.go)
        for index, item in steps do
            put(item, layout.steps[index])
        end
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
    UserInputService.InputBegan:Connect(function(input: InputObject)
        if panel.Visible and input.KeyCode == Enum.KeyCode.ButtonB then
            close()
        end
    end)

    return {
        offer = function(isOffered: boolean)
            if gui.Enabled ~= isOffered then
                gui.Enabled = isOffered
                if isOffered then
                    place()
                else
                    close()
                end
            end
        end,
        open = function(from: number)
            set(math.clamp(from, FIRST, LAST))
            panel.Visible = true
            if string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) then
                GuiService.SelectedObject = go
            end
        end,
        close = close,
        isOpen = function()
            return panel.Visible
        end,
    }
end

return table.freeze(Panel)
