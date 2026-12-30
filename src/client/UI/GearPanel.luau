--!strict
-- The shop: one page with three chests and their armor, one with three of the swords and one with the three powers. A card has a picture, what it does
-- and one button.
-- It only draws and reports presses. GearState decides what a card says and GearLayout where everything goes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gear = require(ReplicatedStorage.ASCEND.Gear)
local CollectionView = require(script.Parent.CollectionView)
local CollectionState = require(script.Parent.CollectionState)
local GearLayout = require(script.Parent.GearLayout)
local GearModels = require(script.Parent.Parent.Art.GearModels)
local GearState = require(script.Parent.GearState)
local SwordModels = require(script.Parent.Parent.Art.SwordModels)
local SwordShapes = require(script.Parent.Parent.Art.SwordShapes)
local Settings = require(script.Parent.Settings)
local Skills = require(ReplicatedStorage.ASCEND.Skills)
local Trials = require(ReplicatedStorage.ASCEND.Trials)
local UIState = require(script.Parent.Slice0UIState)
local Theme = require(script.Parent.Slice0UITheme)

export type Shown = GearState.View & {
    powerId: string?, skills: boolean, trials: { [string]: number }, level: number, xp: number, xpToNextLevel: number, maxMana: number, message: string?,
    -- Set between two floors. Powers only change in the Sanctuary.
    nextFloor: number?,
}
export type Page = "Armor" | "Swords" | "Powers"
type CardParts = {
    page: Page,
    frame: Frame, picture: ViewportFrame, camera: Camera, name: TextLabel, effects: TextLabel, button: TextButton,
    -- What the card is about: one of these three.
    chest: Gear.Chest?, sword: Gear.Sword?, power: string?, skills: TextLabel?,
    box: GearModels.Chest?, action: ("Buy" | "Wear" | "Power")?, id: string?, look: string,
}
export type Panel = {
    -- Of the page that is open.
    cards: () -> { CollectionView.Focus },
    render: (shown: Shown) -> (),
    turn: (age: number, owned: { [string]: boolean }, reduced: boolean) -> (),
    setVisible: (visible: boolean) -> (),
    hideNow: () -> (),
}
local POWER_COLORS: { [string]: Color3 } = {
    Flame = Color3.fromRGB(255, 122, 66), Lightning = Color3.fromRGB(176, 148, 255), Frost = Color3.fromRGB(130, 212, 255),
}
local POWER_LINES: { [string]: string } = {
    Flame = "Area damage", Lightning = "Speed", Frost = "Control",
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

local function newCard(parent: Frame, index: number, chest: Gear.Chest?, sword: Gear.Sword?, power: string?): CardParts
    local thing: any = if power then { id = power, name = power } else sword or Gear.armor[(chest :: Gear.Chest).armorId]
    local frame = Instance.new("Frame")
    frame.Name = if chest then chest.id else thing.id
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
    local box: GearModels.Chest? = nil
    if chest then
        GearModels.dressFigure(GearModels.mannequin(world), chest.armorId)
        box = GearModels.chest(world)
    else
        if sword then
            SwordModels.show(world, sword.id)
        end
    end
    local skills: TextLabel? = nil
    if power then
        local list = text(frame, "Skills", 15, "ivory", false)
        list.RichText = true
        list.TextYAlignment = Enum.TextYAlignment.Center
        skills = list
    end
    local camera = Instance.new("Camera")
    camera.FieldOfView = 34
    camera.Parent = picture
    picture.CurrentCamera = camera

    local name = text(frame, "Name", 18, "ivory", true)
    name.Text = thing.name
    local effects = text(frame, "Effects", 14, "lilac", false)
    effects.TextYAlignment = Enum.TextYAlignment.Top
    effects.Text = if power then POWER_LINES[power] else table.concat(if chest then GearState.effects(thing)
        else { GearState.effects({ protection = 0, power = thing.power })[1], GearState.sharpLine(thing.sharpTo) }, "\n")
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
        page = if chest then "Armor" elseif sword then "Swords" else "Powers", chest = chest, sword = sword, power = power, skills = skills, box = box, action = nil, id = nil, look = "",
    }
end

local function new(gui: ScreenGui, onAction: (action: "Buy" | "Wear" | "Power", id: string) -> (), onClose: () -> ()): Panel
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
    local page: Page = "Armor"
    local tabs: { TextButton } = {}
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
    local function add(card: CardParts)
        table.insert(cards, card)
        card.button.Activated:Connect(function()
            local action, id = card.action, card.id
            if id and action == "Buy" then
                onAction("Buy", id)
            elseif id and action == "Wear" then
                onAction("Wear", id)
            elseif id and action == "Power" then
                onAction("Power", id)
            end
        end)
    end
    for index, chest in Gear.chests do
        add(newCard(panel, index, chest, nil, nil))
    end
    for index, sword in Gear.swords do
        add(newCard(panel, index, nil, sword, nil))
    end
    for index, power in Skills.powers do
        local card = newCard(panel, index, nil, nil, power)
        card.name.TextColor3 = POWER_COLORS[power]
        add(card)
    end

    local collection = CollectionView.new(panel, function(id) onAction("Wear", id) end)
    local browsing = false
    -- The swords stand on a shelf that moves on as the player buys them.
    local firstSword = 1
    local function placeOf(card: any): number?
        local place = card.button.LayoutOrder - (if card.sword then firstSword - 1 else 0)
        return if place >= 1 and place <= #Gear.chests then place else nil
    end
    local skillsVisible = false
    local heading = text(panel, "CollectionTitle", 14, "lilac", true)
    heading.Text = "Equipment collection"
    local shopLine = ""
    local notice: string? = nil
    local function updateMessage()
        message.Text = notice or (if browsing then "Select an owned item to equip" else shopLine)
    end
    local function turnTo(next: Page)
        page = next
        updateMessage()
        local down = close
        for _, card in cards do
            card.frame.Visible = not browsing and card.page == next and placeOf(card) ~= nil
            if card.frame.Visible and down == close then down = card.button end
        end
        local active = if next == "Swords" then 2 else 1
        collection.show(if browsing then (if active == 2 then "Swords" else "Armor") else nil, tabs[active])
        heading.Visible = browsing
        level.Visible = not browsing
        tabs[3].Visible = skillsVisible and not browsing
        tabs[4].Text = if browsing then "SHOP" else "LOCKER"
        local first = if browsing then collection.cards()[1] else nil
        for _, tab in tabs do
            tab.NextSelectionDown = if first then first.button else down
            local chosen = tab.Name == next
            tab.BackgroundColor3 = ink(if chosen then "violetDeep" else "charcoal")
            tab.TextColor3 = ink(if chosen then "ivory" else "silver")
            local edge = tab:FindFirstChildOfClass("UIStroke")
            if edge then
                edge.Color = ink(if chosen then "lilac" else "silverDeep")
            end
        end
    end
    for index, name in { "Armor", "Swords", "Powers", "Locker" } do
        local tab = Instance.new("TextButton")
        tab.Name = name
        tab.Text = string.upper(name)
        tab.LayoutOrder = index
        tab.AutoButtonColor = false
        tab.BorderSizePixel = 0
        tab.Font = Enum.Font.GothamBold
        tab.Selectable = true
        tab.Parent = panel
        Theme.applyCorner(tab, 10)
        Theme.applyStroke(tab, "silverDeep", 1.2)
        tab.Activated:Connect(function()
            if not tab.Visible then return end
            if name == "Locker" then
                browsing = not browsing
                turnTo(if page == "Powers" then "Armor" else page)
            else
                turnTo(name :: Page)
            end
        end)
        table.insert(tabs, tab)
    end
    turnTo(page)

    local function resize()
        local size = gui.AbsoluteSize
        if size.X < 1 or size.Y < 1 then
            return
        end
        local layout = GearLayout.measure(size.X, size.Y, #Gear.chests)
        put(panel, layout.panel)
        put(close, layout.close)
        local small = layout.small
        for index, tab in tabs do
            local start = layout.tabs[1]
            local limit = if layout.gold.y > start.y then layout.close.x else layout.gold.x
            local width = CollectionState.tabWidth(start.x, limit)
            put(tab, {x=start.x + (index-1)*(width+4), y=start.y, w=width, h=start.h})
            tab.TextSize = if width < 70 then 11 elseif small then 13 else 17
        end
        put(gold, layout.gold)
        gold.TextSize = if small then 14 else 18
        collection.list.Position = UDim2.fromOffset(layout.cards[1].x, layout.header)
        collection.list.Size = UDim2.new(1, -2 * layout.cards[1].x, 1, -layout.header - 6)
        put(heading, layout.level)
        put(level, layout.level)
        level.TextSize = if small then 11 else 14
        put(message, layout.message)
        message.TextSize = if small then 11 else 13
        message.TextXAlignment = Enum.TextXAlignment.Right
        for _, card in cards do
            put(card.frame, layout.cards[placeOf(card) or 1])
            put(card.picture, layout.inside.picture)
            if card.skills then
                put(card.skills, layout.inside.picture)
                card.skills.TextSize = if small then 12 else 16
            end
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
        local strength = Gear.levelPower(shown.level)
        level.Text = GearState.levelLine(shown.level, strength, shown.maxMana)
        local nextFloor = shown.nextFloor
        local dull = if nextFloor then GearState.dullLine(nextFloor, Gear.keenness(shown.sword, nextFloor)) else nil
        notice = shown.message or dull
        shopLine = (if UIState.isMaxLevel(shown.level, shown.xpToNextLevel)
                then "MAX LEVEL"
                else GearState.nextLine(shown.xp, shown.xpToNextLevel, Gear.levelPower(shown.level + 1) - strength))
        message.TextColor3 = ink(if notice then "ivory" else "silver")
        collection.render(shown)
        skillsVisible = shown.skills and nextFloor == nil
        tabs[3].Visible = skillsVisible and not browsing
        if not skillsVisible and page == "Powers" then turnTo("Armor") end
        updateMessage()
        local first = GearState.shelf(Gear.swords, shown.owned)
        if first ~= firstSword then
            firstSword = first
            resize()
            turnTo(page)
        end
        for _, card in cards do
            local state = if card.chest then GearState.card(card.chest, shown)
                elseif card.sword then GearState.swordCard(card.sword, shown)
                else GearState.powerCard(card.power :: string, shown, Skills.changeLevel, Trials[card.power :: string],
                    shown.trials[card.power :: string])
            local list, power = card.skills, card.power
            if list and power then
                local lines = {}
                for _, actionId in Skills.order do
                    local skill = Skills.get(power, actionId) :: Skills.Skill
                    local key = Settings.label(Settings.keyOf(actionId) or "")
                    table.insert(lines, if shown.level >= skill.level then `<b>{skill.name}</b>  [{key}]`
                        else `<font color="#8c859b">{skill.name}  ·  level {skill.level}</font>`)
                end
                list.Text = table.concat(lines, "\n")
            end
            card.button.Text = state.button
            if power then
                card.effects.Text = state.task or POWER_LINES[power]
            end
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
        if browsing then return end
        for index, card in cards do
            local chest, box, sword = card.chest, card.box, card.sword
            if card.page ~= page or card.power then
                continue
            elseif not chest or not box then
                local length = SwordShapes.shapes[(sword :: Gear.Sword).id].length
                local lean = CFrame.Angles(0, if reduced then 0.9 else 0.9 + math.sin(age * 0.7 + index) * 0.5, 0)
                -- The same distance for all three, so a longer sword looks longer.
                local eye = lean * Vector3.new(0, 0.4, -9.6)
                card.camera.CFrame = CFrame.lookAt(eye, Vector3.zero) * CFrame.Angles(0, 0, math.rad(-32) * math.min(1, length / 4))
                continue
            end
            local has = owned[chest.armorId] == true
            local sway = if reduced then 0.45 else 0.45 + math.sin(age * 0.7 + index) * 0.4
            local target = if has then Vector3.new(0, -0.4, 0) else Vector3.new(0.75, -0.75, 0)
            local eye = target + CFrame.Angles(0, sway, 0) * Vector3.new(0, 1.2, if has then -10.5 else -12.5)
            card.camera.CFrame = CFrame.lookAt(eye, target)
            box.pose(CFrame.new(-2.1, -3.6, -2) * CFrame.Angles(0, math.rad(-18), 0), 0, 0.2, if has then 0 else 1)
        end
    end

    return {
        cards = function()
            if browsing then
                local rows = collection.cards()
                if #rows == 0 then return { {button=tabs[1], action=nil} } end
                return rows
            end
            local open: { CollectionView.Focus } = {}
            for _, card in cards do
                if card.page == page then
                    table.insert(open, {button=card.button, action=card.action})
                end
            end
            return open
        end,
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
