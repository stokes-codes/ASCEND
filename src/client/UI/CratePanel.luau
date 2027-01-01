--!strict
-- The crates' screen: six tiers on top, the odds and everything that can come out below, and one button. Opening shows on the
-- same screen. Controllers/Crates holds the state and talks to the server.
local Panel = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Layout = { panel: Rect, title: Rect, gold: Rect, back: Rect, close: Rect, tabs: { Rect }, picture: Rect, name: Rect,
    odds: { Rect }, open: Rect, note: Rect, list: Rect }
export type Reveal = { picture: Rect, rarity: Rect, name: Rect, line: Rect, wear: Rect, again: Rect, done: Rect }
export type Row = { id: string, name: string, kind: string, chance: string, color: Color3 }
export type Crate = { id: string, name: string, price: number, main: Color3, light: Color3,
    odds: { { name: string, chance: string, color: Color3 } }, rows: { Row } }
export type Result = { isNew: boolean, back: number, item: string, name: string, rarity: number }
export type Actions = {
    open: (crateId: string) -> (),
    wear: (item: string) -> (),
    back: () -> (),
    -- Puts the look's model on `parent`. Yields, and says whether it is there.
    preview: (item: string, parent: GuiObject) -> boolean,
}
export type Handle = {
    open: () -> (),
    close: () -> (),
    isOpen: () -> boolean,
    render: (gold: number?, owned: { [string]: boolean }, isBusy: boolean) -> (),
    -- Plays the opening of the crate that is chosen.
    reveal: (result: Result) -> (),
    refuse: (text: string) -> (),
}

Panel.copy = table.freeze({
    title = "Crates", back = "Shop", note = "One random look. Every look of a rarity is equally likely.", have = "Yours",
    wear = "Wear it", worn = "Wearing it", again = "Open another", done = "Done",
    short = "Not enough Gold yet. Clear floors to earn more.", failed = "The crate stayed shut. Your Gold is safe.",
})

local EDGE, GAP = 8, 8
local HEAD, ROW, LINE = 44, 24, 18
local TWO_COLUMNS, LOW = 540, 420
local BEAMS, BEAMS_EACH = 10, 2

function Panel.measure(width: number, height: number): Layout
    local w, h = math.min(width - EDGE * 2, 900), math.min(height - EDGE * 2, 640)
    local isLow = h < LOW
    local pad = if isLow then 8 else 14
    local inner = w - pad * 2
    local tabH = if isLow then 44 else 72
    local tabW = (inner - GAP * 5) / 6
    local tabs: { Rect } = {}
    for index = 1, 6 do
        tabs[index] = { x = pad + (tabW + GAP) * (index - 1), y = pad + HEAD + GAP, w = tabW, h = tabH }
    end
    local top = pad + HEAD + GAP + tabH + GAP
    local bottom = h - pad
    local isWide = w >= TWO_COLUMNS
    local leftW = if isWide then math.floor(inner * 0.48) else inner
    -- Name, odds and button under or beside the picture of the crate.
    local oddsH = LINE * 5
    local leftBottom = if isWide then bottom else top + 24 + oddsH + GAP + 44 + LINE + GAP
    local openY = leftBottom - 44 - LINE - 2
    local side = math.min(openY - GAP - top, leftW * 0.46)
    local picture, textX, textY = { x = pad, y = top, w = side, h = side }, pad + side + 12, top
    if isWide and not isLow then
        -- Room for a large crate with its odds below.
        textX, textY = pad, openY - GAP - oddsH - 28
        picture = { x = pad, y = top, w = leftW, h = textY - GAP - top }
    end
    local textW = pad + leftW - textX
    local odds: { Rect } = {}
    for index = 1, 5 do
        odds[index] = { x = textX, y = textY + 24 + LINE * (index - 1), w = textW, h = LINE }
    end
    local listX, listY = if isWide then pad + leftW + 14 else pad, if isWide then top else leftBottom + GAP
    return {
        panel = { x = (width - w) / 2, y = (height - h) / 2, w = w, h = h },
        title = { x = pad, y = pad, w = inner - 88 - HEAD - 120 - GAP * 3, h = HEAD },
        gold = { x = w - pad - HEAD - 88 - 120 - GAP * 2, y = pad, w = 120, h = HEAD },
        back = { x = w - pad - HEAD - 88 - GAP, y = pad, w = 88, h = HEAD },
        close = { x = w - pad - HEAD, y = pad, w = HEAD, h = HEAD },
        tabs = tabs,
        picture = picture,
        name = { x = textX, y = textY, w = textW, h = 24 },
        odds = odds,
        open = { x = pad, y = openY, w = leftW, h = 44 },
        note = { x = pad, y = openY + 46, w = leftW, h = LINE },
        list = { x = listX, y = listY, w = w - pad - listX, h = bottom - listY },
    }
end

function Panel.measureReveal(w: number, h: number): Reveal
    local words = 24 + 34 + 22
    local pad = if h < LOW then 8 else 16
    local buttonW = math.min((w - 24 - GAP * 2) / 3, 190)
    local side = math.min(h - pad * 2 - words - 44 - 12, w - 24, 380)
    local top = pad + math.max(h - pad * 2 - words - 44 - 12 - side, 0) / 2
    local x = (w - buttonW * 3 - GAP * 2) / 2
    local buttonY = top + side + words + 12
    return {
        picture = { x = (w - side) / 2, y = top, w = side, h = side },
        rarity = { x = 12, y = top + side, w = w - 24, h = 24 },
        name = { x = 12, y = top + side + 24, w = w - 24, h = 34 },
        line = { x = 12, y = top + side + 58, w = w - 24, h = 22 },
        wear = { x = x, y = buttonY, w = buttonW, h = 44 },
        again = { x = x + buttonW + GAP, y = buttonY, w = buttonW, h = 44 },
        done = { x = x + (buttonW + GAP) * 2, y = buttonY, w = buttonW, h = 44 },
    }
end

function Panel.openText(price: number, gold: number?, isBusy: boolean): string
    if isBusy then
        return "One moment..."
    elseif gold and gold < price then
        return `{price - gold} more Gold`
    end
    return `Open for {price} Gold`
end

function Panel.resultText(result: { isNew: boolean, back: number }): string
    return if result.isNew then "New look" else `You have it already. {result.back} Gold back.`
end

function Panel.new(playerGui: Instance, crates: { Crate }, rarities: { { name: string, color: Color3 } }, actions: Actions): Handle
    local GuiService = game:GetService("GuiService")
    local RunService = game:GetService("RunService")
    local UserInputService = game:GetService("UserInputService")
    local CrateMotion = require(script.Parent.Parent.Effects.CrateMotion)
    local GearModels = require(script.Parent.Parent.Art.GearModels)
    local Theme = require(script.Parent.Slice0UITheme)

    local chosen = 1
    local gold: number? = nil
    local owned: { [string]: boolean } = {}
    local isBusy = false

    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "ASCENDCrates", false, 42, false
    -- Children stay above their own parent, so the look is not hidden by its picture's background.
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = playerGui
    local shade = Instance.new("TextButton")
    shade.Name, shade.Text, shade.AutoButtonColor, shade.Selectable = "Shade", "", false, false
    shade.BackgroundColor3, shade.BackgroundTransparency, shade.BorderSizePixel = assert(Theme.color("void"), "void"), 0.35, 0
    shade.Position, shade.Size = UDim2.fromScale(0, -0.2), UDim2.fromScale(1, 1.4)
    shade.Parent = gui

    local function put(item: GuiObject, rect: Rect)
        item.Position, item.Size = UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h)
    end
    local function box(parent: Instance, name: string): Frame
        local made = Instance.new("Frame")
        made.Name, made.BorderSizePixel, made.SelectionGroup = name, 0, true
        for _, way in { "SelectionBehaviorUp", "SelectionBehaviorDown", "SelectionBehaviorLeft", "SelectionBehaviorRight" } do
            (made :: any)[way] = Enum.SelectionBehavior.Stop
        end
        made.ClipsDescendants = true
        made.Parent = parent
        Theme.stylePanel(made)
        Theme.styleMistPanel(made)
        return made
    end
    local function label(parent: Instance, name: string, text: string, size: number, color: string, title: boolean): TextLabel
        local made = Instance.new("TextLabel")
        made.Name, made.Text = name, text
        Theme.styleLabel(made, size, color, title)
        made.TextXAlignment = Enum.TextXAlignment.Left
        made.TextTruncate = Enum.TextTruncate.AtEnd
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
    -- A crate in a picture of its own.
    type Stage = { view: ViewportFrame, pose: (lid: number, glow: number, shown: number, shake: number) -> (), paint: (main: Color3, light: Color3) -> () }
    local function stage(parent: Instance): Stage
        local view = Instance.new("ViewportFrame")
        view.Name, view.BackgroundTransparency, view.BorderSizePixel = "Crate", 1, 0
        view.Ambient, view.LightColor, view.LightDirection = Color3.fromRGB(150, 142, 170), Color3.fromRGB(255, 246, 236), Vector3.new(0.5, -0.8, 1)
        local world = Instance.new("WorldModel")
        world.Parent = view
        local camera = Instance.new("Camera")
        camera.FieldOfView = 30
        camera.CFrame = CFrame.lookAt(Vector3.new(-2.1, 3, -5.2), Vector3.new(0, 0.95, 0))
        camera.Parent = view
        view.CurrentCamera = camera
        view.Parent = parent
        local chest = GearModels.chest(world)
        return {
            view = view, paint = chest.paint,
            pose = function(lid, glow, shown, shake)
                chest.pose(CFrame.new(0, math.abs(shake) * 0.08, 0) * CFrame.Angles(0, 0, shake * 0.06), lid, glow, shown)
            end,
        }
    end

    local hide: () -> ()
    local panel = box(gui, "Panel")
    local title = label(panel, "Title", Panel.copy.title, 24, "ivory", true)
    local balance = label(panel, "Gold", "", 16, "gold", true)
    balance.TextXAlignment = Enum.TextXAlignment.Right
    local back = button(panel, "Back", Panel.copy.back, nil, function()
        hide()
        actions.back()
    end)
    local close = button(panel, "Close", "×", nil, function()
        hide()
    end)
    close.TextSize = 26
    local picture = stage(panel)
    picture.pose(0, 0.6, 1, 0)
    local name = label(panel, "Name", "", 18, "ivory", true)
    local open = button(panel, "Open", "", "ember", function()
        actions.open(crates[chosen].id)
    end)
    local note = label(panel, "Note", Panel.copy.note, 13, "silver", false)
    local list = Instance.new("ScrollingFrame")
    list.Name, list.BackgroundTransparency, list.BorderSizePixel, list.ScrollBarThickness = "Contents", 1, 0, 5
    list.ScrollBarImageColor3, list.ScrollingDirection = assert(Theme.color("lifted"), "lifted"), Enum.ScrollingDirection.Y
    -- A controller scrolls it with the right stick.
    list.Selectable = true
    list.Parent = panel

    type Pair = { name: TextLabel, chance: TextLabel }
    local odds: { Pair } = {}
    for index = 1, #rarities do
        local row: Pair = { name = label(panel, `Rarity{index}`, "", 14, "ivory", false), chance = label(panel, `Chance{index}`, "", 14, "ivory", false) }
        row.chance.TextXAlignment = Enum.TextXAlignment.Right
        odds[index] = row
    end
    local tabs: { TextButton } = {}
    local choose: (index: number) -> ()
    for index, crate in crates do
        local tab = button(panel, "Tab_" .. crate.id, "", nil, function()
            choose(index)
        end)
        tab.TextWrapped = true
        local bar = Instance.new("Frame")
        bar.Name, bar.BorderSizePixel, bar.BackgroundColor3 = "Bar", 0, crate.light
        bar.AnchorPoint, bar.Position, bar.Size = Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.new(1, 0, 0, 4)
        bar.Parent = tab
        tabs[index] = tab
    end
    type Entry = { frame: Frame, id: string, chance: TextLabel, text: string }
    local entries: { Entry } = {}

    -- The opening, over everything else on this screen.
    local reveal = box(gui, "Reveal")
    reveal.Visible = false
    local revealStage = stage(reveal)
    local itemPicture = Instance.new("Frame")
    itemPicture.Name, itemPicture.BorderSizePixel = "Item", 0
    itemPicture.AnchorPoint = Vector2.new(0.5, 0.5)
    itemPicture.ZIndex = 2
    -- Beams behind the look, more of them the rarer it is.
    local beams: { Frame } = {}
    for index = 1, BEAMS do
        local beam = Instance.new("Frame")
        beam.Name, beam.BorderSizePixel, beam.Visible, beam.AnchorPoint = "Beam", 0, false, Vector2.new(0.5, 0.5)
        local fade = Instance.new("UIGradient")
        fade.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(1, 1),
        })
        fade.Rotation = 90
        fade.Parent = beam
        beam.Parent = reveal
        beams[index] = beam
    end
    itemPicture.Parent = reveal
    Theme.applyCorner(itemPicture, 6)
    local itemShade = Instance.new("UIGradient")
    itemShade.Rotation = 90
    itemShade.Parent = itemPicture
    local itemWord = label(itemPicture, "Kind", "", 18, "ivory", true)
    itemWord.TextXAlignment, itemWord.Size = Enum.TextXAlignment.Center, UDim2.fromScale(1, 1)
    local rarityWord = label(reveal, "Rarity", "", 18, "ivory", true)
    local itemName = label(reveal, "Name", "", 26, "ivory", true)
    local itemLine = label(reveal, "Line", "", 15, "silver", false)
    for _, word in { rarityWord, itemName, itemLine } do
        word.TextXAlignment, word.ZIndex = Enum.TextXAlignment.Center, 3
        Theme.liftLabel(word)
    end
    local current: Result? = nil
    local wear = button(reveal, "Wear", Panel.copy.wear, "ember", function() end)
    local again = button(reveal, "Again", Panel.copy.again, nil, function()
        actions.open(crates[chosen].id)
    end)
    local done = button(reveal, "Done", Panel.copy.done, nil, function() end)
    for _, press in { wear, again, done } do
        press.ZIndex = 3
    end
    local startedAt, finished = 0, true
    -- Counts the openings, so a model that loads late does not land on the next one.
    local opening = 0

    local function usesPad(): boolean
        return string.find(UserInputService:GetLastInputType().Name, "Gamepad", 1, true) ~= nil
    end
    local function refresh()
        local crate = crates[chosen]
        balance.Text = if gold then `{gold} Gold` else ""
        open.Text = Panel.openText(crate.price, gold, isBusy)
        local canPay = not isBusy and (gold == nil or gold >= crate.price)
        open.Active, open.BackgroundTransparency = canPay, if canPay then 0 else 0.45
        again.Text = if isBusy then "One moment..." elseif canPay then `{Panel.copy.again}: {crate.price}` else Panel.openText(crate.price, gold, false)
        again.Active, again.BackgroundTransparency = canPay, if canPay then 0 else 0.45
        for _, entry in entries do
            entry.chance.Text = if owned[entry.id] then `{Panel.copy.have}  ·  {entry.text}` else entry.text
        end
    end

    local function place()
        local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
        if width <= 1 or height <= 1 then
            return
        end
        local at = Panel.measure(width, height)
        put(panel, at.panel)
        put(reveal, at.panel)
        for index, tab in tabs do
            put(tab, at.tabs[index])
            tab.TextSize = if at.tabs[index].w < 90 then 13 else 15
        end
        for index, row in odds do
            put(row.name, at.odds[index])
            put(row.chance, at.odds[index])
        end
        for item, rect in {
            [title] = at.title, [balance] = at.gold, [back] = at.back, [close] = at.close, [picture.view] = at.picture,
            [name] = at.name, [open] = at.open, [note] = at.note, [list] = at.list,
        } :: { [GuiObject]: Rect } do
            put(item, rect)
        end
        local show = Panel.measureReveal(at.panel.w, at.panel.h)
        for item, rect in {
            [revealStage.view] = show.picture, [rarityWord] = show.rarity, [itemName] = show.name, [itemLine] = show.line,
            [wear] = show.wear, [again] = show.again, [done] = show.done,
        } :: { [GuiObject]: Rect } do
            put(item, rect)
        end
        itemPicture.Position = UDim2.fromOffset(show.picture.x + show.picture.w / 2, show.picture.y + show.picture.h / 2)
        itemPicture.Size = UDim2.fromOffset(show.picture.w - 12, show.picture.h - 12)
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

    function choose(index: number)
        chosen = index
        local crate = crates[index]
        note.Text = Panel.copy.note
        name.Text = crate.name
        picture.paint(crate.main, crate.light)
        for place, tab in tabs do
            tab.Text = string.gsub(crates[place].name, " Crate$", "")
            tab.BackgroundColor3 = assert(Theme.color(if place == index then "lifted" else "slate"), "tab")
        end
        for place, row in odds do
            local entry = crate.odds[place]
            row.name.Text, row.chance.Text = entry.name, entry.chance
            row.name.TextColor3, row.chance.TextColor3 = entry.color, entry.color
        end
        for _, entry in entries do
            entry.frame:Destroy()
        end
        table.clear(entries)
        for order, row in crate.rows do
            local frame = Instance.new("Frame")
            frame.Name, frame.BorderSizePixel = row.id, 0
            frame.BackgroundColor3, frame.BackgroundTransparency = assert(Theme.color("charcoal"), "charcoal"), if order % 2 == 0 then 1 else 0.4
            frame.Position, frame.Size = UDim2.fromOffset(0, ROW * (order - 1)), UDim2.new(1, -8, 0, ROW)
            frame.Parent = list
            local bar = Instance.new("Frame")
            bar.BorderSizePixel, bar.BackgroundColor3, bar.Size = 0, row.color, UDim2.new(0, 3, 1, 0)
            bar.Parent = frame
            local text = label(frame, "Name", row.name, 14, "ivory", false)
            text.Position, text.Size = UDim2.fromOffset(12, 0), UDim2.new(0.62, -12, 1, 0)
            local chance = label(frame, "Chance", row.chance, 14, "silver", false)
            chance.TextXAlignment = Enum.TextXAlignment.Right
            chance.Position, chance.Size = UDim2.fromScale(0.62, 0), UDim2.new(0.38, -6, 1, 0)
            table.insert(entries, { frame = frame, id = row.id, chance = chance, text = row.chance })
        end
        list.CanvasSize, list.CanvasPosition = UDim2.fromOffset(0, ROW * #crate.rows), Vector2.zero
        refresh()
    end

    local function endReveal()
        opening += 1
        finished, current = true, nil
        reveal.Visible, panel.Visible = false, true
        if gui.Enabled and usesPad() then
            GuiService.SelectedObject = open
        end
    end
    done.Activated:Connect(endReveal)
    wear.Activated:Connect(function()
        local shown = current
        if shown and finished then
            actions.wear(shown.item)
            wear.Text = Panel.copy.worn
        end
    end)

    local function step()
        local shown = current
        if not shown or not gui.Enabled then
            return
        end
        local age = if finished then CrateMotion.SECONDS else os.clock() - startedAt
        local look = CrateMotion.sample(age, shown.rarity, GuiService.ReducedMotionEnabled)
        local color = rarities[look.rarity].color
        revealStage.paint(crates[chosen].main, color)
        revealStage.pose(look.lid, look.glow, look.chest, look.shake)
        revealStage.view.Visible = look.chest > 0.02
        reveal.BackgroundColor3 = assert(Theme.color("mist"), "mist"):Lerp(color, 0.07 * look.glow)
        itemPicture.Visible = look.item > 0
        local size = itemPicture.Size.X.Offset
        for index, beam in beams do
            beam.Visible = look.item > 0 and index <= shown.rarity * BEAMS_EACH
            beam.BackgroundColor3, beam.Position = color, itemPicture.Position
            beam.Size = UDim2.fromOffset(math.max(size * 0.07, 6), size * 1.7 * look.item)
            beam.Rotation = 180 / (shown.rarity * BEAMS_EACH) * index + (if GuiService.ReducedMotionEnabled then 0 else os.clock() * 14 % 180)
        end
        local scale = itemPicture:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
        scale.Scale, scale.Parent = math.max(look.item, 0.01), itemPicture
        if not finished and age >= CrateMotion.SECONDS then
            finished = true
        end
        for _, item in { rarityWord, itemName, itemLine, wear, again, done } :: { GuiObject } do
            item.Visible = look.item >= 1
        end
        if finished and usesPad() and not (GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(reveal)) then
            GuiService.SelectedObject = wear
        end
    end
    RunService.PreRender:Connect(step)

    function hide()
        local selected = GuiService.SelectedObject
        if selected and selected:IsDescendantOf(gui) then
            GuiService.SelectedObject = nil
        end
        endReveal()
        gui.Enabled = false
    end
    -- Any press shows the end at once.
    shade.Activated:Connect(function()
        finished = true
    end)
    UserInputService.InputBegan:Connect(function(input)
        if not gui.Enabled then
            return
        elseif input.KeyCode == Enum.KeyCode.ButtonB then
            if current then
                endReveal()
            else
                hide()
            end
        elseif current and not finished and os.clock() - startedAt > 0.5 then
            local kind = input.UserInputType
            if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.Return then
                finished = true
            end
        end
    end)
    -- Somebody picked up a controller, or put it down. During the opening scene nothing is selected, because any press ends it.
    UserInputService.LastInputTypeChanged:Connect(function()
        if not gui.Enabled then
            return
        end
        local selected = GuiService.SelectedObject
        local isInside = selected ~= nil and selected:IsDescendantOf(gui)
        if not usesPad() then
            if isInside then
                GuiService.SelectedObject = nil
            end
        elseif not isInside then
            GuiService.SelectedObject = if not current then tabs[chosen] elseif finished then wear else nil
        end
    end)
    choose(1)

    return {
        open = function()
            place()
            gui.Enabled = true
            if usesPad() then
                GuiService.SelectedObject = tabs[chosen]
            end
        end,
        close = hide,
        isOpen = function()
            return gui.Enabled
        end,
        render = function(newGold, newOwned, newBusy)
            gold, owned, isBusy = newGold, newOwned, newBusy
            refresh()
        end,
        refuse = function(text)
            note.Text = text
            endReveal()
        end,
        reveal = function(result)
            opening += 1
            local mine = opening
            local rarity = rarities[result.rarity]
            current, startedAt, finished = result, os.clock(), false
            rarityWord.Text, rarityWord.TextColor3 = rarity.name, rarity.color
            itemName.Text, itemLine.Text, wear.Text = result.name, Panel.resultText(result), Panel.copy.wear
            itemPicture.BackgroundColor3 = Color3.new(1, 1, 1)
            local dark = assert(Theme.color("void"), "void")
            itemShade.Color = ColorSequence.new(dark:Lerp(rarity.color, 0.4), dark:Lerp(rarity.color, 0.08))
            local old = itemPicture:FindFirstChild("Preview")
            if old then
                old:Destroy()
            end
            itemWord.Text = ""
            local holder = Instance.new("Frame")
            holder.Name, holder.BackgroundTransparency, holder.Size = "Preview", 1, UDim2.fromScale(1, 1)
            holder.Parent = itemPicture
            panel.Visible, reveal.Visible = false, true
            step()
            task.spawn(function()
                if not actions.preview(result.item, holder) and mine == opening then
                    itemWord.Text = result.name
                end
            end)
        end,
    }
end

return table.freeze(Panel)
