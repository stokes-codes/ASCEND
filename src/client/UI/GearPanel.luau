--!strict
-- The shop: a page with chests and their armor, one with weapons and one with the three powers. Three cards are shown at a
-- time, and arrows move along the shelf. A card has a picture, what it does and one button.
-- It only draws and reports presses. GearState decides what a card says and GearLayout where everything goes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Gear = require(ReplicatedStorage.ASCEND.Gear)
local CollectionView = require(script.Parent.CollectionView)
local CollectionState = require(script.Parent.CollectionState)
local GearLayout = require(script.Parent.GearLayout)
local PowerIcons = require(script.Parent.Parent.Art.PowerIcons)
local PowerPicture = require(script.Parent.PowerPicture)
local GearModels = require(script.Parent.Parent.Art.GearModels)
local GearState = require(script.Parent.GearState)
local SwordModels = require(script.Parent.Parent.Art.SwordModels)
local Skills = require(ReplicatedStorage.ASCEND.Skills)
local Trials = require(ReplicatedStorage.ASCEND.Trials)
local UIState = require(script.Parent.Slice0UIState)
local Theme = require(script.Parent.Slice0UITheme)

export type Shown = GearState.View & {
    powerId: string?, skills: boolean, trials: { [string]: number }, level: number, xp: number, xpToNextLevel: number, maxMana: number, message: string?,
    -- Set between two floors. Powers only change in the Sanctuary.
    nextFloor: number?,
    -- Between two waves of Limitless. Like between floors, the power stays as it is.
    isBreak: boolean,
}
export type Page = "Armor" | "Swords" | "Powers"
type CardParts = {
    emblem: PowerPicture.Picture?,
    page: Page,
    frame: Frame, picture: ViewportFrame, camera: Camera, name: TextLabel, effects: TextLabel, button: TextButton,
    -- What the card is about: one of these three.
    chest: Gear.Chest?, sword: Gear.Sword?, power: string?, skills: TextLabel?,
    -- Draws the picture. Once, when the card is first seen.
    fill: (() -> ())?,
    box: GearModels.Chest?, action: ("Buy" | "Wear" | "Power")?, id: string?, look: string,
}
export type Panel = {
    -- Of the page that is open.
    cards: () -> { CollectionView.Focus },
    render: (shown: Shown) -> (),
    turn: (age: number, owned: { [string]: boolean }, reduced: boolean) -> (),
    setShopSeconds: (seconds: number?) -> (),
    setVisible: (visible: boolean) -> (),
    hideNow: () -> (),
}
local POWER_COLORS: { [string]: Color3 } = {
    Flame = Color3.fromRGB(255, 122, 66), Lightning = Color3.fromRGB(176, 148, 255), Frost = Color3.fromRGB(130, 212, 255),
}
local POWER_LINES: { [string]: string } = {
    Flame = "Area damage", Lightning = "Speed", Frost = "Control",
}
type Look = { fill: string, text: string }

-- One strong button per card at most: only a chest that can be opened is bright.
local LOOKS: { [string]: Look } = {
    Buy = { fill = "ember", text = "obsidian" },
    Wear = { fill = "lifted", text = "ivory" },
    Worn = { fill = "slate", text = "ivory" },
    Short = { fill = "locked", text = "muted" },
    Wait = { fill = "locked", text = "muted" },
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
    frame.BackgroundColor3 = ink("charcoal")
    frame.BorderSizePixel = 0
    frame.Parent = parent
    Theme.applyCorner(frame, 4)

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
    local function fill()
        if chest then
            GearModels.dressFigure(GearModels.mannequin(world), chest.armorId)
        elseif sword then
            SwordModels.show(world, sword.id)
        end
    end
    if chest then
        box = GearModels.chest(world)
    end
    local skills: TextLabel? = nil
    if power then
        local list = text(frame, "Skills", 15, "ivory", false)
        list.RichText = true
        list.TextYAlignment = Enum.TextYAlignment.Top
        list.LineHeight = 1.5
        local space = Instance.new("UIPadding")
        space.PaddingTop, space.PaddingLeft = UDim.new(0, 14), UDim.new(0, 10)
        space.Parent = list
        skills = list
    end
    local camera = Instance.new("Camera")
    camera.FieldOfView = 34
    camera.Parent = picture
    picture.CurrentCamera = camera

    local name = text(frame, "Name", 18, "ivory", true)
    name.Text = thing.name
    if power then
        name.TextScaled = true
        name.TextWrapped = false
        local bounds = Instance.new("UITextSizeConstraint")
        bounds.MaxTextSize = 25
        bounds.Parent = name
    end
    local effects = text(frame, "Effects", 14, "silver", false)
    effects.TextYAlignment = Enum.TextYAlignment.Top
    effects.Text = if power then POWER_LINES[power] else table.concat(if chest then GearState.effects(thing)
        else { GearState.effects({ protection = 0, power = thing.power })[1], GearState.sharpLine(thing.sharpTo) }, "\n")
    local button = Instance.new("TextButton")
    button.Name = "Action"
    button.LayoutOrder = index
    button.AutoButtonColor = false
    button.BorderSizePixel = 0
    button.Font = Enum.Font.BuilderSansBold
    button.TextSize = 16
    button.Selectable = true
    button.Parent = frame
    Theme.applyCorner(button, 3)
    return {
        emblem = if power then PowerPicture.new(frame, nil) else nil,
        frame = frame, picture = picture, camera = camera, name = name, effects = effects, button = button,
        page = if chest then "Armor" elseif sword then "Swords" else "Powers", chest = chest, sword = sword, power = power, skills = skills, fill = fill, box = box, action = nil, id = nil, look = "",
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
    local level = text(panel, "Level", 14, "silver", false)
    local message = text(panel, "Message", 13, "silver", false)
    local close = Instance.new("TextButton")
    close.Name = "Close"
    close.Text = "×"
    close.TextSize = 30
    close.Font = Enum.Font.BuilderSansMedium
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
            if not gui.Enabled or not shade.Visible or not panel.Visible or not card.frame.Visible then return end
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
    -- Chests and swords stand on a shelf that moves on as the player buys them, or by the arrows.
    local firsts: { [string]: number } = { Armor = 1, Swords = 1, Powers = 1 }
    local suggested: { [string]: number } = { Armor = 1, Swords = 1 }
    -- How many fit on this screen.
    local shelf = GearState.SHELF
    local counts: { [string]: number } = { Armor = #Gear.chests, Swords = #Gear.swords, Powers = #Skills.powers }
    local function placeOf(card: any): number?
        local place = card.button.LayoutOrder - firsts[card.page] + 1
        return if place >= 1 and place <= shelf then place else nil
    end
    local back, onward = Instance.new("TextButton"), Instance.new("TextButton")
    for button, sign in { [back] = "‹", [onward] = "›" } do
        button.Name = if button == back then "Back" else "Next"
        button.Text, button.TextSize, button.Font = sign, 34, Enum.Font.BuilderSansMedium
        button.AutoButtonColor, button.BorderSizePixel, button.Selectable = false, 0, true
        button.Visible = false
        button.Parent = panel
        Theme.applyCorner(button, 3)
    end
    local counter = text(panel, "Count", 13, "silver", false)
    counter.TextXAlignment = Enum.TextXAlignment.Center
    local skillsVisible = false
    local heading = text(panel, "CollectionTitle", 14, "silver", true)
    heading.Text = "Equipment collection"
    -- Share the level/title slot so purchases and Gold remain readable.
    local timer = text(panel, "TeamShopTimer", 14, "gold", true)
    timer.Visible = false
    local remaining: number? = nil
    local function showHeading()
        heading.Visible = browsing and remaining == nil
        level.Visible = not browsing and remaining == nil
        timer.Visible = remaining ~= nil
    end
    local function setShopSeconds(seconds: number?)
        if seconds == remaining then return end
        remaining = seconds
        timer.Text = if seconds then `Team leaves in {seconds}s` else ""
        showHeading()
    end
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
            local fill = card.fill
            if card.frame.Visible and panel.Visible and fill then
                card.fill = nil
                -- A model may still have to load.
                task.spawn(fill)
            end
        end
        local first, count = firsts[next], counts[next]
        local isLong = not browsing and count > shelf
        local last = math.min(first + shelf - 1, count)
        back.Visible, onward.Visible, counter.Visible = isLong, isLong, isLong
        for button, isOn in { [back] = first > 1, [onward] = last < count } do
            button.Active = isOn
            button.BackgroundColor3 = ink(if isOn then "lifted" else "charcoal")
            button.TextColor3 = ink(if isOn then "ivory" else "locked")
        end
        counter.Text = `{first}–{last}\nof {count}`
        local active = if next == "Swords" then 2 else 1
        collection.show(if browsing then (if active == 2 then "Swords" else "Armor") else nil, tabs[active])
        showHeading()
        tabs[3].Visible = skillsVisible and not browsing
        tabs[4].Text = if browsing then "Shop" else "Locker"
        local under = if browsing then collection.cards()[1] else nil
        for _, tab in tabs do
            tab.NextSelectionDown = if under then under.button else down
            local chosen = tab.Name == next
            tab.TextColor3 = ink(if chosen then "ivory" else "muted")
            local line = tab:FindFirstChild("Line")
            if line and line:IsA("Frame") then
                line.Visible = chosen
            end
        end
    end
    local resize: () -> ()
    for button, step in { [back] = -1, [onward] = 1 } do
        button.Activated:Connect(function()
            if button.Visible then
                firsts[page] = GearState.turnShelf(firsts[page], step, counts[page], shelf)
                resize()
                turnTo(page)
            end
        end)
    end
    for index, name in { "Armor", "Swords", "Powers", "Locker" } do
        local tab = Instance.new("TextButton")
        tab.Name = name
        tab.Text = if name == "Swords" then "Weapons" else name
        tab.LayoutOrder = index
        tab.AutoButtonColor = false
        tab.BorderSizePixel = 0
        tab.BackgroundTransparency = 1
        tab.Font = Enum.Font.BuilderSansBold
        tab.Selectable = true
        tab.Parent = panel
        -- The open page is underlined.
        local line = Instance.new("Frame")
        line.Name, line.BorderSizePixel, line.BackgroundColor3, line.Visible = "Line", 0, ink("ember"), false
        line.AnchorPoint, line.Position, line.Size = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 1), UDim2.new(1, -16, 0, 3)
        line.Parent = tab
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

    function resize()
        local size = gui.AbsoluteSize
        if size.X < 1 or size.Y < 1 then
            return
        end
        local layout = GearLayout.measure(size.X, size.Y, GearState.SHELF)
        if shelf ~= #layout.cards then
            shelf = #layout.cards
            for name, first in firsts do
                firsts[name] = GearState.turnShelf(first, 0, counts[name], shelf)
            end
            turnTo(page)
        end
        -- By its middle, because it opens and closes towards that.
        put(panel, layout.panel)
        panel.AnchorPoint = Vector2.new(0.5, 0.5)
        panel.Position += UDim2.fromOffset(layout.panel.w / 2, layout.panel.h / 2)
        put(close, layout.close)
        put(back, layout.back)
        put(onward, layout.next)
        put(counter, layout.count)
        local small = layout.small
        -- A tab that is not there leaves no gap.
        local column = 0
        for _, tab in tabs do
            local start = layout.tabs[1]
            local limit = if layout.gold.y > start.y then layout.close.x else layout.gold.x
            local width = CollectionState.tabWidth(start.x, limit)
            put(tab, {x=start.x + column*(width+4), y=start.y, w=width, h=start.h})
            tab.TextSize = if width < 70 then 13 elseif small then 15 else 19
            if tab.Visible then
                column += 1
            end
        end
        put(gold, layout.gold)
        Theme.resizeLabel(gold, if small then 14 else 17, false)
        collection.list.Position = UDim2.fromOffset(layout.back.x, layout.header)
        collection.list.Size = UDim2.new(1, -2 * layout.back.x, 1, -layout.header - 6)
        put(heading, layout.level)
        put(level, layout.level)
        put(timer, layout.level)
        Theme.resizeLabel(timer, if small then 12 else 14, true)
        Theme.resizeLabel(level, if small then 11 else 14, false)
        put(message, layout.message)
        Theme.resizeLabel(message, if small then 11 else 13, false)
        message.TextXAlignment = Enum.TextXAlignment.Right
        for _, card in cards do
            put(card.frame, layout.cards[placeOf(card) or 1])
            put(card.picture, layout.inside.picture)
            if card.skills then
                put(card.skills, layout.inside.picture)
                Theme.resizeLabel(card.skills, if small then 12 else 15, false)
            end
            local title = layout.inside.name
            put(card.name, title)
            if card.emblem then
                local side = title.h
                card.emblem.image.Position = UDim2.fromOffset(title.x, title.y)
                card.emblem.image.Size = UDim2.fromOffset(side, side)
                card.name.Position = UDim2.fromOffset(title.x + side + 4, title.y)
                card.name.Size = UDim2.fromOffset(title.w - side - 4, title.h)
            end
            put(card.effects, layout.inside.effects)
            put(card.button, layout.inside.button)
            Theme.resizeLabel(card.name, if small then 15 else 20, true)
            Theme.resizeLabel(card.effects, if small then 12 else 14, false)
            card.button.TextSize = if small then 14 else 16
        end
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    tabs[3]:GetPropertyChangedSignal("Visible"):Connect(resize)
    resize()

    local function render(shown: Shown)
        gold.Text = `{math.floor(shown.gold)} Gold`
        local strength = Gear.levelPower(shown.level)
        level.Text = GearState.levelLine(shown.level, strength, shown.maxMana)
        local nextFloor = shown.nextFloor
        local dull = if nextFloor then GearState.dullLine(nextFloor, Gear.keenness(shown.sword, nextFloor)) else nil
        notice = shown.message or dull
        shopLine = (if UIState.isMaxLevel(shown.level, shown.xpToNextLevel)
                then "Highest level"
                else GearState.nextLine(shown.xp, shown.xpToNextLevel, Gear.levelPower(shown.level + 1) - strength))
        message.TextColor3 = ink(if notice then "ivory" else "silver")
        collection.render(shown)
        skillsVisible = shown.skills and nextFloor == nil and not shown.isBreak
        tabs[3].Visible = skillsVisible and not browsing
        if not skillsVisible and page == "Powers" then turnTo("Armor") end
        updateMessage()
        for name, goods in { Armor = Gear.chests, Swords = Gear.swords } :: { [string]: any } do
            local first = GearState.shelf(goods, shown.owned, shelf)
            -- Only when something was bought: until then the shelf stays where the player moved it.
            if first ~= suggested[name] then
                suggested[name], firsts[name] = first, first
                resize()
                turnTo(page)
            end
        end
        for _, card in cards do
            local state = if card.chest then GearState.card(card.chest, shown)
                elseif card.sword then GearState.swordCard(card.sword, shown)
                else GearState.powerCard(card.power :: string, shown, Skills.changeLevel, Trials[card.power :: string],
                    shown.trials[card.power :: string])
            local list, power = card.skills, card.power
            if card.emblem and power then
                local icons = PowerIcons.icons[power]
                card.emblem.show(if state.look == "Short" then icons.locked else icons.ready)
            end
            if list and power then
                local lines = {}
                local input = UserInputService:GetLastInputType().Name
                for _, actionId in Skills.order do
                    local skill = Skills.get(power, actionId) :: Skills.Skill
                    table.insert(lines, if shown.level >= skill.level then Theme.skillLine(actionId, skill.name, input)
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
                card.frame.BackgroundColor3 = ink(if state.look == "Worn" then "lifted" else "charcoal")
            end
        end
    end

    -- Turns the figures a little. `owned` chests are gone from their picture.
    local function turn(age: number, owned: { [string]: boolean }, reduced: boolean)
        if browsing then return end
        for index, card in cards do
            local chest, box, sword = card.chest, card.box, card.sword
            if card.page ~= page or card.power or not card.frame.Visible then
                continue
            elseif not chest or not box then
                local length = SwordModels.length((sword :: Gear.Sword).id)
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
                if card.page == page and card.frame.Visible then
                    table.insert(open, {button=card.button, action=card.action})
                end
            end
            return open
        end,
        render = render,
        turn = turn,
        setShopSeconds = setShopSeconds,
        setVisible = function(visible: boolean)
            shade.Visible = visible
            if visible then
                Theme.playPanelOpen(panel)
                -- Now its pictures are worth drawing.
                turnTo(page)
            else
                local selected = GuiService.SelectedObject
                if selected and selected:IsDescendantOf(panel) then GuiService.SelectedObject = nil end
                Theme.playPanelClose(panel)
            end
        end,
        hideNow = function()
            shade.Visible = false
            Theme.hidePanelNow(panel)
        end,
    }
end

return table.freeze({ new = new, powerColors = POWER_COLORS })
