--!strict
-- The question after Floor 100: go home, or stay and help. Two choices of the same size, for mouse, touch and controller.
-- The words are proposals. Joshua decided the choice itself on 2026-12-30.
local Prompt = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Layout = { panel: Rect, line: Rect, question: Rect, home: Rect, stay: Rect, note: Rect, stacked: boolean }
export type Handle = { show: (onChoose: (choice: string) -> ()) -> (), hide: () -> (), isOpen: () -> boolean }

Prompt.copy = table.freeze({
    line = "Keeper: You have earned your freedom. But others remain trapped within the Tower.",
    question = "What will you do?",
    home = "Go home",
    homeBody = "Walk out into the daylight.",
    stay = "Stay and help",
    stayBody = "Turn back for those still trapped.",
    staySoon = "Coming soon",
    note = "Both are a win. You keep everything you earned.",
    noteSoon = "You keep everything you earned.",
})
-- Joshua, 2027-01-01: staying is locked for now. The server has the same switch in Tower/Tuning.
Prompt.IS_STAY_OPEN = false
-- Somebody still pressing Attack from the last fight must not choose by accident.
Prompt.ARM_SECONDS = 1.2
-- Without an answer from the server the buttons come back.
Prompt.WAIT_SECONDS = 3

local ORDER = 42
local EDGE, PAD, GAP = 16, 20, 14

-- The panel in the middle of the screen, everything else from the panel's corner.
function Prompt.layout(width: number, height: number): Layout
    local w = math.min(width - EDGE * 2, 640)
    local inner = w - PAD * 2
    local stacked = inner < 440
    local low = height < 400
    local lineH, questionH, noteH = 44, 32, if stacked then 38 else 22
    local button = if low then 72 elseif stacked then 84 else 104
    local gap = if low then 8 else GAP
    local y = if low then 12 else PAD
    local line = { x = PAD, y = y, w = inner, h = lineH }
    y += lineH + gap / 2
    local question = { x = PAD, y = y, w = inner, h = questionH }
    y += questionH + gap
    local half = if stacked then inner else (inner - GAP) / 2
    local home = { x = PAD, y = y, w = half, h = button }
    local stay = if stacked then { x = PAD, y = y + button + gap, w = half, h = button }
        else { x = PAD + half + GAP, y = y, w = half, h = button }
    y = stay.y + button + gap
    local note = { x = PAD, y = y, w = inner, h = noteH }
    local h = y + noteH + (if low then 10 else 16)
    return {
        panel = { x = (width - w) / 2, y = (height - h) / 2, w = w, h = h },
        line = line, question = question, home = home, stay = stay, note = note, stacked = stacked,
    }
end

function Prompt.new(playerGui: Instance): Handle
    local GuiService = game:GetService("GuiService")
    local UserInputService = game:GetService("UserInputService")
    local Theme = require(script.Parent.Slice0UITheme)
    local gui: ScreenGui? = nil

    local inputChanged: RBXScriptConnection? = nil
    local function hide()
        if inputChanged then
            inputChanged:Disconnect()
            inputChanged = nil
        end
        if gui then
            local selected = GuiService.SelectedObject
            if selected and selected:IsDescendantOf(gui) then GuiService.SelectedObject = nil end
            gui:Destroy()
            gui = nil
        end
    end

    local function show(onChoose: (choice: string) -> ())
        hide()
        local shown = Instance.new("ScreenGui")
        gui = shown
        shown.Name = "ASCENDEnding"
        shown.ResetOnSpawn = false
        shown.DisplayOrder = ORDER
        local function ink(name: string): Color3
            return assert(Theme.color(name), name)
        end
        local shade = Instance.new("TextButton")
        shade.Name, shade.Text, shade.AutoButtonColor, shade.Selectable = "Shade", "", false, false
        shade.BackgroundColor3, shade.BackgroundTransparency, shade.BorderSizePixel = ink("void"), 0.4, 0
        shade.Position, shade.Size = UDim2.fromOffset(0, -100), UDim2.new(1, 0, 1, 200)
        shade.Parent = shown
        local panel = Instance.new("Frame")
        panel.Name = "Ending"
        panel.SelectionGroup = true
        for _, way in { "SelectionBehaviorUp", "SelectionBehaviorDown", "SelectionBehaviorLeft", "SelectionBehaviorRight" } do
            (panel :: any)[way] = Enum.SelectionBehavior.Stop
        end
        panel.Parent = shown
        Theme.stylePanel(panel)
        Theme.styleMistPanel(panel)

        local function label(parent: GuiObject, name: string, copy: string, size: number, color: string, title: boolean): TextLabel
            local made = Instance.new("TextLabel")
            made.Name, made.Text, made.TextWrapped = name, copy, true
            Theme.styleLabel(made, size, color, title)
            made.Parent = parent
            return made
        end
        local line = label(panel, "Line", Prompt.copy.line, 16, "silver", false)
        local question = label(panel, "Question", Prompt.copy.question, 26, "ivory", true)
        local note = label(panel, "Note", if Prompt.IS_STAY_OPEN then Prompt.copy.note else Prompt.copy.noteSoon, 14, "silver", false)
        local ready = false
        local buttons: { TextButton } = {}
        local function arm(on: boolean)
            ready = on
            for _, button in buttons do
                button.Active, button.Selectable = on, on
                button.BackgroundTransparency = if on then 0 else 0.45
            end
            local selected = GuiService.SelectedObject
            local owned = selected == buttons[1] or selected == buttons[2]
            if on and string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) then
                if not owned then GuiService.SelectedObject = buttons[1] end
            elseif owned then
                GuiService.SelectedObject = nil
            end
        end
        local function choice(id: string, title: string, body: string): TextButton
            local button = Instance.new("TextButton")
            button.Name, button.Text, button.AutoButtonColor, button.Selectable = id, "", false, true
            button.BackgroundColor3, button.BorderSizePixel = ink("slate"), 0
            button.Parent = panel
            Theme.applyCorner(button, 4)
            local head = label(button, "Title", title, 20, "ivory", true)
            head.Position, head.Size = UDim2.new(0, 8, 0.5, -26), UDim2.new(1, -16, 0, 26)
            local text = label(button, "Body", body, 14, "ivory", false)
            text.Position, text.Size = UDim2.new(0, 8, 0.5, 2), UDim2.new(1, -16, 0, 20)
            button.Activated:Connect(function()
                if not ready then
                    return
                end
                arm(false)
                onChoose(id)
                task.delay(Prompt.WAIT_SECONDS, function()
                    if gui == shown then
                        arm(true)
                    end
                end)
            end)
            table.insert(buttons, button)
            return button
        end
        local home = choice("Home", Prompt.copy.home, Prompt.copy.homeBody)
        local stay = choice("Stay", Prompt.copy.stay, if Prompt.IS_STAY_OPEN then Prompt.copy.stayBody else Prompt.copy.staySoon)
        if not Prompt.IS_STAY_OPEN then
            -- It stays where it was, grey, and takes no press.
            table.remove(buttons)
            stay.Active, stay.Selectable, stay.Interactable, stay.BackgroundTransparency = false, false, false, 0.6
            for _, item in stay:GetChildren() do
                if item:IsA("TextLabel") then
                    item.TextTransparency = 0.45
                end
            end
        end
        local function place()
            local size = shown.AbsoluteSize
            local layout = Prompt.layout(size.X, size.Y)
            for item, rect in {
                [panel] = layout.panel, [line] = layout.line, [question] = layout.question,
                [home] = layout.home, [stay] = layout.stay, [note] = layout.note,
            } :: { [GuiObject]: Rect } do
                item.Position, item.Size = UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h)
            end
        end
        shown.Parent = playerGui
        place()
        shown:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
        arm(false)
        inputChanged = UserInputService.LastInputTypeChanged:Connect(function()
            if gui == shown then arm(ready) end
        end)
        task.delay(Prompt.ARM_SECONDS, function()
            if gui == shown then
                arm(true)
            end
        end)
    end

    return {
        show = show,
        hide = hide,
        isOpen = function()
            return gui ~= nil
        end,
    }
end

return table.freeze(Prompt)
