--!strict
-- The chest screen: three chests side by side, each with a picture of the armor inside, what it does and one button.
-- It only draws and reports presses. GearState decides what a card says and GearLayout where everything goes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gear = require(ReplicatedStorage.ASCEND.Gear)
local GearLayout = require(script.Parent.GearLayout)
local GearModels = require(script.Parent.Parent.Art.GearModels)
local GearState = require(script.Parent.GearState)
local UIState = require(script.Parent.Slice0UIState)
local Theme = require(script.Parent.Slice0UITheme)

export type Shown = GearState.View & {
    level: number, xp: number, xpToNextLevel: number, maxMana: number, message: string?,
}
type CardParts = {
    frame: Frame, picture: ViewportFrame, camera: Camera, name: TextLabel, effects: TextLabel, button: TextButton,
    chest: GearModels.Chest, action: ("Buy" | "Wear")?, id: string?, look: string,
}
export type Panel = {
    cards: { CardParts },
    render: (shown: Shown) -> (),
    turn: (age: number, owned: { [string]: boolean }, reduced: boolean) -> (),
    setVisible: (visible: boolean) -> (),
    hideNow: () -> (),
}
type Look = { fill: string, text: string, stroke: string }

-- One strong button per card at most: only a chest that can be opened is bright.
local LOOKS: { [string]: Look } = {
    Buy = { fill = "lilac", text = "obsidian", stroke = "pearl" },
    Wear = { fill = "slate", text = "ivory", stroke = "lilac" },
    Worn = { fill = "violetDeep", text = "lilac", stroke = "violet" },
    Short = { fill = "charcoal", text = "muted", stroke = "silverDeep" },
    Wait = { fill = "charcoal", text = "muted", stroke = "silverDeep" },
}

local function ink(name: string): Color3
    return assert(Theme.color(name), name)
end

local function put(object: GuiObject, rect: GearLayout.Rect)
    object.Position = UDim2.fromOffset(rect.x, rect.y)
    object.Size = UDim2.fromOffset(rect.w, rect.h)
end

local function text(parent: Instance, name: string, size: number, color: string, title: boolean): TextLabel
    local label = Instance.new("TextLabel")
    label.Name = name
    label.Text = ""
    label.TextWrapped = true
    label.TextXAlignment = Enum.TextXAlignment.Left
    Theme.styleLabel(label, size, color, title)
    label.Parent = parent
    return label
end

local function newCard(parent: Frame, index: number, chest: Gear.Chest): CardParts
    local armor = Gear.armor[chest.armorId]
    local frame = Instance.new("Frame")
    frame.Name = chest.id
    frame.BackgroundColor3 = ink("panelRaised")
    frame.BorderSizePixel = 0
    frame.Parent = parent
    Theme.applyCorner(frame, 12)
    Theme.applyStroke(frame, "silverDeep", 1)
    Theme.applyVerticalGradient(frame, "plum", "obsidian")

    local picture = Instance.new("ViewportFrame")
    picture.Name = "Picture"
    picture.BackgroundTransparency = 1
    picture.Ambient = Color3.fromRGB(150, 140, 176)
    picture.LightColor = Color3.fromRGB(255, 246, 236)
    picture.LightDirection = Vector3.new(0.6, -0.7, 0.9)
    picture.Parent = frame
    local world = Instance.new("WorldModel")
    world.Parent = picture
    GearModels.dressFigure(GearModels.mannequin(world), chest.armorId)
    local box = GearModels.chest(world)
    local camera = Instance.new("Camera")
    camera.FieldOfView = 34
    camera.Parent = picture
    picture.CurrentCamera = camera

    local name = text(frame, "Name", 18, "ivory", true)
    name.Text = armor.name
    local effects = text(frame, "Effects", 14, "lilac", false)
    effects.TextYAlignment = Enum.TextYAlignment.Top
    effects.Text = table.concat(GearState.effects(armor), "\n")
    local button = Instance.new("TextButton")
    button.Name = "Action"
    button.LayoutOrder = index
    button.AutoButtonColor = false
    button.BorderSizePixel = 0
    button.Font = Enum.Font.GothamBold
    button.TextSize = 15
    button.Selectable = true
    button.Parent = frame
    Theme.applyCorner(button, 10)
    Theme.applyStroke(button, "silverDeep", 1.2)
    return {
        frame = frame, picture = picture, camera = camera, name = name, effects = effects, button = button,
        chest = box, action = nil, id = nil, look = "",
    }
end

local function new(gui: ScreenGui, onAction: (action: "Buy" | "Wear", id: string) -> (), onClose: () -> ()): Panel
    -- Stops presses from reaching the world and other menus behind it.
    local shade = Instance.new("TextButton")
    shade.Name = "Shade"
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
    panel.Name = "Chests"
    panel.Visible = false
    panel.Parent = gui
    Theme.stylePanel(panel)
    Theme.styleMistPanel(panel)
    local title = text(panel, "Title", 26, "ivory", true)
    title.Text = "Chests & Armor"
    local gold = text(panel, "Gold", 18, "gold", true)
    gold.TextXAlignment = Enum.TextXAlignment.Right
    local level = text(panel, "Level", 14, "lilac", false)
    local message = text(panel, "Message", 13, "silver", false)
    local close = Instance.new("TextButton")
    close.Name = "Close"
    close.Text = "×"
    close.TextSize = 30
    close.Font = Enum.Font.GothamMedium
    close.TextColor3 = ink("parchment")
    close.BackgroundTransparency = 1
    close.Selectable = true
    close.Parent = panel
    close.Activated:Connect(function()
        onClose()
    end)

    local cards: { CardParts } = {}
    for index, chest in Gear.chests do
        local card = newCard(panel, index, chest)
        table.insert(cards, card)
        card.button.Activated:Connect(function()
            local action, id = card.action, card.id
            if id and action == "Buy" then
                onAction("Buy", id)
            elseif id and action == "Wear" then
                onAction("Wear", id)
            end
        end)
    end

    local function resize()
        local size = gui.AbsoluteSize
        if size.X < 1 or size.Y < 1 then
            return
        end
        local layout = GearLayout.measure(size.X, size.Y, #cards)
        put(panel, layout.panel)
        put(close, layout.close)
        local w, small = layout.panel.w, layout.small
        put(title, { x = 14, y = if small then 6 else 14, w = w * 0.5, h = 28 })
        title.TextSize = if small then 20 else 26
        put(gold, { x = w * 0.5, y = if small then 6 else 14, w = w * 0.5 - 64, h = 28 })
        put(level, { x = 14, y = if small then 34 else 46, w = w * 0.52, h = 20 })
        level.TextSize = if small then 11 else 14
        put(message, { x = w * 0.52, y = if small then 34 else 46, w = w * 0.48 - 64, h = 24 })
        message.TextSize = if small then 11 else 13
        message.TextXAlignment = Enum.TextXAlignment.Right
        for index, card in cards do
            put(card.frame, layout.cards[index])
            put(card.picture, layout.inside.picture)
            put(card.name, layout.inside.name)
            put(card.effects, layout.inside.effects)
            put(card.button, layout.inside.button)
            card.name.TextSize = if small then 15 else 20
            card.effects.TextSize = if small then 12 else 15
            card.button.TextSize = if small then 13 else 15
        end
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    resize()

    local function render(shown: Shown)
        gold.Text = `{math.floor(shown.gold)} Gold`
        local power = Gear.levelPower(shown.level)
        level.Text = GearState.levelLine(shown.level, power, shown.maxMana)
        message.Text = shown.message
            or (if UIState.isMaxLevel(shown.level, shown.xpToNextLevel)
                then "MAX LEVEL"
                else GearState.nextLine(shown.xp, shown.xpToNextLevel, Gear.levelPower(shown.level + 1) - power))
        message.TextColor3 = ink(if shown.message then "ivory" else "silver")
        for index, card in cards do
            local chest = Gear.chests[index]
            local state = GearState.card(chest, shown)
            card.button.Text = state.button
            card.action, card.id = state.action :: any, state.id
            if card.look ~= state.look then
                card.look = state.look
                local look = LOOKS[state.look]
                card.button.BackgroundColor3 = ink(look.fill)
                card.button.TextColor3 = ink(look.text)
                local edge = card.button:FindFirstChildOfClass("UIStroke")
                if edge then
                    edge.Color = ink(look.stroke)
                end
                local rim = card.frame:FindFirstChildOfClass("UIStroke")
                if rim then
                    rim.Color = ink(if state.look == "Worn" then "violet" else "silverDeep")
                    rim.Thickness = if state.look == "Worn" then 2 else 1
                end
            end
        end
    end

    -- Turns the figures a little. `owned` chests are gone from their picture.
    local function turn(age: number, owned: { [string]: boolean }, reduced: boolean)
        for index, card in cards do
            local has = owned[Gear.chests[index].armorId] == true
            local sway = if reduced then 0.45 else 0.45 + math.sin(age * 0.7 + index) * 0.4
            local target = if has then Vector3.new(0, -0.4, 0) else Vector3.new(0.75, -0.75, 0)
            local eye = target + CFrame.Angles(0, sway, 0) * Vector3.new(0, 1.2, if has then -10.5 else -12.5)
            card.camera.CFrame = CFrame.lookAt(eye, target)
            card.chest.pose(CFrame.new(-2.1, -3.6, -2) * CFrame.Angles(0, math.rad(-18), 0), 0, 0.2, if has then 0 else 1)
        end
    end

    return {
        cards = cards,
        render = render,
        turn = turn,
        setVisible = function(visible: boolean)
            shade.Visible = visible
            if visible then
                Theme.playPanelOpen(panel)
            else
                Theme.playPanelClose(panel)
            end
        end,
        hideNow = function()
            shade.Visible = false
            Theme.hidePanelNow(panel)
        end,
    }
end

return table.freeze({ new = new })
